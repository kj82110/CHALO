from abc import ABC, abstractmethod
from datetime import datetime
from typing import Any, Dict, Optional
from sqlalchemy.orm import Session
from backend.app.models.communication import (
    ConversationMember,
    Message,
    Notification,
    NotificationType,
)
from backend.app.models.user import UserPreference
from backend.app.services.firebase_service import FirebasePushService


class PushNotificationProvider(ABC):
    """Abstract interface for mobile push notification delivery."""

    @abstractmethod
    def send_push(
        self, user_id: int, title: str, body: str, data: Optional[Dict[str, Any]] = None
    ) -> bool:
        pass


class SimulatedPushProvider(PushNotificationProvider):
    """Development fallback logger when Firebase credentials are not configured."""

    def __init__(self):
        self.sent_history = []

    def send_push(
        self, user_id: int, title: str, body: str, data: Optional[Dict[str, Any]] = None
    ) -> bool:
        record = {
            "user_id": user_id,
            "title": title,
            "body": body,
            "data": data or {},
            "status": "SIMULATED_SUCCESS",
            "provider": "MockPushService_Dev",
        }
        self.sent_history.append(record)
        return True


class NotificationService:
    push_provider: PushNotificationProvider = SimulatedPushProvider()

    @classmethod
    def get_unread_counts(cls, db: Session, user_id: int) -> Dict[str, int]:
        unread_notifications = (
            db.query(Notification)
            .filter(Notification.user_id == user_id, Notification.is_read == False)
            .count()
        )
        memberships = (
            db.query(ConversationMember)
            .filter(ConversationMember.user_id == user_id)
            .all()
        )
        unread_messages = 0
        for mem in memberships:
            unread_messages += (
                db.query(Message)
                .filter(
                    Message.conversation_id == mem.conversation_id,
                    Message.sender_id != user_id,
                    Message.is_read == False,
                )
                .count()
            )
        return {
            "unread_notifications": unread_notifications,
            "unread_messages": unread_messages,
            "total_unread": unread_notifications,
        }

    @classmethod
    def dispatch(
        cls,
        db: Session,
        user_id: int,
        title: str,
        body: str,
        notification_type: NotificationType,
        reference_id: Optional[str] = None,
        sender_id: Optional[int] = None,
        sender_name: Optional[str] = None,
        conversation_id: Optional[int] = None,
        ride_id: Optional[int] = None,
        dedupe_key: Optional[str] = None,
        mark_read_immediately: bool = False,
        send_fcm: bool = True,
    ) -> Notification:
        """Persists a deduplicated notification record and dispatches FCM push if configured."""
        if dedupe_key:
            existing = (
                db.query(Notification)
                .filter(Notification.user_id == user_id, Notification.dedupe_key == dedupe_key)
                .first()
            )
            if existing:
                return existing

        notif = Notification(
            user_id=user_id,
            sender_id=sender_id,
            sender_name=sender_name,
            conversation_id=conversation_id,
            ride_id=ride_id,
            title=title,
            body=body,
            notification_type=notification_type,
            reference_id=reference_id,
            dedupe_key=dedupe_key,
            is_read=mark_read_immediately,
            created_at=datetime.utcnow(),
        )
        db.add(notif)
        db.commit()
        db.refresh(notif)

        pref = (
            db.query(UserPreference).filter(UserPreference.user_id == user_id).first()
        )
        push_allowed = pref.notifications_enabled if pref is not None else True

        if send_fcm and push_allowed and not mark_read_immediately:
            payload = {
                "type": notification_type.value,
                "notification_id": notif.id,
                "reference_id": reference_id,
                "conversation_id": conversation_id,
                "ride_id": ride_id,
                "sender_id": sender_id,
                "sender_name": sender_name,
                "title": title,
                "body": body,
            }
            fcm_res = FirebasePushService.send_to_user(
                db=db,
                user_id=user_id,
                title=title,
                body=body,
                data=payload,
            )
            if not fcm_res.get("configured"):
                cls.push_provider.send_push(
                    user_id=user_id,
                    title=title,
                    body=body,
                    data=payload,
                )

        return notif
