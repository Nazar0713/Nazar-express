import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nazar_express_mobile/main.dart';

void main() {
  testWidgets('shows setup instructions when Supabase is not configured',
      (WidgetTester tester) async {
    await tester.pumpWidget(const NazarExpressApp(configured: false));

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme?.colorScheme.primary, const Color(0xFF0B3D2E));
    expect(app.darkTheme?.scaffoldBackgroundColor, const Color(0xFF09130E));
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

  testWidgets('offers phone OTP as the primary customer sign-in method',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AuthPage()),
    );

    expect(find.text('Telefon (SMS kod)'), findsOneWidget);
    expect(find.text('Email va parol'), findsOneWidget);
    expect(find.text('Telefon raqami'), findsOneWidget);
    expect(find.text('SMS kodni yuborish'), findsOneWidget);
    expect(find.textContaining('SMS provayderi sozlangan bo‘lishi kerak'),
        findsOneWidget);

    await tester.tap(find.text('SMS kodni yuborish'));
    await tester.pumpAndSettle();
    expect(
      find.text('O‘zbekiston raqamini +998 bilan yoki 9 xonali ko‘rinishda kiriting'),
      findsOneWidget,
    );
  });

  testWidgets('requires phone OTP for new customer accounts',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AuthPage()),
    );

    await tester.tap(find.text('Email va parol'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yangi hisob yaratish'));
    await tester.pumpAndSettle();

    expect(find.text('Mijoz hisobini yarating'), findsOneWidget);
    expect(find.text('Telefon raqami'), findsOneWidget);
    expect(find.text('Email'), findsNothing);
  });
}

void _ignoreRoleSelection(bool courier) {}
