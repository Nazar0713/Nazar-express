import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nazar_express_mobile/main.dart';

void main() {
  testWidgets('shows setup instructions when Supabase is not configured',
      (WidgetTester tester) async {
    await tester.pumpWidget(const NazarExpressApp(configured: false));

    expect(
      find.textContaining('Supabase sozlamalari topilmadi'),
      findsOneWidget,
    );
  });
}

  testWidgets('customer and courier entry choices are separate and selectable',
      (WidgetTester tester) async {
    bool? selectedCourierMode;

    await tester.pumpWidget(
      MaterialApp(
        home: RoleSelectionPage(
          onSelect: (courier) => selectedCourierMode = courier,
        ),
      ),
    );

    expect(find.text('Mijoz'), findsOneWidget);
    expect(find.text('Kuryer'), findsOneWidget);

    await tester.tap(find.text('Mijoz'));
    expect(selectedCourierMode, isFalse);

    await tester.tap(find.text('Kuryer'));
    expect(selectedCourierMode, isTrue);
  });
}
