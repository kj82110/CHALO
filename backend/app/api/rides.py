from typing import List, Optional
from datetime import datetime, timedelta
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.core.dependencies import get_current_user
from backend.app.models.user import User, UserRole
from backend.app.models.vehicle import Vehicle
from backend.app.models.ride import (
    Ride, RideStop, RecurringRide, FavouriteRoute,
    RideStatus, BookingMode
)
from backend.app.models.payment import RideCost
from backend.app.schemas.ride import (
    RideCreate, RideUpdate, RideOut,
    RecurringRideCreate, RecurringRideOut,
    FavouriteRouteCreate, FavouriteRouteOut
)
from backend.app.services.routing_adapter import RoutingAdapter
from backend.app.services.cost_calculator import CostCalculator

router = APIRouter(prefix="/rides", tags=["Rides Management"])

@router.post("", response_model=RideOut, status_code=status.HTTP_201_CREATED)
async def publish_ride(
    ride_in: RideCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    # Verify vehicle belongs to user
    vehicle = db.query(Vehicle).filter(
        Vehicle.id == ride_in.vehicle_id,
        Vehicle.driver_id == current_user.id,
        Vehicle.is_active == True
    ).first()
    if not vehicle:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid vehicle selected or does not belong to you")

    # Compute distance and duration via routing adapter
    route_meta = RoutingAdapter.get_route(
        ride_in.pickup_latitude, ride_in.pickup_longitude,
        ride_in.destination_latitude, ride_in.destination_longitude,
        waypoints=[(s.latitude, s.longitude) for s in (ride_in.stops or [])]
    )

    ride = Ride(
        driver_id=current_user.id,
        vehicle_id=vehicle.id,
        pickup_title=ride_in.pickup_title,
        pickup_latitude=ride_in.pickup_latitude,
        pickup_longitude=ride_in.pickup_longitude,
        destination_title=ride_in.destination_title,
        destination_latitude=ride_in.destination_latitude,
        destination_longitude=ride_in.destination_longitude,
        departure_time=ride_in.departure_time,
        estimated_distance_km=route_meta["distance_km"],
        estimated_duration_minutes=route_meta["duration_minutes"],
        total_seats=ride_in.total_seats,
        available_seats=ride_in.available_seats,
        price_per_seat_paise=ride_in.price_per_seat_paise,
        booking_mode=ride_in.booking_mode,
        status=RideStatus.PUBLISHED,
        allow_smoking=ride_in.allow_smoking,
        allow_music=ride_in.allow_music,
        allow_pets=ride_in.allow_pets,
        has_ac=ride_in.has_ac,
        luggage_size=ride_in.luggage_size,
        women_only=ride_in.women_only
    )
    db.add(ride)
    db.flush()

    # Add intermediate stops
    if ride_in.stops:
        for stop_in in ride_in.stops:
            stop = RideStop(
                ride_id=ride.id,
                stop_order=stop_in.stop_order,
                stop_title=stop_in.stop_title,
                latitude=stop_in.latitude,
                longitude=stop_in.longitude,
                estimated_arrival_time=stop_in.estimated_arrival_time,
                price_from_pickup_paise=stop_in.price_from_pickup_paise
            )
            db.add(stop)

    # Automatically generate initial cost breakdown
    cost_calc = CostCalculator.calculate_trip_cost(
        distance_km=route_meta["distance_km"],
        passenger_count=ride_in.available_seats
    )
    ride_cost = RideCost(
        ride_id=ride.id,
        distance_km=cost_calc["distance_km"],
        vehicle_mileage_kmpl=cost_calc["vehicle_mileage_kmpl"],
        fuel_price_per_litre_paise=cost_calc["fuel_price_per_litre_paise"],
        calculated_fuel_cost_paise=cost_calc["calculated_fuel_cost_paise"],
        estimated_tolls_paise=0,
        estimated_parking_paise=0,
        total_estimated_cost_paise=cost_calc["total_estimated_cost_paise"],
        per_passenger_contribution_paise=cost_calc["per_passenger_contribution_paise"]
    )
    db.add(ride_cost)

    db.commit()
    db.refresh(ride)
    return ride

@router.get("/my-rides", response_model=List[RideOut])
def get_my_published_rides(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return db.query(Ride).filter(Ride.driver_id == current_user.id).order_by(Ride.departure_time.desc()).all()

@router.get("/discover", response_model=List[RideOut])
def discover_rides(
    pickup_query: Optional[str] = Query(None, description="Filter pickup location text"),
    destination_query: Optional[str] = Query(None, description="Filter destination text"),
    date: Optional[str] = Query(None, description="Travel date YYYY-MM-DD"),
    max_price_paise: Optional[int] = Query(None, ge=0),
    min_seats: int = Query(1, ge=1, le=8),
    women_only: Optional[bool] = Query(None),
    has_ac: Optional[bool] = Query(None),
    include_demo: bool = Query(True),
    sort_by: str = Query("departure_asc", description="departure_asc, price_asc, price_desc, seats_desc"),
    limit: int = Query(30, ge=1, le=100),
    db: Session = Depends(get_db)
):
    """Lists upcoming published rides with destination, date, price, seat, and preference filters."""
    query = db.query(Ride).filter(
        Ride.status == RideStatus.PUBLISHED,
        Ride.available_seats >= min_seats,
        Ride.departure_time >= datetime.utcnow()
    )

    if not include_demo:
        query = query.filter(Ride.is_demo == False)
    if women_only is True:
        query = query.filter(Ride.women_only == True)
    if has_ac is True:
        query = query.filter(Ride.has_ac == True)
    if max_price_paise is not None:
        query = query.filter(Ride.price_per_seat_paise <= max_price_paise)

    candidates = query.all()

    p_q = (pickup_query or "").strip().lower()
    d_q = (destination_query or "").strip().lower()
    filtered = []
    for r in candidates:
        if p_q:
            stop_titles = " ".join(s.stop_title.lower() for s in (r.stops or []))
            if p_q not in r.pickup_title.lower() and p_q not in stop_titles:
                continue
        if d_q:
            stop_titles = " ".join(s.stop_title.lower() for s in (r.stops or []))
            if d_q not in r.destination_title.lower() and d_q not in stop_titles:
                continue
        if date:
            if r.departure_time.strftime("%Y-%m-%d") != date.strip():
                continue
        filtered.append(r)

    if sort_by == "price_asc":
        filtered.sort(key=lambda r: (r.price_per_seat_paise, r.departure_time))
    elif sort_by == "price_desc":
        filtered.sort(key=lambda r: (-r.price_per_seat_paise, r.departure_time))
    elif sort_by == "seats_desc":
        filtered.sort(key=lambda r: (-r.available_seats, r.departure_time))
    else:
        filtered.sort(key=lambda r: (r.is_demo, r.departure_time))

    return filtered[:limit]

@router.get("/{ride_id}", response_model=RideOut)
def get_ride_details(ride_id: int, db: Session = Depends(get_db)):
    ride = db.query(Ride).filter(Ride.id == ride_id).first()
    if not ride:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found")
    return ride

@router.put("/{ride_id}/cancel")
def cancel_ride(
    ride_id: int,
    reason: Optional[str] = "Driver cancelled the journey",
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    ride = db.query(Ride).filter(Ride.id == ride_id).first()
    if not ride:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found")

    if ride.driver_id != current_user.id and current_user.role not in [UserRole.ADMIN, UserRole.SUPER_ADMIN]:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Only the driver can cancel this ride")

    ride.status = RideStatus.CANCELLED
    ride.cancellation_reason = reason
    db.commit()
    return {"message": "Ride cancelled successfully", "status": ride.status.value}

# Recurring Rides
@router.post("/recurring", response_model=RecurringRideOut, status_code=status.HTTP_201_CREATED)
def create_recurring_schedule(
    rec_in: RecurringRideCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    recurring = RecurringRide(
        driver_id=current_user.id,
        vehicle_id=rec_in.vehicle_id,
        pickup_title=rec_in.pickup_title,
        pickup_latitude=rec_in.pickup_latitude,
        pickup_longitude=rec_in.pickup_longitude,
        destination_title=rec_in.destination_title,
        destination_latitude=rec_in.destination_latitude,
        destination_longitude=rec_in.destination_longitude,
        departure_time_of_day=rec_in.departure_time_of_day,
        days_of_week=rec_in.days_of_week.lower(),
        start_date=rec_in.start_date,
        end_date=rec_in.end_date,
        total_seats=rec_in.total_seats,
        price_per_seat_paise=rec_in.price_per_seat_paise,
        is_active=True
    )
    db.add(recurring)
    db.commit()
    db.refresh(recurring)
    return recurring

@router.post("/recurring/{schedule_id}/generate-instances")
def generate_schedule_instances(
    schedule_id: int,
    days_ahead: int = 7,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """Generates future ride instances safely preventing duplicate ride creation."""
    sched = db.query(RecurringRide).filter(RecurringRide.id == schedule_id, RecurringRide.driver_id == current_user.id).first()
    if not sched:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Recurring schedule not found")

    target_days = [d.strip()[:3].lower() for d in sched.days_of_week.split(",")]
    day_map = {0: "mon", 1: "tue", 2: "wed", 3: "thu", 4: "fri", 5: "sat", 6: "sun"}

    hour, minute = [int(p) for p in sched.departure_time_of_day.split(":")]
    generated_count = 0

    now = datetime.utcnow()
    for offset in range(days_ahead):
        candidate_date = now + timedelta(days=offset)
        weekday_str = day_map[candidate_date.weekday()]
        
        if weekday_str in target_days:
            dep_time = candidate_date.replace(hour=hour, minute=minute, second=0, microsecond=0)
            if dep_time > now:
                # Check duplicate prevention
                existing_ride = db.query(Ride).filter(
                    Ride.recurring_schedule_id == sched.id,
                    Ride.departure_time == dep_time
                ).first()

                if not existing_ride:
                    new_ride = Ride(
                        driver_id=sched.driver_id,
                        vehicle_id=sched.vehicle_id,
                        pickup_title=sched.pickup_title,
                        pickup_latitude=sched.pickup_latitude,
                        pickup_longitude=sched.pickup_longitude,
                        destination_title=sched.destination_title,
                        destination_latitude=sched.destination_latitude,
                        destination_longitude=sched.destination_longitude,
                        departure_time=dep_time,
                        estimated_distance_km=30.0,
                        estimated_duration_minutes=45,
                        total_seats=sched.total_seats,
                        available_seats=sched.total_seats,
                        price_per_seat_paise=sched.price_per_seat_paise,
                        booking_mode=BookingMode.MANUAL_APPROVAL,
                        status=RideStatus.PUBLISHED,
                        recurring_schedule_id=sched.id
                    )
                    db.add(new_ride)
                    generated_count += 1

    db.commit()
    return {"message": f"Generated {generated_count} future ride instances", "generated_count": generated_count}

# Favourites
@router.post("/favourites", response_model=FavouriteRouteOut)
def save_favourite_route(
    fav_in: FavouriteRouteCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    fav = FavouriteRoute(
        user_id=current_user.id,
        title=fav_in.title,
        pickup_title=fav_in.pickup_title,
        pickup_latitude=fav_in.pickup_latitude,
        pickup_longitude=fav_in.pickup_longitude,
        destination_title=fav_in.destination_title,
        destination_latitude=fav_in.destination_latitude,
        destination_longitude=fav_in.destination_longitude
    )
    db.add(fav)
    db.commit()
    db.refresh(fav)
    return fav

@router.get("/favourites/my", response_model=List[FavouriteRouteOut])
def get_my_favourites(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return db.query(FavouriteRoute).filter(FavouriteRoute.user_id == current_user.id).all()
