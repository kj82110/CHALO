from abc import ABC, abstractmethod
from typing import Dict, Any, Optional
from sqlalchemy.orm import Session
from backend.app.models.communication import Notification, NotificationType

class PushNotificationProvider(ABC):
    """Abstract interface for mobile push notification delivery."""
    @abstractmethod
    def send_push(self, user_id: int, title: str, body: str, data: Optional[Dict[str, Any]] = None) -> bool:
        pass

class SimulatedPushProvider(PushNotificationProvider):
    """Development simulator that records simulated push deliveries without external paid APIs."""
    def __init__(self):
        self.sent_history = []

    def send_push(self, user_id: int, title: str, body: str, data: Optional[Dict[str, Any]] = None) -> bool:
        record = {
            "user_id": user_id,
            "title": title,
            "body": body,
            "data": data or {},
            "status": "SIMULATED_SUCCESS",
            "provider": "MockPushService_Dev"
        }
        self.sent_history.append(record)
        # Never claim it went through external APNS/FCM when in local simulation mode
        return True

class NotificationService:
    push_provider: PushNotificationProvider = SimulatedPushProvider()

    @classmethod
    def dispatch(
        cls,
        db: Session,
        user_id: int,
        title: str,
        body: str,
        notification_type: NotificationType,
        reference_id: Optional[str] = None
    ) -> Notification:
        """Stores in-app notification in SQLite and dispatches simulated push delivery."""
        notif = Notification(
            user_id=user_id,
            title=title,
            body=body,
            notification_type=notification_type,
            reference_id=reference_id,
            is_read=False
        )
        db.add(notif)
        db.commit()
        db.refresh(notif)

        # Dispatch simulated push
        cls.push_provider.send_push(
            user_id=user_id,
            title=title,
            body=body,
            data={"reference_id": reference_id, "type": notification_type.value}
        )
        return notif
