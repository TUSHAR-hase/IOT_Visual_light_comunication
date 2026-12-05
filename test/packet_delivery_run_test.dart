import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vlc_receiver/models/packet_delivery_run.dart';
import 'package:vlc_receiver/providers/detection_provider.dart';
import 'package:vlc_receiver/screens/detection_screen.dart';

class _LiveReceiver extends DetectionProvider {
  @override
  bool get isDetecting => true;

  @override
  int get frames => 1;

  @override
  Future<void> openCamera() async {}
}

void main() {
  test(
    'uses the transmitted total, including packets the receiver never saw',
    () {
      var run = const PacketDeliveryRun.started();
      for (var i = 0; i < 8; i++) {
        run = run.recordVerified();
      }

      expect(run.verified, 8);
      expect(run.withTotalSent(10).deliveryRate, isNull);
      run = run.stop();
      expect(run.recordVerified().verified, 8);
      expect(run.withTotalSent(7).deliveryRate, isNull);
      expect(run.withTotalSent(10).deliveryRate, 80);
    },
  );

  test('a run with no reception can report zero percent', () {
    final run = const PacketDeliveryRun.started().stop();
    expect(run.withTotalSent(0).deliveryRate, isNull);
    expect(run.withTotalSent(10).deliveryRate, 0);
    expect(const PacketDeliveryRun.started().verified, 0);
  });

  testWidgets('the receiver card saves and displays the transmitted total', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final receiver = _LiveReceiver();
    addTearDown(receiver.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<DetectionProvider>.value(
        value: receiver,
        child: const MaterialApp(home: DetectionScreen()),
      ),
    );
    await tester.pump();
    final start = find.text('Start test');
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pump();
    final stop = find.text('Stop test');
    await tester.ensureVisible(stop);
    await tester.tap(stop);
    await tester.pump();
    final field = find.byType(TextField);
    await tester.ensureVisible(field);
    await tester.enterText(field, '0');
    final apply = find.text('Apply');
    await tester.ensureVisible(apply);
    await tester.tap(apply);
    await tester.pump();
    expect(receiver.deliveryRun.totalSent, isNull);
    await tester.enterText(field, '10');
    await tester.tap(apply);
    await tester.pump();
    expect(
      find.byWidgetPredicate((widget) => widget is Text && widget.data == '10'),
      findsOneWidget,
    );
    expect(find.text('0.0%'), findsOneWidget);
    expect(receiver.deliveryRun.totalSent, 10);
  });
}
