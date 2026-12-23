import enum
from datetime import datetime
from sqlalchemy import Column, Integer, Float, String, Boolean, DateTime, ForeignKey, Enum, Text
from sqlalchemy.orm import relationship
from backend.app.core.database import Base

class RideStatus(str, enum.Enum):
    DRAFT = "draft"
    PUBLISHED = "published"
    FULLY_BOOKED = "fully_booked"
    IN_PROGRESS = "in_progress"
    COMPLETED = "completed"
    CANCELLED = "cancelled"

class BookingMode(str, enum.Enum):
    INSTANT = "instant"
    MANUAL_APPROVAL = "manual_approval"

class Ride(Base):
    __tablename__ = "rides"

    id = Column(Integer, primary_key=True, index=True)
    driver_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    vehicle_id = Column(Integer, ForeignKey("vehicles.id", ondelete="CASCADE"), nullable=False)
    
    # Pickup details
    pickup_title = Column(String(200), nullable=False)
    pickup_latitude = Column(Float, nullable=False)
    pickup_longitude = Column(Float, nullable=False)
    
    # Destination details
    destination_title = Column(String(200), nullable=False)
    destination_latitude = Column(Float, nullable=False)
    destination_longitude = Column(Float, nullable=False)
    
    # Schedule & capacity
    departure_time = Column(DateTime, nullable=False)
    estimated_distance_km = Column(Float, default=0.0, nullable=False)
    estimated_duration_minutes = Column(Integer, default=0, nullable=False)
    total_seats = Column(Integer, nullable=False)
    available_seats = Column(Integer, nullable=False)
    
    # Cost (Integer paise: e.g. 15000 = Rs 150.00)
    price_per_seat_paise = Column(Integer, nullable=False)
    booking_mode = Column(Enum(BookingMode), default=BookingMode.MANUAL_APPROVAL, nullable=False)
    status = Column(Enum(RideStatus), default=RideStatus.PUBLISHED, nullable=False)
    cancellation_reason = Column(Text, nullable=True)
    
    # Preferences
    allow_smoking = Column(Boolean, default=False, nullable=False)
    allow_music = Column(Boolean, default=True, nullable=False)
    allow_pets = Column(Boolean, default=False, nullable=False)
    has_ac = Column(Boolean, default=True, nullable=False)
    luggage_size = Column(String(20), default="medium", nullable=False) # small, medium, large
    women_only = Column(Boolean, default=False, nullable=False)
    
    # Recurring link if generated from schedule
    recurring_schedule_id = Column(Integer, ForeignKey("recurring_rides.id", ondelete="SET NULL"), nullable=True)
    is_demo = Column(Boolean, default=False, nullable=False)
    
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow, nullable=False)

    # Relationships
    driver = relationship("User", foreign_keys=[driver_id])
    vehicle = relationship("Vehicle", back_populates="rides")
    stops = relationship("RideStop", back_populates="ride", cascade="all, delete-orphan", order_by="RideStop.stop_order")
    bookings = relationship("Booking", back_populates="ride", cascade="all, delete-orphan")
    recurring_schedule = relationship("RecurringRide", back_populates="rides")
    trip = relationship("Trip", back_populates="ride", uselist=False, cascade="all, delete-orphan")
    cost_breakdown = relationship("RideCost", back_populates="ride", uselist=False, cascade="all, delete-orphan")

class RideStop(Base):
    __tablename__ = "ride_stops"

    id = Column(Integer, primary_key=True, index=True)
    ride_id = Column(Integer, ForeignKey("rides.id", ondelete="CASCADE"), nullable=False)
    stop_order = Column(Integer, nullable=False)
    stop_title = Column(String(200), nullable=False)
    latitude = Column(Float, nullable=False)
    longitude = Column(Float, nullable=False)
    estimated_arrival_time = Column(DateTime, nullable=True)
    price_from_pickup_paise = Column(Integer, nullable=False) # In paise

    ride = relationship("Ride", back_populates="stops")

class RecurringRide(Base):
    __tablename__ = "recurring_rides"

    id = Column(Integer, primary_key=True, index=True)
    driver_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    vehicle_id = Column(Integer, ForeignKey("vehicles.id", ondelete="CASCADE"), nullable=False)
    
    pickup_title = Column(String(200), nullable=False)
    pickup_latitude = Column(Float, nullable=False)
    pickup_longitude = Column(Float, nullable=False)
    
    destination_title = Column(String(200), nullable=False)
    destination_latitude = Column(Float, nullable=False)
    destination_longitude = Column(Float, nullable=False)
    
    departure_time_of_day = Column(String(10), nullable=False) # e.g. "08:30"
    days_of_week = Column(String(50), nullable=False) # comma-separated: "mon,tue,wed,thu,fri"
    start_date = Column(DateTime, nullable=False)
    end_date = Column(DateTime, nullable=False)
    
    total_seats = Column(Integer, default=4, nullable=False)
    price_per_seat_paise = Column(Integer, nullable=False)
    is_active = Column(Boolean, default=True, nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)

    driver = relationship("User", foreign_keys=[driver_id])
    vehicle = relationship("Vehicle")
    rides = relationship("Ride", back_populates="recurring_schedule")

class FavouriteRoute(Base):
    __tablename__ = "favourite_routes"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    title = Column(String(100), nullable=False)
    pickup_title = Column(String(200), nullable=False)
    pickup_latitude = Column(Float, nullable=False)
    pickup_longitude = Column(Float, nullable=False)
    destination_title = Column(String(200), nullable=False)
    destination_latitude = Column(Float, nullable=False)
    destination_longitude = Column(Float, nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)

    user = relationship("User")
