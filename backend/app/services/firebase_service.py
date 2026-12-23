import json
import logging
import os
from typing import Any, Dict, List, Optional
from sqlalchemy.orm import Session
from backend.app.core.config import settings
from backend.app.models.communication import DeviceToken

logger = logging.getLogger("chalo.fcm")

try:
    import firebase_admin
    from firebase_admin import credentials, messaging
except Exception:  # pragma: no cover - safe fallback if dependency missing
    firebase_admin = None
    credentials = None
    messaging = None


class FirebasePushService:
    """Firebase Cloud Messaging (HTTP v1) sender powered by firebase-admin."""

    _initialized = False
    _configured = False

    @classmethod
    def _ensure_initialized(cls) -> bool:
        if cls._initialized:
            return cls._configured
        cls._initialized = True

        if firebase_admin is None:
            logger.info("firebase-admin package not available; FCM disabled.")
            cls._configured = False
            return False

        if firebase_admin._apps:
            cls._configured = True
            return True

        cred_json = (settings.FIREBASE_CREDENTIALS_JSON or os.environ.get("FIREBASE_CREDENTIALS_JSON", "")).strip()
        cred_path = (settings.FIREBASE_CREDENTIALS_PATH or os.environ.get("FIREBASE_CREDENTIALS_PATH", "")).strip()

        try:
            cred = None
            if cred_json:
                parsed = json.loads(cred_json)
                cred = credentials.Certificate(parsed)
            elif cred_path and os.path.exists(cred_path):
                cred = credentials.Certificate(cred_path)

            if cred is not None:
                firebase_admin.initialize_app(cred)
                cls._configured = True
                logger.info("Firebase Admin SDK initialized successfully for FCM HTTP v1.")
            else:
                cls._configured = False
                logger.info(
                    "Firebase Admin credentials not configured (set FIREBASE_CREDENTIALS_PATH or FIREBASE_CREDENTIALS_JSON)."
                )
        except Exception:
            logger.exception("Failed to initialize Firebase Admin SDK")
            cls._configured = False

        return cls._configured

    @classmethod
    def is_configured(cls) -> bool:
        return cls._ensure_initialized()

    @classmethod
    def send_to_user(
        cls,
        db: Session,
        user_id: int,
        title: str,
        body: str,
        data: Optional[Dict[str, Any]] = None,
    ) -> Dict[str, Any]:
        tokens_rows: List[DeviceToken] = (
            db.query(DeviceToken)
            .filter(DeviceToken.user_id == user_id, DeviceToken.is_active == True)
            .all()
        )
        if not tokens_rows:
            return {"configured": cls.is_configured(), "sent": 0, "failed": 0, "reason": "no_active_tokens"}

        if not cls._ensure_initialized():
            return {"configured": False, "sent": 0, "failed": 0, "reason": "credentials_not_configured"}

        str_data = {str(k): str(v) for k, v in (data or {}).items() if v is not None}
        str_data.setdefault("click_action", "FLUTTER_NOTIFICATION_CLICK")

        token_strings = [row.token for row in tokens_rows]
        message = messaging.MulticastMessage(
            notification=messaging.Notification(title=title, body=body),
            data=str_data,
            android=messaging.AndroidConfig(
                priority="high",
                notification=messaging.AndroidNotification(
                    channel_id="chalo_messages_channel",
                    sound="default",
                    click_action="FLUTTER_NOTIFICATION_CLICK",
                ),
            ),
            tokens=token_strings,
        )

        try:
            batch_response = messaging.send_each_for_multicast(message)
        except Exception:
            logger.exception("FCM multicast delivery error for user %s", user_id)
            return {"configured": True, "sent": 0, "failed": len(token_strings), "reason": "send_exception"}

        invalid_tokens: List[str] = []
        for idx, resp in enumerate(batch_response.responses):
            if not resp.success and resp.exception is not None:
                err_str = str(resp.exception).lower()
                if "unregistered" in err_str or "not-found" in err_str or "invalid" in err_str:
                    invalid_tokens.append(token_strings[idx])

        if invalid_tokens:
            db.query(DeviceToken).filter(DeviceToken.token.in_(invalid_tokens)).update(
                {"is_active": False}, synchronize_session=False
            )
            db.commit()

        return {
            "configured": True,
            "sent": batch_response.success_count,
            "failed": batch_response.failure_count,
            "deactivated": len(invalid_tokens),
        }
