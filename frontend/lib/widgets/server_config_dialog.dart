import 'package:flutter/material.dart';
import 'package:chalo/core/constants/app_colors.dart';
import 'package:chalo/core/network/api_client.dart';

Future<void> showServerConfigDialog(BuildContext context) async {
  final controller = TextEditingController(text: ApiClient().baseUrl);
  bool testing = false;
  String? statusMsg;
  bool? isOk;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlgState) => AlertDialog(
        title: const Text('Backend Server Connection'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Choose how the Android app connects to the FastAPI backend (port 8000):',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondaryLight),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'API Base URL',
                  hintText: 'https://chalo-eqmx.onrender.com/api',
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ActionChip(
                    label: const Text('Cloud (Render)', style: TextStyle(fontSize: 11)),
                    onPressed: () {
                      controller.text = 'https://chalo-eqmx.onrender.com/api';
                    },
                  ),
                  ActionChip(
                    label: const Text('USB (127.0.0.1)', style: TextStyle(fontSize: 11)),
                    onPressed: () {
                      controller.text = 'http://127.0.0.1:8000/api';
                    },
                  ),
                  ActionChip(
                    label: const Text('Emulator (10.0.2.2)', style: TextStyle(fontSize: 11)),
                    onPressed: () {
                      controller.text = 'http://10.0.2.2:8000/api';
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'For physical smartphone via USB, run:\nadb reverse tcp:8000 tcp:8000',
                style: TextStyle(fontSize: 11, fontFamily: 'monospace'),
              ),
              if (statusMsg != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (isOk == true ? AppColors.success : AppColors.error)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    statusMsg!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isOk == true ? AppColors.success : AppColors.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: testing
                ? null
                : () async {
                    setDlgState(() {
                      testing = true;
                      statusMsg = null;
                    });
                    await ApiClient().setCustomBaseUrl(controller.text);
                    controller.text = ApiClient().baseUrl;
                    final ok = await ApiClient().testHealth();
                    if (!ctx.mounted) return;
                    setDlgState(() {
                      testing = false;
                      isOk = ok;
                      statusMsg = ok
                          ? 'Connected! FastAPI /health responded 200 OK.'
                          : 'Connection failed. Check backend & adb reverse.';
                    });
                  },
            child: Text(testing ? 'Testing...' : 'Test'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(80, 38),
              backgroundColor: AppColors.primary,
            ),
            onPressed: () async {
              await ApiClient().setCustomBaseUrl(controller.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );

  controller.dispose();
}
