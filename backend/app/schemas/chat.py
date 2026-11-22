from pydantic import BaseModel
from typing import Optional, List
from datetime import datetime
from backend.app.schemas.auth import UserOut

class MessageCreate(BaseModel):
    message_text: str

class MessageOut(BaseModel):
    id: int
    conversation_id: int
    sender_id: int
    message_text: str
    is_read: bool
    created_at: datetime
    sender: Optional[UserOut] = None

    class Config:
        from_attributes = True

class ConversationOut(BaseModel):
    id: int
    ride_id: Optional[int] = None
    title: str
    created_at: datetime
    updated_at: datetime
    last_message: Optional[MessageOut] = None
    unread_count: int = 0

    class Config:
        from_attributes = True
