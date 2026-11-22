from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime
from backend.app.models.safety import SosStatus, ReportStatus

class EmergencyContactCreate(BaseModel):
    name: str = Field(..., max_length=100)
    phone: str = Field(..., min_length=10, max_length=20)
    relationship_type: str = "Family"

class EmergencyContactOut(BaseModel):
    id: int
    user_id: int
    name: str
    phone: str
    relationship_type: str
    is_active: bool
    created_at: datetime

    class Config:
        from_attributes = True

class SosCreate(BaseModel):
    ride_id: Optional[int] = None
    latitude: float
    longitude: float
    address: Optional[str] = None
    battery_percentage: Optional[int] = None

class SosOut(BaseModel):
    id: int
    user_id: int
    ride_id: Optional[int] = None
    latitude: float
    longitude: float
    address: Optional[str] = None
    battery_percentage: Optional[int] = None
    status: SosStatus
    resolution_notes: Optional[str] = None
    created_at: datetime
    resolved_at: Optional[datetime] = None

    class Config:
        from_attributes = True

class ReportCreate(BaseModel):
    reported_user_id: int
    ride_id: Optional[int] = None
    category: str
    description: str

class ReportOut(BaseModel):
    id: int
    reporter_id: int
    reported_user_id: int
    ride_id: Optional[int] = None
    category: str
    description: str
    status: ReportStatus
    admin_action_taken: Optional[str] = None
    created_at: datetime

    class Config:
        from_attributes = True

class BlockCreate(BaseModel):
    blocked_id: int
    reason: Optional[str] = None
