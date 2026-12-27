import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/app_config.dart';
import 'models/app_user.dart';
import 'screens/admin/admin_home.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/splash_screen.dart';
import 'screens/auth/welcome_screen.dart';
import 'screens/collector/collector_home.dart';
import 'screens/seller/seller_home.dart';
import 'services/auth_service.dart';
import 'services/material_service.dart';
import 'services/prefs_service.dart';
import 'services/realtime_service.dart';
import 'services/supabase_service.dart';
import 'theme/app_theme.dart';
import 'widgets/state_views.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Connect to Supabase (set the URL and key in lib/config/app_config.dart).
  await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabaseAnonKey);
  // Light or dark: the saved choice, otherwise dark.
  final saved = await PrefsService.darkMode();
  AppColors.dark = saved ?? true; // dark mode is the default
  ThemeController.isDark.value = AppColors.dark;
  runApp(const KabadiyaApp());
  // Materials list (new ones added by the admin), loaded after the app is on screen so it
  // never waits for the internet. The built-in list is used if this fails or takes too long.
  MaterialService.load().timeout(const Duration(seconds: 10)).catchError((_) {});
}

class KabadiyaApp extends StatelessWidget {
  const KabadiyaApp({super.key});

  @override
  Widget build(BuildContext context) {
    // builds the app again with the new colours when dark mode is switched
    return ValueListenableBuilder<bool>(
      valueListenable: ThemeController.isDark,
      builder: (context, isDark, _) => _app(),
    );
  }

  Widget _app() {
    return MaterialApp(
      title: 'Kabadiya',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeAnimationDuration: Duration.zero,
      // Big phones often use a large system font. Keep it readable but stop it from breaking the layout.
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: media.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.15)),
          child: child!,
        );
      },
      home: const AuthGate(),
    );
  }
}

// Decides which screen to show: welcome / login / the home of the user's role.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _subscription;
  bool _loading = true;
  bool _seenWelcome = true;
  bool _splashDone = false; // the logo stays at least 1.5 seconds
  bool _seenTutorial = true; // role tutorial after the first sign-in
  bool _firstLoadDone = false; // the splash covers only the very first load
  String? _error;
  AppUser? _user;

  @override
  void initState() {
    super.initState();
    Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _splashDone = true);
    });
    _start();
    RealtimeService.changes.addListener(_onDataChanged);
    // Runs again whenever the user logs in or out.
    _subscription = db.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedIn || data.event == AuthChangeEvent.signedOut) {
        _loadProfile();
      }
    });
  }

  Future<void> _start() async {
    _seenWelcome = await PrefsService.seenWelcome();
    await _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await AuthService.currentProfile();
      final seenTutorial = user == null || user.isAdmin ? true : await PrefsService.seenTutorial(user.id);
      if (!mounted) return;
      setState(() {
        _user = user;
        _seenTutorial = seenTutorial;
        _loading = false;
        _firstLoadDone = true;
      });
      if (user == null) {
        await RealtimeService.stop();
      } else {
        RealtimeService.start(); // live updates while logged in
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorText(e);
        _loading = false;
        _firstLoadDone = true;
      });
    }
  }

  // Admin approved or rejected this account: show it at once (no "Check again" needed).
  bool _checkingProfile = false;

  Future<void> _onDataChanged() async {
    final current = _user;
    if (current == null || _loading || _checkingProfile) return;
    _checkingProfile = true;
    try {
      final fresh = await AuthService.currentProfile();
      if (!mounted || fresh == null) return;
      if (fresh.verificationStatus != current.verificationStatus || fresh.role != current.role) {
        setState(() => _user = fresh);
      }
    } catch (_) {
      // a failed background check is ignored; the next change tries again
    }
    _checkingProfile = false;
  }

  @override
  void dispose() {
    RealtimeService.changes.removeListener(_onDataChanged);
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // a soft fade between splash, tutorial, login and home
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      child: _screen(),
    );
  }

  Widget _screen() {
    if (!_splashDone || !_firstLoadDone) {
      return const SplashScreen(key: ValueKey('splash'));
    }
    if (_loading) {
      return const Scaffold(key: ValueKey('loading'), body: LoadingView());
    }
    if (_error != null) {
      return Scaffold(
        key: const ValueKey('error'),
        appBar: AppBar(
          title: const Text('Kabadiya'),
          actions: [
            TextButton(
              onPressed: () => db.auth.signOut(),
              child: const Text('Log out'),
            ),
          ],
        ),
        body: ErrorView(message: _error!, onRetry: _loadProfile),
      );
    }
    final user = _user;
    if (user == null) {
      if (!_seenWelcome) {
        return WelcomeScreen(
          key: const ValueKey('welcome'),
          onDone: () async {
            await PrefsService.setSeenWelcome();
            if (mounted) setState(() => _seenWelcome = true);
          },
        );
      }
      return const LoginScreen(key: ValueKey('login'));
    }
    if (!_seenTutorial) {
      return WelcomeScreen(
        key: ValueKey('tutorial${user.id}'),
        role: user.role,
        onDone: () async {
          await PrefsService.setSeenTutorial(user.id);
          if (mounted) setState(() => _seenTutorial = true);
        },
      );
    }
    if (user.isAdmin) return AdminHome(key: ValueKey('admin${user.id}'), user: user);
    if (user.isCollector) return CollectorHome(key: ValueKey('collector${user.id}'), user: user, onProfileChanged: _loadProfile);
    return SellerHome(key: ValueKey('seller${user.id}'), user: user, onProfileChanged: _loadProfile);
  }
}
