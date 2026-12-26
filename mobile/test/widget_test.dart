import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nazar_express_mobile/main.dart';

void main() {
  group('selected app role authorization', () {
    test('customer can enter customer area', () {
      expect(
        canEnterSelectedAppRole(
          profileRole: 'customer',
          courierEnabled: false,
          courierEntry: false,
        ),
        isTrue,
      );
    });

    test('customer with courier access can enter courier area', () {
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

    test('courier can enter either selected area', () {
      for (final courierEntry in [false, true]) {
        expect(
          canEnterSelectedAppRole(
            profileRole: 'courier',
            courierEnabled: false,
            courierEntry: courierEntry,
          ),
          isTrue,
        );
      }
    });

    test('staff and unknown roles cannot enter client or courier apps', () {
      for (final role in [
        'admin',
        'super_admin',
        'operator',
        'supervisor',
        'unknown',
      ]) {
        for (final courierEntry in [false, true]) {
          expect(
            canEnterSelectedAppRole(
              profileRole: role,
              courierEnabled: true,
              courierEntry: courierEntry,
            ),
            isFalse,
            reason: '$role must not enter a customer/courier app',
          );
        }
      }
    });

    test('role matching ignores case and surrounding whitespace', () {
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

  testWidgets('customer and courier choices are made on external entry',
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
