import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_image_probe_app/main.dart';

void main() {
  testWidgets('renders the probe launcher without running native code', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const FlutterImageProbeApp());

    expect(find.text('Flutter Image Probe'), findsWidgets);
    expect(find.text('Run probe suite'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
  });
}
