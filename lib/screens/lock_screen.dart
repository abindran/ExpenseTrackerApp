import 'package:flutter/material.dart';

import '../services/auth_service.dart';

/// Shown on launch (and after re-lock) when biometrics are available.
/// Automatically triggers the system auth prompt on first build.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.onUnlocked});

  /// Called once authentication succeeds — replaces this screen with the app.
  final VoidCallback onUnlocked;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _trying = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    // Kick off auth as soon as the screen renders.
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryAuth());
  }

  Future<void> _tryAuth() async {
    setState(() {
      _trying = true;
      _failed = false;
    });
    final ok = await AuthService.instance.authenticate();
    if (!mounted) return;
    if (ok) {
      widget.onUnlocked();
    } else {
      setState(() {
        _trying = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🔒', style: TextStyle(fontSize: 64)),
              const SizedBox(height: 24),
              Text(
                'Expense Tracker',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'Authenticate to continue',
                style: TextStyle(color: Colors.grey[500]),
              ),
              const SizedBox(height: 40),
              if (_trying)
                const CircularProgressIndicator()
              else
                FilledButton.icon(
                  onPressed: _tryAuth,
                  icon: const Icon(Icons.fingerprint),
                  label: Text(_failed ? 'Try Again' : 'Unlock'),
                ),
              if (_failed) ...[
                const SizedBox(height: 16),
                Text(
                  'Authentication failed. Please try again.',
                  style: TextStyle(color: Colors.red[400], fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
