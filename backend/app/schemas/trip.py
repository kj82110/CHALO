from pydantic import BaseModel
from typing import Optional, List
from datetime import datetime
from backend.app.models.trip import TripStatus

class LocationUpdate(BaseModel):
    latitude: float
    longitude: float
    speed_kmh: float = 0.0

class TripLocationOut(BaseModel):
    id: int
    trip_id: int
    latitude: float
    longitude: float
    speed_kmh: float
    recorded_at: datetime

    class Config:
        from_attributes = True

class RouteDeviationOut(BaseModel):
    id: int
    trip_id: int
    deviation_distance_meters: float
    latitude: float
    longitude: float
    is_resolved: bool
    notes: Optional[str] = None
    detected_at: datetime

    class Config:
        from_attributes = True

class TripShareCreate(BaseModel):
    recipient_identifier: str
    duration_hours: int = 4

class TripShareOut(BaseModel):
    id: int
    trip_id: int
    share_token: str
    recipient_identifier: str
    expires_at: datetime
    is_active: bool
    created_at: datetime

    class Config:
        from_attributes = True

class TripOut(BaseModel):
    id: int
    ride_id: int
    driver_id: int
    status: TripStatus
    actual_start_time: Optional[datetime] = None
    actual_end_time: Optional[datetime] = None
    current_latitude: Optional[float] = None
    current_longitude: Optional[float] = None
    last_location_update: Optional[datetime] = None
    locations: List[TripLocationOut] = []
    deviations: List[RouteDeviationOut] = []

    class Config:
        from_attributes = True
