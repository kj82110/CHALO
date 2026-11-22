class CostCalculator:
    """Calculates fuel and trip expense sharing using standard automotive formulas."""

    @staticmethod
    def calculate_trip_cost(
        distance_km: float,
        vehicle_mileage_kmpl: float = 16.0,
        fuel_price_per_litre_paise: int = 9600, # Rs 96.00 / L
        estimated_tolls_paise: int = 0,
        estimated_parking_paise: int = 0,
        passenger_count: int = 1
    ) -> dict:
        """
        Fuel cost = (Distance in km / Mileage in kmpl) * Fuel price per litre.
        All currency values computed strictly in integer paise.
        """
        if vehicle_mileage_kmpl <= 0:
            vehicle_mileage_kmpl = 16.0

        litres_needed = distance_km / vehicle_mileage_kmpl
        fuel_cost_paise = int(round(litres_needed * fuel_price_per_litre_paise))

        total_cost_paise = fuel_cost_paise + estimated_tolls_paise + estimated_parking_paise

        # Cost is shared amongst all vehicle occupants (driver + passengers)
        total_occupants = max(1, passenger_count + 1)
        per_passenger_paise = int(round(total_cost_paise / total_occupants))

        return {
            "distance_km": round(distance_km, 2),
            "vehicle_mileage_kmpl": vehicle_mileage_kmpl,
            "fuel_price_per_litre_paise": fuel_price_per_litre_paise,
            "calculated_fuel_cost_paise": fuel_cost_paise,
            "estimated_tolls_paise": estimated_tolls_paise,
            "estimated_parking_paise": estimated_parking_paise,
            "total_estimated_cost_paise": total_cost_paise,
            "cost_sharing_method": "equal_split",
            "per_passenger_contribution_paise": per_passenger_paise
        }
