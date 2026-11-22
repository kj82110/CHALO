from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime
from backend.app.models.payment import PaymentStatus, PaymentMethod, RefundStatus

class RideCostCalculation(BaseModel):
    distance_km: float
    vehicle_mileage_kmpl: float = 16.0
    fuel_price_per_litre_paise: int = 9600
    estimated_tolls_paise: int = 0
    estimated_parking_paise: int = 0
    passenger_count: int = 1

class RideCostOut(BaseModel):
    id: int
    ride_id: int
    distance_km: float
    vehicle_mileage_kmpl: float
    fuel_price_per_litre_paise: int
    calculated_fuel_cost_paise: int
    estimated_tolls_paise: int
    estimated_parking_paise: int
    total_estimated_cost_paise: int
    cost_sharing_method: str
    per_passenger_contribution_paise: int

    class Config:
        from_attributes = True

class PaymentCreate(BaseModel):
    booking_id: int
    payment_method: PaymentMethod = PaymentMethod.SIMULATED_UPI
    simulate_failure: bool = False

class PaymentOut(BaseModel):
    id: int
    booking_id: int
    user_id: int
    amount_paise: int
    currency: str
    payment_method: PaymentMethod
    status: PaymentStatus
    transaction_reference: str
    created_at: datetime

    class Config:
        from_attributes = True

class RefundRequest(BaseModel):
    payment_id: int
    reason: str = Field(..., min_length=5)
    amount_paise: Optional[int] = None # None means full refund

class RefundOut(BaseModel):
    id: int
    payment_id: int
    booking_id: int
    amount_paise: int
    reason: str
    status: RefundStatus
    requester_id: int
    reviewed_by_id: Optional[int] = None
    admin_notes: Optional[str] = None
    created_at: datetime
    processed_at: Optional[datetime] = None

    class Config:
        from_attributes = True
