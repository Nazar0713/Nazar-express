import 'package:flutter_test/flutter_test.dart';
import 'package:nazar_express_mobile/main.dart';
import 'package:nazar_express_mobile/validation/order_input_validators.dart';

void main() {
  group('delivery code validation', () {
    test('accepts exactly four ASCII digits', () {
      expect(isValidDeliveryCode('4821'), isTrue);
      expect(isValidDeliveryCode(' 4821 '), isTrue);
    });

    test('rejects wrong length and non-numeric input', () {
      expect(isValidDeliveryCode(null), isFalse);
      expect(isValidDeliveryCode(''), isFalse);
      expect(isValidDeliveryCode('123'), isFalse);
      expect(isValidDeliveryCode('12345'), isFalse);
      expect(isValidDeliveryCode('12a4'), isFalse);
      expect(isValidDeliveryCode('１２３４'), isFalse);
    });
  });

  group('cancellation reason validation', () {
    test('requires 5 to 300 non-whitespace characters', () {
      expect(isValidCancellationReason('Sabab'), isTrue);
      expect(isValidCancellationReason('   Sabab   '), isTrue);
      expect(isValidCancellationReason(List.filled(300, 'A').join()), isTrue);
    });

    test('rejects missing, short, and overlong reasons', () {
      expect(isValidCancellationReason(null), isFalse);
      expect(isValidCancellationReason('   '), isFalse);
      expect(isValidCancellationReason('Yo‘q'), isFalse);
      expect(isValidCancellationReason(List.filled(301, 'A').join()), isFalse);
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
}
