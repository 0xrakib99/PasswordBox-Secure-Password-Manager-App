import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import 'widgets.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit(AppController controller, bool isSetup) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _error = null);
    if (isSetup) {
      await controller.setupMasterPassword(_password.text);
    } else {
      final ok = await controller.unlock(_password.text);
      if (!ok && mounted) {
        setState(() => _error = 'wrong_password'.tr);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return Scaffold(
      body: SafeArea(
        child: Obx(() {
          final isSetup = controller.lockState.value == VaultLockState.setup;
          final busy = controller.busy.value;
          final showBiometric =
              !isSetup &&
              controller.biometricEnabled.value &&
              controller.biometricAvailable.value;
          final locale = controller.localeCode.value;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () =>
                          controller.setLocale(locale == 'bn' ? 'en' : 'bn'),
                      icon: const Icon(Icons.language_rounded),
                      label: Text(locale == 'bn' ? 'English' : 'বাংলা'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: <Color>[Color(0xFF3949AB), Color(0xFF7B1FA2)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: const Icon(
                        Icons.lock_rounded,
                        size: 52,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'app_name'.tr,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'tagline'.tr,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 32),
                  Text(
                    isSetup ? 'create_master'.tr : 'unlock_hint'.tr,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (isSetup) ...<Widget>[
                    const SizedBox(height: 6),
                    Text('create_master_hint'.tr),
                  ],
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    obscureText: !_showPassword,
                    autofocus: !isSetup,
                    textInputAction: isSetup
                        ? TextInputAction.next
                        : TextInputAction.done,
                    onChanged: (_) => setState(() {}),
                    onFieldSubmitted: (_) {
                      if (!isSetup) _submit(controller, isSetup);
                    },
                    decoration: InputDecoration(
                      labelText: 'master_password'.tr,
                      prefixIcon: const Icon(Icons.key_rounded),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                        ),
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'required_field'.tr;
                      }
                      if (isSetup && value.length < 8) {
                        return 'master_too_short'.tr;
                      }
                      return null;
                    },
                  ),
                  if (isSetup) StrengthMeter(password: _password.text),
                  if (isSetup) ...<Widget>[
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _confirm,
                      obscureText: !_showPassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(controller, isSetup),
                      decoration: InputDecoration(
                        labelText: 'confirm_password'.tr,
                        prefixIcon: const Icon(Icons.key_rounded),
                        border: const OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value != _password.text) {
                          return 'passwords_do_not_match'.tr;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Card(
                      color: Theme.of(
                        context,
                      ).colorScheme.errorContainer.withValues(alpha: 0.6),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: <Widget>[
                            const Icon(Icons.warning_amber_rounded),
                            const SizedBox(width: 10),
                            Expanded(child: Text('master_warning'.tr)),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: busy ? null : () => _submit(controller, isSetup),
                    icon: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.lock_open_rounded),
                    label: Text(isSetup ? 'create_master'.tr : 'unlock'.tr),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                  if (showBiometric) ...<Widget>[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () => controller.unlockWithBiometric(
                              'biometric_reason'.tr,
                            ),
                      icon: const Icon(Icons.fingerprint_rounded),
                      label: Text('biometric_unlock'.tr),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
