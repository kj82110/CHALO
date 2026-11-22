from pydantic import BaseModel
from typing import Optional, List, Dict, Any
from datetime import datetime
from backend.app.models.user import UserRole

class AdminStatsOut(BaseModel):
    total_users: int
    active_users: int
    total_drivers: int
    verified_drivers: int
    total_vehicles: int
    verified_vehicles: int
    published_rides: int
    completed_rides: int
    total_bookings: int
    confirmed_bookings: int
    cancelled_bookings: int
    pending_verifications: int
    open_reports: int
    active_sos_alerts: int
    total_revenue_paise: int
    popular_routes: List[Dict[str, Any]]

class UserModerationUpdate(BaseModel):
    is_active: Optional[bool] = None
    role: Optional[UserRole] = None
    admin_notes: Optional[str] = None

class VerificationReviewAction(BaseModel):
    status: str # "approved", "rejected", "resubmission_required"
    remarks: Optional[str] = None

class RefundDecisionAction(BaseModel):
    status: str # "approved", "rejected"
    admin_notes: Optional[str] = None

class AuditLogOut(BaseModel):
    id: int
    admin_user_id: Optional[int] = None
    action: str
    entity_type: str
    entity_id: str
    details: Optional[str] = None
    ip_address: Optional[str] = None
    created_at: datetime

    class Config:
        from_attributes = True
