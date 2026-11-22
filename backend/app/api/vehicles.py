from typing import List
from datetime import datetime
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.core.dependencies import get_current_user
from backend.app.models.user import User, UserRole
from backend.app.models.vehicle import (
    Vehicle, DriverVerification, VehicleVerification,
    VerificationStatus
)
from backend.app.schemas.vehicle import (
    VehicleCreate, VehicleUpdate, VehicleOut,
    DriverVerificationCreate, DriverVerificationOut,
    VehicleVerificationCreate, VehicleVerificationOut
)

router = APIRouter(prefix="/vehicles", tags=["Vehicles & Verification"])

@router.get("", response_model=List[VehicleOut])
def list_my_vehicles(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return db.query(Vehicle).filter(Vehicle.driver_id == current_user.id, Vehicle.is_active == True).all()

@router.post("", response_model=VehicleOut, status_code=status.HTTP_201_CREATED)
def add_vehicle(
    vehicle_in: VehicleCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    # Check duplicate license plate
    existing = db.query(Vehicle).filter(
        Vehicle.license_plate == vehicle_in.license_plate.strip().upper(),
        Vehicle.is_active == True
    ).first()
    if existing:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="A vehicle with this registration plate is already registered"
        )

    # Automatically promote user role to DRIVER if currently PASSENGER
    if current_user.role == UserRole.PASSENGER:
        current_user.role = UserRole.DRIVER

    vehicle = Vehicle(
        driver_id=current_user.id,
        make=vehicle_in.make,
        model=vehicle_in.model,
        year=vehicle_in.year,
        color=vehicle_in.color,
        license_plate=vehicle_in.license_plate.strip().upper(),
        vehicle_type=vehicle_in.vehicle_type,
        seating_capacity=vehicle_in.seating_capacity,
        available_passenger_seats=vehicle_in.available_passenger_seats,
        photo_url=vehicle_in.photo_url,
        is_active=True,
        is_verified=False
    )
    db.add(vehicle)
    db.commit()
    db.refresh(vehicle)
    return vehicle

@router.put("/{vehicle_id}", response_model=VehicleOut)
def update_vehicle(
    vehicle_id: int,
    vehicle_in: VehicleUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    vehicle = db.query(Vehicle).filter(Vehicle.id == vehicle_id, Vehicle.driver_id == current_user.id).first()
    if not vehicle:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Vehicle not found")

    for field, val in vehicle_in.dict(exclude_unset=True).items():
        setattr(vehicle, field, val)

    db.commit()
    db.refresh(vehicle)
    return vehicle

@router.delete("/{vehicle_id}")
def delete_vehicle(
    vehicle_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    vehicle = db.query(Vehicle).filter(Vehicle.id == vehicle_id, Vehicle.driver_id == current_user.id).first()
    if not vehicle:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Vehicle not found")

    vehicle.is_active = False
    db.commit()
    return {"message": "Vehicle deleted successfully"}

# Driver Verification endpoints
@router.post("/driver-verification", response_model=DriverVerificationOut)
def submit_driver_verification(
    verif_in: DriverVerificationCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    existing = db.query(DriverVerification).filter(DriverVerification.user_id == current_user.id).first()
    if existing:
        existing.license_number = verif_in.license_number
        existing.license_doc_path = verif_in.license_doc_path
        existing.identity_doc_path = verif_in.identity_doc_path
        existing.review_status = VerificationStatus.PENDING
        existing.submitted_at = datetime.utcnow()
        db.commit()
        db.refresh(existing)
        return existing

    verif = DriverVerification(
        user_id=current_user.id,
        license_number=verif_in.license_number,
        license_doc_path=verif_in.license_doc_path,
        identity_doc_path=verif_in.identity_doc_path,
        review_status=VerificationStatus.PENDING
    )
    db.add(verif)
    db.commit()
    db.refresh(verif)
    return verif

@router.get("/driver-verification/status", response_model=DriverVerificationOut)
def get_driver_verification_status(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    verif = db.query(DriverVerification).filter(DriverVerification.user_id == current_user.id).first()
    if not verif:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="No verification submission found")
    return verif

# Vehicle Verification endpoints
@router.post("/vehicle-verification", response_model=VehicleVerificationOut)
def submit_vehicle_verification(
    verif_in: VehicleVerificationCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    vehicle = db.query(Vehicle).filter(Vehicle.id == verif_in.vehicle_id, Vehicle.driver_id == current_user.id).first()
    if not vehicle:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Vehicle not found or does not belong to you")

    existing = db.query(VehicleVerification).filter(VehicleVerification.vehicle_id == vehicle.id).first()
    if existing:
        existing.registration_certificate_number = verif_in.registration_certificate_number
        existing.registration_doc_path = verif_in.registration_doc_path
        existing.insurance_policy_number = verif_in.insurance_policy_number
        existing.insurance_doc_path = verif_in.insurance_doc_path
        existing.review_status = VerificationStatus.PENDING
        existing.submitted_at = datetime.utcnow()
        db.commit()
        db.refresh(existing)
        return existing

    v_verif = VehicleVerification(
        vehicle_id=vehicle.id,
        registration_certificate_number=verif_in.registration_certificate_number,
        registration_doc_path=verif_in.registration_doc_path,
        insurance_policy_number=verif_in.insurance_policy_number,
        insurance_doc_path=verif_in.insurance_doc_path,
        review_status=VerificationStatus.PENDING
    )
    db.add(v_verif)
    db.commit()
    db.refresh(v_verif)
    return v_verif
