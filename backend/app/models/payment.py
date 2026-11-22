import enum
from datetime import datetime
from sqlalchemy import Column, Integer, Float, String, DateTime, ForeignKey, Enum, Text
from sqlalchemy.orm import relationship
from backend.app.core.database import Base

class PaymentStatus(str, enum.Enum):
    PENDING = "pending"
    SUCCESSFUL = "successful"
    FAILED = "failed"
    CANCELLED = "cancelled"
    REFUNDED = "refunded"
    PARTIALLY_REFUNDED = "partially_refunded"

class PaymentMethod(str, enum.Enum):
    SIMULATED_UPI = "simulated_upi"
    SIMULATED_CARD = "simulated_card"
    CASH = "cash"

class RefundStatus(str, enum.Enum):
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"

class RideCost(Base):
    __tablename__ = "ride_costs"

    id = Column(Integer, primary_key=True, index=True)
    ride_id = Column(Integer, ForeignKey("rides.id", ondelete="CASCADE"), unique=True, nullable=False)
    
    distance_km = Column(Float, nullable=False)
    vehicle_mileage_kmpl = Column(Float, default=16.0, nullable=False)
    fuel_price_per_litre_paise = Column(Integer, default=9600, nullable=False) # e.g. Rs 96.00 = 9600 paise
    
    calculated_fuel_cost_paise = Column(Integer, nullable=False)
    estimated_tolls_paise = Column(Integer, default=0, nullable=False)
    estimated_parking_paise = Column(Integer, default=0, nullable=False)
    total_estimated_cost_paise = Column(Integer, nullable=False)
    
    cost_sharing_method = Column(String(30), default="equal_split", nullable=False)
    per_passenger_contribution_paise = Column(Integer, nullable=False)

    ride = relationship("Ride", back_populates="cost_breakdown")

class Payment(Base):
    __tablename__ = "payments"

    id = Column(Integer, primary_key=True, index=True)
    booking_id = Column(Integer, ForeignKey("bookings.id", ondelete="CASCADE"), unique=True, nullable=False)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    
    amount_paise = Column(Integer, nullable=False)
    currency = Column(String(5), default="INR", nullable=False)
    payment_method = Column(Enum(PaymentMethod), default=PaymentMethod.SIMULATED_UPI, nullable=False)
    status = Column(Enum(PaymentStatus), default=PaymentStatus.PENDING, nullable=False)
    
    transaction_reference = Column(String(50), unique=True, index=True, nullable=False) # e.g. "TXN-SIM-2026-98765"
    simulated_gateway_response = Column(Text, nullable=True)
    
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow, nullable=False)

    booking = relationship("Booking", back_populates="payment")
    user = relationship("User")
    refunds = relationship("Refund", back_populates="payment", cascade="all, delete-orphan")

class Refund(Base):
    __tablename__ = "refunds"

    id = Column(Integer, primary_key=True, index=True)
    payment_id = Column(Integer, ForeignKey("payments.id", ondelete="CASCADE"), nullable=False)
    booking_id = Column(Integer, ForeignKey("bookings.id", ondelete="CASCADE"), nullable=False)
    
    amount_paise = Column(Integer, nullable=False)
    reason = Column(Text, nullable=False)
    status = Column(Enum(RefundStatus), default=RefundStatus.PENDING, nullable=False)
    
    requester_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    reviewed_by_id = Column(Integer, ForeignKey("users.id"), nullable=True)
    admin_notes = Column(Text, nullable=True)
    
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    processed_at = Column(DateTime, nullable=True)

    payment = relationship("Payment", back_populates="refunds")
    requester = relationship("User", foreign_keys=[requester_id])
    reviewer = relationship("User", foreign_keys=[reviewed_by_id])
