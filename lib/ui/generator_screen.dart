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
        SegmentedButton<GeneratorMode>(
          segments: [
            ButtonSegment(
              value: GeneratorMode.password,
              icon: const Icon(Icons.password_rounded),
              label: Text('mode_password'.tr),
            ),
            ButtonSegment(
              value: GeneratorMode.pin,
              icon: const Icon(Icons.pin_rounded),
              label: Text('mode_pin'.tr),
            ),
            ButtonSegment(
              value: GeneratorMode.passphrase,
              icon: const Icon(Icons.text_fields_rounded),
              label: Text('mode_passphrase'.tr),
            ),
            ButtonSegment(
              value: GeneratorMode.pronounceable,
              icon: const Icon(Icons.record_voice_over_rounded),
              label: Text('mode_pronounceable'.tr),
            ),
          ],
          selected: {_options.mode},
          onSelectionChanged: (selection) => _update(
            _options.copyWith(
              mode: selection.first,
              length: selection.first == GeneratorMode.pin
                  ? 6
                  : (_options.length < 8 ? 16 : _options.length),
            ),
          ),
        ),
        const SizedBox(height: 16),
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
                          await controller.addGeneratorHistory(
                            _password,
                            _options.mode.name,
                          );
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
                    onPressed: () async {
                      await controller.addGeneratorHistory(
                        _password,
                        _options.mode.name,
                      );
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
                if (_options.mode == GeneratorMode.passphrase) ...[
                  Row(
                    children: [
                      Expanded(child: Text('word_count'.tr)),
                      Text(
                        '${_options.wordCount}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Slider(
                    value: _options.wordCount.toDouble(),
                    min: 3,
                    max: 8,
                    divisions: 5,
                    label: '${_options.wordCount}',
                    onChanged: (v) =>
                        _update(_options.copyWith(wordCount: v.round())),
                  ),
                ] else ...[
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
                    min: _options.mode == GeneratorMode.pin ? 4 : 8,
                    max: _options.mode == GeneratorMode.pin ? 12 : 64,
                    divisions: _options.mode == GeneratorMode.pin ? 8 : 56,
                    label: '${_options.length}',
                    onChanged: (value) =>
                        _update(_options.copyWith(length: value.round())),
                  ),
                ],
                if (_options.mode == GeneratorMode.password) ...[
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
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Obx(() {
          final history = controller.generatorHistory.toList();
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'generator_history'.tr,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (history.isNotEmpty)
                        TextButton(
                          onPressed: controller.clearGeneratorHistory,
                          child: Text('clear_history'.tr),
                        ),
                    ],
                  ),
                  if (history.isEmpty) Text('empty_history'.tr),
                  ...history
                      .take(10)
                      .map(
                        (h) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.history_rounded),
                          title: Text(
                            h.value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(h.mode),
                          trailing: IconButton(
                            icon: const Icon(Icons.copy_rounded),
                            onPressed: () async {
                              await controller.copyWithAutoClear(h.value);
                              Get.snackbar('app_name'.tr, 'copied'.tr);
                            },
                          ),
                        ),
                      ),
                ],
              ),
            ),
          );
        }),
      ],
    );
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: Text('generate_password'.tr)),
      body: body,
    );
  }
}
