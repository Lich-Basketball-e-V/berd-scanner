import 'package:flutter/material.dart';

import '../api/scanner_api.dart';
import '../config.dart';
import 'pair_screen.dart';
import 'scan_screen.dart';
import 'unlock_screen.dart';

class HomeGate extends StatefulWidget {
  const HomeGate({super.key});

  @override
  State<HomeGate> createState() => _HomeGateState();
}

class _HomeGateState extends State<HomeGate> {
  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final token = await loadDeviceToken();
    if (!mounted) return;
    if (token == null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const PairScreen()),
      );
      return;
    }

    final localUntil = await loadAccessUnlockedUntil();
    if (localUntil != null && localUntil.isAfter(DateTime.now())) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ScanScreen()),
      );
      return;
    }

    try {
      final base = await loadBookingBaseUrl();
      final session = await ScannerApi(base).session(token);
      if (!mounted) return;
      if (session.unlocked) {
        await saveAccessUnlockedUntil(session.unlockedUntil);
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ScanScreen()),
        );
        return;
      }
      await clearAccessSession();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => UnlockScreen(requiresCode: session.requiresCode),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      if (localUntil != null && localUntil.isAfter(DateTime.now())) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ScanScreen()),
        );
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const UnlockScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}