from typing import Optional, List
from sqlalchemy.orm import Session
from sqlalchemy import select, update
from fastapi import HTTPException, status
from backend.app.models.booking import Booking, BookingPassenger, BookingStatus
from backend.app.models.ride import Ride, RideStatus, BookingMode
from backend.app.models.user import User, UserRole
from backend.app.core.security import generate_reference_code
from backend.app.models.communication import Notification, NotificationType

class BookingService:
    @staticmethod
    def create_booking(
        db: Session,
        passenger: User,
        ride_id: int,
        seats_booked: int,
        pickup_stop_id: Optional[int] = None,
        dropoff_stop_id: Optional[int] = None,
        passengers_data: Optional[List[dict]] = None
    ) -> Booking:
        # Fetch ride
        ride = db.query(Ride).filter(Ride.id == ride_id).first()
        if not ride:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found")
        
        if ride.driver_id == passenger.id:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Drivers cannot book their own ride")
            
        if ride.status != RideStatus.PUBLISHED:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=f"Ride is not open for bookings (status: {ride.status.value})")

        if ride.available_seats < seats_booked:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Only {ride.available_seats} seats available, requested {seats_booked}"
            )

        # Calculate total price
        per_seat_price = ride.price_per_seat_paise
        total_price = per_seat_price * seats_booked

        # Determine initial booking status based on ride booking mode
        initial_status = BookingStatus.CONFIRMED if ride.booking_mode == BookingMode.INSTANT else BookingStatus.PENDING

        ref_code = generate_reference_code(prefix="CHL-BK")

        booking = Booking(
            booking_reference=ref_code,
            ride_id=ride.id,
            passenger_id=passenger.id,
            seats_booked=seats_booked,
            total_price_paise=total_price,
            pickup_stop_id=pickup_stop_id,
            dropoff_stop_id=dropoff_stop_id,
            status=initial_status
        )
        db.add(booking)
        db.flush()

        # Add passenger list if provided
        if passengers_data:
            for p_info in passengers_data:
                p_entry = BookingPassenger(
                    booking_id=booking.id,
                    passenger_name=p_info.get("passenger_name", passenger.full_name),
                    passenger_phone=p_info.get("passenger_phone", passenger.phone),
                    age=p_info.get("age"),
                    gender=p_info.get("gender")
                )
                db.add(p_entry)
        else:
            # Default passenger entry
            p_entry = BookingPassenger(
                booking_id=booking.id,
                passenger_name=passenger.full_name,
                passenger_phone=passenger.phone
            )
            db.add(p_entry)

        # If instant booking, atomically decrement seats
        if initial_status == BookingStatus.CONFIRMED:
            ride.available_seats -= seats_booked
            if ride.available_seats == 0:
                ride.status = RideStatus.FULLY_BOOKED

        # Create notification for driver
        notif = Notification(
            user_id=ride.driver_id,
            title="New Booking Request" if initial_status == BookingStatus.PENDING else "Instant Booking Confirmed",
            body=f"{passenger.full_name} booked {seats_booked} seat(s) for ride {ride.pickup_title} to {ride.destination_title}.",
            notification_type=NotificationType.BOOKING_REQUEST if initial_status == BookingStatus.PENDING else NotificationType.BOOKING_APPROVAL,
            reference_id=str(booking.id)
        )
        db.add(notif)
        db.commit()
        db.refresh(booking)
        return booking

    @staticmethod
    def approve_booking(db: Session, booking_id: int, current_user: User) -> Booking:
        """
        Atomically approve a booking ensuring seat limits and preventing double approval.
        """
        booking = db.query(Booking).filter(Booking.id == booking_id).first()
        if not booking:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Booking not found")

        ride = db.query(Ride).filter(Ride.id == booking.ride_id).first()
        if not ride:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found")

        # Authorization: only the ride driver or admin can approve
        if ride.driver_id != current_user.id and current_user.role not in [UserRole.ADMIN, UserRole.SUPER_ADMIN]:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Only the driver can approve this booking")

        if booking.status == BookingStatus.CONFIRMED:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Booking is already confirmed")

        if booking.status != BookingStatus.PENDING:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=f"Cannot approve booking in status {booking.status.value}")

        # Atomic seat availability check
        if ride.available_seats < booking.seats_booked:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=f"Cannot approve: only {ride.available_seats} seats remaining, but booking requires {booking.seats_booked}"
            )

        # Atomic state change and seat decrement
        booking.status = BookingStatus.CONFIRMED
        ride.available_seats -= booking.seats_booked
        if ride.available_seats == 0:
            ride.status = RideStatus.FULLY_BOOKED

        # Send confirmation notification to passenger
        notif = Notification(
            user_id=booking.passenger_id,
            title="Booking Confirmed!",
            body=f"Your booking for {ride.pickup_title} to {ride.destination_title} has been confirmed by the driver.",
            notification_type=NotificationType.BOOKING_APPROVAL,
            reference_id=str(booking.id)
        )
        db.add(notif)
        db.commit()
        db.refresh(booking)
        return booking

    @staticmethod
    def reject_or_cancel_booking(
        db: Session,
        booking_id: int,
        current_user: User,
        new_status: BookingStatus,
        reason: Optional[str] = None
    ) -> Booking:
        booking = db.query(Booking).filter(Booking.id == booking_id).first()
        if not booking:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Booking not found")

        ride = db.query(Ride).filter(Ride.id == booking.ride_id).first()
        if not ride:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Ride not found")

        is_driver = (ride.driver_id == current_user.id)
        is_passenger = (booking.passenger_id == current_user.id)
        is_admin = (current_user.role in [UserRole.ADMIN, UserRole.SUPER_ADMIN])

        if not (is_driver or is_passenger or is_admin):
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Unauthorized to modify this booking")

        was_confirmed = (booking.status == BookingStatus.CONFIRMED)

        booking.status = new_status
        booking.cancellation_reason = reason
        booking.cancelled_by_id = current_user.id

        # If booking was previously confirmed, return seats back to ride
        if was_confirmed:
            ride.available_seats += booking.seats_booked
            if ride.status == RideStatus.FULLY_BOOKED:
                ride.status = RideStatus.PUBLISHED

        # Notify appropriate party
        recipient_id = booking.passenger_id if is_driver else ride.driver_id
        notif = Notification(
            user_id=recipient_id,
            title=f"Booking {new_status.value.capitalize()}",
            body=f"Booking {booking.booking_reference} was {new_status.value}. Reason: {reason or 'No reason provided'}",
            notification_type=NotificationType.BOOKING_CANCELLATION if new_status == BookingStatus.CANCELLED else NotificationType.BOOKING_REJECTION,
            reference_id=str(booking.id)
        )
        db.add(notif)
        db.commit()
        db.refresh(booking)
        return booking
