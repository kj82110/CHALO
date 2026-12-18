import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/network/api_client.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<dynamic> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchNotifications();
  }

  Future<void> _fetchNotifications() async {
    try {
      final res = await ApiClient().dio.get('/notifications');
      setState(() {
        _notifications = res.data as List<dynamic>;
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _markAllRead() async {
    await ApiClient().dio.put('/notifications/mark-all-read');
    _fetchNotifications();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: _markAllRead,
            child: const Text('Mark all read', style: TextStyle(color: AppColors.primary)),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _notifications.isEmpty
                ? const Center(
                    child: Text(
                      'No notifications right now.',
                      style: TextStyle(color: AppColors.textSecondaryLight),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _notifications.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (ctx, idx) {
                      final n = _notifications[idx];
                      final isRead = n['is_read'] ?? false;
                      final date = DateTime.tryParse(n['created_at'] ?? '') ?? DateTime.now();

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isRead ? Colors.grey.withValues(alpha: 0.15) : AppColors.primary.withValues(alpha: 0.15),
                          child: Icon(
                            Icons.notifications_active_outlined,
                            size: 20,
                            color: isRead ? AppColors.textSecondaryLight : AppColors.primary,
                          ),
                        ),
                        title: Text(
                          n['title'] ?? 'Notification',
                          style: TextStyle(fontWeight: isRead ? FontWeight.normal : FontWeight.bold, fontSize: 14),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(n['body'] ?? '', style: const TextStyle(fontSize: 13)),
                            const SizedBox(height: 4),
                            Text(DateFormat('d MMM • hh:mm a').format(date), style: const TextStyle(fontSize: 11, color: AppColors.textSecondaryLight)),
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
