import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl_standalone.dart';

import 'providers/providers.dart';
import 'screens/home_screen.dart';
import 'screens/lock_screen.dart';
import 'screens/sign_in_screen.dart';
import 'services/auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await findSystemLocale();
  runApp(
    const ProviderScope(
      child: ExpenseTrackerApp(),
    ),
  );
}

class ExpenseTrackerApp extends StatelessWidget {
  const ExpenseTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Expense Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A1A2E),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          scrolledUnderElevation: 0,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          elevation: 2,
        ),
      ),
      home: const _AuthGate(),
    );
  }
}

/// Gates access through three layers in order:
///   1. Clerk sign-in  (network identity)
///   2. Biometric lock (device security — optional)
///   3. HomeScreen     (the app)
class _AuthGate extends ConsumerStatefulWidget {
  const _AuthGate();

  @override
  ConsumerState<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<_AuthGate>
    with WidgetsBindingObserver {
  /// True once the user has passed the biometric check for this session.
  bool _biometricUnlocked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkBiometric();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Re-check biometric after the app returns from background.
      AuthService.instance.authenticateIfNeeded().then((ok) {
        if (mounted) setState(() => _biometricUnlocked = ok);
      });
    }
  }

  Future<void> _checkBiometric() async {
    final available = await AuthService.instance.isBiometricAvailable();
    if (!available) {
      setState(() => _biometricUnlocked = true);
    }
    // If biometrics are available, _biometricUnlocked stays false until
    // LockScreen calls onUnlocked.
  }

  @override
  Widget build(BuildContext context) {
    final authAsync = ref.watch(clerkAuthProvider);

    return authAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => const SignInScreen(),
      data: (authState) {
        if (authState == AuthState.signedOut) {
          return const SignInScreen();
        }
        // Signed in — apply biometric gate if needed.
        if (!_biometricUnlocked) {
          return LockScreen(
            onUnlocked: () => setState(() => _biometricUnlocked = true),
          );
        }
        return const HomeScreen();
      },
    );
  }
}
