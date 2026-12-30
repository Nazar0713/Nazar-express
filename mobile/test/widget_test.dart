import 'package:flutter_test/flutter_test.dart';
import 'package:nazar_express_mobile/main.dart';

void main() {
  test('customer app rejects administrator profiles', () {
    expect(
      canAccessAppRole(
        appRole: 'customer',
        profileRole: 'admin',
        courierEnabled: false,
      ),
      isFalse,
    );
  });

  test('customer app allows customer and courier profiles', () {
    expect(
      canAccessAppRole(
        appRole: 'customer',
        profileRole: 'customer',
        courierEnabled: false,
      ),
      isTrue,
    );
    expect(
      canAccessAppRole(
        appRole: 'customer',
        profileRole: 'courier',
        courierEnabled: true,
      ),
      isTrue,
    );
  });

  test('administrator profiles are blocked from courier app even with courier flag', () {
    expect(
      canAccessAppRole(
        appRole: 'courier',
        profileRole: 'admin',
        courierEnabled: true,
      ),
      isFalse,
    );
  });

  test('courier app requires a courier profile or courier entitlement', () {
    expect(
      canAccessAppRole(
        appRole: 'courier',
        profileRole: 'customer',
        courierEnabled: false,
      ),
      isFalse,
    );
    expect(
      canAccessAppRole(
        appRole: 'courier',
        profileRole: 'customer',
        courierEnabled: true,
      ),
      isTrue,
    );
    expect(
      canAccessAppRole(
        appRole: 'courier',
        profileRole: 'courier',
        courierEnabled: false,
      ),
      isTrue,
    );
  });

  testWidgets('shows setup instructions when Supabase is not configured',
      (WidgetTester tester) async {
    await tester.pumpWidget(const NazarExpressApp(configured: false));

    expect(
      find.textContaining('Supabase sozlamalari topilmadi'),
      findsOneWidget,
    );
  });
}
