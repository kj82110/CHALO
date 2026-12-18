from datetime import datetime, timedelta
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.core.config import settings
from backend.app.core.security import (
    get_password_hash, verify_password,
    create_access_token, create_refresh_token,
    decode_token, generate_otp_code
)
from backend.app.models.user import User, UserProfile, UserPreference, OtpVerification, SessionToken, UserRole
from backend.app.schemas.auth import (
    UserRegister, UserLogin, TokenResponse,
    OtpRequest, OtpVerify, PasswordReset, UserOut
)

router = APIRouter(prefix="/auth", tags=["Authentication"])

@router.post("/register", response_model=TokenResponse, status_code=status.HTTP_201_CREATED)
def register(user_in: UserRegister, db: Session = Depends(get_db)):
    # Check duplicate email
    if db.query(User).filter(User.email == user_in.email).first():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email already registered")
    
    # Check duplicate phone
    if db.query(User).filter(User.phone == user_in.phone).first():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Phone number already registered")

    user = User(
        email=user_in.email,
        phone=user_in.phone,
        hashed_password=get_password_hash(user_in.password),
        full_name=user_in.full_name,
        role=user_in.role or UserRole.PASSENGER,
        is_active=True,
        is_verified=False
    )
    db.add(user)
    db.flush()

    # Create associated default profile & preferences
    profile = UserProfile(
        user_id=user.id,
        city=user_in.city or "Phagwara"
    )
    db.add(profile)

    preferences = UserPreference(
        user_id=user.id,
        language="en",
        theme="system",
        active_mode="driver" if user.role == UserRole.DRIVER else "passenger"
    )
    db.add(preferences)

    # Automatically generate initial welcome referral code
    from backend.app.models.community import Referral
    from backend.app.core.security import generate_reference_code
    referral = Referral(
        referrer_id=user.id,
        referral_code=f"CHALO-{user.full_name[:4].upper()}{user.id}X",
        reward_paise=5000
    )
    db.add(referral)

    db.commit()
    db.refresh(user)

    access_token = create_access_token(user.id)
    refresh_token = create_refresh_token(user.id)

    # Store refresh session
    session = SessionToken(
        user_id=user.id,
        token=refresh_token,
        expires_at=datetime.utcnow() + timedelta(minutes=settings.REFRESH_TOKEN_EXPIRE_MINUTES)
    )
    db.add(session)
    db.commit()

    return TokenResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        user=user
    )

@router.post("/login", response_model=TokenResponse)
def login(login_in: UserLogin, db: Session = Depends(get_db)):
    user = db.query(User).filter(
        (User.email == login_in.email_or_phone) | (User.phone == login_in.email_or_phone)
    ).first()

    if not user or not verify_password(login_in.password, user.hashed_password):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid email/phone or password")

    if not user.is_active:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Account is suspended or deactivated")

    access_token = create_access_token(user.id)
    refresh_token = create_refresh_token(user.id)

    session = SessionToken(
        user_id=user.id,
        token=refresh_token,
        expires_at=datetime.utcnow() + timedelta(minutes=settings.REFRESH_TOKEN_EXPIRE_MINUTES)
    )
    db.add(session)
    db.commit()

    return TokenResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        user=user
    )

@router.post("/otp/request")
def request_otp(otp_in: OtpRequest, db: Session = Depends(get_db)):
    # Check rate limit/resend limit
    recent_otps = db.query(OtpVerification).filter(
        OtpVerification.phone_or_email == otp_in.phone_or_email,
        OtpVerification.created_at >= datetime.utcnow() - timedelta(minutes=15)
    ).count()

    if recent_otps >= settings.OTP_MAX_RESEND_LIMIT:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Too many OTP requests. Please wait a few minutes before trying again."
        )

    otp_val = generate_otp_code()
    otp_record = OtpVerification(
        phone_or_email=otp_in.phone_or_email,
        otp_code=otp_val,
        otp_type=otp_in.otp_type,
        expires_at=datetime.utcnow() + timedelta(seconds=settings.OTP_EXPIRY_SECONDS),
        is_used=False
    )
    db.add(otp_record)
    db.commit()

    # Never expose OTP in production responses; in development simulation mode, indicate clearly
    return {
        "message": f"OTP sent successfully to {otp_in.phone_or_email}.",
        "simulated_mode": settings.SIMULATED_OTP_MODE,
        "dev_hint": "In simulated development mode, use standard test OTP: 123456" if settings.SIMULATED_OTP_MODE else None,
        "expires_in_seconds": settings.OTP_EXPIRY_SECONDS
    }

@router.post("/otp/verify")
def verify_otp(verify_in: OtpVerify, db: Session = Depends(get_db)):
    otp_record = db.query(OtpVerification).filter(
        OtpVerification.phone_or_email == verify_in.phone_or_email,
        OtpVerification.otp_type == verify_in.otp_type,
        OtpVerification.is_used == False
    ).order_by(OtpVerification.created_at.desc()).first()

    if not otp_record:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="No active OTP found for this contact")

    if otp_record.expires_at < datetime.utcnow():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="OTP has expired. Please request a new one.")

    if otp_record.attempts_count >= 5:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Too many invalid OTP attempts. Please request a new OTP."
        )

    # Match code or accept dev default only when simulated mode is active
    is_valid_otp = (
        otp_record.otp_code == verify_in.otp_code
        or (settings.SIMULATED_OTP_MODE and verify_in.otp_code == settings.SIMULATED_DEFAULT_OTP)
    )
    if not is_valid_otp:
        otp_record.attempts_count += 1
        db.commit()
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid OTP code")

    otp_record.is_used = True
    
    # Mark user verified if exists
    user = db.query(User).filter(
        (User.email == verify_in.phone_or_email) | (User.phone == verify_in.phone_or_email)
    ).first()
    if user:
        user.is_verified = True

    db.commit()

    return {"message": "OTP verified successfully", "verified": True}

@router.post("/password-reset")
def reset_password(reset_in: PasswordReset, db: Session = Depends(get_db)):
    # Verify OTP first
    otp_record = db.query(OtpVerification).filter(
        OtpVerification.phone_or_email == reset_in.phone_or_email,
        OtpVerification.otp_type == "reset_password",
        OtpVerification.is_used == False
    ).order_by(OtpVerification.created_at.desc()).first()

    if not otp_record or otp_record.expires_at < datetime.utcnow():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid or expired OTP for password reset")

    is_valid_reset_otp = (
        otp_record.otp_code == reset_in.otp_code
        or (settings.SIMULATED_OTP_MODE and reset_in.otp_code == settings.SIMULATED_DEFAULT_OTP)
    )
    if not is_valid_reset_otp:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid OTP code")

    user = db.query(User).filter(
        (User.email == reset_in.phone_or_email) | (User.phone == reset_in.phone_or_email)
    ).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    user.hashed_password = get_password_hash(reset_in.new_password)
    otp_record.is_used = True
    db.commit()

    return {"message": "Password reset successfully. You can now log in with your new password."}
