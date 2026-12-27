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

  testWidgets('shows role choices in customer and courier entry',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RoleSelectionPage(onSelect: _ignoreRoleSelection),
      ),
    );

    expect(find.text('Davom etish uchun xizmat turini tanlang'), findsOneWidget);
    expect(find.text('Mijoz'), findsOneWidget);
    expect(find.text('Kuryer'), findsOneWidget);
  });
}

void _ignoreRoleSelection(bool courier) {}
