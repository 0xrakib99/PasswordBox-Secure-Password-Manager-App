import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../data/vault_entry.dart';
import 'entry_form_screen.dart';
import 'generator_screen.dart';
import 'security_screen.dart';
import 'settings_screen.dart';
import 'wallet_screen.dart';
import 'widgets.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _statCard(
    BuildContext context, {
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            children: <Widget>[
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 8),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(label, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dashboard(BuildContext context, AppController controller) {
    return Obx(() {
      final entries = controller.entries.toList();
      final favorites = controller.favorites.length;
      final categories = controller.categoryCount;
      final report = controller.securityReport;
      final recentlyUsed = controller.recentlyUsed;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).colorScheme.primary,
                  Theme.of(context).colorScheme.tertiary,
                ],
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.shield_rounded, color: Colors.white, size: 42),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PasswordBox Premium',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'premium_offline'.tr,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: CircleAvatar(child: Text('${report.score}')),
              title: Text('security_score'.tr),
              subtitle: LinearProgressIndicator(
                value: report.score / 100,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
              trailing: Badge(
                label: Text('${report.warningCount}'),
                child: const Icon(Icons.chevron_right_rounded),
              ),
              onTap: () => Get.to<void>(() => const SecurityScreen()),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              _statCard(
                context,
                icon: Icons.lock_rounded,
                value: '${entries.length}',
                label: 'total_passwords'.tr,
                color: const Color(0xFF3949AB),
              ),
              const SizedBox(width: 12),
              _statCard(
                context,
                icon: Icons.star_rounded,
                value: '$favorites',
                label: 'favorites'.tr,
                color: Colors.amber.shade700,
              ),
              const SizedBox(width: 12),
              _statCard(
                context,
                icon: Icons.category_rounded,
                value: '$categories',
                label: 'categories'.tr,
                color: const Color(0xFF00897B),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'quick_actions'.tr,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Get.to<void>(() => const EntryFormScreen()),
                  icon: const Icon(Icons.add_rounded),
                  label: Text('add_password'.tr),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _index = 2),
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: Text('generate_password'.tr),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (controller.favorites.isNotEmpty) ...<Widget>[
            Text(
              'favorites'.tr,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: controller.favorites
                    .map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          avatar: Icon(
                            categoryIcon(e.category),
                            size: 16,
                            color: categoryColor(e.category),
                          ),
                          label: Text(e.title),
                          onPressed: () => setState(() => _index = 4),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (recentlyUsed.isNotEmpty) ...<Widget>[
            Text(
              'recently_used'.tr,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...recentlyUsed.map((entry) => EntryTile(entry: entry)),
            const SizedBox(height: 8),
          ],
          if (entries.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: EmptyState(
                  icon: Icons.lock_outline_rounded,
                  title: 'empty_vault'.tr,
                  hint: 'empty_vault_hint'.tr,
                  actionLabel: 'add_password'.tr,
                  onAction: () => Get.to<void>(() => const EntryFormScreen()),
                ),
              ),
            )
          else ...<Widget>[
            Text(
              'recent'.tr,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...entries.take(5).map((entry) => EntryTile(entry: entry)),
          ],
          const SizedBox(height: 16),
          Card(
            color: Theme.of(
              context,
            ).colorScheme.primaryContainer.withValues(alpha: 0.5),
            child: ListTile(
              leading: const Icon(Icons.shield_rounded),
              title: Text('security_tip_title'.tr),
              subtitle: Text('security_tip_body'.tr),
            ),
          ),
        ],
      );
    });
  }

  Widget _vault(BuildContext context, AppController controller) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => controller.searchQuery.value = value,
            decoration: InputDecoration(
              hintText: 'search_hint'.tr,
              prefixIcon: const Icon(Icons.search_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              suffixIcon: Obx(
                () => controller.searchQuery.value.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          controller.searchQuery.value = '';
                        },
                      ),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 48,
          child: Obx(() {
            final selected = controller.selectedCategory.value;
            final allEntries = controller.entries.toList();
            return ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('${'all'.tr} (${allEntries.length})'),
                    selected: selected == 'all',
                    onSelected: (_) =>
                        controller.selectedCategory.value = 'all',
                  ),
                ),
                ...VaultEntry.categories.map((category) {
                  final count = allEntries
                      .where((e) => e.category == category)
                      .length;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(
                        categoryIcon(category),
                        size: 16,
                        color: categoryColor(category),
                      ),
                      label: Text('${categoryLabel(category)} ($count)'),
                      selected: selected == category,
                      onSelected: (_) =>
                          controller.selectedCategory.value = category,
                    ),
                  );
                }),
              ],
            );
          }),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Obx(() {
            final sort = controller.sortMode.value;
            final favOnly = controller.favoritesOnly.value;
            final weakOnly = controller.weakOnly.value;
            return Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<VaultSort>(
                  value: sort,
                  items: [
                    DropdownMenuItem(
                      value: VaultSort.recent,
                      child: Text('sort_recent'.tr),
                    ),
                    DropdownMenuItem(
                      value: VaultSort.name,
                      child: Text('sort_name'.tr),
                    ),
                    DropdownMenuItem(
                      value: VaultSort.oldestPassword,
                      child: Text('sort_oldest'.tr),
                    ),
                    DropdownMenuItem(
                      value: VaultSort.recentlyUsed,
                      child: Text('sort_used'.tr),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) controller.sortMode.value = v;
                  },
                ),
                FilterChip(
                  label: Text('favorites_only'.tr),
                  selected: favOnly,
                  onSelected: (v) => controller.favoritesOnly.value = v,
                ),
                FilterChip(
                  label: Text('weak_only'.tr),
                  selected: weakOnly,
                  onSelected: (v) => controller.weakOnly.value = v,
                ),
              ],
            );
          }),
        ),
        Expanded(
          child: Obx(() {
            final filtered = controller.filteredEntries;
            final total = controller.entries.length;
            if (total == 0) {
              return EmptyState(
                icon: Icons.lock_outline_rounded,
                title: 'empty_vault'.tr,
                hint: 'empty_vault_hint'.tr,
                actionLabel: 'add_password'.tr,
                onAction: () => Get.to<void>(() => const EntryFormScreen()),
              );
            }
            if (filtered.isEmpty) {
              return EmptyState(
                icon: Icons.search_off_rounded,
                title: 'no_results'.tr,
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: filtered.length,
              itemBuilder: (context, index) =>
                  EntryTile(entry: filtered[index]),
            );
          }),
        ),
      ],
    );
  }

  Widget _favorites(AppController controller) {
    return Obx(() {
      final favorites = controller.favorites;
      if (favorites.isEmpty) {
        return EmptyState(
          icon: Icons.star_border_rounded,
          title: 'empty_favorites'.tr,
        );
      }
      return ListView.builder(
        padding: const EdgeInsets.only(top: 8, bottom: 88),
        itemCount: favorites.length,
        itemBuilder: (context, index) => EntryTile(entry: favorites[index]),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final titles = <String>[
      'dashboard'.tr,
      'vault'.tr,
      'generator'.tr,
      'wallet'.tr,
      'favorites'.tr,
      'settings'.tr,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text('${'app_name'.tr} • ${titles[_index]}'),
        actions: <Widget>[
          IconButton(
            tooltip: 'lock_now'.tr,
            icon: const Icon(Icons.lock_rounded),
            onPressed: controller.lock,
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          _dashboard(context, controller),
          _vault(context, controller),
          const GeneratorScreen(embedded: true),
          const WalletScreen(),
          _favorites(controller),
          const SettingsScreen(),
        ],
      ),
      floatingActionButton: _index == 2 || _index == 3 || _index == 5
          ? null
          : FloatingActionButton.extended(
              onPressed: () => Get.to<void>(() => const EntryFormScreen()),
              icon: const Icon(Icons.add_rounded),
              label: Text('add_password'.tr),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: const Icon(Icons.dashboard_rounded),
            label: 'dashboard'.tr,
          ),
          NavigationDestination(
            icon: const Icon(Icons.lock_rounded),
            label: 'vault'.tr,
          ),
          NavigationDestination(
            icon: const Icon(Icons.auto_awesome_rounded),
            label: 'generator'.tr,
          ),
          NavigationDestination(
            icon: const Icon(Icons.account_balance_wallet_rounded),
            label: 'wallet'.tr,
          ),
          NavigationDestination(
            icon: const Icon(Icons.star_rounded),
            label: 'favorites'.tr,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_rounded),
            label: 'settings'.tr,
          ),
        ],
      ),
    );
  }
}
