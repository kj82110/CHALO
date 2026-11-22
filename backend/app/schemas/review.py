from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime
from backend.app.schemas.auth import UserOut

class ReviewCreate(BaseModel):
    ride_id: int
    reviewee_id: int
    rating: int = Field(..., ge=1, le=5)
    comment: Optional[str] = None

class ReviewOut(BaseModel):
    id: int
    ride_id: int
    reviewer_id: int
    reviewee_id: int
    rating: int
    comment: Optional[str] = None
    created_at: datetime
    reviewer: Optional[UserOut] = None

    class Config:
        from_attributes = True
