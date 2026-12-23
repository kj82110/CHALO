import json
from typing import List, Optional
from fastapi import (
    APIRouter,
    Depends,
    HTTPException,
    Query,
    WebSocket,
    WebSocketDisconnect,
    status,
)
from pydantic import BaseModel
from sqlalchemy.orm import Session
from backend.app.core.database import SessionLocal, get_db
from backend.app.core.dependencies import get_current_user
from backend.app.core.security import decode_token
from backend.app.models.communication import (
    Conversation,
    ConversationMember,
    Message,
    NotificationType,
)
from backend.app.models.ride import Ride
from backend.app.models.user import User
from backend.app.schemas.chat import ConversationOut, MessageCreate, MessageOut
from backend.app.services.chat_service import ChatService
from backend.app.services.notification_service import NotificationService
from backend.app.services.websocket_manager import ws_manager

router = APIRouter(prefix="/chat", tags=["Real-time Chat"])


class DirectConversationCreate(BaseModel):
    recipient_user_id: int
    ride_id: Optional[int] = None


def _serialize_message(m: Message) -> dict:
    return {
        "id": m.id,
        "message_id": m.id,
        "conversation_id": m.conversation_id,
        "sender_id": m.sender_id,
        "sender_name": m.sender.full_name if m.sender else None,
        "message_text": m.message_text,
        "client_msg_id": m.client_msg_id,
        "status": m.status,
        "is_read": m.is_read,
        "delivered_at": m.delivered_at.isoformat() if m.delivered_at else None,
        "read_at": m.read_at.isoformat() if m.read_at else None,
        "created_at": m.created_at.isoformat(),
    }


def _build_conversation_out(
    db: Session, conv: Conversation, current_user_id: int
) -> ConversationOut:
    last_msg = (
        db.query(Message)
        .filter(Message.conversation_id == conv.id)
        .order_by(Message.created_at.desc())
        .first()
    )
    unread = (
        db.query(Message)
        .filter(
            Message.conversation_id == conv.id,
            Message.sender_id != current_user_id,
            Message.is_read == False,
        )
        .count()
    )
    other_member = next(
        (m for m in conv.members if m.user_id != current_user_id), None
    )
    other_user_id = other_member.user_id if other_member else None
    other_user_name = (
        other_member.user.full_name
        if (other_member and other_member.user)
        else None
    )
    ride_pickup = None
    ride_destination = None
    if conv.ride_id:
        ride = db.query(Ride).filter(Ride.id == conv.ride_id).first()
        if ride:
            ride_pickup = ride.pickup_title
            ride_destination = ride.destination_title

    last_out = None
    if last_msg:
        last_out = MessageOut(
            id=last_msg.id,
            conversation_id=last_msg.conversation_id,
            sender_id=last_msg.sender_id,
            sender_name=last_msg.sender.full_name if last_msg.sender else None,
            message_text=last_msg.message_text,
            client_msg_id=last_msg.client_msg_id,
            status=last_msg.status,
            is_read=last_msg.is_read,
            delivered_at=last_msg.delivered_at,
            read_at=last_msg.read_at,
            created_at=last_msg.created_at,
            sender=last_msg.sender,
        )

    return ConversationOut(
        id=conv.id,
        ride_id=conv.ride_id,
        title=conv.title,
        other_user_id=other_user_id,
        other_user_name=other_user_name,
        other_user_online=(
            ws_manager.is_user_online(other_user_id) if other_user_id else False
        ),
        ride_pickup=ride_pickup,
        ride_destination=ride_destination,
        created_at=conv.created_at,
        updated_at=conv.updated_at,
        last_message=last_out,
        unread_count=unread,
    )


