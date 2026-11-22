from typing import Optional, List
from datetime import datetime
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.core.dependencies import get_current_user
from backend.app.models.user import User, UserRole
from backend.app.models.trip import Trip, TripLocation, RouteDeviation, TripStatus
from backend.app.models.ride import Ride, RideStatus
from backend.app.models.safety import TripShare
from backend.app.schemas.trip import (
    TripOut, LocationUpdate, TripShareCreate, TripShareOut
)
from backend.app.services.safety_service import SafetyService

router = APIRouter(prefix="/trips", tags=["Trips & Tracking"])

@router.post("/start/{ride_id}", response_model=TripOut)
def start_trip(
    ride_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    ride = db.query(Ride).filter(Ride.id == ride_id).first()
    if not ride:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found")

    if ride.driver_id != current_user.id and current_user.role not in [UserRole.ADMIN, UserRole.SUPER_ADMIN]:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Only the driver can start the trip")

    trip = db.query(Trip).filter(Trip.ride_id == ride.id).first()
    if not trip:
        trip = Trip(
            ride_id=ride.id,
            driver_id=current_user.id,
            status=TripStatus.STARTED,
            actual_start_time=datetime.utcnow(),
            current_latitude=ride.pickup_latitude,
            current_longitude=ride.pickup_longitude,
            last_location_update=datetime.utcnow()
        )
        db.add(trip)
    else:
        trip.status = TripStatus.STARTED
        trip.actual_start_time = datetime.utcnow()

    ride.status = RideStatus.IN_PROGRESS
    db.commit()
    db.refresh(trip)
    return trip

@router.post("/{trip_id}/location")
def update_trip_location(
    trip_id: int,
    loc_in: LocationUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    trip = db.query(Trip).filter(Trip.id == trip_id).first()
    if not trip:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Trip not found")

    if trip.driver_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Only the driver can send location updates")

    now = datetime.utcnow()
    trip.current_latitude = loc_in.latitude
    trip.current_longitude = loc_in.longitude
    trip.last_location_update = now

    loc = TripLocation(
        trip_id=trip.id,
        latitude=loc_in.latitude,
        longitude=loc_in.longitude,
        speed_kmh=loc_in.speed_kmh,
        recorded_at=now
    )
    db.add(loc)

    # Route deviation check against ride origin & destination corridor
    ride = trip.ride
    if ride:
        corridor = [
            [ride.pickup_longitude, ride.pickup_latitude],
            [ride.destination_longitude, ride.destination_latitude]
        ]
        SafetyService.check_route_deviation(db, trip, loc_in.latitude, loc_in.longitude, corridor)

    db.commit()
    return {"status": "recorded", "latitude": loc_in.latitude, "longitude": loc_in.longitude}

@router.post("/{trip_id}/complete")
def complete_trip(
    trip_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    trip = db.query(Trip).filter(Trip.id == trip_id).first()
    if not trip:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Trip not found")

    if trip.driver_id != current_user.id and current_user.role not in [UserRole.ADMIN, UserRole.SUPER_ADMIN]:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Only the driver can complete the trip")

    trip.status = TripStatus.COMPLETED
    trip.actual_end_time = datetime.utcnow()
    
    if trip.ride:
        trip.ride.status = RideStatus.COMPLETED

    db.commit()
    return {"message": "Trip marked as completed", "status": trip.status.value}

@router.post("/{trip_id}/share", response_model=TripShareOut)
def share_trip_live_location(
    trip_id: int,
    share_in: TripShareCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return SafetyService.create_trip_share_link(
        db=db,
        user=current_user,
        trip_id=trip_id,
        recipient_identifier=share_in.recipient_identifier,
        duration_hours=share_in.duration_hours
    )

@router.get("/shared/{token}")
def view_shared_trip(token: str, db: Session = Depends(get_db)):
    share = db.query(TripShare).filter(
        TripShare.share_token == token,
        TripShare.is_active == True
    ).first()

    if not share or share.expires_at < datetime.utcnow():
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Live share link is expired or invalid")

    trip = share.trip
    return {
        "trip_id": trip.id,
        "status": trip.status.value,
        "current_latitude": trip.current_latitude,
        "current_longitude": trip.current_longitude,
        "last_update": trip.last_location_update.isoformat() if trip.last_location_update else None,
        "ride_pickup": trip.ride.pickup_title if trip.ride else None,
        "ride_destination": trip.ride.destination_title if trip.ride else None
    }
