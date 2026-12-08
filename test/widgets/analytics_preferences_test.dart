import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nust/app/services/analytics_service.dart';
import 'package:nust/app/modules/widgets/analytics_consent_dialog.dart';
import 'package:nust/app/modules/widgets/app_update_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/analytics_service_test.dart' show RecordingAnalytics;

void main() {
  late RecordingAnalytics backend;
  late AnalyticsService service;
  Future<void> initializeService() async {
    SharedPreferences.setMockInitialValues({});
    backend = RecordingAnalytics();
    service = AnalyticsService(backend: backend);
    await service.initialize();
  }

  Future<void> prompt(WidgetTester tester, {bool accessible = false}) async {
    await initializeService();
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(accessibleNavigation: accessible),
            child: child!),
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () =>
                        showAnalyticsConsent(context, service: service),
                    child: const Text('Ask'))))));
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
  }

  testWidgets('analytics is on while the notice waits', (tester) async {
    await prompt(tester);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Usage analytics is on'), findsOneWidget);
    expect(service.enabled.value, true);
    expect(service.needsConsent, true);
  });
  testWidgets('OK keeps it on and is remembered', (tester) async {
    await prompt(tester);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(service.enabled.value, true);
    expect(service.needsConsent, false);
  });
  testWidgets('turn off is remembered across launches', (tester) async {
    await prompt(tester);
    await tester.tap(find.text('Turn off'));
    await tester.pumpAndSettle();
    final next = AnalyticsService(backend: backend);
    await next.initialize();
    expect(next.enabled.value, false);
  });
  for (final brightness in Brightness.values) {
    testWidgets(
        'compact cards and details fit narrow large-text layout in $brightness',
        (tester) async {
      await initializeService();
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData(brightness: brightness),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!),
          home: Scaffold(
              body: SingleChildScrollView(
                  child: Column(children: [
            AnalyticsPreferenceTile(service: service),
            AppUpdateTile(
                checking: false,
                available: false,
                status: 'Checks on launch',
                onCheck: () {}),
          ])))));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Usage analytics'));
      await tester.pumpAndSettle();
      expect(find.text('What is shared with Google Firebase'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    });
  }
}
