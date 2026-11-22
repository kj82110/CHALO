from pydantic import BaseModel, EmailStr, Field
from typing import Optional
from datetime import datetime
from backend.app.models.user import UserRole

class UserRegister(BaseModel):
    email: EmailStr
    phone: str = Field(..., min_length=10, max_length=15)
    password: str = Field(..., min_length=6)
    full_name: str = Field(..., min_length=2, max_length=100)
    role: Optional[UserRole] = UserRole.PASSENGER
    city: Optional[str] = "Phagwara"

class UserLogin(BaseModel):
    email_or_phone: str
    password: str

class OtpRequest(BaseModel):
    phone_or_email: str
    otp_type: str = "registration"

class OtpVerify(BaseModel):
    phone_or_email: str
    otp_code: str
    otp_type: str = "registration"

class PasswordReset(BaseModel):
    phone_or_email: str
    otp_code: str
    new_password: str = Field(..., min_length=6)

class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    user: "UserOut"

class UserProfileUpdate(BaseModel):
    full_name: Optional[str] = None
    bio: Optional[str] = None
    city: Optional[str] = None
    profile_photo_url: Optional[str] = None
    emergency_number: Optional[str] = None

class UserPreferenceUpdate(BaseModel):
    language: Optional[str] = None
    theme: Optional[str] = None
    active_mode: Optional[str] = None
    allow_smoking: Optional[bool] = None
    allow_music: Optional[bool] = None
    allow_pets: Optional[bool] = None
    women_only_pref: Optional[bool] = None
    notifications_enabled: Optional[bool] = None

class UserProfileOut(BaseModel):
    id: int
    bio: Optional[str] = None
    city: str
    profile_photo_url: Optional[str] = None
    emergency_number: Optional[str] = None
    rating_average: int
    rating_count: int

    class Config:
        from_attributes = True

class UserPreferenceOut(BaseModel):
    language: str
    theme: str
    active_mode: str
    allow_smoking: bool
    allow_music: bool
    allow_pets: bool
    women_only_pref: bool
    notifications_enabled: bool

    class Config:
        from_attributes = True

class UserOut(BaseModel):
    id: int
    email: str
    phone: str
    full_name: str
    role: UserRole
    is_active: bool
    is_verified: bool
    created_at: datetime
    profile: Optional[UserProfileOut] = None
    preferences: Optional[UserPreferenceOut] = None

    class Config:
        from_attributes = True

TokenResponse.model_rebuild()
