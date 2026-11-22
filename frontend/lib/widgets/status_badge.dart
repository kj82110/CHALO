import 'package:flutter/material.dart';
import 'package:chalo/core/constants/app_colors.dart';

class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    String label = status.toUpperCase();

    switch (status.toLowerCase()) {
      case 'confirmed':
      case 'approved':
      case 'published':
      case 'successful':
      case 'active':
        bg = const Color(0xFFE8F5E9);
        fg = AppColors.success;
        break;
      case 'pending':
        bg = const Color(0xFFFFF3E0);
        fg = AppColors.warning;
        break;
      case 'rejected':
      case 'cancelled':
      case 'failed':
        bg = const Color(0xFFFFEBEE);
        fg = AppColors.error;
        break;
      case 'in_progress':
        bg = const Color(0xFFE1F5FE);
        fg = AppColors.info;
        label = 'IN PROGRESS';
        break;
      case 'completed':
        bg = const Color(0xFFEDE7F6);
        fg = const Color(0xFF512DA8);
        break;
      default:
        bg = const Color(0xFFECEFF1);
        fg = const Color(0xFF455A64);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
