import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/l10n/app_strings.dart';
import 'package:chalo/models/ride_model.dart';
import 'package:chalo/providers/auth_provider.dart';
import 'package:chalo/providers/language_provider.dart';
import 'package:chalo/providers/notifications_provider.dart';
import 'package:chalo/providers/rides_provider.dart';
import 'package:chalo/widgets/ride_card.dart';
import 'package:chalo/screens/search_rides_screen.dart';
import 'package:chalo/screens/publish_ride_screen.dart';
import 'package:chalo/screens/booking_management_screen.dart';
import 'package:chalo/screens/driver_dashboard_screen.dart';
import 'package:chalo/screens/user_profile_screen.dart';
import 'package:chalo/screens/safety_centre_screen.dart';
import 'package:chalo/screens/cost_payment_screen.dart';
import 'package:chalo/screens/ai_assistant_screen.dart';
import 'package:chalo/screens/community_screen.dart';
import 'package:chalo/screens/admin_dashboard_screen.dart';
import 'package:chalo/screens/notifications_screen.dart';
import 'package:chalo/screens/conversations_screen.dart';
import 'package:chalo/screens/ride_details_screen.dart';

class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({super.key});

  @override
  ConsumerState<HomeDashboardScreen> createState() =>
      _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  int _currentNavIndex = 0;

  final TextEditingController _pickupCtrl =
      TextEditingController(text: 'LPU Campus');
  final TextEditingController _destCtrl = TextEditingController();
  DateTime? _selectedDate;

  String? _searchInitialPickup;
  String? _searchInitialDest;
  DateTime? _searchInitialDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadHomeData();
    });
  }

  @override
  void dispose() {
    _pickupCtrl.dispose();
    _destCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadHomeData() async {
    await Future.wait([
      ref.read(ridesProvider.notifier).fetchDiscoverRides(),
      ref.read(notificationsProvider.notifier).refreshAll(),
    ]);
  }

  void _onBottomNavTapped(int index) {
    setState(() => _currentNavIndex = index);
  }

  void _openSearchWithQuery({String? dest}) {
    setState(() {
      _searchInitialPickup = _pickupCtrl.text.trim();
      _searchInitialDest = dest ?? _destCtrl.text.trim();
      _searchInitialDate = _selectedDate;
      _currentNavIndex = 1;
    });
    ref.read(ridesProvider.notifier).fetchDiscoverRides(
          pickupQuery: _searchInitialPickup,
          destinationQuery: _searchInitialDest,
          date: _searchInitialDate != null
              ? DateFormat('yyyy-MM-dd').format(_searchInitialDate!)
              : null,
        );
  }

  String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final lang = ref.watch(languageProvider);
    final user = authState.user;
    final isDriverMode = (user?.activeMode == 'driver');
    final isAdmin = (user?.role == 'admin' || user?.role == 'super_admin');

    final List<Widget> pages = [
      _buildHomeFeed(context, user, isDriverMode, isAdmin, lang),
      SearchRidesScreen(
        key: ValueKey(
            '${_searchInitialPickup ?? ""}|${_searchInitialDest ?? ""}|${_searchInitialDate?.toIso8601String() ?? ""}'),
        initialPickup: _searchInitialPickup,
        initialDest: _searchInitialDest,
        initialDate: _searchInitialDate,
      ),
      const PublishRideScreen(),
      const BookingManagementScreen(),
      const UserProfileScreen(),
    ];

    return Scaffold(
      body: pages[_currentNavIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentNavIndex,
        onDestinationSelected: _onBottomNavTapped,
        indicatorColor: AppColors.primary.withValues(alpha: 0.15),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home, color: AppColors.primary),
            label: AppStrings.get('home', lang),
          ),
          NavigationDestination(
            icon: const Icon(Icons.search_outlined),
            selectedIcon: const Icon(Icons.search, color: AppColors.primary),
            label: lang == 'hi' ? 'खोजें' : 'Search',
          ),
          NavigationDestination(
            icon: const Icon(Icons.add_circle_outline),
            selectedIcon:
                const Icon(Icons.add_circle, color: AppColors.primary),
            label: lang == 'hi' ? 'साझा करें' : 'Offer Ride',
          ),
          NavigationDestination(
            icon: const Icon(Icons.bookmark_border),
            selectedIcon: const Icon(Icons.bookmark, color: AppColors.primary),
            label: lang == 'hi' ? 'बुकिंग' : 'My Rides',
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person, color: AppColors.primary),
            label: AppStrings.get('profile', lang),
          ),
        ],
      ),
    );
  }

  Widget _buildHomeFeed(BuildContext context, user, bool isDriverMode,
      bool isAdmin, String lang) {
    final ridesState = ref.watch(ridesProvider);
    final notifState = ref.watch(notificationsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allRides = ridesState.discoverRides;
    final featuredRides = allRides.take(5).toList();
    final firstName = (user?.fullName ?? 'Traveler').toString().split(' ').first;
    final initial = firstName.isNotEmpty ? firstName[0].toUpperCase() : 'C';

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadHomeData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // A. PERSONALIZED HEADER
              Row(
                children: [
                  GestureDetector(
                    onTap: () => setState(() => _currentNavIndex = 4),
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                      child: Text(
                        initial,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_timeGreeting()}, $firstName',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        GestureDetector(
                          onTap: () =>
                              ref.read(authProvider.notifier).switchMode(),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isDriverMode
                                    ? Icons.directions_car
                                    : Icons.directions_walk,
                                size: 13,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isDriverMode
                                    ? AppStrings.get('driver_mode', lang)
                                    : AppStrings.get('passenger_mode', lang),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                              const Icon(Icons.swap_horiz,
                                  size: 14, color: AppColors.primary),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Notification Bell with Live Badge
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IconButton(
                        tooltip: 'Notifications',
                        icon: const Icon(Icons.notifications_outlined, size: 26),
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const NotificationsScreen()),
                          );
                          if (mounted) {
                            ref
                                .read(notificationsProvider.notifier)
                                .refreshAll();
                          }
                        },
                      ),
                      if (notifState.unreadNotifications > 0)
                        Positioned(
                          right: 6,
                          top: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppColors.error,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            constraints: const BoxConstraints(minWidth: 18),
                            child: Text(
                              notifState.unreadNotifications > 99
                                  ? '99+'
                                  : '${notifState.unreadNotifications}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Safety SOS',
                    icon: const Icon(Icons.emergency_outlined,
                        color: AppColors.sosRed, size: 24),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const SafetyCentreScreen()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // B. RIDE SEARCH SECTION (Green / White / Charcoal clean surface)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceDark : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.22),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'GREEN • SAFE • SHARED RIDES',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Where are you heading today?',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _pickupCtrl,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.trip_origin,
                            size: 18, color: AppColors.primary),
                        labelText: 'Pickup Location',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _destCtrl,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.location_on_outlined,
                            size: 20, color: AppColors.error),
                        labelText: 'Destination (e.g. Jalandhar, Chandigarh)',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _selectedDate ?? DateTime.now(),
                                firstDate: DateTime.now()
                                    .subtract(const Duration(days: 1)),
                                lastDate: DateTime.now()
                                    .add(const Duration(days: 60)),
                              );
                              if (picked != null) {
                                setState(() => _selectedDate = picked);
                              }
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                border:
                                    Border.all(color: AppColors.borderLight),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_month_outlined,
                                      size: 18, color: AppColors.primary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _selectedDate != null
                                          ? DateFormat('EEE, d MMM')
                                              .format(_selectedDate!)
                                          : 'Any Upcoming Date',
                                      style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (_selectedDate != null)
                                    GestureDetector(
                                      onTap: () =>
                                          setState(() => _selectedDate = null),
                                      child: const Icon(Icons.close, size: 16),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(120, 46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => _openSearchWithQuery(),
                          icon: const Icon(Icons.search, size: 18),
                          label: const Text('Search',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // C. QUICK ACTIONS (Core 4 Supported Shortcuts)
              const Text(
                'Quick Actions',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildActionCard(
                      icon: Icons.search_rounded,
                      label: 'Find a Ride',
                      color: AppColors.primary,
                      onTap: () => setState(() => _currentNavIndex = 1),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildActionCard(
                      icon: Icons.add_road_rounded,
                      label: 'Offer a Ride',
                      color: const Color(0xFF2E7D32),
                      onTap: () => setState(() => _currentNavIndex = 2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildActionCard(
                      icon: Icons.directions_car_outlined,
                      label: 'My Rides',
                      color: const Color(0xFF263238),
                      onTap: () {
                        if (isDriverMode) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const DriverDashboardScreen()),
                          );
                        } else {
                          setState(() => _currentNavIndex = 3);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildActionCard(
                      icon: Icons.chat_bubble_outline_rounded,
                      label: 'Messages',
                      color: const Color(0xFF00695C),
                      badgeCount: notifState.unreadMessages,
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const ConversationsScreen()),
                        );
                        if (mounted) {
                          ref
                              .read(notificationsProvider.notifier)
                              .refreshAll();
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Secondary CHALO Modules Strip
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildMiniToolChip(
                      icon: Icons.shield_outlined,
                      label: 'Safety Centre',
                      color: AppColors.primary,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const SafetyCentreScreen()),
                      ),
                    ),
                    _buildMiniToolChip(
                      icon: Icons.calculate_outlined,
                      label: 'Fuel Calculator',
                      color: const Color(0xFFE65100),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const CostPaymentScreen()),
                      ),
                    ),
                    _buildMiniToolChip(
                      icon: Icons.groups_outlined,
                      label: 'Campus Circles',
                      color: const Color(0xFF6A1B9A),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const CommunityScreen()),
                      ),
                    ),
                    _buildMiniToolChip(
                      icon: Icons.auto_awesome,
                      label: 'AI Helper',
                      color: const Color(0xFF0277BD),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const AiAssistantScreen()),
                      ),
                    ),
                    if (isAdmin)
                      _buildMiniToolChip(
                        icon: Icons.admin_panel_settings_outlined,
                        label: 'Admin Hub',
                        color: const Color(0xFFC2185B),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const AdminDashboardScreen()),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // D. FEATURED CAMPUS RIDES (Horizontal Highlights)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Featured Campus Routes',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  TextButton(
                    onPressed: () => _openSearchWithQuery(dest: ''),
                    child: const Text('Explore',
                        style: TextStyle(color: AppColors.primary)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (featuredRides.isNotEmpty)
                SizedBox(
                  height: 150,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: featuredRides.length,
                    itemBuilder: (ctx, idx) =>
                        _buildFeaturedRideTile(context, featuredRides[idx]),
                  ),
                ),
              const SizedBox(height: 20),

              // E. RECOMMENDED / UPCOMING RIDES (Actual Backend Data)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Upcoming Rides (${allRides.length})',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _currentNavIndex = 1),
                    child: const Text('See All',
                        style: TextStyle(color: AppColors.primary)),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (ridesState.isDiscoverLoading && allRides.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (allRides.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(26),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.directions_car_outlined,
                          size: 52,
                          color: AppColors.primary.withValues(alpha: 0.4)),
                      const SizedBox(height: 10),
                      const Text(
                        'No upcoming rides available right now',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Offer a ride to share empty seats or pull down to refresh.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: AppColors.textSecondaryLight, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _currentNavIndex = 2),
                        icon: const Icon(Icons.add),
                        label: const Text('Offer a Ride'),
                      ),
                    ],
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: allRides.length,
                  itemBuilder: (ctx, idx) {
                    final ride = allRides[idx];
                    return RideCard(
                      ride: ride,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => RideDetailsScreen(ride: ride)),
                        );
                      },
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturedRideTile(BuildContext context, RideModel ride) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final driverName = ride.driver?.fullName ?? 'Driver';
    final initial = driverName.isNotEmpty ? driverName[0].toUpperCase() : 'D';
    final timeStr = DateFormat('d MMM, hh:mm a').format(ride.departureTime.toLocal());

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => RideDetailsScreen(ride: ride)),
      ),
      child: Container(
        width: 245,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                      child: Text(
                        initial,
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      driverName.split(' ').first,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                Text(
                  '₹${ride.priceInRupees.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${ride.pickupTitle} → ${ride.destinationTitle}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  timeStr,
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textSecondaryLight),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${ride.availableSeats} seats',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    int badgeCount = 0,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                if (badgeCount > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$badgeCount',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style:
                  const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniToolChip({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: Icon(icon, size: 16, color: color),
        label: Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        onPressed: onTap,
      ),
    );
  }
}
