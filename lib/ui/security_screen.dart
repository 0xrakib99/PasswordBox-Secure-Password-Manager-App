import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/app_controller.dart';
import '../data/vault_entry.dart';
import 'widgets.dart';

class SecurityScreen extends StatelessWidget {
  const SecurityScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return Scaffold(
      appBar: AppBar(title: Text('security_score'.tr)),
      body: Obx(() {
        final report = controller.securityReport;
        final color = report.score >= 80
            ? Colors.green.shade700
            : (report.score >= 50
                  ? Colors.amber.shade800
                  : Colors.red.shade700);
        Widget section(String title, IconData icon, List<VaultEntry> items) =>
            items.isEmpty
            ? const SizedBox.shrink()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                    child: Row(
                      children: [
                        Icon(icon, color: color),
                        const SizedBox(width: 8),
                        Text(
                          '$title (${items.length})',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  ...items.map((e) => EntryTile(entry: e)),
                ],
              );
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  colors: [color, color.withValues(alpha: 0.65)],
                ),
              ),
              child: Column(
                children: [
                  Text(
                    '${report.score}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 56,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'security_score'.tr,
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: report.score / 100,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                    color: Colors.white,
                    backgroundColor: Colors.white24,
                  ),
                ],
              ),
            ),
            if (report.warningCount == 0)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'no_warnings'.tr,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            section(
              'weak_passwords'.tr,
              Icons.warning_amber_rounded,
              report.weak,
            ),
            section(
              'duplicate_passwords'.tr,
              Icons.content_copy_rounded,
              report.duplicates,
            ),
            section('old_passwords'.tr, Icons.history_rounded, report.old),
          ],
        );
      }),
    );
  }
}
