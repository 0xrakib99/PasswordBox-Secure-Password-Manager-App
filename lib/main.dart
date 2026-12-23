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

  ThemeData _theme(Brightness brightness, int seed) {
    final scheme = ColorScheme.fromSeed(
      seedColor: Color(seed),
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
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
      final seed = controller.themeSeed.value;
      return Listener(
        onPointerDown: (_) => controller.userActivity(),
        child: GetMaterialApp(
          title: 'PasswordBox',
          debugShowCheckedModeBanner: false,
          translations: AppTranslations(),
          locale: Locale(localeCode),
          fallbackLocale: const Locale('en'),
          theme: _theme(Brightness.light, seed),
          darkTheme: _theme(Brightness.dark, seed),
          themeMode: themeMode,
          home: Obx(() {
            final state = controller.lockState.value;
            return switch (state) {
              VaultLockState.loading => const _SplashScreen(),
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

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [scheme.primary, scheme.tertiary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.8, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_rounded, size: 88, color: Colors.white),
                SizedBox(height: 16),
                Text(
                  'PasswordBox',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Premium • Offline-first • Encrypted',
                  style: TextStyle(color: Colors.white70),
                ),
                SizedBox(height: 28),
                CircularProgressIndicator(color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
