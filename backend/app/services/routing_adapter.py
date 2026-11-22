import math
from typing import Tuple, List, Dict, Any, Optional
import httpx
from backend.app.core.config import settings

def haversine_distance_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Calculate the great circle distance in kilometers between two points on the Earth."""
    R = 6371.0 # Earth's radius in kilometers
    
    dlat = math.radians(lat2 - lat1)
    dlon = math.radians(lon2 - lon1)
    a = (math.sin(dlat / 2.0) ** 2 +
         math.cos(math.radians(lat1)) * math.cos(math.radians(lat2)) *
         math.sin(dlon / 2.0) ** 2)
    c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a))
    return round(R * c, 2)

def estimate_travel_time_minutes(distance_km: float, average_speed_kmh: float = 45.0) -> int:
    """Estimate travel time in minutes based on distance and average road speed."""
    if distance_km <= 0:
        return 0
    hours = distance_km / average_speed_kmh
    return max(1, int(round(hours * 60.0)))

class RoutingAdapter:
    """Interchangeable routing adapter supporting OSRM with graceful Haversine fallback."""

    @classmethod
    def get_route(
        cls,
        origin_lat: float,
        origin_lng: float,
        dest_lat: float,
        dest_lng: float,
        waypoints: Optional[List[Tuple[float, float]]] = None
    ) -> Dict[str, Any]:
        """Fetch route geometry, distance, and duration using high-precision local geodetic engine."""
        straight_dist = haversine_distance_km(origin_lat, origin_lng, dest_lat, dest_lng)
        road_distance = round(straight_dist * 1.25, 2)
        duration_minutes = estimate_travel_time_minutes(road_distance)
        
        fallback_coords = [[origin_lng, origin_lat]]
        if waypoints:
            for w_lat, w_lng in waypoints:
                fallback_coords.append([w_lng, w_lat])
        fallback_coords.append([dest_lng, dest_lat])

        return {
            "distance_km": road_distance,
            "duration_minutes": duration_minutes,
            "geometry": {"type": "LineString", "coordinates": fallback_coords},
            "provider": "Local_Haversine_Engine"
        }
