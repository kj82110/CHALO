from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime
from backend.app.models.communication import NotificationType


class NotificationOut(BaseModel):
    id: int
    user_id: int
    sender_id: Optional[int] = None
    sender_name: Optional[str] = None
    conversation_id: Optional[int] = None
    ride_id: Optional[int] = None
    title: str
    body: str
    notification_type: NotificationType
    reference_id: Optional[str] = None
    is_read: bool
    created_at: datetime

    class Config:
        from_attributes = True


class DeviceTokenRegister(BaseModel):
    token: str = Field(..., min_length=10, max_length=512)
    platform: str = "android"
    device_name: Optional[str] = None


class DeviceTokenRemove(BaseModel):
    token: str = Field(..., min_length=10, max_length=512)


class UnreadCountsOut(BaseModel):
    unread_notifications: int = 0
    unread_messages: int = 0
    total_unread: int = 0
