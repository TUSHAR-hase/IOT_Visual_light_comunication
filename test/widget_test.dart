import 'package:flutter_test/flutter_test.dart';
import 'package:vlc_receiver/main.dart';

void main() {
  testWidgets('VLC Receiver smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const VlcReceiverApp());
    expect(find.text('VLC Receiver'), findsWidgets);
  });
}
