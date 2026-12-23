import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/app_controller.dart';
import '../data/secure_item.dart';
import 'widgets.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: SegmentedButton<int>(
            segments: [
              ButtonSegment(
                value: 0,
                icon: const Icon(Icons.note_alt_rounded),
                label: Text('secure_notes'.tr),
              ),
              ButtonSegment(
                value: 1,
                icon: const Icon(Icons.credit_card_rounded),
                label: Text('bank_cards'.tr),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
        ),
        Expanded(child: _tab == 0 ? _notes(controller) : _cards(controller)),
      ],
    );
  }

  Widget _notes(AppController c) => Obx(() {
    final notes = c.notes.toList();
    if (notes.isEmpty) {
      return EmptyState(
        icon: Icons.note_alt_outlined,
        title: 'empty_notes'.tr,
        actionLabel: 'add_note'.tr,
        onAction: () => _noteForm(c),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: notes.length,
      itemBuilder: (context, i) {
        final n = notes[i];
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: ListTile(
            leading: const CircleAvatar(
              child: Icon(Icons.sticky_note_2_rounded),
            ),
            title: Text(
              n.title,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              n.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              icon: Icon(
                n.favorite ? Icons.star_rounded : Icons.star_border_rounded,
                color: n.favorite ? Colors.amber.shade700 : null,
              ),
              onPressed: () => c.saveNote(
                n.copyWith(
                  favorite: !n.favorite,
                  updatedAt: DateTime.now().millisecondsSinceEpoch,
                ),
              ),
            ),
            onTap: () => _noteForm(c, existing: n),
          ),
        );
      },
    );
  });
  Widget _cards(AppController c) => Obx(() {
    final cards = c.cards.toList();
    if (cards.isEmpty) {
      return EmptyState(
        icon: Icons.credit_card_off_rounded,
        title: 'empty_cards'.tr,
        actionLabel: 'add_card'.tr,
        onAction: () => _cardForm(c),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: cards.length,
      itemBuilder: (context, i) {
        final card = cards[i];
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              colors: [
                Theme.of(context).colorScheme.primary,
                Theme.of(context).colorScheme.tertiary,
              ],
            ),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(18),
            leading: const Icon(
              Icons.credit_card_rounded,
              color: Colors.white,
              size: 34,
            ),
            title: Text(
              card.title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Text(
              '•••• •••• •••• ${card.last4}\n${card.cardholder}  •  ${card.expiry}',
              style: const TextStyle(color: Colors.white70),
            ),
            trailing: IconButton(
              icon: const Icon(Icons.copy_rounded, color: Colors.white),
              onPressed: () async {
                await c.copyWithAutoClear(card.number);
                Get.snackbar('app_name'.tr, 'copied'.tr);
              },
            ),
            onTap: () => _cardForm(c, existing: card),
          ),
        );
      },
    );
  });
  Future<void> _noteForm(AppController c, {SecureNote? existing}) async {
    final title = TextEditingController(text: existing?.title ?? '');
    final body = TextEditingController(text: existing?.body ?? '');
    final form = GlobalKey<FormState>();
    await Get.bottomSheet<void>(
      SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(Get.context!).viewInsets.bottom + 16,
          ),
          child: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    existing == null ? 'add_note'.tr : 'edit_note'.tr,
                    style: Get.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: title,
                    decoration: InputDecoration(
                      labelText: 'note_title'.tr,
                      border: const OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'required_field'.tr
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: body,
                    maxLines: 6,
                    decoration: InputDecoration(
                      labelText: 'note_body'.tr,
                      border: const OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'required_field'.tr
                        : null,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () async {
                      if (!(form.currentState?.validate() ?? false)) return;
                      final now = DateTime.now().millisecondsSinceEpoch;
                      await c.saveNote(
                        SecureNote(
                          id: existing?.id ?? '$now',
                          title: title.text.trim(),
                          body: body.text.trim(),
                          favorite: existing?.favorite ?? false,
                          createdAt: existing?.createdAt ?? now,
                          updatedAt: now,
                        ),
                      );
                      Get.back<void>();
                      Get.snackbar('app_name'.tr, 'saved'.tr);
                    },
                    child: Text('save'.tr),
                  ),
                  if (existing != null)
                    TextButton.icon(
                      onPressed: () async {
                        await c.deleteNote(existing.id);
                        Get.back<void>();
                        Get.snackbar('app_name'.tr, 'deleted'.tr);
                      },
                      icon: const Icon(Icons.delete_rounded),
                      label: Text('delete'.tr),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      backgroundColor: Get.theme.scaffoldBackgroundColor,
      isScrollControlled: true,
    );
  }

  Future<void> _cardForm(AppController c, {BankCard? existing}) async {
    final title = TextEditingController(text: existing?.title ?? '');
    final holder = TextEditingController(text: existing?.cardholder ?? '');
    final number = TextEditingController(text: existing?.number ?? '');
    final expiry = TextEditingController(text: existing?.expiry ?? '');
    final cvv = TextEditingController(text: existing?.cvv ?? '');
    final pin = TextEditingController(text: existing?.pin ?? '');
    final form = GlobalKey<FormState>();
    Widget field(
      TextEditingController ctl,
      String label, {
      bool obscure = false,
      TextInputType? keyboard,
      String? Function(String?)? validator,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: ctl,
        obscureText: obscure,
        keyboardType: keyboard,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator:
            validator ??
            ((v) =>
                (v == null || v.trim().isEmpty) ? 'required_field'.tr : null),
      ),
    );
    await Get.bottomSheet<void>(
      SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(Get.context!).viewInsets.bottom + 16,
          ),
          child: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    existing == null ? 'add_card'.tr : 'edit_card'.tr,
                    style: Get.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  field(title, 'card_name'.tr),
                  field(holder, 'cardholder'.tr),
                  field(
                    number,
                    'card_number'.tr,
                    keyboard: TextInputType.number,
                    validator: (v) {
                      final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                      return d.length < 12 || d.length > 19
                          ? 'invalid_card'.tr
                          : null;
                    },
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: field(
                          expiry,
                          'card_expiry'.tr,
                          keyboard: TextInputType.datetime,
                          validator: (v) =>
                              RegExp(
                                r'^(0[1-9]|1[0-2])/\d{2}$',
                              ).hasMatch(v ?? '')
                              ? null
                              : 'invalid_expiry'.tr,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: field(
                          cvv,
                          'card_cvv'.tr,
                          obscure: true,
                          keyboard: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  field(
                    pin,
                    'card_pin'.tr,
                    obscure: true,
                    keyboard: TextInputType.number,
                    validator: (_) => null,
                  ),
                  FilledButton(
                    onPressed: () async {
                      if (!(form.currentState?.validate() ?? false)) return;
                      final now = DateTime.now().millisecondsSinceEpoch;
                      await c.saveCard(
                        BankCard(
                          id: existing?.id ?? '$now',
                          title: title.text.trim(),
                          cardholder: holder.text.trim(),
                          number: number.text
                              .replaceAll(RegExp(r'\s'), '')
                              .trim(),
                          expiry: expiry.text.trim(),
                          cvv: cvv.text.trim(),
                          pin: pin.text.trim(),
                          favorite: existing?.favorite ?? false,
                          createdAt: existing?.createdAt ?? now,
                          updatedAt: now,
                        ),
                      );
                      Get.back<void>();
                      Get.snackbar('app_name'.tr, 'saved'.tr);
                    },
                    child: Text('save'.tr),
                  ),
                  if (existing != null)
                    TextButton.icon(
                      onPressed: () async {
                        await c.deleteCard(existing.id);
                        Get.back<void>();
                        Get.snackbar('app_name'.tr, 'deleted'.tr);
                      },
                      icon: const Icon(Icons.delete_rounded),
                      label: Text('delete'.tr),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      backgroundColor: Get.theme.scaffoldBackgroundColor,
      isScrollControlled: true,
    );
  }
}
