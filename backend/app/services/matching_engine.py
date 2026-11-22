from typing import List, Optional, Tuple, Dict, Any
from datetime import datetime
from backend.app.models.ride import Ride, RideStatus
from backend.app.services.routing_adapter import haversine_distance_km

class MatchingEngine:
    """Configurable matching engine for ride search and route overlap analysis."""

    @staticmethod
    def evaluate_match(
        ride: Ride,
        passenger_pickup_lat: float,
        passenger_pickup_lng: float,
        passenger_dest_lat: float,
        passenger_dest_lng: float,
        seats_needed: int = 1,
        desired_time: Optional[datetime] = None,
        max_detour_km: float = 15.0,
        women_only_req: Optional[bool] = None,
        ac_req: Optional[bool] = None
    ) -> Optional[Dict[str, Any]]:
        """
        Evaluate if a ride matches the passenger's itinerary and compute a match score (0-100%).
        Returns match metadata or None if the ride is fundamentally incompatible.
        """
        # 1. Capacity & Status Check
        if ride.status != RideStatus.PUBLISHED or ride.available_seats < seats_needed:
            return None

        # 2. Preference Constraints
        if women_only_req and not ride.women_only:
            return None
        if ac_req and not ride.has_ac:
            return None

        # 3. Check Direct Pickup Proximity
        pickup_to_ride_origin = haversine_distance_km(
            passenger_pickup_lat, passenger_pickup_lng,
            ride.pickup_latitude, ride.pickup_longitude
        )
        dest_to_ride_dest = haversine_distance_km(
            passenger_dest_lat, passenger_dest_lng,
            ride.destination_latitude, ride.destination_longitude
        )

        best_pickup_dist = pickup_to_ride_origin
        suggested_pickup = ride.pickup_title
        best_dest_dist = dest_to_ride_dest
        suggested_dest = ride.destination_title
        matched_via_stop = False

        # 4. Check Intermediate Stops for Route Overlap (e.g. Jalandhar -> Phagwara -> Chandigarh)
        if ride.stops:
            for stop in ride.stops:
                stop_dist = haversine_distance_km(
                    passenger_pickup_lat, passenger_pickup_lng,
                    stop.latitude, stop.longitude
                )
                if stop_dist < best_pickup_dist:
                    best_pickup_dist = stop_dist
                    suggested_pickup = stop.stop_title
                    matched_via_stop = True

                stop_dest_dist = haversine_distance_km(
                    passenger_dest_lat, passenger_dest_lng,
                    stop.latitude, stop.longitude
                )
                if stop_dest_dist < best_dest_dist:
                    best_dest_dist = stop_dest_dist
                    suggested_dest = stop.stop_title
                    matched_via_stop = True

        # Check threshold
        if best_pickup_dist > max_detour_km or best_dest_dist > max_detour_km:
            return None

        # 5. Compute Detour & Match Score
        # Direct distance for passenger
        passenger_trip_dist = haversine_distance_km(
            passenger_pickup_lat, passenger_pickup_lng,
            passenger_dest_lat, passenger_dest_lng
        )
        estimated_detour_km = round((best_pickup_dist + best_dest_dist) * 0.75, 2)

        # Base score from proximity (up to 60 points)
        pickup_score = max(0.0, 30.0 - (best_pickup_dist * 2.0))
        dest_score = max(0.0, 30.0 - (best_dest_dist * 2.0))
        proximity_score = pickup_score + dest_score

        # Verification score (up to 15 points)
        driver_verified = getattr(ride.driver, "is_verified", False) if ride.driver else False
        vehicle_verified = getattr(ride.vehicle, "is_verified", False) if ride.vehicle else False
        verification_score = 0
        if driver_verified:
            verification_score += 10
        if vehicle_verified:
            verification_score += 5

        # Rating score (up to 15 points)
        rating_score = 10
        if ride.driver and hasattr(ride.driver, "profile") and ride.driver.profile:
            # rating_average is stored as int*100 (e.g. 480 for 4.8)
            avg = ride.driver.profile.rating_average / 100.0
            rating_score = min(15, int((avg / 5.0) * 15))

        # Schedule compatibility (up to 10 points)
        schedule_score = 10
        if desired_time:
            time_diff_hours = abs((ride.departure_time - desired_time).total_seconds()) / 3600.0
            schedule_score = max(0, int(10 - (time_diff_hours * 2)))

        total_score = int(round(proximity_score + verification_score + rating_score + schedule_score))
        total_score = min(100, max(15, total_score))

        # Generate Explainable Match Reason
        explanation_parts = []
        if best_pickup_dist <= 2.0 and best_dest_dist <= 2.0:
            explanation_parts.append("Exact route alignment with almost zero walking distance.")
        elif matched_via_stop:
            explanation_parts.append(f"Route overlaps via intermediate stop at '{suggested_pickup}'.")
        else:
            explanation_parts.append(f"Convenient pickup ~{best_pickup_dist:.1f} km away.")

        if driver_verified:
            explanation_parts.append("Verified driver profile.")
        if ride.has_ac:
            explanation_parts.append("Air-conditioned vehicle.")

        explanation = " ".join(explanation_parts)

        return {
            "ride": ride,
            "match_score": total_score,
            "match_explanation": explanation,
            "pickup_distance_km": round(best_pickup_dist, 2),
            "destination_distance_km": round(best_dest_dist, 2),
            "estimated_detour_km": estimated_detour_km,
            "suggested_pickup_point": suggested_pickup,
            "suggested_dropoff_point": suggested_dest
        }

    @classmethod
    def rank_rides(
        cls,
        rides: List[Ride],
        passenger_pickup_lat: float,
        passenger_pickup_lng: float,
        passenger_dest_lat: float,
        passenger_dest_lng: float,
        seats_needed: int = 1,
        desired_time: Optional[datetime] = None,
        max_detour_km: float = 15.0,
        women_only_req: Optional[bool] = None,
        ac_req: Optional[bool] = None
    ) -> List[Dict[str, Any]]:
        """Rank all candidate rides by computed match score."""
        results = []
        for ride in rides:
            match_data = cls.evaluate_match(
                ride=ride,
                passenger_pickup_lat=passenger_pickup_lat,
                passenger_pickup_lng=passenger_pickup_lng,
                passenger_dest_lat=passenger_dest_lat,
                passenger_dest_lng=passenger_dest_lng,
                seats_needed=seats_needed,
                desired_time=desired_time,
                max_detour_km=max_detour_km,
                women_only_req=women_only_req,
                ac_req=ac_req
            )
            if match_data:
                results.append(match_data)
        
        # Sort descending by match_score
        results.sort(key=lambda x: x["match_score"], reverse=True)
        return results
