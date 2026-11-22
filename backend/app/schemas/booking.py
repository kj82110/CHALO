from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from backend.app.models.booking import BookingStatus
from backend.app.schemas.auth import UserOut

class PassengerInput(BaseModel):
    passenger_name: str
    passenger_phone: Optional[str] = None
    age: Optional[int] = None
    gender: Optional[str] = None

class BookingPassengerOut(BaseModel):
    id: int
    booking_id: int
    passenger_name: str
    passenger_phone: Optional[str] = None
    age: Optional[int] = None
    gender: Optional[str] = None

    class Config:
        from_attributes = True

class BookingCreate(BaseModel):
    ride_id: int
    seats_booked: int = Field(1, ge=1, le=8)
    pickup_stop_id: Optional[int] = None
    dropoff_stop_id: Optional[int] = None
    passengers: Optional[List[PassengerInput]] = []

class BookingStatusUpdate(BaseModel):
    status: BookingStatus
    cancellation_reason: Optional[str] = None

class BookingOut(BaseModel):
    id: int
    booking_reference: str
    ride_id: int
    passenger_id: int
    seats_booked: int
    total_price_paise: int
    pickup_stop_id: Optional[int] = None
    dropoff_stop_id: Optional[int] = None
    status: BookingStatus
    cancellation_reason: Optional[str] = None
    created_at: datetime
    updated_at: datetime
    passenger: Optional[UserOut] = None
    passengers: List[BookingPassengerOut] = []

    class Config:
        from_attributes = True
