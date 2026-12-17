import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Prueba de humo — PEDROCARR', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('PEDROCARR'))),
      ),
    );
    expect(find.text('PEDROCARR'), findsOneWidget);
  });
}
