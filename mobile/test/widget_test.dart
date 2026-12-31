import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

    final zoomIn = find.widgetWithIcon(IconButton, Icons.add_rounded);
    final reset = find.widgetWithIcon(IconButton, Icons.my_location_rounded);
    tester.widget<IconButton>(zoomIn).onPressed!.call();
    await tester.pump();
    tester.widget<IconButton>(reset).onPressed!.call();
    await tester.pump();
  });

  testWidgets('map zoom controls stop at their configured limits',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: MapPage()),
    );
    await tester.pump();

    final zoomIn = find.widgetWithIcon(IconButton, Icons.add_rounded);
    final zoomOut = find.widgetWithIcon(IconButton, Icons.remove_rounded);
    final reset = find.widgetWithIcon(IconButton, Icons.my_location_rounded);

    // Initial zoom is 12 and the configured maximum is 18.
    for (var i = 0; i < 6; i++) {
      tester.widget<IconButton>(zoomIn).onPressed!.call();
      await tester.pump();
    }
    expect(tester.widget<IconButton>(zoomIn).onPressed, isNull);

    // Reset returns to 12, where both directions are available.
    tester.widget<IconButton>(reset).onPressed!.call();
    await tester.pump();
    expect(tester.widget<IconButton>(zoomIn).onPressed, isNotNull);
    expect(tester.widget<IconButton>(zoomOut).onPressed, isNotNull);

    // Initial zoom is 12 and the configured minimum is 4.
    for (var i = 0; i < 8; i++) {
      tester.widget<IconButton>(zoomOut).onPressed!.call();
      await tester.pump();
    }
    expect(tester.widget<IconButton>(zoomOut).onPressed, isNull);
  });

  testWidgets('order form exposes all five approved transport options',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: CreateOrderPage()),
    );

    await tester.scrollUntilVisible(
      find.text('Piyoda'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Piyoda'), findsOneWidget);
    expect(find.text('Skuter'), findsOneWidget);
    expect(find.text('Kichik mashina'), findsOneWidget);
    expect(find.text('O‘rta mashina'), findsOneWidget);
    expect(find.text('Fura'), findsOneWidget);

    final unknownCourierSwitch = find.widgetWithText(
      SwitchListTile,
      'Transporti ko‘rsatilmagan kuryerlar ham qabul qilsin',
    );
    expect(unknownCourierSwitch, findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(unknownCourierSwitch).value,
      isTrue,
    );
    tester
        .widget<SwitchListTile>(unknownCourierSwitch)
        .onChanged!
        .call(false);
    await tester.pump();
    expect(
      tester.widget<SwitchListTile>(unknownCourierSwitch).value,
      isFalse,
    );

    await tester.tap(find.text('Skuter').first);
    await tester.pump();
    expect(
      tester.widget<RadioListTile<String>>(
        find.ancestor(
          of: find.text('Skuter').first,
          matching: find.byType(RadioListTile<String>),
        ).first,
      ).groupValue,
      'scooter',
    );
  });

  test('theme selection updates the app and persists the preference',
      () async {
    SharedPreferences.setMockInitialValues({});
    ThemePreferences.mode.value = ThemeMode.system;

    await ThemePreferences.setMode(ThemeMode.dark);

    expect(ThemePreferences.mode.value, ThemeMode.dark);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('nazar_theme_mode'), 'dark');

    await ThemePreferences.setMode(ThemeMode.system);
  });
}
