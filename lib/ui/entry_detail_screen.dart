import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../data/vault_entry.dart';
import 'entry_form_screen.dart';
import 'widgets.dart';

class EntryDetailScreen extends StatefulWidget {
  const EntryDetailScreen({super.key, required this.entryId});

  final String entryId;

  @override
  State<EntryDetailScreen> createState() => _EntryDetailScreenState();
}

class _EntryDetailScreenState extends State<EntryDetailScreen> {
  bool _showPassword = false;

  String _formatDate(int ms) {
    if (ms <= 0) return '-';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _confirmDelete(
    AppController controller,
    VaultEntry entry,
  ) async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: Text('delete_confirm_title'.tr),
        content: Text('${entry.title}\n${'delete_confirm_body'.tr}'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Get.back<bool>(result: false),
            child: Text('cancel'.tr),
          ),
          FilledButton(
            onPressed: () => Get.back<bool>(result: true),
            child: Text('delete'.tr),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await controller.deleteEntry(entry.id);
      Get.back<void>();
      Get.snackbar('app_name'.tr, 'deleted'.tr);
    }
  }

  Widget _fieldRow(
    AppController controller, {
    required IconData icon,
    required String label,
    required String value,
    bool obscure = false,
    Widget? trailing,
  }) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon),
        title: Text(label, style: const TextStyle(fontSize: 12)),
        subtitle: SelectableText(
          obscure ? '•' * value.length.clamp(4, 24) : value,
          style: const TextStyle(fontSize: 16),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ?trailing,
            IconButton(
              tooltip: 'copy'.tr,
              icon: const Icon(Icons.copy_rounded),
              onPressed: () async {
                await controller.copyWithAutoClear(value);
                Get.snackbar('app_name'.tr, 'copied'.tr);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return Obx(() {
      final matches = controller.entries
          .where((e) => e.id == widget.entryId)
          .toList();
      if (matches.isEmpty) {
        return Scaffold(
          appBar: AppBar(title: Text('app_name'.tr)),
          body: EmptyState(icon: Icons.lock_rounded, title: 'no_results'.tr),
        );
      }
      final entry = matches.first;
      final color = categoryColor(entry.category);
      return Scaffold(
        appBar: AppBar(
          title: Text(entry.title),
          actions: <Widget>[
            IconButton(
              tooltip: 'favorite'.tr,
              icon: Icon(
                entry.favorite ? Icons.star_rounded : Icons.star_border_rounded,
                color: entry.favorite ? Colors.amber.shade700 : null,
              ),
              onPressed: () => controller.toggleFavorite(entry),
            ),
            IconButton(
              tooltip: 'edit'.tr,
              icon: const Icon(Icons.edit_rounded),
              onPressed: () =>
                  Get.to<void>(() => EntryFormScreen(existing: entry)),
            ),
            IconButton(
              tooltip: 'delete'.tr,
              icon: const Icon(Icons.delete_rounded),
              onPressed: () => _confirmDelete(controller, entry),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Center(
              child: Column(
                children: <Widget>[
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: color.withValues(alpha: 0.15),
                    child: Icon(
                      categoryIcon(entry.category),
                      size: 36,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    entry.title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Chip(
                    avatar: Icon(categoryIcon(entry.category), size: 16),
                    label: Text(categoryLabel(entry.category)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _fieldRow(
              controller,
              icon: Icons.person_rounded,
              label: 'username'.tr,
              value: entry.username,
            ),
            _fieldRow(
              controller,
              icon: Icons.mail_rounded,
              label: 'email'.tr,
              value: entry.email,
            ),
            _fieldRow(
              controller,
              icon: Icons.key_rounded,
              label: 'password'.tr,
              value: entry.password,
              obscure: !_showPassword,
              trailing: IconButton(
                icon: Icon(
                  _showPassword
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                ),
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
            _fieldRow(
              controller,
              icon: Icons.link_rounded,
              label: 'website'.tr,
              value: entry.url,
            ),
            _fieldRow(
              controller,
              icon: Icons.note_rounded,
              label: 'note'.tr,
              value: entry.note,
            ),
            const SizedBox(height: 8),
            Text(
              '${'created'.tr}: ${_formatDate(entry.createdAt)}\n'
              '${'updated'.tr}: ${_formatDate(entry.updatedAt)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      );
    });
  }
}
