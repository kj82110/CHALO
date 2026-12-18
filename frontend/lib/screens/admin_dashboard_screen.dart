import 'package:flutter/material.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/network/api_client.dart';
import 'package:chalo/widgets/status_badge.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Map<String, dynamic>? _stats;
  List<dynamic> _users = [];
  List<dynamic> _auditLogs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAdminData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAdminData() async {
    try {
      final statsRes = await ApiClient().dio.get('/admin/stats');
      final usersRes = await ApiClient().dio.get('/admin/users');
      final logsRes = await ApiClient().dio.get('/admin/audit-logs');

      setState(() {
        _stats = statsRes.data;
        _users = usersRes.data as List<dynamic>;
        _auditLogs = logsRes.data as List<dynamic>;
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleUserStatus(int userId, bool currentActive) async {
    try {
      await ApiClient().dio.put('/admin/users/$userId/moderate', data: {
        'is_active': !currentActive,
        'admin_notes': 'Toggled via mobile admin console',
      });
      _loadAdminData();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Operations Hub'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          tabs: const [
            Tab(text: 'Metrics'),
            Tab(text: 'Users'),
            Tab(text: 'Audit Logs'),
          ],
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabController,
                children: [
                  // TAB 1: METRICS & POPULAR CORRIDORS
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('System Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 1.6,
                          children: [
                            _buildStatBox('Registered Users', '${_stats?["total_users"] ?? 0}', Icons.people, AppColors.primary),
                            _buildStatBox('Active Drivers', '${_stats?["total_drivers"] ?? 0}', Icons.drive_eta, const Color(0xFF1976D2)),
                            _buildStatBox('Published Rides', '${_stats?["published_rides"] ?? 0}', Icons.alt_route, const Color(0xFF7B1FA2)),
                            _buildStatBox('Total Bookings', '${_stats?["total_bookings"] ?? 0}', Icons.confirmation_number_outlined, const Color(0xFFF57C00)),
                            _buildStatBox('Verified Vehicles', '${_stats?["verified_vehicles"] ?? 0}', Icons.verified, AppColors.success),
                            _buildStatBox('Revenue (Simulated)', '₹${((_stats?["total_revenue_paise"] ?? 0) / 100).toStringAsFixed(0)}', Icons.currency_rupee, const Color(0xFF00796B)),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // Popular Routes
                        const Text('Popular Corridors (Real Aggregation)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 10),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: (_stats?['popular_routes'] as List<dynamic>?)?.length ?? 0,
                          itemBuilder: (ctx, idx) {
                            final r = _stats!['popular_routes'][idx];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: const Icon(Icons.trending_up, color: AppColors.primary),
                                title: Text('${r["pickup"]} ➔ ${r["destination"]}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                trailing: Text('${r["rides_count"]} rides', style: const TextStyle(fontWeight: FontWeight.bold)),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  // TAB 2: USER MANAGEMENT
                  ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _users.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (ctx, idx) {
                      final u = _users[idx];
                      final isActive = u['is_active'] ?? true;
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                          child: Text(u['full_name'] != null ? u['full_name'][0] : 'U'),
                        ),
                        title: Text(u['full_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${u["email"]} • Role: ${u["role"]}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            StatusBadge(status: isActive ? 'active' : 'suspended'),
                            IconButton(
                              icon: Icon(isActive ? Icons.block : Icons.check_circle, color: isActive ? AppColors.error : AppColors.success),
                              onPressed: () => _toggleUserStatus(u['id'], isActive),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  // TAB 3: AUDIT LOGS
                  ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _auditLogs.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (ctx, idx) {
                      final log = _auditLogs[idx];
                      return ListTile(
                        leading: const Icon(Icons.security, color: AppColors.primary),
                        title: Text(log['action'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        subtitle: Text('Entity: ${log["entity_type"]} #${log["entity_id"]} • ${log["details"] ?? ""}'),
                      );
                    },
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildStatBox(String title, String val, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 11, color: AppColors.textSecondaryLight, fontWeight: FontWeight.w600)),
              Icon(icon, color: color, size: 18),
            ],
          ),
          const SizedBox(height: 4),
          Text(val, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }
}
