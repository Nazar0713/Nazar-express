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

  testWidgets('customer and courier choices return the correct roles',
      (WidgetTester tester) async {
    bool? selectedRole;

    await tester.pumpWidget(
      MaterialApp(
        home: RoleSelectionPage(
          onSelect: (isCourier) => selectedRole = isCourier,
        ),
      ),
    );

    expect(find.text('Mijoz'), findsOneWidget);
    expect(find.text('Kuryer'), findsOneWidget);

    await tester.tap(find.text('Mijoz'));
    await tester.pump();
    expect(selectedRole, isFalse);

    await tester.tap(find.text('Kuryer'));
    await tester.pump();
    expect(selectedRole, isTrue);
  });
}
