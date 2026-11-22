from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime
from backend.app.models.vehicle import VehicleType, VerificationStatus

class VehicleCreate(BaseModel):
    make: str = Field(..., max_length=50) # e.g. Maruti Suzuki
    model: str = Field(..., max_length=50) # e.g. Swift
    year: int = Field(..., ge=1995, le=2030)
    color: str = Field(..., max_length=30)
    license_plate: str = Field(..., max_length=30)
    vehicle_type: VehicleType = VehicleType.SEDAN
    seating_capacity: int = Field(5, ge=2, le=20)
    available_passenger_seats: int = Field(4, ge=1, le=19)
    photo_url: Optional[str] = None

class VehicleUpdate(BaseModel):
    make: Optional[str] = None
    model: Optional[str] = None
    year: Optional[int] = None
    color: Optional[str] = None
    available_passenger_seats: Optional[int] = None
    photo_url: Optional[str] = None

class VehicleOut(BaseModel):
    id: int
    driver_id: int
    make: str
    model: str
    year: int
    color: str
    license_plate: str
    vehicle_type: VehicleType
    seating_capacity: int
    available_passenger_seats: int
    photo_url: Optional[str] = None
    is_active: bool
    is_verified: bool
    created_at: datetime

    class Config:
        from_attributes = True

class DriverVerificationCreate(BaseModel):
    license_number: str = Field(..., max_length=50)
    license_doc_path: Optional[str] = None
    identity_doc_path: Optional[str] = None

class DriverVerificationOut(BaseModel):
    id: int
    user_id: int
    license_number: str
    license_doc_path: Optional[str] = None
    identity_doc_path: Optional[str] = None
    review_status: VerificationStatus
    review_remarks: Optional[str] = None
    submitted_at: datetime
    reviewed_at: Optional[datetime] = None

    class Config:
        from_attributes = True

class VehicleVerificationCreate(BaseModel):
    vehicle_id: int
    registration_certificate_number: str
    registration_doc_path: Optional[str] = None
    insurance_policy_number: str
    insurance_doc_path: Optional[str] = None

class VehicleVerificationOut(BaseModel):
    id: int
    vehicle_id: int
    registration_certificate_number: str
    registration_doc_path: Optional[str] = None
    insurance_policy_number: str
    insurance_doc_path: Optional[str] = None
    review_status: VerificationStatus
    review_remarks: Optional[str] = None
    submitted_at: datetime
    reviewed_at: Optional[datetime] = None

    class Config:
        from_attributes = True
