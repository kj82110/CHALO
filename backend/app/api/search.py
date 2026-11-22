from typing import List, Optional
from datetime import datetime
from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session
from backend.app.core.database import get_db
from backend.app.models.ride import Ride, RideStatus
from backend.app.schemas.ride import RideMatchResult, RideOut
from backend.app.services.matching_engine import MatchingEngine
from backend.app.services.routing_adapter import RoutingAdapter

router = APIRouter(prefix="/search", tags=["Ride Search & Route Matching"])

@router.get("/match", response_model=List[RideMatchResult])
def search_and_match_rides(
    pickup_lat: float = Query(..., description="Passenger pickup latitude"),
    pickup_lng: float = Query(..., description="Passenger pickup longitude"),
    dest_lat: float = Query(..., description="Passenger destination latitude"),
    dest_lng: float = Query(..., description="Passenger destination longitude"),
    date: Optional[str] = Query(None, description="Travel date YYYY-MM-DD"),
    seats_needed: int = Query(1, ge=1, le=8),
    women_only: Optional[bool] = Query(None),
    has_ac: Optional[bool] = Query(None),
    max_detour_km: float = Query(15.0, description="Max acceptable detour in km"),
    db: Session = Depends(get_db)
):
    query = db.query(Ride).filter(
        Ride.status == RideStatus.PUBLISHED,
        Ride.available_seats >= seats_needed,
        Ride.departure_time >= datetime.utcnow()
    )

    if women_only:
        query = query.filter(Ride.women_only == True)
    if has_ac:
        query = query.filter(Ride.has_ac == True)

    candidate_rides = query.all()

    target_time = None
    if date:
        try:
            target_time = datetime.strptime(date, "%Y-%m-%d")
        except Exception:
            pass

    ranked = MatchingEngine.rank_rides(
        rides=candidate_rides,
        passenger_pickup_lat=pickup_lat,
        passenger_pickup_lng=pickup_lng,
        passenger_dest_lat=dest_lat,
        passenger_dest_lng=dest_lng,
        seats_needed=seats_needed,
        desired_time=target_time,
        max_detour_km=max_detour_km,
        women_only_req=women_only,
        ac_req=has_ac
    )

    results = []
    for r in ranked:
        results.append(
            RideMatchResult(
                ride=RideOut.from_orm(r["ride"]),
                match_score=r["match_score"],
                match_explanation=r["match_explanation"],
                pickup_distance_km=r["pickup_distance_km"],
                destination_distance_km=r["destination_distance_km"],
                estimated_detour_km=r["estimated_detour_km"],
                suggested_pickup_point=r["suggested_pickup_point"],
                suggested_dropoff_point=r["suggested_dropoff_point"]
            )
        )
    return results

@router.get("/route-geometry")
def get_route_geometry(
    origin_lat: float = Query(...),
    origin_lng: float = Query(...),
    dest_lat: float = Query(...),
    dest_lng: float = Query(...)
):
    """Provides OpenStreetMap compatible GeoJSON route polylines."""
    route_data = RoutingAdapter.get_route(origin_lat, origin_lng, dest_lat, dest_lng)
    return route_data
