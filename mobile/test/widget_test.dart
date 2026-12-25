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
  testWidgets('courier dashboard exposes separate courier tools',
      (WidgetTester tester) async {
    var openedOrders = false;
    var openedMap = false;
    var openedNotifications = false;
    var openedProfile = false;

    await tester.pumpWidget(
      MaterialApp(
        home: CourierDashboard(
          connected: true,
          message: 'Server bilan aloqa mavjud',
          checking: false,
          onCheck: () {},
          onOpenOrders: () => openedOrders = true,
          onOpenNotifications: () => openedNotifications = true,
          onOpenProfile: () => openedProfile = true,
          onOpenMap: () => openedMap = true,
        ),
      ),
    );

    expect(find.text('KURYER KABINETI'), findsOneWidget);
    expect(find.text('Ochiq va mening buyurtmalarim'), findsOneWidget);
    expect(find.text('Xarita'), findsOneWidget);
    expect(find.text('Xabarlar'), findsOneWidget);
    expect(find.text('Kuryer faolligi va profil'), findsOneWidget);

    final orderTool = find.text('Ochiq va mening buyurtmalarim');
    await tester.ensureVisible(orderTool);
    await tester.tap(orderTool);
    final mapTool = find.text('Xarita');
    await tester.ensureVisible(mapTool);
    await tester.tap(mapTool);
    final notificationsTool = find.text('Xabarlar');
    await tester.ensureVisible(notificationsTool);
    await tester.tap(notificationsTool);
    final profileTool = find.text('Kuryer faolligi va profil');
    await tester.ensureVisible(profileTool);
    await tester.tap(profileTool);

    expect(openedOrders, isTrue);
    expect(openedMap, isTrue);
    expect(openedNotifications, isTrue);
    expect(openedProfile, isTrue);
  });

}
