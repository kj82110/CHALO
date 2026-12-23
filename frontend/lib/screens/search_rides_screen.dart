import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/providers/rides_provider.dart';
import 'package:chalo/widgets/ride_card.dart';
import 'package:chalo/screens/ride_details_screen.dart';

class SearchRidesScreen extends ConsumerStatefulWidget {
  final String? initialPickup;
  final String? initialDest;
  final DateTime? initialDate;

  const SearchRidesScreen({
    super.key,
    this.initialPickup,
    this.initialDest,
    this.initialDate,
  });

  @override
  ConsumerState<SearchRidesScreen> createState() => _SearchRidesScreenState();
}

class _SearchRidesScreenState extends ConsumerState<SearchRidesScreen> {
  late final TextEditingController _pickupController;
  late final TextEditingController _destController;

  DateTime? _selectedDate;
  int _minSeats = 1;
  int? _maxPricePaise;
  bool _womenOnlyFilter = false;
  bool _acFilter = false;
  String _sortBy = 'departure_asc';

  static const List<String> _popularDestinations = [
    'All',
    'Jalandhar',
    'Phagwara',
    'Amritsar',
    'Ludhiana',
    'Chandigarh',
    'Mall',
  ];

  @override
  void initState() {
    super.initState();
    _pickupController =
        TextEditingController(text: widget.initialPickup ?? '');
    _destController = TextEditingController(text: widget.initialDest ?? '');
    _selectedDate = widget.initialDate;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _performSearch();
    });
  }

  @override
  void dispose() {
    _pickupController.dispose();
    _destController.dispose();
    super.dispose();
  }

  void _performSearch() {
    ref.read(ridesProvider.notifier).fetchDiscoverRides(
          pickupQuery: _pickupController.text,
          destinationQuery: _destController.text,
          date: _selectedDate != null
              ? DateFormat('yyyy-MM-dd').format(_selectedDate!)
              : null,
          maxPricePaise: _maxPricePaise,
          minSeats: _minSeats,
          womenOnly: _womenOnlyFilter ? true : null,
          hasAc: _acFilter ? true : null,
          sortBy: _sortBy,
        );
  }

  void _swapLocations() {
    setState(() {
      final tmp = _pickupController.text;
      _pickupController.text = _destController.text;
      _destController.text = tmp;
    });
    _performSearch();
  }

  void _resetFilters() {
    setState(() {
      _pickupController.clear();
      _destController.clear();
      _selectedDate = null;
      _minSeats = 1;
      _maxPricePaise = null;
      _womenOnlyFilter = false;
      _acFilter = false;
      _sortBy = 'departure_asc';
    });
    _performSearch();
  }

  @override
  Widget build(BuildContext context) {
    final ridesState = ref.watch(ridesProvider);
    final rides = ridesState.discoverRides;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Discover Rides'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Sort rides',
            icon: const Icon(Icons.sort_rounded),
            onSelected: (val) {
              setState(() => _sortBy = val);
              _performSearch();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                  value: 'departure_asc', child: Text('Sort: Earliest Departure')),
              PopupMenuItem(
                  value: 'price_asc', child: Text('Sort: Lowest Price')),
              PopupMenuItem(
                  value: 'price_desc', child: Text('Sort: Highest Price')),
              PopupMenuItem(
                  value: 'seats_desc', child: Text('Sort: Most Available Seats')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                border: const Border(
                    bottom: BorderSide(color: AppColors.borderLight)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            TextField(
                              controller: _pickupController,
                              onSubmitted: (_) => _performSearch(),
                              style: const TextStyle(
                                  fontSize: 13.5, fontWeight: FontWeight.w600),
                              decoration: const InputDecoration(
                                isDense: true,
                                prefixIcon: Icon(Icons.trip_origin,
                                    size: 16, color: AppColors.primary),
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                hintText: 'Pickup (e.g. LPU Campus)',
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _destController,
                              onSubmitted: (_) => _performSearch(),
                              style: const TextStyle(
                                  fontSize: 13.5, fontWeight: FontWeight.w600),
                              decoration: const InputDecoration(
                                isDense: true,
                                prefixIcon: Icon(Icons.location_on_outlined,
                                    size: 18, color: AppColors.error),
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                hintText:
                                    'Destination (e.g. Jalandhar, Amritsar)',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Column(
                        children: [
                          IconButton(
                            tooltip: 'Swap pickup & drop',
                            icon: const Icon(Icons.swap_vert,
                                color: AppColors.primary),
                            onPressed: _swapLocations,
                          ),
                          IconButton(
                            tooltip: 'Search now',
                            icon: const Icon(Icons.search_rounded,
                                color: AppColors.primary),
                            onPressed: _performSearch,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Quick Destination Chips
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _popularDestinations.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (ctx, idx) {
                        final dest = _popularDestinations[idx];
                        final selected = dest == 'All'
                            ? _destController.text.trim().isEmpty
                            : _destController.text
                                .trim()
                                .toLowerCase()
                                .contains(dest.toLowerCase());
                        return ChoiceChip(
                          label: Text(dest, style: const TextStyle(fontSize: 11.5)),
                          selected: selected,
                          selectedColor:
                              AppColors.primary.withValues(alpha: 0.16),
                          onSelected: (_) {
                            setState(() {
                              _destController.text = dest == 'All' ? '' : dest;
                            });
                            _performSearch();
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Date, Seats, Price, Women-Only, AC filters
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          selected: _selectedDate != null,
                          avatar: const Icon(Icons.calendar_today, size: 14),
                          label: Text(_selectedDate != null
                              ? DateFormat('d MMM').format(_selectedDate!)
                              : 'Any Date'),
                          onSelected: (_) async {
                            if (_selectedDate != null) {
                              setState(() => _selectedDate = null);
                              _performSearch();
                              return;
                            }
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now(),
                              firstDate: DateTime.now()
                                  .subtract(const Duration(days: 1)),
                              lastDate:
                                  DateTime.now().add(const Duration(days: 60)),
                            );
                            if (picked != null) {
                              setState(() => _selectedDate = picked);
                              _performSearch();
                            }
                          },
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          selected: _minSeats > 1,
                          label: Text('$_minSeats+ Seats'),
                          onSelected: (_) {
                            setState(() => _minSeats = (_minSeats % 4) + 1);
                            _performSearch();
                          },
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          selected: _maxPricePaise != null,
                          label: Text(_maxPricePaise == null
                              ? 'Any Price'
                              : '≤ ₹${_maxPricePaise! ~/ 100}'),
                          onSelected: (_) {
                            setState(() {
                              if (_maxPricePaise == null) {
                                _maxPricePaise = 6500;
                              } else if (_maxPricePaise == 6500) {
                                _maxPricePaise = 12000;
                              } else if (_maxPricePaise == 12000) {
                                _maxPricePaise = 25000;
                              } else {
                                _maxPricePaise = null;
                              }
                            });
                            _performSearch();
                          },
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          selected: _womenOnlyFilter,
                          label: const Text('Women-Only'),
                          selectedColor:
                              AppColors.primary.withValues(alpha: 0.15),
                          onSelected: (val) {
                            setState(() => _womenOnlyFilter = val);
                            _performSearch();
                          },
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          selected: _acFilter,
                          label: const Text('AC Only'),
                          selectedColor:
                              AppColors.primary.withValues(alpha: 0.15),
                          onSelected: (val) {
                            setState(() => _acFilter = val);
                            _performSearch();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Search Results Feed
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => _performSearch(),
                child: ridesState.isDiscoverLoading
                    ? const Center(child: CircularProgressIndicator())
                    : rides.isEmpty
                        ? ListView(
                            children: [
                              SizedBox(
                                height:
                                    MediaQuery.of(context).size.height * 0.45,
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.directions_car_filled_outlined,
                                          size: 62,
                                          color: Colors.grey
                                              .withValues(alpha: 0.4),
                                        ),
                                        const SizedBox(height: 12),
                                        const Text(
                                          'No rides match your filters',
                                          style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold),
                                        ),
                                        const SizedBox(height: 6),
                                        const Text(
                                          'Try clearing destination, date, or price filters.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              color:
                                                  AppColors.textSecondaryLight),
                                        ),
                                        const SizedBox(height: 12),
                                        OutlinedButton(
                                          onPressed: _resetFilters,
                                          child: const Text('Reset Filters'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: rides.length,
                            itemBuilder: (ctx, idx) {
                              final ride = rides[idx];
                              return RideCard(
                                ride: ride,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          RideDetailsScreen(ride: ride),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
