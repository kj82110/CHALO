from pydantic import BaseModel
from typing import Optional
from datetime import datetime
from backend.app.schemas.auth import UserOut


class MessageCreate(BaseModel):
    message_text: str
    client_msg_id: Optional[str] = None


class MessageOut(BaseModel):
    id: int
    conversation_id: int
    sender_id: int
    sender_name: Optional[str] = None
    message_text: str
    client_msg_id: Optional[str] = None
    status: str = "sent"
    is_read: bool
    delivered_at: Optional[datetime] = None
    read_at: Optional[datetime] = None
    created_at: datetime
    sender: Optional[UserOut] = None

    class Config:
        from_attributes = True


class ConversationOut(BaseModel):
    id: int
    ride_id: Optional[int] = None
    title: str
    other_user_id: Optional[int] = None
    other_user_name: Optional[str] = None
    other_user_online: bool = False
    ride_pickup: Optional[str] = None
    ride_destination: Optional[str] = None
    created_at: datetime
    updated_at: datetime
    last_message: Optional[MessageOut] = None
    unread_count: int = 0

    class Config:
        from_attributes = True
