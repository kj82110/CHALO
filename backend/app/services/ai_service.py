import json
from datetime import datetime
from typing import Dict, Any, List, Optional
from sqlalchemy.orm import Session
from backend.app.models.user import User
from backend.app.models.ride import Ride, RideStatus
from backend.app.models.booking import Booking, BookingStatus
from backend.app.models.ai import RiskAssessment, RiskLevel, RiskStatus, AiInteraction

class LocalAiService:
    """Local, offline-capable AI service providing assistant QA, risk heuristics, and demand predictions."""

    KNOWLEDGE_BASE = [
        {
            "keywords": ["book", "reserve", "how to book", "booking"],
            "reply": "To book a ride on CHALO:\n1. Search for your pickup and destination in the 'Search Rides' tab.\n2. Choose a ride that matches your schedule.\n3. Tap 'Book Seats' and select your seat count.\n4. If the ride has Instant Booking, your seat is confirmed immediately! If Manual Approval is on, the driver will review your request.",
            "actions": ["Search Rides", "View Bookings"],
            "intent": "booking_guide"
        },
        {
            "keywords": ["publish", "offer", "driver", "create ride", "drive"],
            "reply": "To publish a ride as a driver:\n1. Switch to Driver Mode in your Profile or top toggle.\n2. Ensure your vehicle and driving licence are submitted for verification in 'Vehicle Management'.\n3. Tap 'Publish Ride', select your pickup, destination, intermediate stops, and price contribution per seat.\n4. Tap 'Publish' to make it available to passengers!",
            "actions": ["Publish Ride", "Vehicle Management"],
            "intent": "publish_guide"
        },
        {
            "keywords": ["cost", "price", "calculate", "fuel", "fare", "split"],
            "reply": "CHALO uses a transparent cost-sharing formula:\nFuel Cost = (Trip Distance in km / Vehicle Mileage in kmpl) × Fuel Price per Litre.\nTolls and parking are shared equally amongst all occupants (driver + passengers). We never add hidden surge markups!",
            "actions": ["Cost Calculator", "Payment History"],
            "intent": "fare_calculation"
        },
        {
            "keywords": ["cancel", "refund", "cancellation"],
            "reply": "You can cancel a booking from your 'Booking Management' screen before the trip begins. If you paid online via our simulated gateway, a refund request is automatically logged and reviewed according to the cancellation policy.",
            "actions": ["Booking Management"],
            "intent": "cancellation_policy"
        },
        {
            "keywords": ["safety", "sos", "emergency", "safe", "tracking"],
            "reply": "Your safety is our top priority! In CHALO:\n- All drivers & vehicles can be verified by administrators.\n- Live trip sharing lets family track your journey with secure expiring links.\n- Route deviation monitors unexpected route changes.\n- The Emergency SOS button provides instant access to emergency contacts and helpline 112.",
            "actions": ["Safety Centre", "Emergency Contacts"],
            "intent": "safety_info"
        },
        {
            "keywords": ["women", "female", "ladies", "women only"],
            "reply": "CHALO supports 'Women-Only' ride preferences! Female drivers can publish women-only rides, and female passengers can filter search results to only view verified women-only journeys.",
            "actions": ["Search Rides", "Update Preferences"],
            "intent": "women_safety"
        }
    ]

    @classmethod
    def answer_query(cls, db: Session, user: Optional[User], query_text: str) -> Dict[str, Any]:
        """Provides instant intelligent rule-based answers without requiring external paid LLM APIs."""
        q_lower = query_text.lower().strip()
        best_match = None
        max_overlap = 0

        for item in cls.KNOWLEDGE_BASE:
            overlap = sum(1 for kw in item["keywords"] if kw in q_lower)
            if overlap > max_overlap:
                max_overlap = overlap
                best_match = item

        if best_match and max_overlap > 0:
            reply = best_match["reply"]
            actions = best_match["actions"]
            intent = best_match["intent"]
        else:
            reply = (
                "Welcome to CHALO! I am your AI mobility assistant. "
                "You can ask me how to search or publish rides, understand our fuel-cost sharing formula, "
                "explore women-only ride filters, or learn about our Safety Centre features."
            )
            actions = ["Search Rides", "Publish Ride", "Safety Centre"]
            intent = "general_faq"

        # Log AI interaction to database
        interaction = AiInteraction(
            user_id=user.id if user else None,
            query_text=query_text,
            response_text=reply,
            intent=intent
        )
        db.add(interaction)
        db.commit()

        return {
            "reply": reply,
            "suggested_actions": actions,
            "intent": intent
        }

    @classmethod
    def evaluate_account_risk(cls, db: Session, user: User) -> RiskAssessment:
        """
        Calculates an explainable risk score (0.0 to 1.0) using clear behavioural signals.
        Flagged cases are routed to human admin review.
        """
        score = 0.0
        factors = []

        # 1. Profile completeness
        if not user.profile or not user.profile.bio or not user.profile.profile_photo_url:
            score += 0.15
            factors.append("Incomplete user profile (missing photo or bio)")

        # 2. Account age check
        days_active = (datetime.utcnow() - user.created_at).days
        if days_active < 1:
            score += 0.10
            factors.append("Newly created account (< 24 hours)")

        # 3. High cancellation rate
        total_bookings = db.query(Booking).filter(Booking.passenger_id == user.id).count()
        cancelled_bookings = db.query(Booking).filter(
            Booking.passenger_id == user.id,
            Booking.status == BookingStatus.CANCELLED
        ).count()

        if total_bookings >= 3 and (cancelled_bookings / total_bookings) > 0.5:
            score += 0.35
            factors.append(f"High cancellation ratio ({cancelled_bookings}/{total_bookings} rides cancelled)")

        # 4. Driver verification status check
        if user.role.value == "driver" and not user.is_verified:
            score += 0.20
            factors.append("Driver role active without completed admin document verification")

        # 5. User reports against this user
        from backend.app.models.safety import UserReport
        reports_count = db.query(UserReport).filter(UserReport.reported_user_id == user.id).count()
        if reports_count > 0:
            score += min(0.40, reports_count * 0.20)
            factors.append(f"Received {reports_count} user report(s) flagged for review")

        score = min(1.0, round(score, 2))

        if score >= 0.60:
            level = RiskLevel.HIGH
            status = RiskStatus.FLAGGED_FOR_REVIEW
        elif score >= 0.30:
            level = RiskLevel.MEDIUM
            status = RiskStatus.CLEAN
        else:
            level = RiskLevel.LOW
            status = RiskStatus.CLEAN

        # Store or update assessment
        assessment = db.query(RiskAssessment).filter(RiskAssessment.user_id == user.id).first()
        if not assessment:
            assessment = RiskAssessment(
                user_id=user.id,
                risk_score=score,
                risk_level=level,
                risk_factors=json.dumps(factors),
                status=status,
                admin_reviewed=False
            )
            db.add(assessment)
        else:
            assessment.risk_score = score
            assessment.risk_level = level
            assessment.risk_factors = json.dumps(factors)
            assessment.status = status
            assessment.updated_at = datetime.utcnow()

        db.commit()
        db.refresh(assessment)
        return assessment

    @classmethod
    def predict_route_demand(cls, db: Session, origin: str, destination: str) -> Dict[str, Any]:
        """Provides demand prediction and peak hours based on route corridor data."""
        # Check published rides count on similar corridor
        corridor_rides = db.query(Ride).filter(
            Ride.pickup_title.ilike(f"%{origin[:4]}%"),
            Ride.destination_title.ilike(f"%{destination[:4]}%")
        ).count()

        if corridor_rides >= 5:
            demand = "high"
            volume = 45 + (corridor_rides * 5)
            peak_hours = ["07:30 - 09:30 AM", "05:00 - 07:30 PM"]
            suggested_fare = 18000 # Rs 180
        elif corridor_rides >= 2:
            demand = "moderate"
            volume = 20 + (corridor_rides * 4)
            peak_hours = ["08:00 - 10:00 AM", "06:00 - 08:00 PM"]
            suggested_fare = 15000 # Rs 150
        else:
            demand = "low"
            volume = 8
            peak_hours = ["09:00 - 11:00 AM"]
            suggested_fare = 12000 # Rs 120

        return {
            "origin": origin,
            "destination": destination,
            "demand_level": demand,
            "predicted_passenger_volume": volume,
            "peak_departure_hours": peak_hours,
            "suggested_fare_paise": suggested_fare
        }