async def _deliver_message_realtime(
    db: Session,
    message: Message,
    sender: User,
    conversation_id: int,
    recipient_ids: List[int],
):
    conv = db.query(Conversation).filter(Conversation.id == conversation_id).first()
    ride_id = conv.ride_id if conv else None
    msg_payload = {
        "event": "new_message",
        "ride_id": ride_id,
        **_serialize_message(message),
        "sender_name": sender.full_name,
    }
    # Broadcast live message to everyone viewing this conversation (including sender's devices)
    await ws_manager.broadcast_to_conversation(conversation_id, msg_payload)

    preview = (
        message.message_text[:100] + "..."
        if len(message.message_text) > 100
        else message.message_text
    )

    for recipient_id in recipient_ids:
        in_active_chat = ws_manager.is_user_in_conversation(
            conversation_id, recipient_id
        )
        notif = NotificationService.dispatch(
            db=db,
            user_id=recipient_id,
            title="CHALO – New Message",
            body=f"{sender.full_name}: {preview}",
            notification_type=NotificationType.NEW_CHAT_MESSAGE,
            reference_id=str(conversation_id),
            sender_id=sender.id,
            sender_name=sender.full_name,
            conversation_id=conversation_id,
            ride_id=ride_id,
            dedupe_key=f"chat_msg:{message.id}:u:{recipient_id}",
            mark_read_immediately=in_active_chat,
            send_fcm=not in_active_chat,
        )
        counts = NotificationService.get_unread_counts(db, recipient_id)
        if not in_active_chat:
            await ws_manager.send_personal_message(
                {
                    "event": "new_message_alert",
                    "conversation_id": conversation_id,
                    "ride_id": ride_id,
                    "sender_id": sender.id,
                    "sender_name": sender.full_name,
                    "message_text": preview,
                    "notification_id": notif.id,
                    "created_at": message.created_at.isoformat(),
                },
                recipient_id,
            )
            await ws_manager.send_personal_message(
                {
                    "event": "notification_created",
                    "notification": {
                        "id": notif.id,
                        "title": notif.title,
                        "body": notif.body,
                        "notification_type": notif.notification_type.value,
                        "conversation_id": conversation_id,
                        "ride_id": ride_id,
                        "sender_id": sender.id,
                        "sender_name": sender.full_name,
                        "is_read": notif.is_read,
                        "created_at": notif.created_at.isoformat(),
                    },
                },
                recipient_id,
            )
        await ws_manager.send_personal_message(
            {"event": "unread_counts", **counts}, recipient_id
        )


