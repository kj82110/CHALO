from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.core.dependencies import get_current_user
from backend.app.models.user import User
from backend.app.models.payment import Payment, Refund
from backend.app.schemas.payment import (
    RideCostCalculation, PaymentCreate, PaymentOut,
    RefundRequest, RefundOut
)
from backend.app.services.cost_calculator import CostCalculator
from backend.app.services.payment_service import PaymentService

router = APIRouter(prefix="/payments", tags=["Cost Sharing & Payments"])

@router.post("/calculate-cost")
def calculate_cost(calc_in: RideCostCalculation):
    return CostCalculator.calculate_trip_cost(
        distance_km=calc_in.distance_km,
        vehicle_mileage_kmpl=calc_in.vehicle_mileage_kmpl,
        fuel_price_per_litre_paise=calc_in.fuel_price_per_litre_paise,
        estimated_tolls_paise=calc_in.estimated_tolls_paise,
        estimated_parking_paise=calc_in.estimated_parking_paise,
        passenger_count=calc_in.passenger_count
    )

@router.post("/charge", response_model=PaymentOut, status_code=status.HTTP_201_CREATED)
def process_payment(
    payment_in: PaymentCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return PaymentService.initiate_payment(
        db=db,
        booking_id=payment_in.booking_id,
        user=current_user,
        method=payment_in.payment_method,
        simulate_failure=payment_in.simulate_failure
    )

@router.get("/my-transactions", response_model=List[PaymentOut])
def get_my_transactions(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return db.query(Payment).filter(Payment.user_id == current_user.id).order_by(Payment.created_at.desc()).all()

@router.post("/refund", response_model=RefundOut, status_code=status.HTTP_201_CREATED)
def request_refund(
    refund_in: RefundRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return PaymentService.request_refund(
        db=db,
        payment_id=refund_in.payment_id,
        requester=current_user,
        reason=refund_in.reason,
        amount_paise=refund_in.amount_paise
    )
