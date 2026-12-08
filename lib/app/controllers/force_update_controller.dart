import 'dart:async';
import 'dart:io';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Where the minimum build comes from; faked in tests.
abstract class MinimumBuildSource {
  /// The last activated value, available offline. Zero means no minimum.
  Future<int> cached();
  Future<int> fetch();
  Stream<void> get changes;
}

class RemoteConfigMinimumBuildSource implements MinimumBuildSource {
  static const key = 'min_supported_build';
  FirebaseRemoteConfig get _config => FirebaseRemoteConfig.instance;

  @override
  Future<int> cached() async {
    await _config.setConfigSettings(RemoteConfigSettings(
      fetchTimeout: const Duration(seconds: 10),
      minimumFetchInterval: const Duration(hours: 1),
    ));
    await _config.setDefaults(const {key: 0});
    return _config.getInt(key);
  }

  @override
  Future<int> fetch() async {
    await _config.fetchAndActivate();
    return _config.getInt(key);
  }

  @override
  Stream<void> get changes =>
      _config.onConfigUpdated.asyncMap((_) => _config.activate());
}

/// Blocks builds older than the Remote Config minimum. A student who has never
/// reached Remote Config is not blocked; a received minimum also holds offline.
class ForceUpdateController extends GetxController with WidgetsBindingObserver {
  ForceUpdateController({
    MinimumBuildSource? source,
    Future<int> Function()? currentBuild,
    bool? supported,
  })  : _source = source ?? RemoteConfigMinimumBuildSource(),
        _currentBuild = currentBuild ?? _installedBuild,
        // Only Google Play is published, so only Android can be sent to update.
        _supported = supported ?? Platform.isAndroid;

  final MinimumBuildSource _source;
  final Future<int> Function() _currentBuild;
  final bool _supported;
  final updateRequired = false.obs;
  StreamSubscription<void>? _changes;
  int _build = 0;

  static Future<int> _installedBuild() async =>
      int.parse((await PackageInfo.fromPlatform()).buildNumber);

  Future<void> start() async {
    if (!_supported) return;
    WidgetsBinding.instance.addObserver(this);
    try {
      _build = await _currentBuild();
      _apply(await _source.cached());
      _changes = _source.changes.listen(
        (_) async => _apply(await _source.cached()),
        onError: (_) {},
      );
    } catch (_) {
      debugPrint('Update requirement unavailable.');
    }
    await refreshRequirement();
  }

  Future<void> refreshRequirement() async {
    if (!_supported || _build == 0) return;
    try {
      _apply(await _source.fetch());
    } catch (_) {
      debugPrint('Update requirement not refreshed.');
    }
  }

  void _apply(int minimum) => updateRequired.value = _build < minimum;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshRequirement();
  }

  @override
  void onClose() {
    _changes?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }
}
