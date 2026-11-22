from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.core.dependencies import get_current_user
from backend.app.models.user import User, UserProfile, UserPreference
from backend.app.schemas.auth import (
    UserOut, UserProfileUpdate, UserPreferenceUpdate,
    UserProfileOut, UserPreferenceOut
)

router = APIRouter(prefix="/users", tags=["Users & Profiles"])

@router.get("/me", response_model=UserOut)
def get_my_account(current_user: User = Depends(get_current_user)):
    return current_user

@router.put("/me/profile", response_model=UserProfileOut)
def update_my_profile(
    profile_in: UserProfileUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    profile = current_user.profile
    if not profile:
        profile = UserProfile(user_id=current_user.id)
        db.add(profile)

    if profile_in.full_name is not None:
        current_user.full_name = profile_in.full_name
    if profile_in.bio is not None:
        profile.bio = profile_in.bio
    if profile_in.city is not None:
        profile.city = profile_in.city
    if profile_in.profile_photo_url is not None:
        profile.profile_photo_url = profile_in.profile_photo_url
    if profile_in.emergency_number is not None:
        profile.emergency_number = profile_in.emergency_number

    db.commit()
    db.refresh(profile)
    return profile

@router.put("/me/preferences", response_model=UserPreferenceOut)
def update_my_preferences(
    pref_in: UserPreferenceUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    pref = current_user.preferences
    if not pref:
        pref = UserPreference(user_id=current_user.id)
        db.add(pref)

    for field, val in pref_in.dict(exclude_unset=True).items():
        setattr(pref, field, val)

    db.commit()
    db.refresh(pref)
    return pref

@router.post("/me/switch-mode")
def switch_active_mode(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    pref = current_user.preferences
    if not pref:
        pref = UserPreference(user_id=current_user.id, active_mode="passenger")
        db.add(pref)

    new_mode = "driver" if pref.active_mode == "passenger" else "passenger"
    pref.active_mode = new_mode
    db.commit()
    return {"message": f"Switched to {new_mode} mode", "active_mode": new_mode}

@router.delete("/me")
def delete_my_account(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    current_user.is_active = False
    current_user.email = f"deleted_{current_user.id}_{current_user.email}"
    current_user.phone = f"deleted_{current_user.id}_{current_user.phone}"
    db.commit()
    return {"message": "Account has been successfully deactivated and marked for deletion"}
