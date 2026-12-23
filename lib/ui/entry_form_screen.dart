import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../core/password_generator.dart';
import '../data/vault_entry.dart';
import 'generator_screen.dart';
import 'widgets.dart';

class EntryFormScreen extends StatefulWidget {
  const EntryFormScreen({super.key, this.existing});

  final VaultEntry? existing;

  @override
  State<EntryFormScreen> createState() => _EntryFormScreenState();
}

class _EntryFormScreenState extends State<EntryFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _username;
  late final TextEditingController _email;
  late final TextEditingController _password;
  late final TextEditingController _url;
  late final TextEditingController _note;
  late String _category;
  late bool _favorite;
  bool _showPassword = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _username = TextEditingController(text: e?.username ?? '');
    _email = TextEditingController(text: e?.email ?? '');
    _password = TextEditingController(text: e?.password ?? '');
    _url = TextEditingController(text: e?.url ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _category = e?.category ?? 'other';
    _favorite = e?.favorite ?? false;
  }

  @override
  void dispose() {
    _title.dispose();
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _url.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final controller = Get.find<AppController>();
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = widget.existing;
    final entry = VaultEntry(
      id:
          existing?.id ??
          'e${now}_${PasswordGenerator().generate(const GeneratorOptions(length: 8, symbols: false))}',
      title: _title.text.trim(),
      username: _username.text.trim(),
      email: _email.text.trim(),
      password: _password.text,
      url: _url.text.trim(),
      category: _category,
      note: _note.text.trim(),
      favorite: _favorite,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      lastUsedAt: existing?.lastUsedAt ?? 0,
      passwordUpdatedAt:
          (existing == null || existing.password != _password.text)
          ? now
          : (existing.passwordUpdatedAt > 0
                ? existing.passwordUpdatedAt
                : existing.updatedAt),
    );
    await controller.saveEntry(entry);
    Get.back<void>();
    Get.snackbar('app_name'.tr, 'saved'.tr);
  }

  InputDecoration _decoration(String label, IconData icon, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
      border: const OutlineInputBorder(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'edit_password'.tr : 'add_password'.tr),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            TextFormField(
              controller: _title,
              textInputAction: TextInputAction.next,
              decoration: _decoration(
                'title'.tr,
                Icons.apps_rounded,
                hint: 'title_hint'.tr,
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'required_field'.tr
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _username,
              textInputAction: TextInputAction.next,
              decoration: _decoration('username'.tr, Icons.person_rounded),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: _decoration('email'.tr, Icons.mail_rounded),
              validator: (value) {
                final v = value?.trim() ?? '';
                if (v.isEmpty) return null;
                final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v);
                return ok ? null : 'invalid_email'.tr;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              obscureText: !_showPassword,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'password'.tr,
                prefixIcon: const Icon(Icons.key_rounded),
                border: const OutlineInputBorder(),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IconButton(
                      tooltip: 'generate_password'.tr,
                      icon: const Icon(Icons.auto_awesome_rounded),
                      onPressed: () => Get.to<void>(
                        () => GeneratorScreen(
                          onUse: (generated) =>
                              setState(() => _password.text = generated),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        _showPassword
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                      ),
                      onPressed: () =>
                          setState(() => _showPassword = !_showPassword),
                    ),
                  ],
                ),
              ),
              validator: (value) =>
                  (value == null || value.isEmpty) ? 'required_field'.tr : null,
            ),
            StrengthMeter(password: _password.text),
            const SizedBox(height: 16),
            Text('category'.tr, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: VaultEntry.categories.map((category) {
                return ChoiceChip(
                  avatar: Icon(
                    categoryIcon(category),
                    size: 18,
                    color: categoryColor(category),
                  ),
                  label: Text(categoryLabel(category)),
                  selected: _category == category,
                  onSelected: (_) => setState(() => _category = category),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('favorite'.tr),
              secondary: const Icon(Icons.star_rounded),
              value: _favorite,
              onChanged: (v) => setState(() => _favorite = v),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('optional_details'.tr),
              children: <Widget>[
                TextFormField(
                  controller: _url,
                  keyboardType: TextInputType.url,
                  decoration: _decoration('website'.tr, Icons.link_rounded),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _note,
                  maxLines: 3,
                  decoration: _decoration('note'.tr, Icons.note_rounded),
                ),
                const SizedBox(height: 8),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save_rounded),
              label: Text('save'.tr),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
