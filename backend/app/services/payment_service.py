from abc import ABC, abstractmethod
from datetime import datetime
from typing import Dict, Any, Optional
from sqlalchemy.orm import Session
from fastapi import HTTPException, status
from backend.app.models.payment import Payment, Refund, PaymentStatus, PaymentMethod, RefundStatus
from backend.app.models.booking import Booking, BookingStatus
from backend.app.models.user import User, UserRole
from backend.app.core.security import generate_reference_code

class PaymentGatewayProvider(ABC):
    @abstractmethod
    def process_charge(self, amount_paise: int, reference: str, method: str) -> Dict[str, Any]:
        pass

    @abstractmethod
    def process_refund(self, original_reference: str, amount_paise: int) -> Dict[str, Any]:
        pass

class MockPaymentProvider(PaymentGatewayProvider):
    """Local simulation gateway for development without external payments/UPI."""
    def process_charge(self, amount_paise: int, reference: str, method: str) -> Dict[str, Any]:
        return {
            "status": "SUCCESS",
            "provider_reference": f"SIM_PAY_{reference}",
            "mode": "DEVELOPMENT_SIMULATION",
            "timestamp": datetime.utcnow().isoformat()
        }

    def process_refund(self, original_reference: str, amount_paise: int) -> Dict[str, Any]:
        return {
            "status": "REFUNDED",
            "provider_refund_id": f"SIM_REF_{original_reference}",
            "amount_paise": amount_paise,
            "mode": "DEVELOPMENT_SIMULATION"
        }

class PaymentService:
    gateway: PaymentGatewayProvider = MockPaymentProvider()

    @classmethod
    def initiate_payment(
        cls,
        db: Session,
        booking_id: int,
        user: User,
        method: PaymentMethod = PaymentMethod.SIMULATED_UPI,
        simulate_failure: bool = False
    ) -> Payment:
        booking = db.query(Booking).filter(Booking.id == booking_id).first()
        if not booking:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Booking not found")

        if booking.passenger_id != user.id:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="You can only pay for your own booking")

        # Check existing payment
        existing_payment = db.query(Payment).filter(Payment.booking_id == booking.id).first()
        if existing_payment and existing_payment.status == PaymentStatus.SUCCESSFUL:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Booking has already been paid for")

        txn_ref = generate_reference_code(prefix="TXN-SIM")

        if simulate_failure:
            payment = Payment(
                booking_id=booking.id,
                user_id=user.id,
                amount_paise=booking.total_price_paise,
                payment_method=method,
                status=PaymentStatus.FAILED,
                transaction_reference=txn_ref,
                simulated_gateway_response="Simulated bank gateway timeout / insufficient balance"
            )
            db.add(payment)
            db.commit()
            db.refresh(payment)
            return payment

        # Process through mock gateway
        gw_resp = cls.gateway.process_charge(booking.total_price_paise, txn_ref, method.value)

        payment = Payment(
            booking_id=booking.id,
            user_id=user.id,
            amount_paise=booking.total_price_paise,
            payment_method=method,
            status=PaymentStatus.SUCCESSFUL,
            transaction_reference=txn_ref,
            simulated_gateway_response=str(gw_resp)
        )
        db.add(payment)
        db.commit()
        db.refresh(payment)
        return payment

    @classmethod
    def request_refund(
        cls,
        db: Session,
        payment_id: int,
        requester: User,
        reason: str,
        amount_paise: Optional[int] = None
    ) -> Refund:
        payment = db.query(Payment).filter(Payment.id == payment_id).first()
        if not payment:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Payment not found")

        if payment.status != PaymentStatus.SUCCESSFUL:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Only successful payments can be refunded")

        refund_amount = amount_paise or payment.amount_paise
        if refund_amount > payment.amount_paise:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Refund amount exceeds paid amount")

        refund = Refund(
            payment_id=payment.id,
            booking_id=payment.booking_id,
            amount_paise=refund_amount,
            reason=reason,
            status=RefundStatus.PENDING,
            requester_id=requester.id
        )
        db.add(refund)
        db.commit()
        db.refresh(refund)
        return refund

    @classmethod
    def review_refund(
        cls,
        db: Session,
        refund_id: int,
        reviewer: User,
        approve: bool,
        admin_notes: Optional[str] = None
    ) -> Refund:
        refund = db.query(Refund).filter(Refund.id == refund_id).first()
        if not refund:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Refund request not found")

        if refund.status != RefundStatus.PENDING:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Refund request is already processed")

        refund.reviewed_by_id = reviewer.id
        refund.admin_notes = admin_notes
        refund.processed_at = datetime.utcnow()

        if approve:
            refund.status = RefundStatus.APPROVED
            payment = db.query(Payment).filter(Payment.id == refund.payment_id).first()
            if payment:
                payment.status = PaymentStatus.REFUNDED if refund.amount_paise >= payment.amount_paise else PaymentStatus.PARTIALLY_REFUNDED
            cls.gateway.process_refund(payment.transaction_reference, refund.amount_paise)
        else:
            refund.status = RefundStatus.REJECTED

        db.commit()
        db.refresh(refund)
        return refund
