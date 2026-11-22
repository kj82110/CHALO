from typing import List
from datetime import datetime
from fastapi import APIRouter, Depends, WebSocket, WebSocketDisconnect, HTTPException, status, Query
from sqlalchemy.orm import Session
from backend.app.core.database import get_db, SessionLocal
from backend.app.core.dependencies import get_current_user
from backend.app.core.security import decode_token
from backend.app.models.user import User
from backend.app.models.communication import Conversation, Message, ConversationMember
from backend.app.schemas.chat import ConversationOut, MessageOut, MessageCreate
from backend.app.services.chat_service import ChatService
from backend.app.services.websocket_manager import ws_manager

router = APIRouter(prefix="/chat", tags=["Real-time Chat"])

@router.get("/conversations", response_model=List[ConversationOut])
def get_my_conversations(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    memberships = db.query(ConversationMember).filter(ConversationMember.user_id == current_user.id).all()
    conv_ids = [m.conversation_id for m in memberships]
    
    conversations = db.query(Conversation).filter(Conversation.id.in_(conv_ids)).order_by(Conversation.updated_at.desc()).all()
    results = []
    for c in conversations:
        last_msg = db.query(Message).filter(Message.conversation_id == c.id).order_by(Message.created_at.desc()).first()
        mem = next((m for m in memberships if m.conversation_id == c.id), None)
        unread = 0
        if mem:
            unread = db.query(Message).filter(
                Message.conversation_id == c.id,
                Message.sender_id != current_user.id,
                Message.created_at > mem.last_read_at
            ).count()

        results.append(
            ConversationOut(
                id=c.id,
                ride_id=c.ride_id,
                title=c.title,
                created_at=c.created_at,
                updated_at=c.updated_at,
                last_message=MessageOut.from_orm(last_msg) if last_msg else None,
                unread_count=unread
            )
        )
    return results

@router.get("/rides/{ride_id}", response_model=ConversationOut)
def get_ride_conversation(
    ride_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    conv = ChatService.get_or_create_ride_conversation(db, ride_id, current_user)
    last_msg = db.query(Message).filter(Message.conversation_id == conv.id).order_by(Message.created_at.desc()).first()
    return ConversationOut(
        id=conv.id,
        ride_id=conv.ride_id,
        title=conv.title,
        created_at=conv.created_at,
        updated_at=conv.updated_at,
        last_message=MessageOut.from_orm(last_msg) if last_msg else None,
        unread_count=0
    )

@router.get("/conversations/{conversation_id}/messages", response_model=List[MessageOut])
def get_messages(
    conversation_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    # Check membership
    mem = db.query(ConversationMember).filter(
        ConversationMember.conversation_id == conversation_id,
        ConversationMember.user_id == current_user.id
    ).first()
    if not mem and current_user.role.value not in ["admin", "super_admin"]:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Access denied")

    ChatService.mark_conversation_as_read(db, conversation_id, current_user.id)
    return db.query(Message).filter(Message.conversation_id == conversation_id).order_by(Message.created_at.asc()).all()

@router.post("/conversations/{conversation_id}/messages", response_model=MessageOut)
async def send_message(
    conversation_id: int,
    msg_in: MessageCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    message = ChatService.post_message(db, conversation_id, current_user, msg_in.message_text)
    
    # Broadcast through WebSockets to live listeners
    msg_dict = {
        "event": "new_message",
        "conversation_id": conversation_id,
        "message_id": message.id,
        "sender_id": current_user.id,
        "sender_name": current_user.full_name,
        "message_text": message.message_text,
        "created_at": message.created_at.isoformat()
    }
    await ws_manager.broadcast_to_conversation(conversation_id, msg_dict, exclude_user_id=current_user.id)
    return message

@router.websocket("/ws/{conversation_id}")
async def websocket_chat_endpoint(
    websocket: WebSocket,
    conversation_id: int,
    token: str = Query(...)
):
    # Verify token
    payload = decode_token(token)
    if not payload:
        await websocket.close(code=status.WS_1008_POLICY_VIOLATION)
        return

    user_id = int(payload.get("sub"))
    db = SessionLocal()
    try:
        # Check membership
        member = db.query(ConversationMember).filter(
            ConversationMember.conversation_id == conversation_id,
            ConversationMember.user_id == user_id
        ).first()
        if not member:
            await websocket.close(code=status.WS_1008_POLICY_VIOLATION)
            return

        await ws_manager.connect(websocket, user_id)
        ws_manager.join_conversation(conversation_id, user_id)

        while True:
            data_text = await websocket.receive_text()
            # Handle incoming text over websocket
            msg = ChatService.post_message(db, conversation_id, db.query(User).get(user_id), data_text)
            broadcast_payload = {
                "event": "new_message",
                "conversation_id": conversation_id,
                "message_id": msg.id,
                "sender_id": user_id,
                "message_text": msg.message_text,
                "created_at": msg.created_at.isoformat()
            }
            await ws_manager.broadcast_to_conversation(conversation_id, broadcast_payload)
    except WebSocketDisconnect:
        ws_manager.leave_conversation(conversation_id, user_id)
        ws_manager.disconnect(websocket, user_id)
    finally:
        db.close()
