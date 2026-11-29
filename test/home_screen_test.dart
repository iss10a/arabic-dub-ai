import 'package:arabic_dub_ai/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home explains that dubbing needs a configured server', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(textDirection: TextDirection.rtl, child: HomeScreen()),
    ));

    expect(find.text('تنزيل الفيديو إلى الصور'), findsOneWidget);
    expect(find.text('الدبلجة تحتاج ربط خادم المعالجة'), findsOneWidget);
    final dubbingButton = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'الدبلجة تحتاج ربط خادم المعالجة'),
    );
    expect(dubbingButton.onPressed, isNull);
  });
}
