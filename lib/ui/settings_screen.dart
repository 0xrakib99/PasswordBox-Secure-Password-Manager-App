import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../controllers/app_controller.dart';
import '../data/backup_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<String?> _askBackupPassword({required bool confirm}) async {
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final result = await Get.dialog<String>(
      AlertDialog(
        title: Text('backup_password'.tr),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('backup_password_hint'.tr),
              const SizedBox(height: 12),
              TextFormField(
                controller: passwordController,
                obscureText: true,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'backup_password'.tr,
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'required_field'.tr;
                  }
                  if (confirm && value.length < 8) {
                    return 'master_too_short'.tr;
                  }
                  return null;
                },
              ),
              if (confirm) ...<Widget>[
                const SizedBox(height: 12),
                TextFormField(
                  controller: confirmController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'confirm_password'.tr,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) => value != passwordController.text
                      ? 'passwords_do_not_match'.tr
                      : null,
                ),
              ],
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Get.back<String>(),
            child: Text('cancel'.tr),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Get.back<String>(result: passwordController.text);
              }
            },
            child: Text('save'.tr),
          ),
        ],
      ),
    );
    return result;
  }

  Future<void> _exportBackup(AppController controller) async {
    final password = await _askBackupPassword(confirm: true);
    if (password == null) return;
    final text = await controller.exportBackup(password);
    final bytes = Uint8List.fromList(utf8.encode(text));
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final fileName =
        'passwordbox-backup-${now.year}${two(now.month)}${two(now.day)}.json';
    await Get.bottomSheet<void>(
      SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.share_rounded),
              title: Text('share_backup'.tr),
              onTap: () async {
                Get.back<void>();
                controller.suppressAutoLock = true;
                try {
                  await SharePlus.instance.share(
                    ShareParams(
                      files: <XFile>[
                        XFile.fromData(
                          bytes,
                          name: fileName,
                          mimeType: 'application/json',
                        ),
                      ],
                      subject: fileName,
                    ),
                  );
                } finally {
                  controller.suppressAutoLock = false;
                  controller.userActivity();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.save_alt_rounded),
              title: Text('save_backup_file'.tr),
              onTap: () async {
                Get.back<void>();
                controller.suppressAutoLock = true;
                try {
                  await FilePicker.saveFile(
                    fileName: fileName,
                    bytes: bytes,
                    mimeType: 'application/json',
                  );
                } finally {
                  controller.suppressAutoLock = false;
                  controller.userActivity();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: Text('copy_backup_text'.tr),
              onTap: () async {
                Get.back<void>();
                await controller.copyWithAutoClear(text);
                Get.snackbar('app_name'.tr, 'copied'.tr);
              },
            ),
          ],
        ),
      ),
      backgroundColor: Get.theme.scaffoldBackgroundColor,
    );
  }

  Future<void> _importFromText(AppController controller, String text) async {
    final password = await _askBackupPassword(confirm: false);
    if (password == null) return;
    final BackupBundle incoming;
    try {
      incoming = await controller.decryptBundle(text, password);
    } catch (_) {
      Get.snackbar('app_name'.tr, 'backup_wrong'.tr);
      return;
    }
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: Text('backup_import'.tr),
        content: Text(
          'import_preview'.trParams(<String, String>{
            'count': '${incoming.totalCount}',
          }),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Get.back<bool>(result: false),
            child: Text('cancel'.tr),
          ),
          FilledButton(
            onPressed: () => Get.back<bool>(result: true),
            child: Text('save'.tr),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false)) return;
    final result = await controller.applyImport(incoming.entries);
    await controller.applyBundle(
      BackupBundle(
        entries: const [],
        notes: incoming.notes,
        cards: incoming.cards,
      ),
    );
    Get.snackbar(
      'app_name'.tr,
      'import_done'.trParams(<String, String>{
        'added': '${result.added}',
        'updated': '${result.updated}',
        'skipped': '${result.skipped}',
      }),
    );
  }

  Future<void> _importBackup(AppController controller) async {
    await Get.bottomSheet<void>(
      SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.folder_open_rounded),
              title: Text('import_from_file'.tr),
              onTap: () async {
                Get.back<void>();
                controller.suppressAutoLock = true;
                try {
                  final file = await FilePicker.pickFile(
                    type: FileType.custom,
                    allowedExtensions: <String>['json'],
                  );
                  if (file == null) return;
                  final bytes = await file.readAsBytes();
                  await _importFromText(controller, utf8.decode(bytes));
                } catch (_) {
                  Get.snackbar('app_name'.tr, 'backup_wrong'.tr);
                } finally {
                  controller.suppressAutoLock = false;
                  controller.userActivity();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.content_paste_rounded),
              title: Text('import_from_text'.tr),
              onTap: () async {
                Get.back<void>();
                final textController = TextEditingController();
                final text = await Get.dialog<String>(
                  AlertDialog(
                    title: Text('import_from_text'.tr),
                    content: TextField(
                      controller: textController,
                      maxLines: 6,
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: 'paste_backup_hint'.tr,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    actions: <Widget>[
                      TextButton(
                        onPressed: () => Get.back<String>(),
                        child: Text('cancel'.tr),
                      ),
                      FilledButton(
                        onPressed: () =>
                            Get.back<String>(result: textController.text),
                        child: Text('save'.tr),
                      ),
                    ],
                  ),
                );
                if (text != null && text.trim().isNotEmpty) {
                  await _importFromText(controller, text.trim());
                }
              },
            ),
          ],
        ),
      ),
      backgroundColor: Get.theme.scaffoldBackgroundColor,
    );
  }

  Future<void> _changeMaster(AppController controller) async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: Text('change_master'.tr),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                controller: currentController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'current_master'.tr,
                  border: const OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'required_field'.tr : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: newController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'new_master'.tr,
                  border: const OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.length < 8) ? 'master_too_short'.tr : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'confirm_password'.tr,
                  border: const OutlineInputBorder(),
                ),
                validator: (v) => v != newController.text
                    ? 'passwords_do_not_match'.tr
                    : null,
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Get.back<bool>(result: false),
            child: Text('cancel'.tr),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Get.back<bool>(result: true);
              }
            },
            child: Text('save'.tr),
          ),
        ],
      ),
    );
    if (!(ok ?? false)) return;
    final changed = await controller.changeMasterPassword(
      currentController.text,
      newController.text,
    );
    Get.snackbar(
      'app_name'.tr,
      changed ? 'master_changed'.tr : 'wrong_password'.tr,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return Obx(() {
      final locale = controller.localeCode.value;
      final themeMode = controller.themeMode.value;
      final biometricAvailable = controller.biometricAvailable.value;
      final biometricEnabled = controller.biometricEnabled.value;
      final autoLock = controller.autoLockMinutes.value;
      final backgroundLock = controller.backgroundLock.value;
      final themeSeed = controller.themeSeed.value;
      final clipboardSeconds = controller.clipboardSeconds.value;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.language_rounded),
                  title: Text('language'.tr),
                  trailing: SegmentedButton<String>(
                    segments: const <ButtonSegment<String>>[
                      ButtonSegment<String>(value: 'bn', label: Text('বাংলা')),
                      ButtonSegment<String>(value: 'en', label: Text('EN')),
                    ],
                    selected: <String>{locale},
                    onSelectionChanged: (selection) =>
                        controller.setLocale(selection.first),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.brightness_6_rounded),
                  title: Text('theme'.tr),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SegmentedButton<ThemeMode>(
                      segments: <ButtonSegment<ThemeMode>>[
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.light,
                          label: Text('theme_light'.tr),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.dark,
                          label: Text('theme_dark'.tr),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.system,
                          label: Text('theme_system'.tr),
                        ),
                      ],
                      selected: <ThemeMode>{themeMode},
                      onSelectionChanged: (selection) =>
                          controller.setThemeMode(selection.first),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.palette_rounded),
                  title: Text('theme_color'.tr),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 10,
                      children:
                          [
                                0xFF3949AB,
                                0xFF00897B,
                                0xFF8E24AA,
                                0xFFEF6C00,
                                0xFFC62828,
                                0xFF1565C0,
                              ]
                              .map(
                                (seed) => InkWell(
                                  onTap: () => controller.setThemeSeed(seed),
                                  child: CircleAvatar(
                                    backgroundColor: Color(seed),
                                    child: themeSeed == seed
                                        ? const Icon(
                                            Icons.check_rounded,
                                            color: Colors.white,
                                          )
                                        : null,
                                  ),
                                ),
                              )
                              .toList(),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.content_paste_off_rounded),
                  title: Text('clipboard_clear'.tr),
                  trailing: DropdownButton<int>(
                    value: clipboardSeconds,
                    items: [10, 30, 60, 120, 0]
                        .map(
                          (v) => DropdownMenuItem(
                            value: v,
                            child: Text(
                              v == 0 ? 'never'.tr : '$v ${'seconds'.tr}',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) controller.setClipboardSeconds(v);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: <Widget>[
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint_rounded),
                  title: Text('biometric'.tr),
                  subtitle: Text(
                    biometricAvailable
                        ? 'biometric_hint'.tr
                        : 'biometric_unavailable'.tr,
                  ),
                  value: biometricEnabled && biometricAvailable,
                  onChanged: biometricAvailable
                      ? (value) async {
                          final ok = await controller.setBiometricEnabled(
                            value,
                            'biometric_reason'.tr,
                          );
                          if (!ok) {
                            Get.snackbar('app_name'.tr, 'error_generic'.tr);
                          }
                        }
                      : null,
                ),
                ListTile(
                  leading: const Icon(Icons.timer_rounded),
                  title: Text('auto_lock'.tr),
                  subtitle: Text('auto_lock_hint'.tr),
                  trailing: DropdownButton<int>(
                    value: autoLock,
                    items: <int>[1, 5, 15, 30, 0]
                        .map(
                          (minutes) => DropdownMenuItem<int>(
                            value: minutes,
                            child: Text(
                              minutes == 0
                                  ? 'never'.tr
                                  : '$minutes ${'minutes'.tr}',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) controller.setAutoLockMinutes(value);
                    },
                  ),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.phonelink_lock_rounded),
                  title: Text('background_lock'.tr),
                  subtitle: Text('background_lock_hint'.tr),
                  value: backgroundLock,
                  onChanged: controller.setBackgroundLock,
                ),
                ListTile(
                  leading: const Icon(Icons.key_rounded),
                  title: Text('change_master'.tr),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _changeMaster(controller),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.backup_rounded),
                  title: Text('backup'.tr),
                  subtitle: Text('backup_password_hint'.tr),
                ),
                ListTile(
                  leading: const Icon(Icons.upload_rounded),
                  title: Text('backup_export'.tr),
                  onTap: () => _exportBackup(controller),
                ),
                ListTile(
                  leading: const Icon(Icons.download_rounded),
                  title: Text('backup_import'.tr),
                  onTap: () => _importBackup(controller),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.shield_rounded),
                  title: Text('about_security'.tr),
                  subtitle: Text('about_security_body'.tr),
                ),
                ListTile(
                  leading: const Icon(Icons.lock_rounded),
                  title: Text('lock_now'.tr),
                  onTap: controller.lock,
                ),
              ],
            ),
          ),
        ],
      );
    });
  }
}
