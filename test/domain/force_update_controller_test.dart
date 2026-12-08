import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nust/app/controllers/force_update_controller.dart';
import 'package:nust/app/modules/widgets/force_update_gate.dart';

class FakeSource implements MinimumBuildSource {
  FakeSource({this.saved = 0, this.remote = 0, this.offline = false});
  int saved, remote;
  bool offline;
  final updates = StreamController<void>.broadcast();

  @override
  Future<int> cached() async => saved;
  @override
  Future<int> fetch() async {
    if (offline) throw StateError('offline');
    return saved = remote;
  }

  @override
  Stream<void> get changes => updates.stream;
}

ForceUpdateController controllerFor(FakeSource source) => ForceUpdateController(
    source: source, currentBuild: () async => 42, supported: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('only builds below the minimum are blocked', () async {
    for (final entry in {0: false, 42: false, 43: true}.entries) {
      final controller = controllerFor(FakeSource(remote: entry.key));
      await controller.start();
      expect(controller.updateRequired.value, entry.value);
      controller.onClose();
    }
  });

  test('offline keeps the last received requirement', () async {
    final blocked = controllerFor(FakeSource(saved: 43, offline: true));
    await blocked.start();
    expect(blocked.updateRequired.value, isTrue);
    final fresh = controllerFor(FakeSource(offline: true));
    await fresh.start();
    expect(fresh.updateRequired.value, isFalse);
  });

  testWidgets('a live change blocks the open app and can be lifted',
      (tester) async {
    final source = FakeSource();
    final controller = controllerFor(source);
    await controller.start();
    await tester.pumpWidget(MaterialApp(
        builder: (_, child) =>
            ForceUpdateGate(controller: controller, child: child!),
        home: const Text('Home')));
    expect(find.text('Home'), findsOneWidget);
    source.saved = 43;
    source.updates.add(null);
    await tester.pumpAndSettle();
    expect(find.text('Update required'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
    expect(find.text('Later'), findsNothing);
    source.saved = 0;
    source.updates.add(null);
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    controller.onClose();
  });
}
