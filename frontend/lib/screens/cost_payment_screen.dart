import 'package:flutter/material.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/network/api_client.dart';

class CostPaymentScreen extends StatefulWidget {
  const CostPaymentScreen({super.key});

  @override
  State<CostPaymentScreen> createState() => _CostPaymentScreenState();
}

class _CostPaymentScreenState extends State<CostPaymentScreen> {
  final _distController = TextEditingController(text: '148');
  final _mileageController = TextEditingController(text: '18');
  final _fuelPriceController = TextEditingController(text: '96');
  final _tollController = TextEditingController(text: '120');
  int _passengerCount = 3;

  Map<String, dynamic>? _calcResult;
  bool _isCalculating = false;

  @override
  void initState() {
    super.initState();
    _calculate();
  }

  Future<void> _calculate() async {
    setState(() => _isCalculating = true);
    final dist = double.tryParse(_distController.text.trim()) ?? 148.0;
    final mileage = double.tryParse(_mileageController.text.trim()) ?? 18.0;
    final fuelPrice = double.tryParse(_fuelPriceController.text.trim()) ?? 96.0;
    final tolls = double.tryParse(_tollController.text.trim()) ?? 0.0;

    try {
      final res = await ApiClient().dio.post('/payments/calculate-cost', data: {
        'distance_km': dist,
        'vehicle_mileage_kmpl': mileage,
        'fuel_price_per_litre_paise': (fuelPrice * 100).round(),
        'estimated_tolls_paise': (tolls * 100).round(),
        'passenger_count': _passengerCount,
      });
      setState(() {
        _calcResult = res.data;
        _isCalculating = false;
      });
    } catch (_) {
      setState(() => _isCalculating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fuel & Toll Calculator')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Formula Banner
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline,
                        color: AppColors.primary, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Standard Formula: (Distance / Mileage) × Fuel Price + Tolls. Evenly split among driver and passengers.',
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Inputs
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _distController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Distance (km)', suffixText: 'km'),
                      onChanged: (_) => _calculate(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _mileageController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Mileage (km/L)', suffixText: 'km/L'),
                      onChanged: (_) => _calculate(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _fuelPriceController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Fuel Price (₹/L)', prefixText: '₹ '),
                      onChanged: (_) => _calculate(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _tollController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Tolls (₹)', prefixText: '₹ '),
                      onChanged: (_) => _calculate(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              DropdownButtonFormField<int>(
                initialValue: _passengerCount,
                decoration: const InputDecoration(
                    labelText: 'Co-Passengers sharing ride'),
                items: [1, 2, 3, 4, 5]
                    .map((c) => DropdownMenuItem(
                        value: c, child: Text('$c Passenger(s) (+ Driver)')))
                    .toList(),
                onChanged: (val) {
                  setState(() => _passengerCount = val ?? 3);
                  _calculate();
                },
              ),
              const SizedBox(height: 24),

              if (_isCalculating)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),

              // Calculation Breakdown Card
              if (_calcResult != null) ...[
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.primary, width: 1.5),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Calculated Fuel Cost:',
                              style: TextStyle(fontSize: 14)),
                          Text(
                              '₹${((_calcResult!["calculated_fuel_cost_paise"] ?? 0) / 100).toStringAsFixed(1)}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Tolls & Parking:',
                              style: TextStyle(fontSize: 14)),
                          Text(
                              '₹${((_calcResult!["estimated_tolls_paise"] ?? 0) / 100).toStringAsFixed(0)}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total Journey Cost:',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600)),
                          Text(
                              '₹${((_calcResult!["total_estimated_cost_paise"] ?? 0) / 100).toStringAsFixed(0)}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 16)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Fair Per-Seat Contribution:',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary),
                            ),
                            Text(
                              '₹${((_calcResult!["per_passenger_contribution_paise"] ?? 0) / 100).toStringAsFixed(0)}',
                              style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.primary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
