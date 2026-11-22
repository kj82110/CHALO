from typing import List
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.core.dependencies import get_current_user
from backend.app.core.config import settings
from backend.app.models.user import User
from backend.app.models.safety import (
    EmergencyContact, UserBlock, UserReport, SosEvent,
    ReportStatus
)
from backend.app.schemas.safety import (
    EmergencyContactCreate, EmergencyContactOut,
    SosCreate, SosOut, ReportCreate, ReportOut, BlockCreate
)
from backend.app.services.safety_service import SafetyService

router = APIRouter(prefix="/safety", tags=["Safety Centre"])

@router.get("/config")
def get_safety_config():
    return {
        "emergency_number": settings.EMERGENCY_NUMBER,
        "is_test_mode": settings.TEST_MODE_EMERGENCY,
        "helpline_disclaimer": "In an immediate physical danger, dial 112 directly. CHALO SOS logs alerts for emergency contacts."
    }

@router.get("/emergency-contacts", response_model=List[EmergencyContactOut])
def get_contacts(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return db.query(EmergencyContact).filter(
        EmergencyContact.user_id == current_user.id,
        EmergencyContact.is_active == True
    ).all()

@router.post("/emergency-contacts", response_model=EmergencyContactOut, status_code=status.HTTP_201_CREATED)
def add_contact(
    contact_in: EmergencyContactCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    contact = EmergencyContact(
        user_id=current_user.id,
        name=contact_in.name,
        phone=contact_in.phone,
        relationship_type=contact_in.relationship_type,
        is_active=True
    )
    db.add(contact)
    db.commit()
    db.refresh(contact)
    return contact

@router.delete("/emergency-contacts/{contact_id}")
def delete_contact(contact_id: int, current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    contact = db.query(EmergencyContact).filter(
        EmergencyContact.id == contact_id,
        EmergencyContact.user_id == current_user.id
    ).first()
    if contact:
        contact.is_active = False
        db.commit()
    return {"message": "Contact removed"}

@router.post("/sos", response_model=SosOut, status_code=status.HTTP_201_CREATED)
def trigger_sos(
    sos_in: SosCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    return SafetyService.trigger_sos(
        db=db,
        user=current_user,
        latitude=sos_in.latitude,
        longitude=sos_in.longitude,
        ride_id=sos_in.ride_id,
        address=sos_in.address,
        battery_percentage=sos_in.battery_percentage
    )

@router.get("/sos/my", response_model=List[SosOut])
def get_my_sos_events(current_user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return db.query(SosEvent).filter(SosEvent.user_id == current_user.id).order_by(SosEvent.created_at.desc()).all()

@router.post("/reports", response_model=ReportOut, status_code=status.HTTP_201_CREATED)
def submit_report(
    report_in: ReportCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    report = UserReport(
        reporter_id=current_user.id,
        reported_user_id=report_in.reported_user_id,
        ride_id=report_in.ride_id,
        category=report_in.category,
        description=report_in.description,
        status=ReportStatus.PENDING
    )
    db.add(report)
    db.commit()
    db.refresh(report)
    return report

@router.post("/blocks")
def block_user(
    block_in: BlockCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    existing = db.query(UserBlock).filter(
        UserBlock.blocker_id == current_user.id,
        UserBlock.blocked_id == block_in.blocked_id
    ).first()
    if not existing:
        block = UserBlock(
            blocker_id=current_user.id,
            blocked_id=block_in.blocked_id,
            reason=block_in.reason
        )
        db.add(block)
        db.commit()
    return {"message": "User blocked successfully"}
