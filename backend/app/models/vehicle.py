import enum
from datetime import datetime
from sqlalchemy import Column, Integer, String, Boolean, DateTime, ForeignKey, Enum, Text
from sqlalchemy.orm import relationship
from backend.app.core.database import Base

class VerificationStatus(str, enum.Enum):
    NOT_SUBMITTED = "not_submitted"
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"
    RESUBMISSION_REQUIRED = "resubmission_required"

class VehicleType(str, enum.Enum):
    SEDAN = "sedan"
    HATCHBACK = "hatchback"
    SUV = "suv"
    VAN = "van"
    ELECTRIC = "electric"

class Vehicle(Base):
    __tablename__ = "vehicles"

    id = Column(Integer, primary_key=True, index=True)
    driver_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    make = Column(String(50), nullable=False) # e.g. Maruti Suzuki, Hyundai, Tata
    model = Column(String(50), nullable=False) # e.g. Swift, Creta, Nexon
    year = Column(Integer, nullable=False)
    color = Column(String(30), nullable=False)
    license_plate = Column(String(30), unique=True, index=True, nullable=False)
    vehicle_type = Column(Enum(VehicleType), default=VehicleType.SEDAN, nullable=False)
    seating_capacity = Column(Integer, default=5, nullable=False)
    available_passenger_seats = Column(Integer, default=4, nullable=False)
    photo_url = Column(String(500), nullable=True)
    is_active = Column(Boolean, default=True, nullable=False)
    is_verified = Column(Boolean, default=False, nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow, nullable=False)

    driver = relationship("User", back_populates="vehicles")
    verification = relationship("VehicleVerification", back_populates="vehicle", uselist=False, cascade="all, delete-orphan")
    rides = relationship("Ride", back_populates="vehicle")

class DriverVerification(Base):
    __tablename__ = "driver_verifications"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), unique=True, nullable=False)
    license_number = Column(String(50), unique=True, nullable=False)
    license_doc_path = Column(String(500), nullable=True)
    identity_doc_path = Column(String(500), nullable=True)
    review_status = Column(Enum(VerificationStatus), default=VerificationStatus.PENDING, nullable=False)
    review_remarks = Column(Text, nullable=True)
    reviewed_by_id = Column(Integer, ForeignKey("users.id"), nullable=True)
    submitted_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    reviewed_at = Column(DateTime, nullable=True)

    user = relationship("User", foreign_keys=[user_id], back_populates="driver_verification")
    reviewer = relationship("User", foreign_keys=[reviewed_by_id])

class VehicleVerification(Base):
    __tablename__ = "vehicle_verifications"

    id = Column(Integer, primary_key=True, index=True)
    vehicle_id = Column(Integer, ForeignKey("vehicles.id", ondelete="CASCADE"), unique=True, nullable=False)
    registration_certificate_number = Column(String(50), nullable=False)
    registration_doc_path = Column(String(500), nullable=True)
    insurance_policy_number = Column(String(50), nullable=False)
    insurance_doc_path = Column(String(500), nullable=True)
    review_status = Column(Enum(VerificationStatus), default=VerificationStatus.PENDING, nullable=False)
    review_remarks = Column(Text, nullable=True)
    reviewed_by_id = Column(Integer, ForeignKey("users.id"), nullable=True)
    submitted_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    reviewed_at = Column(DateTime, nullable=True)

    vehicle = relationship("Vehicle", back_populates="verification")
    reviewer = relationship("User", foreign_keys=[reviewed_by_id])
