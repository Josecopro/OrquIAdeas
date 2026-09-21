import 'package:flutter/material.dart';

import 'core/services/session.dart';
import 'features/chat/presentation/chat_page.dart';
import 'features/onboarding/data/onboarding_prefs.dart';
import 'features/onboarding/presentation/onboarding_page.dart';

void main() {
  runApp(const OrquIAdeasApp());
}

class OrquIAdeasApp extends StatelessWidget {
  const OrquIAdeasApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OrquIAdeas',
      debugShowCheckedModeBanner: false,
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
  const HomeShell({Key? key}) : super(key: key);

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

    if (!_seenOnboarding) {
      return OnboardingPage(
        onDone: () => setState(() => _seenOnboarding = true),
      );
    }

    return ChatPage(deviceId: _deviceId);
  }
}
