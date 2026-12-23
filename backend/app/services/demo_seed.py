from datetime import datetime, timedelta
from sqlalchemy.orm import Session
from backend.app.models.user import User, UserRole
from backend.app.models.vehicle import Vehicle
from backend.app.models.ride import Ride, RideStatus, BookingMode
from backend.app.models.payment import RideCost
from backend.app.services.cost_calculator import CostCalculator


DEMO_CAMPUS_RIDES = [
    {
        "driver_email": "vikram.driver@chalo.app",
        "pickup_title": "LPU Campus (Main Gate NH-44)",
        "pickup_latitude": 31.2554,
        "pickup_longitude": 75.7049,
        "destination_title": "Jalandhar Bus Stand",
        "destination_latitude": 31.3218,
        "destination_longitude": 75.5792,
        "hours_ahead": 14,
        "distance_km": 17.5,
        "duration_minutes": 28,
        "total_seats": 4,
        "available_seats": 3,
        "price_per_seat_paise": 6000,
        "booking_mode": BookingMode.INSTANT,
        "women_only": False,
        "has_ac": True,
    },
    {
        "driver_email": "rohit.driver@chalo.app",
        "pickup_title": "LPU Campus (Block 14 Parking)",
        "pickup_latitude": 31.2554,
        "pickup_longitude": 75.7049,
        "destination_title": "Jalandhar Railway Station",
        "destination_latitude": 31.3292,
        "destination_longitude": 75.5955,
        "hours_ahead": 17,
        "distance_km": 19.0,
        "duration_minutes": 30,
        "total_seats": 4,
        "available_seats": 3,
        "price_per_seat_paise": 6500,
        "booking_mode": BookingMode.INSTANT,
        "women_only": False,
        "has_ac": True,
    },
    {
        "driver_email": "vikram.driver@chalo.app",
        "pickup_title": "LPU Campus (Uni-Mall Gate)",
        "pickup_latitude": 31.2554,
        "pickup_longitude": 75.7049,
        "destination_title": "Phagwara Railway Station",
        "destination_latitude": 31.2195,
        "destination_longitude": 75.7720,
        "hours_ahead": 21,
        "distance_km": 9.2,
        "duration_minutes": 18,
        "total_seats": 4,
        "available_seats": 4,
        "price_per_seat_paise": 3500,
        "booking_mode": BookingMode.INSTANT,
        "women_only": False,
        "has_ac": True,
    },
    {
        "driver_email": "ananya.driver@chalo.app",
        "pickup_title": "LPU Campus (Main Gate)",
        "pickup_latitude": 31.2554,
        "pickup_longitude": 75.7049,
        "destination_title": "Phagwara City",
        "destination_latitude": 31.2240,
        "destination_longitude": 75.7708,
        "hours_ahead": 26,
        "distance_km": 8.4,
        "duration_minutes": 16,
        "total_seats": 3,
        "available_seats": 3,
        "price_per_seat_paise": 3000,
        "booking_mode": BookingMode.MANUAL_APPROVAL,
        "women_only": True,
        "has_ac": True,
    },
    {
        "driver_email": "rohit.driver@chalo.app",
        "pickup_title": "LPU Campus (Main Gate NH-44)",
        "pickup_latitude": 31.2554,
        "pickup_longitude": 75.7049,
        "destination_title": "Amritsar ISBT",
        "destination_latitude": 31.6340,
        "destination_longitude": 74.8723,
        "hours_ahead": 34,
        "distance_km": 98.0,
        "duration_minutes": 105,
        "total_seats": 4,
        "available_seats": 3,
        "price_per_seat_paise": 19000,
        "booking_mode": BookingMode.INSTANT,
        "women_only": False,
        "has_ac": True,
    },
    {
        "driver_email": "vikram.driver@chalo.app",
        "pickup_title": "LPU Campus (Main Gate NH-44)",
        "pickup_latitude": 31.2554,
        "pickup_longitude": 75.7049,
        "destination_title": "Ludhiana Bus Stand",
        "destination_latitude": 30.8927,
        "destination_longitude": 75.8442,
        "hours_ahead": 40,
        "distance_km": 49.0,
        "duration_minutes": 58,
        "total_seats": 4,
        "available_seats": 2,
        "price_per_seat_paise": 11000,
        "booking_mode": BookingMode.INSTANT,
        "women_only": False,
        "has_ac": True,
    },
    {
        "driver_email": "ananya.driver@chalo.app",
        "pickup_title": "LPU Campus (Main Gate NH-44)",
        "pickup_latitude": 31.2554,
        "pickup_longitude": 75.7049,
        "destination_title": "Chandigarh Sector 17 ISBT",
        "destination_latitude": 30.7398,
        "destination_longitude": 76.7827,
        "hours_ahead": 50,
        "distance_km": 132.0,
        "duration_minutes": 140,
        "total_seats": 3,
        "available_seats": 3,
        "price_per_seat_paise": 23000,
        "booking_mode": BookingMode.MANUAL_APPROVAL,
        "women_only": True,
        "has_ac": True,
    },
    {
        "driver_email": "rohit.driver@chalo.app",
        "pickup_title": "LPU Campus (Law Gate)",
        "pickup_latitude": 31.2528,
        "pickup_longitude": 75.7002,
        "destination_title": "Viva Collage Mall & Shopping Hub",
        "destination_latitude": 31.2788,
        "destination_longitude": 75.6612,
        "hours_ahead": 62,
        "distance_km": 7.5,
        "duration_minutes": 14,
        "total_seats": 4,
        "available_seats": 4,
        "price_per_seat_paise": 4500,
        "booking_mode": BookingMode.INSTANT,
        "women_only": False,
        "has_ac": True,
    },
]


