from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.core.dependencies import get_current_user
from backend.app.models.user import User
from backend.app.models.booking import Booking, BookingStatus
from backend.app.models.ride import Ride
from backend.app.schemas.booking import (
    BookingCreate, BookingOut, BookingStatusUpdate
)
from backend.app.services.booking_service import BookingService

router = APIRouter(prefix="/bookings", tags=["Bookings & Seats"])

@router.post("", response_model=BookingOut, status_code=status.HTTP_201_CREATED)
def request_booking(
    booking_in: BookingCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    passengers_list = [p.dict() for p in (booking_in.passengers or [])]
    return BookingService.create_booking(
        db=db,
        passenger=current_user,
        ride_id=booking_in.ride_id,
        seats_booked=booking_in.seats_booked,
        pickup_stop_id=booking_in.pickup_stop_id,
        dropoff_stop_id=booking_in.dropoff_stop_id,
        passengers_data=passengers_list
    )

@router.get("/my", response_model=List[BookingOut])
def get_my_passenger_bookings(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return db.query(Booking).filter(Booking.passenger_id == current_user.id).order_by(Booking.created_at.desc()).all()

@router.get("/driver-requests", response_model=List[BookingOut])
def get_driver_ride_requests(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return db.query(Booking).join(Ride).filter(Ride.driver_id == current_user.id).order_by(Booking.created_at.desc()).all()

@router.put("/{booking_id}/approve", response_model=BookingOut)
def approve_booking(
    booking_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return BookingService.approve_booking(db, booking_id, current_user)

@router.put("/{booking_id}/reject", response_model=BookingOut)
def reject_booking(
    booking_id: int,
    reason: Optional[str] = "Driver unavailable or fully booked",
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return BookingService.reject_or_cancel_booking(
        db, booking_id, current_user, new_status=BookingStatus.REJECTED, reason=reason
    )

@router.put("/{booking_id}/cancel", response_model=BookingOut)
def cancel_booking(
    booking_id: int,
    reason: Optional[str] = "Passenger changed plans",
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return BookingService.reject_or_cancel_booking(
        db, booking_id, current_user, new_status=BookingStatus.CANCELLED, reason=reason
    )
