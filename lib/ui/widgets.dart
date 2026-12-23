import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../core/password_generator.dart';
import '../core/security_audit.dart';
import '../data/vault_entry.dart';
import 'entry_detail_screen.dart';

IconData categoryIcon(String category) {
  return switch (category) {
    'social' => Icons.people_alt_rounded,
    'email' => Icons.mail_rounded,
    'banking' => Icons.account_balance_rounded,
    'shopping' => Icons.shopping_bag_rounded,
    'work' => Icons.work_rounded,
    'entertainment' => Icons.movie_rounded,
    _ => Icons.lock_rounded,
  };
}

Color categoryColor(String category) {
  return switch (category) {
    'social' => const Color(0xFF5B6ABF),
    'email' => const Color(0xFF00897B),
    'banking' => const Color(0xFF2E7D32),
    'shopping' => const Color(0xFFEF6C00),
    'work' => const Color(0xFF455A64),
    'entertainment' => const Color(0xFF8E24AA),
    _ => const Color(0xFF3949AB),
  };
}

String categoryLabel(String category) => 'cat_$category'.tr;

class EntryTile extends StatelessWidget {
  const EntryTile({super.key, required this.entry});

  final VaultEntry entry;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final color = categoryColor(entry.category);
    final subtitle = entry.username.isNotEmpty
        ? entry.username
        : (entry.email.isNotEmpty
              ? entry.email
              : categoryLabel(entry.category));
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(categoryIcon(entry.category), color: color),
        ),
        title: Text(
          entry.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '$subtitle • ${'password_age'.trParams({'days': '${entry.passwordAgeDays}'})}${SecurityAudit.isWeak(entry.password) ? ' • ⚠' : ''}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              tooltip: 'copy'.tr,
              icon: const Icon(Icons.copy_rounded),
              onPressed: () async {
                await controller.copyWithAutoClear(entry.password);
                await controller.markUsed(entry);
                Get.snackbar('app_name'.tr, 'copied'.tr);
              },
            ),
            IconButton(
              tooltip: 'favorite'.tr,
              icon: Icon(
                entry.favorite ? Icons.star_rounded : Icons.star_border_rounded,
                color: entry.favorite ? Colors.amber.shade700 : null,
              ),
              onPressed: () => controller.toggleFavorite(entry),
            ),
          ],
        ),
        onTap: () => Get.to<void>(() => EntryDetailScreen(entryId: entry.id)),
      ),
    );
  }
}

class StrengthMeter extends StatelessWidget {
  const StrengthMeter({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final score = PasswordGenerator.strengthScore(password);
    final colors = <Color>[
      Colors.red,
      Colors.deepOrange,
      Colors.amber.shade700,
      Colors.lightGreen.shade700,
      Colors.green.shade700,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: password.isEmpty ? 0 : (score + 1) / 5,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
          color: colors[score],
          backgroundColor: colors[score].withValues(alpha: 0.15),
        ),
        const SizedBox(height: 4),
        Text(
          'strength_$score'.tr,
          style: TextStyle(color: colors[score], fontSize: 12),
        ),
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.hint,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? hint;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 72,
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (hint != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(hint!, textAlign: TextAlign.center),
            ],
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.add_rounded),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
