from datetime import datetime
from typing import List, Optional, Tuple
from sqlalchemy.orm import Session
from fastapi import HTTPException, status
from backend.app.models.communication import Conversation, ConversationMember, Message
from backend.app.models.ride import Ride, RideStatus
from backend.app.models.booking import Booking
from backend.app.models.user import User
from backend.app.services.websocket_manager import ws_manager


class ChatService:
    @staticmethod
    def get_or_create_ride_conversation(
        db: Session, ride_id: int, requesting_user: User
    ) -> Conversation:
        ride = db.query(Ride).filter(Ride.id == ride_id).first()
        if not ride:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found"
            )

        is_driver = ride.driver_id == requesting_user.id
        has_booking = (
            db.query(Booking)
            .filter(
                Booking.ride_id == ride.id,
                Booking.passenger_id == requesting_user.id,
            )
            .first()
            is not None
        )
        is_admin = requesting_user.role.value in ["admin", "super_admin"]

        # Any authenticated passenger can initiate a ride inquiry with the driver
        # when the ride is published (so users can message before booking too).
        if not (is_driver or has_booking or is_admin or ride.status == RideStatus.PUBLISHED):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You are not authorized to access this ride conversation",
            )

        # If a passenger (non-driver) opens chat on a ride, use a dedicated pair conversation
        # between that passenger and the ride's driver unless they already belong to an existing ride thread.
        conversation = None
        if not is_driver and not is_admin:
            pair_key = f"ride:{ride_id}:pax:{requesting_user.id}:drv:{ride.driver_id}"
            conversation = (
                db.query(Conversation)
                .filter(Conversation.direct_key == pair_key)
                .first()
            )
            if not conversation:
                # Check if they are already members of an existing ride-level conversation
                existing_ride_convs = (
                    db.query(Conversation)
                    .filter(Conversation.ride_id == ride_id)
                    .all()
                )
                for rc in existing_ride_convs:
                    mem_ids = {m.user_id for m in rc.members}
                    if requesting_user.id in mem_ids and ride.driver_id in mem_ids:
                        conversation = rc
                        break

            if not conversation:
                conversation = Conversation(
                    ride_id=ride_id,
                    direct_key=pair_key,
                    title=f"{ride.pickup_title} → {ride.destination_title}",
                )
                db.add(conversation)
                db.flush()
                db.add(
                    ConversationMember(
                        conversation_id=conversation.id,
                        user_id=ride.driver_id,
                        joined_at=datetime.utcnow(),
                        last_read_at=datetime.utcnow(),
                    )
                )
                db.add(
                    ConversationMember(
                        conversation_id=conversation.id,
                        user_id=requesting_user.id,
                        joined_at=datetime.utcnow(),
                        last_read_at=datetime.utcnow(),
                    )
                )
        else:
            # Driver or Admin opening via ride_id gets the most recently updated conversation for this ride, or creates base ride chat
            conversation = (
                db.query(Conversation)
                .filter(Conversation.ride_id == ride_id)
                .order_by(Conversation.updated_at.desc())
                .first()
            )
            if not conversation:
                conversation = Conversation(
                    ride_id=ride_id,
                    title=f"{ride.pickup_title} → {ride.destination_title}",
                )
                db.add(conversation)
                db.flush()
                db.add(
                    ConversationMember(
                        conversation_id=conversation.id,
                        user_id=ride.driver_id,
                        joined_at=datetime.utcnow(),
                        last_read_at=datetime.utcnow(),
                    )
                )

            existing_member = (
                db.query(ConversationMember)
                .filter(
                    ConversationMember.conversation_id == conversation.id,
                    ConversationMember.user_id == requesting_user.id,
                )
                .first()
            )
            if not existing_member:
                db.add(
                    ConversationMember(
                        conversation_id=conversation.id,
                        user_id=requesting_user.id,
                        joined_at=datetime.utcnow(),
                        last_read_at=datetime.utcnow(),
                    )
                )

        db.commit()
        db.refresh(conversation)
        return conversation

    @staticmethod
    def get_or_create_direct_conversation(
        db: Session,
        requesting_user: User,
        other_user_id: int,
        ride_id: Optional[int] = None,
    ) -> Conversation:
        if other_user_id == requesting_user.id:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Cannot start a conversation with yourself",
            )
        other_user = db.query(User).filter(User.id == other_user_id).first()
        if not other_user:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND, detail="Recipient user not found"
            )

        low_id, high_id = sorted([requesting_user.id, other_user_id])
        direct_key = f"dm:{low_id}:{high_id}:ride:{ride_id or 0}"
        conversation = (
            db.query(Conversation)
            .filter(Conversation.direct_key == direct_key)
            .first()
        )
        if not conversation:
            title = f"Chat with {other_user.full_name}"
            if ride_id:
                ride = db.query(Ride).filter(Ride.id == ride_id).first()
                if ride:
                    title = f"{ride.pickup_title} → {ride.destination_title}"
            conversation = Conversation(
                ride_id=ride_id,
                direct_key=direct_key,
                title=title,
            )
            db.add(conversation)
            db.flush()
            now = datetime.utcnow()
            db.add_all(
                [
                    ConversationMember(
                        conversation_id=conversation.id,
                        user_id=requesting_user.id,
                        joined_at=now,
                        last_read_at=now,
                    ),
                    ConversationMember(
                        conversation_id=conversation.id,
                        user_id=other_user_id,
                        joined_at=now,
                        last_read_at=now,
                    ),
                ]
            )
            db.commit()
            db.refresh(conversation)
        return conversation

    @staticmethod
    def post_message(
        db: Session,
        conversation_id: int,
        sender: User,
        message_text: str,
        client_msg_id: Optional[str] = None,
    ) -> Tuple[Message, List[int], bool]:
        """
        Persists a chat message safely, deduplicates via client_msg_id,
        and determines initial delivery/read status.
        Returns (message, recipient_user_ids, was_duplicate).
        """
        clean_text = message_text.strip()
        if not clean_text:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Message text cannot be empty",
            )

        member = (
            db.query(ConversationMember)
            .filter(
                ConversationMember.conversation_id == conversation_id,
                ConversationMember.user_id == sender.id,
            )
            .first()
        )
        if not member:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You are not a member of this conversation",
            )

        all_members = (
            db.query(ConversationMember)
            .filter(ConversationMember.conversation_id == conversation_id)
            .all()
        )
        recipient_ids = [m.user_id for m in all_members if m.user_id != sender.id]

        if client_msg_id:
            dup = (
                db.query(Message)
                .filter(
                    Message.conversation_id == conversation_id,
                    Message.sender_id == sender.id,
                    Message.client_msg_id == client_msg_id,
                )
                .first()
            )
            if dup:
                return dup, recipient_ids, True

        now = datetime.utcnow()
        any_recipient_in_conv = any(
            ws_manager.is_user_in_conversation(conversation_id, rid)
            for rid in recipient_ids
        )
        any_recipient_online = any(
            ws_manager.is_user_online(rid) for rid in recipient_ids
        )

        msg_status = "sent"
        is_read = False
        delivered_at = None
        read_at = None
        if any_recipient_in_conv:
            msg_status = "read"
            is_read = True
            delivered_at = now
            read_at = now
        elif any_recipient_online:
            msg_status = "delivered"
            delivered_at = now

        message = Message(
            conversation_id=conversation_id,
            sender_id=sender.id,
            message_text=clean_text,
            client_msg_id=client_msg_id,
            status=msg_status,
            is_read=is_read,
            delivered_at=delivered_at,
            read_at=read_at,
            created_at=now,
        )
        db.add(message)

        conversation = (
            db.query(Conversation).filter(Conversation.id == conversation_id).first()
        )
        if conversation:
            conversation.updated_at = now
        member.last_read_at = now

        for rec_member in all_members:
            if rec_member.user_id in recipient_ids and ws_manager.is_user_in_conversation(
                conversation_id, rec_member.user_id
            ):
                rec_member.last_read_at = now

        db.commit()
        db.refresh(message)
        return message, recipient_ids, False

    @staticmethod
    def mark_conversation_as_read(db: Session, conversation_id: int, user_id: int) -> int:
        now = datetime.utcnow()
        member = (
            db.query(ConversationMember)
            .filter(
                ConversationMember.conversation_id == conversation_id,
                ConversationMember.user_id == user_id,
            )
            .first()
        )
        if member:
            member.last_read_at = now

        updated = (
            db.query(Message)
            .filter(
                Message.conversation_id == conversation_id,
                Message.sender_id != user_id,
                Message.is_read == False,
            )
            .update(
                {
                    "is_read": True,
                    "status": "read",
                    "read_at": now,
                    "delivered_at": now,
                },
                synchronize_session=False,
            )
        )
        db.commit()
        return updated

    @staticmethod
    def mark_pending_delivered_for_user(db: Session, user_id: int):
        now = datetime.utcnow()
        memberships = (
            db.query(ConversationMember)
            .filter(ConversationMember.user_id == user_id)
            .all()
        )
        conv_ids = [m.conversation_id for m in memberships]
        if not conv_ids:
            return
        db.query(Message).filter(
            Message.conversation_id.in_(conv_ids),
            Message.sender_id != user_id,
            Message.status == "sent",
        ).update({"status": "delivered", "delivered_at": now}, synchronize_session=False)
        db.commit()
