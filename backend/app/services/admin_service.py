from typing import Dict, Any, List
from sqlalchemy.orm import Session
from sqlalchemy import func
from datetime import datetime
from backend.app.models.user import User, UserRole
from backend.app.models.vehicle import Vehicle, DriverVerification, VehicleVerification, VerificationStatus
from backend.app.models.ride import Ride, RideStatus
from backend.app.models.booking import Booking, BookingStatus
from backend.app.models.payment import Payment, PaymentStatus, Refund, RefundStatus
from backend.app.models.safety import UserReport, SosEvent, SosStatus, ReportStatus
from backend.app.models.admin import AuditLog

class AdminService:
    @staticmethod
    def log_action(
        db: Session,
        admin_id: int,
        action: str,
        entity_type: str,
        entity_id: str,
        details: str = None,
        ip_address: str = None
    ) -> AuditLog:
        log = AuditLog(
            admin_user_id=admin_id,
            action=action,
            entity_type=entity_type,
            entity_id=entity_id,
            details=details,
            ip_address=ip_address,
            created_at=datetime.utcnow()
        )
        db.add(log)
        db.commit()
        return log

    @staticmethod
    def get_dashboard_stats(db: Session) -> Dict[str, Any]:
        total_users = db.query(User).count()
        active_users = db.query(User).filter(User.is_active == True).count()
        total_drivers = db.query(User).filter(User.role.in_([UserRole.DRIVER, UserRole.ADMIN, UserRole.SUPER_ADMIN])).count()
        verified_drivers = db.query(DriverVerification).filter(DriverVerification.review_status == VerificationStatus.APPROVED).count()
        
        total_vehicles = db.query(Vehicle).count()
        verified_vehicles = db.query(Vehicle).filter(Vehicle.is_verified == True).count()
        
        published_rides = db.query(Ride).filter(Ride.status == RideStatus.PUBLISHED).count()
        completed_rides = db.query(Ride).filter(Ride.status == RideStatus.COMPLETED).count()
        
        total_bookings = db.query(Booking).count()
        confirmed_bookings = db.query(Booking).filter(Booking.status == BookingStatus.CONFIRMED).count()
        cancelled_bookings = db.query(Booking).filter(Booking.status == BookingStatus.CANCELLED).count()
        
        pending_verifications = (
            db.query(DriverVerification).filter(DriverVerification.review_status == VerificationStatus.PENDING).count() +
            db.query(VehicleVerification).filter(VehicleVerification.review_status == VerificationStatus.PENDING).count()
        )
        
        open_reports = db.query(UserReport).filter(UserReport.status == ReportStatus.PENDING).count()
        active_sos_alerts = db.query(SosEvent).filter(SosEvent.status == SosStatus.TRIGGERED).count()
        
        total_revenue_paise = db.query(func.coalesce(func.sum(Payment.amount_paise), 0)).filter(
            Payment.status == PaymentStatus.SUCCESSFUL
        ).scalar()

        # Popular routes aggregation
        route_counts = db.query(
            Ride.pickup_title, Ride.destination_title, func.count(Ride.id).label("count")
        ).group_by(Ride.pickup_title, Ride.destination_title).order_by(func.count(Ride.id).desc()).limit(5).all()

        popular_routes = [
            {"pickup": r[0], "destination": r[1], "rides_count": r[2]}
            for r in route_counts
        ]

        return {
            "total_users": total_users,
            "active_users": active_users,
            "total_drivers": total_drivers,
            "verified_drivers": verified_drivers,
            "total_vehicles": total_vehicles,
            "verified_vehicles": verified_vehicles,
            "published_rides": published_rides,
            "completed_rides": completed_rides,
            "total_bookings": total_bookings,
            "confirmed_bookings": confirmed_bookings,
            "cancelled_bookings": cancelled_bookings,
            "pending_verifications": pending_verifications,
            "open_reports": open_reports,
            "active_sos_alerts": active_sos_alerts,
            "total_revenue_paise": total_revenue_paise,
            "popular_routes": popular_routes
        }
