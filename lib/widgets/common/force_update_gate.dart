import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/version_service.dart';
import '../../theme/colors.dart';
import '../../theme/js.dart';

/// Wraps the whole app. When admins have set a newer version than this app, the app is replaced by an
/// "Update available" screen that cannot be closed; its button opens the store. Checked at start-up and
/// when the app comes back to the front (at most every 15 minutes).
class ForceUpdateGate extends StatefulWidget {
  final Widget child;
  final Future<UpdateInfo?> Function()? check; // for tests
  const ForceUpdateGate({super.key, required this.child, this.check});

  @override
  State<ForceUpdateGate> createState() => _ForceUpdateGateState();
}

class _ForceUpdateGateState extends State<ForceUpdateGate> with WidgetsBindingObserver {
  static const _every = Duration(minutes: 15);
  UpdateInfo? _update;
  DateTime? _lastCheck;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Someone who is stuck on the update screen may have just updated: always check then.
    if (_update != null || _lastCheck == null || DateTime.now().difference(_lastCheck!) >= _every) _check();
  }

  Future<void> _check() async {
    if (_checking) return;
    _checking = true;
    _lastCheck = DateTime.now();
    try {
      final update = await (widget.check ?? VersionService.instance.requiredUpdate)();
      if (mounted) setState(() => _update = update);
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = _update;
    if (update == null) return widget.child;
    return UpdateRequiredScreen(update: update);
  }
}

class UpdateRequiredScreen extends StatelessWidget {
  final UpdateInfo update;
  const UpdateRequiredScreen({super.key, required this.update});

  Future<void> _openStore(BuildContext context) async {
    final uri = Uri.tryParse(update.storeUrl);
    final opened =
        uri != null && update.storeUrl.isNotEmpty && await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please open the Play Store and update Abhyasi Matrimony.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
            child: Column(
              children: [
                const Spacer(flex: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: Image.asset('assets/images/brand/am_icon.png', width: 112, height: 112),
                ),
                const SizedBox(height: 30),
                const Text(
                  'Update available',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Js.ink),
                ),
                const SizedBox(height: 12),
                const Text(
                  'A new version of Abhyasi Matrimony is available. Please update to continue.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, height: 1.45, color: Js.text),
                ),
                const SizedBox(height: 10),
                Text(
                  'Version ${update.latest}',
                  style: const TextStyle(fontSize: 13.5, color: Js.muted),
                ),
                const Spacer(flex: 4),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    key: const Key('update-now'),
                    onPressed: () => _openStore(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Update now', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
