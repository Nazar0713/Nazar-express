import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nazar_express_mobile/main.dart';
import 'package:nazar_express_mobile/map_page.dart';

void main() {
  testWidgets('shows setup instructions when Supabase is not configured',
      (WidgetTester tester) async {
    await tester.pumpWidget(const NazarExpressApp(configured: false));

    expect(
      find.textContaining('Supabase sozlamalari topilmadi'),
      findsOneWidget,
    );
  });

  testWidgets('map screen displays branded Qarshi header and map controls',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: MapPage()),
    );
    await tester.pump();

    expect(find.text('Nazar Express xaritasi'), findsOneWidget);
    expect(find.text('Boshlang‘ich hudud: Qarshi'), findsOneWidget);
    expect(find.text('Qarshi'), findsOneWidget);
    expect(find.byTooltip('Kattalashtirish'), findsOneWidget);
    expect(find.byTooltip('Kichraytirish'), findsOneWidget);
    expect(
      find.byTooltip('Xaritani boshlang‘ich holatga qaytarish'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Kattalashtirish'));
    await tester.pump();
    await tester.tap(
      find.byTooltip('Xaritani boshlang‘ich holatga qaytarish'),
    );
    await tester.pump();
  });
}