def seed_demo_campus_rides(db: Session) -> int:
    """
    Idempotently seeds the 8 realistic campus demo rides if they do not already exist.
    Never creates duplicates and never modifies or deletes genuine user-created rides.
    """
    now = datetime.utcnow()
    inserted = 0

    fallback_driver = db.query(User).filter(User.role == UserRole.DRIVER).first()
    if not fallback_driver:
        return 0

    for item in DEMO_CAMPUS_RIDES:
        driver = db.query(User).filter(User.email == item["driver_email"]).first() or fallback_driver
        vehicle = (
            db.query(Vehicle)
            .filter(Vehicle.driver_id == driver.id, Vehicle.is_active == True)
            .first()
        )
        if not vehicle:
            vehicle = db.query(Vehicle).filter(Vehicle.is_active == True).first()
        if not vehicle:
            continue

        existing = (
            db.query(Ride)
            .filter(
                Ride.is_demo == True,
                Ride.pickup_title == item["pickup_title"],
                Ride.destination_title == item["destination_title"],
            )
            .first()
        )
        if existing:
            # Refresh past demo departures cleanly without duplicating or touching user rides
            if existing.departure_time < now and existing.status == RideStatus.PUBLISHED:
                existing.departure_time = (now + timedelta(hours=item["hours_ahead"])).replace(
                    minute=30, second=0, microsecond=0
                )
            continue

        dep_time = (now + timedelta(hours=item["hours_ahead"])).replace(
            minute=30, second=0, microsecond=0
        )
        ride = Ride(
            driver_id=driver.id,
            vehicle_id=vehicle.id,
            pickup_title=item["pickup_title"],
            pickup_latitude=item["pickup_latitude"],
            pickup_longitude=item["pickup_longitude"],
            destination_title=item["destination_title"],
            destination_latitude=item["destination_latitude"],
            destination_longitude=item["destination_longitude"],
            departure_time=dep_time,
            estimated_distance_km=item["distance_km"],
            estimated_duration_minutes=item["duration_minutes"],
            total_seats=item["total_seats"],
            available_seats=item["available_seats"],
            price_per_seat_paise=item["price_per_seat_paise"],
            booking_mode=item["booking_mode"],
            status=RideStatus.PUBLISHED,
            allow_music=True,
            allow_smoking=False,
            has_ac=item["has_ac"],
            luggage_size="medium",
            women_only=item["women_only"],
            is_demo=True,
        )
        db.add(ride)
        db.flush()

        cost_calc = CostCalculator.calculate_trip_cost(
            distance_km=item["distance_km"],
            passenger_count=item["available_seats"],
        )
        db.add(
            RideCost(
                ride_id=ride.id,
                distance_km=cost_calc["distance_km"],
                vehicle_mileage_kmpl=cost_calc["vehicle_mileage_kmpl"],
                fuel_price_per_litre_paise=cost_calc["fuel_price_per_litre_paise"],
                calculated_fuel_cost_paise=cost_calc["calculated_fuel_cost_paise"],
                estimated_tolls_paise=0,
                estimated_parking_paise=0,
                total_estimated_cost_paise=cost_calc["total_estimated_cost_paise"],
                cost_sharing_method="equal_split",
                per_passenger_contribution_paise=cost_calc["per_passenger_contribution_paise"],
            )
        )
        inserted += 1

    db.commit()
    return inserted
