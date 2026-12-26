import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nazar_express_mobile/main.dart';

void main() {
  group('admin staff membership authorization', () {
    test('all active staff roles may enter the admin app', () {
      for (final role in [
        'super_admin',
        'admin',
        'operator',
        'supervisor',
      ]) {
        expect(
          canEnterAdminPanel(staffRole: role, isActive: true),
          isTrue,
          reason: '$role is an allowed active staff role',
        );
      }
    });

    test('inactive and unknown memberships are rejected', () {
      expect(
        canEnterAdminPanel(staffRole: 'admin', isActive: false),
        isFalse,
      );
      for (final role in ['customer', 'courier', 'unknown', '']) {
        expect(
          canEnterAdminPanel(staffRole: role, isActive: true),
          isFalse,
          reason: '$role must not enter the admin app',
        );
      }
    });

    test('staff role comparison ignores case and whitespace', () {
      expect(
        canEnterAdminPanel(staffRole: ' Operator ', isActive: true),
        isTrue,
      );
    });
  });
  group('selected app role authorization', () {
    test('customer profile can enter customer area', () {
      expect(
        canEnterSelectedAppRole(
          profileRole: 'customer',
          courierEnabled: false,
          courierEntry: false,
        ),
        isTrue,
      );
    });

    test('customer profile with courier access can enter both areas', () {
      expect(
        canEnterSelectedAppRole(
          profileRole: 'customer',
          courierEnabled: true,
          courierEntry: false,
        ),
        isTrue,
      );
      expect(
        canEnterSelectedAppRole(
          profileRole: 'customer',
          courierEnabled: true,
          courierEntry: true,
        ),
        isTrue,
      );
    });

    test('customer without courier access cannot enter courier area', () {
      expect(
        canEnterSelectedAppRole(
          profileRole: 'customer',
          courierEnabled: false,
          courierEntry: true,
        ),
        isFalse,
      );
    });

    test('courier profile can enter either area after external selection', () {
      expect(
        canEnterSelectedAppRole(
          profileRole: 'courier',
          courierEnabled: true,
          courierEntry: false,
        ),
        isTrue,
      );
      expect(
        canEnterSelectedAppRole(
          profileRole: 'courier',
          courierEnabled: true,
          courierEntry: true,
        ),
        isTrue,
      );
    });

    test('staff and unknown roles cannot enter customer or courier areas', () {
      for (final role in ['admin', 'operator', 'supervisor', 'unknown']) {
        expect(
          canEnterSelectedAppRole(
            profileRole: role,
            courierEnabled: true,
            courierEntry: false,
          ),
          isFalse,
          reason: '$role must not enter the customer app',
        );
        expect(
          canEnterSelectedAppRole(
            profileRole: role,
            courierEnabled: true,
            courierEntry: true,
          ),
          isFalse,
          reason: '$role must not enter the courier app',
        );
      }
    });

    test('role comparison ignores surrounding whitespace and case', () {
      expect(
        canEnterSelectedAppRole(
          profileRole: ' Courier ',
          courierEnabled: false,
          courierEntry: false,
        ),
        isTrue,
      );
    });
  });

  testWidgets('shows setup instructions when Supabase is not configured',
      (WidgetTester tester) async {
    await tester.pumpWidget(const NazarExpressApp(configured: false));

    expect(
      find.textContaining('Supabase sozlamalari topilmadi'),
      findsOneWidget,
    );
  });

  testWidgets('courier sign-up explains the required customer-account application path',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AuthPage(courierEntry: true)),
    );

    expect(find.textContaining('avval Mijoz bo‘limidan hisob yarating'),
        findsOneWidget);
    expect(find.text('Hisobingiz yo‘qmi? Ro‘yxatdan o‘tish'), findsNothing);
  });

  testWidgets('customer and courier choices are only made on external entry',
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
