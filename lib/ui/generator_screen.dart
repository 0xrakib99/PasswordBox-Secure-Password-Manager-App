import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../core/password_generator.dart';
import 'widgets.dart';

class GeneratorScreen extends StatefulWidget {
  const GeneratorScreen({super.key, this.onUse, this.embedded = false});

  /// When opened from the entry form, shows a "use this password" button.
  final ValueChanged<String>? onUse;

  /// True when shown as a bottom-nav tab (no own AppBar).
  final bool embedded;

  @override
  State<GeneratorScreen> createState() => _GeneratorScreenState();
}

class _GeneratorScreenState extends State<GeneratorScreen> {
  final PasswordGenerator _generator = PasswordGenerator();
  GeneratorOptions _options = const GeneratorOptions();
  String _password = '';

  @override
  void initState() {
    super.initState();
    _regenerate();
  }

  void _regenerate() {
    setState(() => _password = _generator.generate(_options));
  }

  void _update(GeneratorOptions options) {
    _options = options;
    _regenerate();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    final body = ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SelectableText(
                  _password,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
                StrengthMeter(password: _password),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _regenerate,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text('regenerate'.tr),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          await controller.copyWithAutoClear(_password);
                          Get.snackbar('app_name'.tr, 'copied'.tr);
                        },
                        icon: const Icon(Icons.copy_rounded),
                        label: Text('copy'.tr),
                      ),
                    ),
                  ],
                ),
                if (widget.onUse != null) ...<Widget>[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () {
                      widget.onUse!(_password);
                      Get.back<void>();
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: Text('use_password'.tr),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(child: Text('length'.tr)),
                    Text(
                      '${_options.length}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Slider(
                  value: _options.length.toDouble(),
                  min: 8,
                  max: 64,
                  divisions: 56,
                  label: '${_options.length}',
                  onChanged: (value) =>
                      _update(_options.copyWith(length: value.round())),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('uppercase'.tr),
                  value: _options.uppercase,
                  onChanged: (v) => _update(_options.copyWith(uppercase: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('lowercase'.tr),
                  value: _options.lowercase,
                  onChanged: (v) => _update(_options.copyWith(lowercase: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('digits'.tr),
                  value: _options.digits,
                  onChanged: (v) => _update(_options.copyWith(digits: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('symbols'.tr),
                  value: _options.symbols,
                  onChanged: (v) => _update(_options.copyWith(symbols: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('exclude_ambiguous'.tr),
                  value: _options.excludeAmbiguous,
                  onChanged: (v) =>
                      _update(_options.copyWith(excludeAmbiguous: v)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: Text('generate_password'.tr)),
      body: body,
    );
  }
}
