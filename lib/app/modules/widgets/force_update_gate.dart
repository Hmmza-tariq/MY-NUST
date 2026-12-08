import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../controllers/force_update_controller.dart';

/// Sits above the navigator, so no route, dialog or shortcut gets past it.
class ForceUpdateGate extends StatelessWidget {
  const ForceUpdateGate(
      {super.key, required this.controller, required this.child});

  final ForceUpdateController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) => Obx(() {
        final blocked = controller.updateRequired.value;
        return Stack(
          children: [
            // Kept mounted so lifting the requirement restores the app as it was.
            Offstage(offstage: blocked, child: child),
            if (blocked) const Positioned.fill(child: ForceUpdateScreen()),
          ],
        );
      });
}

class ForceUpdateScreen extends StatefulWidget {
  const ForceUpdateScreen({super.key});

  @override
  State<ForceUpdateScreen> createState() => _ForceUpdateScreenState();
}

class _ForceUpdateScreenState extends State<ForceUpdateScreen> {
  bool _failed = false;

  Future<void> _openStore() async {
    var opened = false;
    try {
      opened = await launchUrl(
          Uri.https('play.google.com', '/store/apps/details',
              {'id': 'com.hexagone.mynust'}),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (mounted) setState(() => _failed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.system_update_alt_rounded,
                    size: 56, color: theme.colorScheme.primary),
                const SizedBox(height: 20),
                Text('Update required',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall),
                const SizedBox(height: 10),
                const Text(
                  'This version of My NUST no longer works properly. Update from Google Play to continue.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton(
                    onPressed: _openStore, child: const Text('Update now')),
                if (_failed)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                        'Could not open Google Play. Open it and search My NUST.',
                        textAlign: TextAlign.center),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
