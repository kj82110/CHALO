import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/l10n/app_strings.dart';
import 'package:chalo/providers/auth_provider.dart';
import 'package:chalo/providers/language_provider.dart';
import 'package:chalo/providers/rides_provider.dart';
import 'package:chalo/widgets/ride_card.dart';
import 'package:chalo/screens/search_rides_screen.dart';
import 'package:chalo/screens/publish_ride_screen.dart';
import 'package:chalo/screens/booking_management_screen.dart';
import 'package:chalo/screens/user_profile_screen.dart';
import 'package:chalo/screens/safety_centre_screen.dart';
import 'package:chalo/screens/cost_payment_screen.dart';
import 'package:chalo/screens/ai_assistant_screen.dart';
import 'package:chalo/screens/community_screen.dart';
import 'package:chalo/screens/admin_dashboard_screen.dart';
import 'package:chalo/screens/notifications_screen.dart';
import 'package:chalo/screens/ride_details_screen.dart';

class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({super.key});

  @override
  ConsumerState<HomeDashboardScreen> createState() =>
      _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  int _currentNavIndex = 0;

  @override
  void initState() {
    super.initState();
    // Preload candidate rides
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(ridesProvider.notifier).searchAndMatchRides(
            pickupLat: 31.2240, // Phagwara
            pickupLng: 75.7708,
            destLat: 30.7398, // Chandigarh
            destLng: 76.7827,
          );
    });
  }

  void _onBottomNavTapped(int index) {
    setState(() => _currentNavIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final lang = ref.watch(languageProvider);
    final user = authState.user;
    final isDriverMode = (user?.activeMode == 'driver');
    final isAdmin = (user?.role == 'admin' || user?.role == 'super_admin');

    // Pages for Bottom Navigation
    final List<Widget> pages = [
      _buildHomeFeed(context, user, isDriverMode, isAdmin, lang),
      const SearchRidesScreen(),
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
              label: AppStrings.get('home', lang)),
          NavigationDestination(
              icon: const Icon(Icons.search_outlined),
              selectedIcon: const Icon(Icons.search, color: AppColors.primary),
              label: lang == 'hi' ? 'खोजें' : 'Search'),
          NavigationDestination(
              icon: const Icon(Icons.add_circle_outline),
              selectedIcon:
                  const Icon(Icons.add_circle, color: AppColors.primary),
              label: lang == 'hi' ? 'साझा करें' : 'Publish'),
          NavigationDestination(
              icon: const Icon(Icons.bookmark_border),
              selectedIcon:
                  const Icon(Icons.bookmark, color: AppColors.primary),
              label: lang == 'hi' ? 'बुकिंग' : 'Bookings'),
          NavigationDestination(
              icon: const Icon(Icons.person_outline),
              selectedIcon: const Icon(Icons.person, color: AppColors.primary),
              label: AppStrings.get('profile', lang)),
        ],
      ),
    );
  }

  Widget _buildHomeFeed(BuildContext context, user, bool isDriverMode,
      bool isAdmin, String lang) {
    final ridesState = ref.watch(ridesProvider);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top App Bar row: User greeting & quick mode toggle & SOS
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hello, ${user?.fullName.split(" ").first ?? "Traveler"} 👋',
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        isDriverMode
                            ? '🚗 ${AppStrings.get('driver_mode', lang)}'
                            : '🚶 ${AppStrings.get('passenger_mode', lang)}',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondaryLight),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    // Mode switcher button
                    GestureDetector(
                      onTap: () => ref.read(authProvider.notifier).switchMode(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                                isDriverMode
                                    ? Icons.swap_horiz
                                    : Icons.drive_eta,
                                size: 16,
                                color: AppColors.primary),
                            const SizedBox(width: 4),
                            Text(
                              isDriverMode ? 'Passenger' : 'Driver',
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Notifications
                    IconButton(
                      icon: const Icon(Icons.notifications_outlined),
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const NotificationsScreen())),
                    ),
                    // Quick SOS
                    IconButton(
                      icon: const Icon(Icons.emergency_outlined,
                          color: AppColors.sosRed),
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SafetyCentreScreen())),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Hero Carpool Banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryDark, AppColors.primary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  )
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Save 70% on Travel',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Share seats on your daily commute. Eco-friendly, transparent fuel splitting, verified co-riders.',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 13,
                        height: 1.3),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.primary,
                      minimumSize: const Size(140, 40),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => setState(() => _currentNavIndex = 1),
                    icon: const Icon(Icons.search, size: 18),
                    label: const Text('Find a Ride',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Feature Quick Tiles
            const Text('Services & Features',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.85,
              children: [
                _buildQuickTile(
                  icon: Icons.shield_outlined,
                  color: AppColors.primary,
                  title: 'Safety',
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const SafetyCentreScreen())),
                ),
                _buildQuickTile(
                  icon: Icons.calculate_outlined,
                  color: const Color(0xFFE65100),
                  title: 'Cost Calc',
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const CostPaymentScreen())),
                ),
                _buildQuickTile(
                  icon: Icons.groups_outlined,
                  color: const Color(0xFF6A1B9A),
                  title: 'Circles',
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const CommunityScreen())),
                ),
                _buildQuickTile(
                  icon: Icons.auto_awesome,
                  color: const Color(0xFF0277BD),
                  title: 'AI Helper',
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const AiAssistantScreen())),
                ),
                if (isAdmin)
                  _buildQuickTile(
                    icon: Icons.admin_panel_settings_outlined,
                    color: const Color(0xFFC2185B),
                    title: 'Admin',
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const AdminDashboardScreen())),
                  ),
              ],
            ),
            const SizedBox(height: 24),

            // Recommended Active Rides
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Recommended Rides',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                TextButton(
                  onPressed: () => setState(() => _currentNavIndex = 1),
                  child: const Text('View All',
                      style: TextStyle(color: AppColors.primary)),
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (ridesState.isLoading)
              const Center(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator()))
            else if (ridesState.searchResults.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Text(
                    'No active rides found for this route right now. Publish one to start sharing!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondaryLight),
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: ridesState.searchResults.length,
                itemBuilder: (ctx, idx) {
                  final match = ridesState.searchResults[idx];
                  return RideCard(
                    ride: match.ride,
                    matchScore: match.matchScore,
                    matchExplanation: match.matchExplanation,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                RideDetailsScreen(ride: match.ride)),
                      );
                    },
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickTile({
    required IconData icon,
    required Color color,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
