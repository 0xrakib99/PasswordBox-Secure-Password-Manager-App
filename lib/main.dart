import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'controllers/app_controller.dart';
import 'core/crypto_service.dart';
import 'core/translations.dart';
import 'data/vault_repository.dart';
import 'ui/auth_screen.dart';
import 'ui/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  final vaultBox = await Hive.openBox<dynamic>('vault_encrypted');
  final settingsBox = await Hive.openBox<dynamic>('settings');
  final crypto = CryptoService();
  final controller = AppController(
    vaultRepository: VaultRepository(vaultBox, crypto),
    settingsBox: settingsBox,
    secureStore: FlutterSecureStore(),
    biometricService: LocalAuthBiometricService(),
    crypto: crypto,
  );
  Get.put<AppController>(controller, permanent: true);
  runApp(const PasswordBoxApp());
}

class PasswordBoxApp extends StatelessWidget {
  const PasswordBoxApp({super.key});

  ThemeData _theme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF3949AB),
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AppController>();
    return Obx(() {
      final themeMode = controller.themeMode.value;
      final localeCode = controller.localeCode.value;
      return Listener(
        onPointerDown: (_) => controller.userActivity(),
        child: GetMaterialApp(
          title: 'PasswordBox',
          debugShowCheckedModeBanner: false,
          translations: AppTranslations(),
          locale: Locale(localeCode),
          fallbackLocale: const Locale('en'),
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          themeMode: themeMode,
          home: Obx(() {
            final state = controller.lockState.value;
            return switch (state) {
              VaultLockState.loading => const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              ),
              VaultLockState.setup ||
              VaultLockState.locked => const AuthScreen(),
              VaultLockState.unlocked => const HomeShell(),
            };
          }),
        ),
      );
    });
  }
}
