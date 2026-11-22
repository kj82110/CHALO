import enum
from datetime import datetime
from sqlalchemy import Column, Integer, String, DateTime, ForeignKey, Enum, Text
from sqlalchemy.orm import relationship
from backend.app.core.database import Base

class BookingStatus(str, enum.Enum):
    PENDING = "pending"
    CONFIRMED = "confirmed"
    REJECTED = "rejected"
    CANCELLED = "cancelled"
    COMPLETED = "completed"
    NO_SHOW = "no_show"

class Booking(Base):
    __tablename__ = "bookings"

    id = Column(Integer, primary_key=True, index=True)
    booking_reference = Column(String(30), unique=True, index=True, nullable=False) # e.g. "CHL-2026-98124"
    ride_id = Column(Integer, ForeignKey("rides.id", ondelete="CASCADE"), nullable=False)
    passenger_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    
    seats_booked = Column(Integer, default=1, nullable=False)
    total_price_paise = Column(Integer, nullable=False) # e.g. 15000 paise
    
    pickup_stop_id = Column(Integer, ForeignKey("ride_stops.id", ondelete="SET NULL"), nullable=True)
    dropoff_stop_id = Column(Integer, ForeignKey("ride_stops.id", ondelete="SET NULL"), nullable=True)
    
    status = Column(Enum(BookingStatus), default=BookingStatus.PENDING, nullable=False)
    cancellation_reason = Column(Text, nullable=True)
    cancelled_by_id = Column(Integer, ForeignKey("users.id"), nullable=True)
    
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow, nullable=False)

    # Relationships
    ride = relationship("Ride", back_populates="bookings")
    passenger = relationship("User", foreign_keys=[passenger_id], back_populates="bookings")
    cancelled_by = relationship("User", foreign_keys=[cancelled_by_id])
    passengers = relationship("BookingPassenger", back_populates="booking", cascade="all, delete-orphan")
    payment = relationship("Payment", back_populates="booking", uselist=False, cascade="all, delete-orphan")

class BookingPassenger(Base):
    __tablename__ = "booking_passengers"

    id = Column(Integer, primary_key=True, index=True)
    booking_id = Column(Integer, ForeignKey("bookings.id", ondelete="CASCADE"), nullable=False)
    passenger_name = Column(String(100), nullable=False)
    passenger_phone = Column(String(20), nullable=True)
    age = Column(Integer, nullable=True)
    gender = Column(String(20), nullable=True) # "female", "male", "other"

    booking = relationship("Booking", back_populates="passengers")
