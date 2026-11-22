from pydantic import BaseModel
from typing import Optional
from datetime import datetime
from backend.app.models.communication import NotificationType

class NotificationOut(BaseModel):
    id: int
    user_id: int
    title: str
    body: str
    notification_type: NotificationType
    reference_id: Optional[str] = None
    is_read: bool
    created_at: datetime

    class Config:
        from_attributes = True
