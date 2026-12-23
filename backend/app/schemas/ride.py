from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime
from backend.app.models.ride import RideStatus, BookingMode
from backend.app.schemas.vehicle import VehicleOut
from backend.app.schemas.auth import UserOut

class RideStopCreate(BaseModel):
    stop_order: int
    stop_title: str
    latitude: float
    longitude: float
    estimated_arrival_time: Optional[datetime] = None
    price_from_pickup_paise: int

class RideStopOut(BaseModel):
    id: int
    ride_id: int
    stop_order: int
    stop_title: str
    latitude: float
    longitude: float
    estimated_arrival_time: Optional[datetime] = None
    price_from_pickup_paise: int

    class Config:
        from_attributes = True

class RideCreate(BaseModel):
    vehicle_id: int
    pickup_title: str
    pickup_latitude: float
    pickup_longitude: float
    destination_title: str
    destination_latitude: float
    destination_longitude: float
    departure_time: datetime
    total_seats: int = Field(..., ge=1, le=10)
    available_seats: int = Field(..., ge=1, le=10)
    price_per_seat_paise: int = Field(..., ge=0)
    booking_mode: BookingMode = BookingMode.MANUAL_APPROVAL
    allow_smoking: bool = False
    allow_music: bool = True
    allow_pets: bool = False
    has_ac: bool = True
    luggage_size: str = "medium"
    women_only: bool = False
    stops: Optional[List[RideStopCreate]] = []

class RideUpdate(BaseModel):
    available_seats: Optional[int] = None
    price_per_seat_paise: Optional[int] = None
    status: Optional[RideStatus] = None
    cancellation_reason: Optional[str] = None
    departure_time: Optional[datetime] = None

class RideOut(BaseModel):
    id: int
    driver_id: int
    vehicle_id: int
    pickup_title: str
    pickup_latitude: float
    pickup_longitude: float
    destination_title: str
    destination_latitude: float
    destination_longitude: float
    departure_time: datetime
    estimated_distance_km: float
    estimated_duration_minutes: int
    total_seats: int
    available_seats: int
    price_per_seat_paise: int
    booking_mode: BookingMode
    status: RideStatus
    cancellation_reason: Optional[str] = None
    allow_smoking: bool
    allow_music: bool
    allow_pets: bool
    has_ac: bool
    luggage_size: str
    women_only: bool
    is_demo: bool = False
    created_at: datetime
    driver: Optional[UserOut] = None
    vehicle: Optional[VehicleOut] = None
    stops: List[RideStopOut] = []

    class Config:
        from_attributes = True

class RecurringRideCreate(BaseModel):
    vehicle_id: int
    pickup_title: str
    pickup_latitude: float
    pickup_longitude: float
    destination_title: str
    destination_latitude: float
    destination_longitude: float
    departure_time_of_day: str # e.g. "08:30"
    days_of_week: str # e.g. "mon,tue,wed,thu,fri"
    start_date: datetime
    end_date: datetime
    total_seats: int = 4
    price_per_seat_paise: int

class RecurringRideOut(BaseModel):
    id: int
    driver_id: int
    vehicle_id: int
    pickup_title: str
    pickup_latitude: float
    pickup_longitude: float
    destination_title: str
    destination_latitude: float
    destination_longitude: float
    departure_time_of_day: str
    days_of_week: str
    start_date: datetime
    end_date: datetime
    total_seats: int
    price_per_seat_paise: int
    is_active: bool
    created_at: datetime

    class Config:
        from_attributes = True

class FavouriteRouteCreate(BaseModel):
    title: str
    pickup_title: str
    pickup_latitude: float
    pickup_longitude: float
    destination_title: str
    destination_latitude: float
    destination_longitude: float

class FavouriteRouteOut(BaseModel):
    id: int
    user_id: int
    title: str
    pickup_title: str
    pickup_latitude: float
    pickup_longitude: float
    destination_title: str
    destination_latitude: float
    destination_longitude: float
    created_at: datetime

    class Config:
        from_attributes = True

class RideSearchQuery(BaseModel):
    pickup_lat: float
    pickup_lng: float
    destination_lat: float
    destination_lng: float
    date: Optional[str] = None # YYYY-MM-DD
    seats_needed: int = 1
    max_price_paise: Optional[int] = None
    women_only: Optional[bool] = None
    has_ac: Optional[bool] = None
    max_detour_km: float = 15.0

class RideMatchResult(BaseModel):
    ride: RideOut
    match_score: int # 0 to 100%
    match_explanation: str
    pickup_distance_km: float
    destination_distance_km: float
    estimated_detour_km: float
    suggested_pickup_point: str
    suggested_dropoff_point: str
