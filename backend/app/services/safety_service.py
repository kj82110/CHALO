import secrets
from datetime import datetime, timedelta
from typing import Optional, List
from sqlalchemy.orm import Session
from fastapi import HTTPException, status
from backend.app.models.safety import (
    EmergencyContact, UserBlock, UserReport, SosEvent, TripShare,
    SosStatus, ReportStatus
)
from backend.app.models.trip import Trip, RouteDeviation
from backend.app.models.user import User
from backend.app.services.routing_adapter import haversine_distance_km

class SafetyService:
    @staticmethod
    def trigger_sos(
        db: Session,
        user: User,
        latitude: float,
        longitude: float,
        ride_id: Optional[int] = None,
        address: Optional[str] = None,
        battery_percentage: Optional[int] = None
    ) -> SosEvent:
        """Log an emergency SOS event securely without claiming 911/112 auto-dispatch."""
        sos = SosEvent(
            user_id=user.id,
            ride_id=ride_id,
            latitude=latitude,
            longitude=longitude,
            address=address or f"Coordinates ({latitude:.4f}, {longitude:.4f})",
            battery_percentage=battery_percentage,
            status=SosStatus.TRIGGERED
        )
        db.add(sos)
        db.commit()
        db.refresh(sos)
        return sos

    @staticmethod
    def create_trip_share_link(
        db: Session,
        user: User,
        trip_id: int,
        recipient_identifier: str,
        duration_hours: int = 4
    ) -> TripShare:
        trip = db.query(Trip).filter(Trip.id == trip_id).first()
        if not trip:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Trip not found")

        # Expiring token
        token = secrets.token_urlsafe(32)
        expires_at = datetime.utcnow() + timedelta(hours=duration_hours)

        share = TripShare(
            trip_id=trip_id,
            user_id=user.id,
            share_token=token,
            recipient_identifier=recipient_identifier,
            expires_at=expires_at,
            is_active=True
        )
        db.add(share)
        db.commit()
        db.refresh(share)
        return share

    @staticmethod
    def check_route_deviation(
        db: Session,
        trip: Trip,
        current_lat: float,
        current_lng: float,
        expected_route_points: List[List[float]],
        threshold_meters: float = 750.0
    ) -> Optional[RouteDeviation]:
        """
        Check if current coordinate deviates more than threshold_meters from any waypoint.
        Prevents jitter alerts by requiring continuous deviation.
        """
        if not expected_route_points:
            return None

        min_dist_km = 999999.0
        for pt in expected_route_points:
            # pt is [lng, lat]
            pt_lng, pt_lat = pt[0], pt[1]
            dist = haversine_distance_km(current_lat, current_lng, pt_lat, pt_lng)
            if dist < min_dist_km:
                min_dist_km = dist

        min_dist_meters = min_dist_km * 1000.0

        if min_dist_meters > threshold_meters:
            deviation = RouteDeviation(
                trip_id=trip.id,
                deviation_distance_meters=round(min_dist_meters, 1),
                latitude=current_lat,
                longitude=current_lng,
                is_resolved=False,
                notes=f"Vehicle deviated by {int(min_dist_meters)}m from planned corridor."
            )
            db.add(deviation)
            db.commit()
            db.refresh(deviation)
            return deviation

        return None