@router.get("/conversations", response_model=List[ConversationOut])
def get_my_conversations(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    memberships = (
        db.query(ConversationMember)
        .filter(ConversationMember.user_id == current_user.id)
        .all()
    )
    conv_ids = [m.conversation_id for m in memberships]
    if not conv_ids:
        return []
    conversations = (
        db.query(Conversation)
        .filter(Conversation.id.in_(conv_ids))
        .order_by(Conversation.updated_at.desc())
        .all()
    )
    return [_build_conversation_out(db, c, current_user.id) for c in conversations]


@router.post("/direct", response_model=ConversationOut)
def get_or_start_direct_conversation(
    body: DirectConversationCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    conv = ChatService.get_or_create_direct_conversation(
        db=db,
        requesting_user=current_user,
        other_user_id=body.recipient_user_id,
        ride_id=body.ride_id,
    )
    return _build_conversation_out(db, conv, current_user.id)


@router.get("/rides/{ride_id}", response_model=ConversationOut)
def get_ride_conversation(
    ride_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    conv = ChatService.get_or_create_ride_conversation(db, ride_id, current_user)
    return _build_conversation_out(db, conv, current_user.id)


@router.get("/conversations/{conversation_id}/messages", response_model=List[MessageOut])
async def get_messages(
    conversation_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    mem = (
        db.query(ConversationMember)
        .filter(
            ConversationMember.conversation_id == conversation_id,
            ConversationMember.user_id == current_user.id,
        )
        .first()
    )
    if not mem and current_user.role.value not in ["admin", "super_admin"]:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail="Access denied"
        )

    changed = ChatService.mark_conversation_as_read(db, conversation_id, current_user.id)
    if changed:
        await ws_manager.broadcast_to_conversation(
            conversation_id,
            {
                "event": "messages_read",
                "conversation_id": conversation_id,
                "reader_id": current_user.id,
            },
            exclude_user_id=current_user.id,
        )
        counts = NotificationService.get_unread_counts(db, current_user.id)
        await ws_manager.send_personal_message(
            {"event": "unread_counts", **counts}, current_user.id
        )

    rows = (
        db.query(Message)
        .filter(Message.conversation_id == conversation_id)
        .order_by(Message.created_at.asc())
        .all()
    )
    return [
        MessageOut(
            id=m.id,
            conversation_id=m.conversation_id,
            sender_id=m.sender_id,
            sender_name=m.sender.full_name if m.sender else None,
            message_text=m.message_text,
            client_msg_id=m.client_msg_id,
            status=m.status,
            is_read=m.is_read,
            delivered_at=m.delivered_at,
            read_at=m.read_at,
            created_at=m.created_at,
            sender=m.sender,
        )
        for m in rows
    ]


@router.put("/conversations/{conversation_id}/read")
async def mark_conversation_read_endpoint(
    conversation_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    mem = (
        db.query(ConversationMember)
        .filter(
            ConversationMember.conversation_id == conversation_id,
            ConversationMember.user_id == current_user.id,
        )
        .first()
    )
    if not mem:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail="Access denied"
        )
    ChatService.mark_conversation_as_read(db, conversation_id, current_user.id)
    await ws_manager.broadcast_to_conversation(
        conversation_id,
        {
            "event": "messages_read",
            "conversation_id": conversation_id,
            "reader_id": current_user.id,
        },
        exclude_user_id=current_user.id,
    )
    counts = NotificationService.get_unread_counts(db, current_user.id)
    await ws_manager.send_personal_message(
        {"event": "unread_counts", **counts}, current_user.id
    )
    return {"status": "success", **counts}


@router.post("/conversations/{conversation_id}/messages", response_model=MessageOut)
async def send_message(
    conversation_id: int,
    msg_in: MessageCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    message, recipient_ids, was_dup = ChatService.post_message(
        db,
        conversation_id,
        current_user,
        msg_in.message_text,
        client_msg_id=msg_in.client_msg_id,
    )
    if not was_dup:
        await _deliver_message_realtime(
            db, message, current_user, conversation_id, recipient_ids
        )
    return MessageOut(
        id=message.id,
        conversation_id=message.conversation_id,
        sender_id=message.sender_id,
        sender_name=current_user.full_name,
        message_text=message.message_text,
        client_msg_id=message.client_msg_id,
        status=message.status,
        is_read=message.is_read,
        delivered_at=message.delivered_at,
        read_at=message.read_at,
        created_at=message.created_at,
        sender=current_user,
    )


@router.websocket("/ws/user")
async def websocket_user_endpoint(
    websocket: WebSocket,
    token: str = Query(...),
):
    """Global user-level WebSocket for real-time unread bell counts, alerts, and presence."""
    payload = decode_token(token)
    if not payload or payload.get("type") != "access":
        await websocket.close(code=status.WS_1008_POLICY_VIOLATION)
        return

    user_id = int(payload.get("sub"))
    await ws_manager.connect(websocket, user_id)

    db = SessionLocal()
    try:
        ChatService.mark_pending_delivered_for_user(db, user_id)
        counts = NotificationService.get_unread_counts(db, user_id)
        await ws_manager.send_personal_message(
            {"event": "connected", "user_id": user_id, **counts}, user_id
        )
        while True:
            raw = await websocket.receive_text()
            try:
                frame = json.loads(raw)
                if isinstance(frame, dict) and frame.get("type") == "ping":
                    await websocket.send_text(json.dumps({"event": "pong"}))
            except Exception:
                pass
    except WebSocketDisconnect:
        ws_manager.disconnect(websocket, user_id)
    finally:
        db.close()


@router.websocket("/ws/{conversation_id}")
async def websocket_chat_endpoint(
    websocket: WebSocket,
    conversation_id: int,
    token: str = Query(...),
):
    payload = decode_token(token)
    if not payload or payload.get("type") != "access":
        await websocket.close(code=status.WS_1008_POLICY_VIOLATION)
        return

    user_id = int(payload.get("sub"))
    db = SessionLocal()
    try:
        member = (
            db.query(ConversationMember)
            .filter(
                ConversationMember.conversation_id == conversation_id,
                ConversationMember.user_id == user_id,
            )
            .first()
        )
        if not member:
            await websocket.close(code=status.WS_1008_POLICY_VIOLATION)
            return

        sender = db.query(User).filter(User.id == user_id).first()
        if not sender:
            await websocket.close(code=status.WS_1008_POLICY_VIOLATION)
            return

        await ws_manager.connect(websocket, user_id, conversation_id=conversation_id)
        ChatService.mark_conversation_as_read(db, conversation_id, user_id)
        await ws_manager.broadcast_to_conversation(
            conversation_id,
            {
                "event": "messages_read",
                "conversation_id": conversation_id,
                "reader_id": user_id,
            },
            exclude_user_id=user_id,
        )

        while True:
            raw = await websocket.receive_text()
            msg_text = raw
            client_msg_id = None
            frame_type = "message"
            try:
                parsed = json.loads(raw)
                if isinstance(parsed, dict):
                    frame_type = parsed.get("type", "message")
                    msg_text = str(parsed.get("message_text", ""))
                    client_msg_id = parsed.get("client_msg_id")
            except Exception:
                pass

            if frame_type == "ping":
                await websocket.send_text(json.dumps({"event": "pong"}))
                continue

            if frame_type == "mark_read":
                ChatService.mark_conversation_as_read(db, conversation_id, user_id)
                await ws_manager.broadcast_to_conversation(
                    conversation_id,
                    {
                        "event": "messages_read",
                        "conversation_id": conversation_id,
                        "reader_id": user_id,
                    },
                    exclude_user_id=user_id,
                )
                continue

            if not msg_text.strip():
                continue

            msg, recipient_ids, was_dup = ChatService.post_message(
                db, conversation_id, sender, msg_text, client_msg_id=client_msg_id
            )
            if not was_dup:
                await _deliver_message_realtime(
                    db, msg, sender, conversation_id, recipient_ids
                )
    except WebSocketDisconnect:
        ws_manager.disconnect(websocket, user_id)
    finally:
        db.close()
