import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/models/chat_model.dart';
import 'package:chalo/providers/notifications_provider.dart';
import 'package:chalo/screens/chat_screen.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _unreadOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(notificationsProvider.notifier).refreshAll();
    });
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'new_chat_message':
        return Icons.chat_bubble_outline_rounded;
      case 'booking_request':
      case 'booking_approval':
      case 'booking_rejection':
      case 'booking_cancellation':
        return Icons.event_seat_outlined;
      case 'safety_alert':
        return Icons.warning_amber_rounded;
      case 'payment_update':
      case 'refund_update':
        return Icons.payments_outlined;
      default:
        return Icons.notifications_active_outlined;
    }
  }

  Future<void> _handleTapNotification(NotificationModel n) async {
    if (!n.isRead) {
      await ref.read(notificationsProvider.notifier).markAsRead(n.id);
    }
    if (!mounted) return;

    final convId = n.conversationId ??
        (n.notificationType == 'new_chat_message'
            ? int.tryParse(n.referenceId ?? '')
            : null);

    if (convId != null || n.rideId != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            conversationId: convId,
            rideId: n.rideId,
            title: n.senderName != null && n.senderName!.isNotEmpty
                ? 'Chat with ${n.senderName}'
                : 'Ride Chat',
          ),
        ),
      );
      if (mounted) {
        ref.read(notificationsProvider.notifier).refreshAll();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsProvider);
    final items = _unreadOnly
        ? state.notifications.where((n) => !n.isRead).toList()
        : state.notifications;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          state.unreadNotifications > 0
              ? 'Notifications (${state.unreadNotifications})'
              : 'Notifications',
        ),
        actions: [
          if (state.notifications.any((n) => !n.isRead))
            TextButton(
              onPressed: () =>
                  ref.read(notificationsProvider.notifier).markAllAsRead(),
              child: const Text(
                'Mark all read',
                style: TextStyle(
                    color: AppColors.primary, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Filter bar & Push status pill
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  FilterChip(
                    selected: !_unreadOnly,
                    label: Text('All (${state.notifications.length})'),
                    onSelected: (_) => setState(() => _unreadOnly = false),
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    selected: _unreadOnly,
                    label: Text('Unread (${state.unreadNotifications})'),
                    onSelected: (_) => setState(() => _unreadOnly = true),
                  ),
                  const Spacer(),
                  if (state.unreadMessages > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '${state.unreadMessages} unread chat',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () =>
                    ref.read(notificationsProvider.notifier).refreshAll(),
                child: state.isLoading && state.notifications.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : items.isEmpty
                        ? ListView(
                            children: [
                              SizedBox(
                                height:
                                    MediaQuery.of(context).size.height * 0.5,
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.notifications_none_rounded,
                                        size: 62,
                                        color: AppColors.primary
                                            .withValues(alpha: 0.35),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        _unreadOnly
                                            ? 'No unread notifications'
                                            : 'You are all caught up!',
                                        style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'Ride updates, chat alerts, and bookings will appear here.',
                                        style: TextStyle(
                                            color:
                                                AppColors.textSecondaryLight),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (ctx, idx) {
                              final n = items[idx];
                              final dateStr = DateFormat('d MMM • hh:mm a')
                                  .format(n.createdAt.toLocal());

                              return Container(
                                color: n.isRead
                                    ? null
                                    : AppColors.primary.withValues(alpha: 0.04),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 6),
                                  leading: CircleAvatar(
                                    backgroundColor: n.isRead
                                        ? Colors.grey.withValues(alpha: 0.14)
                                        : AppColors.primary
                                            .withValues(alpha: 0.16),
                                    child: Icon(
                                      _iconForType(n.notificationType),
                                      size: 20,
                                      color: n.isRead
                                          ? AppColors.textSecondaryLight
                                          : AppColors.primary,
                                    ),
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          n.senderName != null &&
                                                  n.senderName!.isNotEmpty
                                              ? '${n.title} • ${n.senderName}'
                                              : n.title,
                                          style: TextStyle(
                                            fontWeight: n.isRead
                                                ? FontWeight.w500
                                                : FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (!n.isRead)
                                        Container(
                                          width: 8,
                                          height: 8,
                                          margin:
                                              const EdgeInsets.only(left: 6),
                                          decoration: const BoxDecoration(
                                            color: AppColors.primary,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 4),
                                      Text(
                                        n.body,
                                        style: const TextStyle(fontSize: 13),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Text(
                                            dateStr,
                                            style: const TextStyle(
                                                fontSize: 11,
                                                color: AppColors
                                                    .textSecondaryLight),
                                          ),
                                          if (!n.isRead) ...[
                                            const SizedBox(width: 12),
                                            GestureDetector(
                                              onTap: () => ref
                                                  .read(notificationsProvider
                                                      .notifier)
                                                  .markAsRead(n.id),
                                              child: const Text(
                                                'Mark read',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                  trailing: (n.conversationId != null ||
                                          n.rideId != null)
                                      ? const Icon(
                                          Icons.chevron_right_rounded,
                                          color: AppColors.textSecondaryLight,
                                        )
                                      : null,
                                  onTap: () => _handleTapNotification(n),
                                ),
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
