from datetime import datetime
from typing import List, Optional
from sqlalchemy.orm import Session
from fastapi import HTTPException, status
from backend.app.models.communication import Conversation, ConversationMember, Message
from backend.app.models.ride import Ride
from backend.app.models.booking import Booking, BookingStatus
from backend.app.models.user import User

class ChatService:
    @staticmethod
    def get_or_create_ride_conversation(db: Session, ride_id: int, requesting_user: User) -> Conversation:
        ride = db.query(Ride).filter(Ride.id == ride_id).first()
        if not ride:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found")

        # Verify access: must be driver or have a booking in this ride
        is_driver = (ride.driver_id == requesting_user.id)
        has_booking = db.query(Booking).filter(
            Booking.ride_id == ride.id,
            Booking.passenger_id == requesting_user.id
        ).first() is not None

        if not (is_driver or has_booking or requesting_user.role.value in ["admin", "super_admin"]):
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="You are not authorized to access this ride conversation")

        conversation = db.query(Conversation).filter(Conversation.ride_id == ride_id).first()
        if not conversation:
            conversation = Conversation(
                ride_id=ride_id,
                title=f"Ride Chat: {ride.pickup_title} -> {ride.destination_title}"
            )
            db.add(conversation)
            db.flush()

            # Add driver as member
            driver_member = ConversationMember(
                conversation_id=conversation.id,
                user_id=ride.driver_id,
                joined_at=datetime.utcnow(),
                last_read_at=datetime.utcnow()
            )
            db.add(driver_member)

        # Ensure requesting user is added as member
        existing_member = db.query(ConversationMember).filter(
            ConversationMember.conversation_id == conversation.id,
            ConversationMember.user_id == requesting_user.id
        ).first()

        if not existing_member:
            new_member = ConversationMember(
                conversation_id=conversation.id,
                user_id=requesting_user.id,
                joined_at=datetime.utcnow(),
                last_read_at=datetime.utcnow()
            )
            db.add(new_member)

        db.commit()
        db.refresh(conversation)
        return conversation

    @staticmethod
    def post_message(db: Session, conversation_id: int, sender: User, message_text: str) -> Message:
        # Verify sender is member of conversation
        member = db.query(ConversationMember).filter(
            ConversationMember.conversation_id == conversation_id,
            ConversationMember.user_id == sender.id
        ).first()

        if not member:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="You are not a member of this conversation")

        message = Message(
            conversation_id=conversation_id,
            sender_id=sender.id,
            message_text=message_text,
            is_read=False,
            created_at=datetime.utcnow()
        )
        db.add(message)
        
        # Update conversation timestamp & sender's last_read_at
        conversation = db.query(Conversation).filter(Conversation.id == conversation_id).first()
        if conversation:
            conversation.updated_at = datetime.utcnow()
        member.last_read_at = datetime.utcnow()

        db.commit()
        db.refresh(message)
        return message

    @staticmethod
    def mark_conversation_as_read(db: Session, conversation_id: int, user_id: int):
        member = db.query(ConversationMember).filter(
            ConversationMember.conversation_id == conversation_id,
            ConversationMember.user_id == user_id
        ).first()
        if member:
            member.last_read_at = datetime.utcnow()
            db.commit()
