import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/services/session.dart';
import 'features/chat/presentation/chat_page.dart';
import 'features/onboarding/data/onboarding_prefs.dart';

void main() {
  runApp(const OrquIAdeasApp());
}

class OrquIAdeasApp extends StatelessWidget {
  const OrquIAdeasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OrquIAdeas',
      debugShowCheckedModeBanner: false,
      locale: const Locale('es'),
      supportedLocales: const <Locale>[Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2B6F4C),
          primary: const Color(0xFF2B6F4C),
          secondary: const Color(0xFFCB8C44),
          surface: const Color(0xFFF8F5EF),
        ),
        scaffoldBackgroundColor: const Color(0xFFF8F5EF),
        useMaterial3: true,
      ),
      home: const HomeShell(),
    );
  }
}

/// Decide que pantalla va primero: tutorial o chat. La cuenta ya existe:
/// es el dispositivo.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  bool _loading = true;
  bool _seenOnboarding = false;
  String _deviceId = '';

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final seen = await OnboardingPrefs.hasSeenOnboarding();
    final deviceId = await Session.deviceId();
    if (!mounted) {
      return;
    }
    setState(() {
      _seenOnboarding = seen;
      _deviceId = deviceId;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return ChatPage(
      deviceId: _deviceId,
      mostrarGuia: !_seenOnboarding,
      alVerGuia: OnboardingPrefs.markOnboardingSeen,
    );
  }
}
