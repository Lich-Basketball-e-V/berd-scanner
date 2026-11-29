import 'package:flutter/material.dart';

import '../api/scanner_api.dart';
import '../config.dart';
import '../widgets/berd_header.dart';
import 'scan_screen.dart';
import 'settings_screen.dart';

class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key, this.requiresCode = true});

  final bool requiresCode;

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  final _codeCtrl = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    final deviceToken = await loadDeviceToken();
    if (deviceToken == null) {
      if (!mounted) return;
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final base = await loadBookingBaseUrl();
      final api = ScannerApi(base);
      final session = await api.session(deviceToken);
      if (session.unlocked) {
        await saveAccessUnlockedUntil(session.unlockedUntil);
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ScanScreen()),
        );
        return;
      }
      if (!session.requiresCode) {
        final out = await api.unlock(deviceToken, '');
        await saveAccessUnlockedUntil(out.unlockedUntil);
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ScanScreen()),
        );
        return;
      }
      final code = _codeCtrl.text.trim();
      if (code.isEmpty) {
        setState(() => _error = 'Bitte Zugangscode eingeben');
        return;
      }
      final out = await api.unlock(deviceToken, code);
      await saveAccessUnlockedUntil(out.unlockedUntil);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ScanScreen()),
      );
    } on ScannerApiException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    if (!widget.requiresCode) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const BerdHeader(showPaired: true),
            const SizedBox(height: 8),
            Text(
              'Zugangscode',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.requiresCode
                  ? 'Vor der Nutzung Zugangscode eingeben — gültig für 12 Stunden, danach erneut.'
                  : 'Freischaltung läuft…',
              style: TextStyle(color: Colors.grey.shade700),
            ),
            if (widget.requiresCode) ...[
              const SizedBox(height: 20),
              TextField(
                controller: _codeCtrl,
                obscureText: true,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Zugangscode',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _unlock(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _unlock,
                child: Text(_busy ? 'Wird geprüft…' : 'Freischalten'),
              ),
            ] else if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _busy ? null : _unlock,
                child: const Text('Erneut versuchen'),
              ),
            ],
            const SizedBox(height: 24),
            TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              },
              child: const Text('Einstellungen'),
            ),
          ],
        ),
      ),
    );
  }
}