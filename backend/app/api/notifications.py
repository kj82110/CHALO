from datetime import datetime
from typing import List, Optional
from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.core.dependencies import get_current_user
from backend.app.models.user import User
from backend.app.models.communication import DeviceToken, Notification
from backend.app.schemas.notification import (
    DeviceTokenRegister,
    DeviceTokenRemove,
    NotificationOut,
    UnreadCountsOut,
)
from backend.app.services.firebase_service import FirebasePushService
from backend.app.services.notification_service import NotificationService
from backend.app.services.websocket_manager import ws_manager

router = APIRouter(prefix="/notifications", tags=["Notifications"])


@router.get("", response_model=List[NotificationOut])
def get_my_notifications(
    unread_only: bool = Query(False),
    limit: int = Query(50, ge=1, le=200),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    query = db.query(Notification).filter(Notification.user_id == current_user.id)
    if unread_only:
        query = query.filter(Notification.is_read == False)
    return query.order_by(Notification.created_at.desc()).limit(limit).all()


@router.get("/unread-count", response_model=UnreadCountsOut)
def get_unread_counts(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    counts = NotificationService.get_unread_counts(db, current_user.id)
    return UnreadCountsOut(**counts)


@router.put("/{notification_id}/read")
async def mark_notification_read(
    notification_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    notif = (
        db.query(Notification)
        .filter(
            Notification.id == notification_id,
            Notification.user_id == current_user.id,
        )
        .first()
    )
    if notif:
        notif.is_read = True
        db.commit()
        counts = NotificationService.get_unread_counts(db, current_user.id)
        await ws_manager.send_personal_message(
            {"event": "unread_counts", **counts}, current_user.id
        )
    return {"status": "success"}


@router.put("/mark-all-read")
async def mark_all_notifications_read(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    db.query(Notification).filter(
        Notification.user_id == current_user.id,
        Notification.is_read == False,
    ).update({"is_read": True})
    db.commit()
    counts = NotificationService.get_unread_counts(db, current_user.id)
    await ws_manager.send_personal_message(
        {"event": "unread_counts", **counts}, current_user.id
    )
    return {"status": "success", **counts}


@router.post("/device-tokens")
def register_device_token(
    token_in: DeviceTokenRegister,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    clean_token = token_in.token.strip()
    now = datetime.utcnow()
    existing = db.query(DeviceToken).filter(DeviceToken.token == clean_token).first()
    if existing:
        existing.user_id = current_user.id
        existing.platform = token_in.platform
        if token_in.device_name:
            existing.device_name = token_in.device_name
        existing.is_active = True
        existing.last_seen_at = now
        existing.updated_at = now
    else:
        row = DeviceToken(
            user_id=current_user.id,
            token=clean_token,
            platform=token_in.platform,
            device_name=token_in.device_name,
            is_active=True,
            last_seen_at=now,
        )
        db.add(row)
    db.commit()
    return {
        "status": "registered",
        "firebase_configured": FirebasePushService.is_configured(),
    }


@router.delete("/device-tokens")
def remove_device_token(
    token_in: Optional[DeviceTokenRemove] = None,
    token: Optional[str] = Query(None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    raw_token = (token_in.token if token_in else token) or ""
    clean = raw_token.strip()
    if clean:
        db.query(DeviceToken).filter(
            DeviceToken.user_id == current_user.id, DeviceToken.token == clean
        ).update({"is_active": False}, synchronize_session=False)
    else:
        db.query(DeviceToken).filter(DeviceToken.user_id == current_user.id).update(
            {"is_active": False}, synchronize_session=False
        )
    db.commit()
    return {"status": "removed"}


@router.get("/fcm-status")
def get_fcm_status(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    active_tokens = (
        db.query(DeviceToken)
        .filter(DeviceToken.user_id == current_user.id, DeviceToken.is_active == True)
        .count()
    )
    return {
        "firebase_configured": FirebasePushService.is_configured(),
        "active_device_tokens": active_tokens,
    }
