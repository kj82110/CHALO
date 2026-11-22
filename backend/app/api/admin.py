from typing import List, Optional
from datetime import datetime
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.core.dependencies import get_current_admin
from backend.app.models.user import User, UserRole
from backend.app.models.vehicle import (
    Vehicle, DriverVerification, VehicleVerification,
    VerificationStatus
)
from backend.app.models.payment import Refund, RefundStatus
from backend.app.models.safety import UserReport, ReportStatus
from backend.app.models.admin import AuditLog
from backend.app.schemas.admin import (
    AdminStatsOut, UserModerationUpdate, VerificationReviewAction,
    RefundDecisionAction, AuditLogOut
)
from backend.app.schemas.auth import UserOut
from backend.app.services.admin_service import AdminService
from backend.app.services.payment_service import PaymentService

router = APIRouter(prefix="/admin", tags=["Admin Dashboard & Moderation"])

@router.get("/stats", response_model=AdminStatsOut)
def get_stats(admin_user: User = Depends(get_current_admin), db: Session = Depends(get_db)):
    return AdminService.get_dashboard_stats(db)

@router.get("/users", response_model=List[UserOut])
def list_users(
    skip: int = 0,
    limit: int = 50,
    admin_user: User = Depends(get_current_admin),
    db: Session = Depends(get_db)
):
    return db.query(User).offset(skip).limit(limit).all()

@router.put("/users/{user_id}/moderate")
def moderate_user(
    user_id: int,
    mod_in: UserModerationUpdate,
    admin_user: User = Depends(get_current_admin),
    db: Session = Depends(get_db)
):
    target_user = db.query(User).filter(User.id == user_id).first()
    if not target_user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    if mod_in.is_active is not None:
        target_user.is_active = mod_in.is_active
    if mod_in.role is not None:
        target_user.role = mod_in.role

    AdminService.log_action(
        db, admin_id=admin_user.id,
        action="MODERATE_USER",
        entity_type="user",
        entity_id=str(target_user.id),
        details=mod_in.admin_notes or f"Updated is_active={mod_in.is_active}, role={mod_in.role}"
    )

    db.commit()
    return {"message": "User moderation updated successfully", "is_active": target_user.is_active}

@router.put("/driver-verification/{verif_id}/review")
def review_driver_verification(
    verif_id: int,
    action: VerificationReviewAction,
    admin_user: User = Depends(get_current_admin),
    db: Session = Depends(get_db)
):
    verif = db.query(DriverVerification).filter(DriverVerification.id == verif_id).first()
    if not verif:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Verification submission not found")

    verif.review_status = VerificationStatus(action.status)
    verif.review_remarks = action.remarks
    verif.reviewed_by_id = admin_user.id
    verif.reviewed_at = datetime.utcnow()

    # If approved, mark user as verified
    if action.status == "approved":
        verif.user.is_verified = True

    AdminService.log_action(
        db, admin_id=admin_user.id,
        action=f"DRIVER_VERIFICATION_{action.status.upper()}",
        entity_type="driver_verification",
        entity_id=str(verif.id),
        details=action.remarks
    )

    db.commit()
    return {"message": f"Driver verification marked as {action.status}"}

@router.put("/vehicle-verification/{verif_id}/review")
def review_vehicle_verification(
    verif_id: int,
    action: VerificationReviewAction,
    admin_user: User = Depends(get_current_admin),
    db: Session = Depends(get_db)
):
    verif = db.query(VehicleVerification).filter(VehicleVerification.id == verif_id).first()
    if not verif:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Verification submission not found")

    verif.review_status = VerificationStatus(action.status)
    verif.review_remarks = action.remarks
    verif.reviewed_by_id = admin_user.id
    verif.reviewed_at = datetime.utcnow()

    if action.status == "approved":
        verif.vehicle.is_verified = True

    AdminService.log_action(
        db, admin_id=admin_user.id,
        action=f"VEHICLE_VERIFICATION_{action.status.upper()}",
        entity_type="vehicle_verification",
        entity_id=str(verif.id),
        details=action.remarks
    )

    db.commit()
    return {"message": f"Vehicle verification marked as {action.status}"}

@router.put("/refunds/{refund_id}/review")
def review_refund(
    refund_id: int,
    decision: RefundDecisionAction,
    admin_user: User = Depends(get_current_admin),
    db: Session = Depends(get_db)
):
    approve = (decision.status == "approved")
    refund = PaymentService.review_refund(
        db=db,
        refund_id=refund_id,
        reviewer=admin_user,
        approve=approve,
        admin_notes=decision.admin_notes
    )

    AdminService.log_action(
        db, admin_id=admin_user.id,
        action=f"REFUND_{decision.status.upper()}",
        entity_type="refund",
        entity_id=str(refund.id),
        details=decision.admin_notes
    )

    return {"message": f"Refund has been {refund.status.value}", "status": refund.status.value}

@router.get("/audit-logs", response_model=List[AuditLogOut])
def get_audit_logs(
    limit: int = 50,
    admin_user: User = Depends(get_current_admin),
    db: Session = Depends(get_db)
):
    return db.query(AuditLog).order_by(AuditLog.created_at.desc()).limit(limit).all()
