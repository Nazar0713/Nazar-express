import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'map_page.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
const bool _isAdminBuild = bool.fromEnvironment('ADMIN_APP', defaultValue: false);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final configured =
      _supabaseUrl.startsWith('https://') && _supabaseKey.isNotEmpty;

  if (configured) {
    await Supabase.initialize(url: _supabaseUrl, anonKey: _supabaseKey);
  }

  final preferences = await SharedPreferences.getInstance();
  ThemePreferences.mode.value = _themeModeFromString(
    preferences.getString('nazar_theme_mode'),
  );
  runApp(NazarExpressApp(configured: configured));
}

Future<void> _saveCourierModePreference(bool courier) async {
  try {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('nazar_courier_mode', courier);
  } catch (_) {
    // The current selection still works in memory if storage is unavailable.
  }
}

ThemeMode _themeModeFromString(String? value) {
  switch (value) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
}

String _friendlyError(
  Object error, {
  String fallback = 'So‘rov bajarilmadi. Internetni tekshirib, qayta urinib ko‘ring.',
}) {
  final message = error.toString().toLowerCase();
  if (message.contains('invalid login credentials')) {
    return 'Email yoki parol noto‘g‘ri. Ma’lumotlarni tekshirib qayta urinib ko‘ring.';
  }
  if (message.contains('already registered') ||
      message.contains('user already exists')) {
    return 'Bu email bilan hisob avval yaratilgan. Kirish bo‘limidan foydalaning.';
  }
  if (message.contains('invalid delivery status transition')) {
    return 'Buyurtma holatini hozir bu tarzda o‘zgartirib bo‘lmaydi. Ro‘yxatni yangilang.';
  }
  if (message.contains('row-level security') ||
      message.contains('permission denied') ||
      message.contains('not authorized') ||
      message.contains('42501')) {
    return 'Bu amalni bajarish uchun ruxsat yetarli emas.';
  }
  if (message.contains('timeout') ||
      message.contains('socketexception') ||
      message.contains('network') ||
      message.contains('failed host lookup') ||
      message.contains('connection')) {
    return 'Internet aloqasini tekshiring va qayta urinib ko‘ring.';
  }
  if (message.contains('23505') || message.contains('duplicate key')) {
    return 'Bu ma’lumot avval kiritilgan. Boshqa qiymat kiriting.';
  }
  return fallback;
}

class ThemePreferences {
  static final ValueNotifier<ThemeMode> mode =
      ValueNotifier<ThemeMode>(ThemeMode.system);

  static Future<void> setMode(ThemeMode value) async {
    mode.value = value;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('nazar_theme_mode', value.name);
  }
}

class NazarExpressApp extends StatelessWidget {
  const NazarExpressApp({super.key, required this.configured});
  final bool configured;

  ThemeData _lightTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1A73E8),
      brightness: Brightness.light,
    ).copyWith(
      primary: const Color(0xFF1A73E8),
      secondary: const Color(0xFFF36C21),
      surface: Colors.white,
    );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF7F8FC),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: Color(0xFF0B2454),
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 1.5,
        shadowColor: const Color(0x180B2454),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: const BorderSide(color: Color(0xFFE9EDF4)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF7F9FC),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      useMaterial3: true,
    );
  }

  ThemeData _darkTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1A73E8),
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFF78AEFF),
      secondary: const Color(0xFFFFA56E),
      surface: const Color(0xFF171D2A),
    );
    return ThemeData(
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF101522),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF171D2A),
        foregroundColor: Color(0xFFF4F7FC),
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF171D2A),
        elevation: 1.5,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: const BorderSide(color: Color(0xFF303A4D)),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Color(0xFF171D2A),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF202A3A),
        labelStyle: const TextStyle(color: Color(0xFFB8C5D8)),
        hintStyle: const TextStyle(color: Color(0xFF91A0B5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF3B4960)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF3B4960)),
        ),
      ),
      dividerTheme: const DividerThemeData(color: Color(0xFF303A4D)),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      useMaterial3: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemePreferences.mode,
      builder: (context, mode, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: _isAdminBuild ? 'Nazar Express Admin' : 'Nazar Express',
        theme: _lightTheme(),
        darkTheme: _darkTheme(),
        themeMode: mode,
        home: configured
            ? const AuthGate()
            : const SetupRequiredPage(),
      ),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}
class _AuthGateState extends State<AuthGate> {
  bool _showLogin = false;
  bool _courierEntry = false;
  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (auth.currentSession == null) {
          if (_isAdminBuild) return const AuthPage();
          if (!_showLogin) {
            return RoleSelectionPage(onSelect: (courier) {
              unawaited(_saveCourierModePreference(courier));
              setState(() {
                _courierEntry = courier;
                _showLogin = true;
              });
            });
          }
          return AuthPage(
            courierEntry: _courierEntry,
            onBack: () => setState(() => _showLogin = false),
          );
        }
        return _isAdminBuild ? const AdminRoleGate()
            : HomePage(initialCourierMode: _courierEntry);
      },
    );
  }
}

class RoleSelectionPage extends StatelessWidget {
  const RoleSelectionPage({super.key, required this.onSelect});
  final ValueChanged<bool> onSelect;

  Widget _roleCard(BuildContext context, bool courier, IconData icon,
      String title, String subtitle) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onSelect(courier),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Row(children: [
            Container(
              width: 64, height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFF1A73E8).withOpacity(.12),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, size: 34, color: const Color(0xFF1A73E8)),
            ),
            const SizedBox(width: 18),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text(subtitle, style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            )),
            const Icon(Icons.arrow_forward_ios_rounded, size: 18),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(children: [
          const SizedBox(height: 24),
          SvgPicture.asset('assets/nazar_logo.svg', width: 190, height: 120),
          const SizedBox(height: 18),
          const Text('NAZAR EXPRESS', style: TextStyle(
              fontSize: 27, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text('Davom etish uchun xizmat turini tanlang',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 16)),
          const SizedBox(height: 30),
          _roleCard(context, false, Icons.inventory_2_outlined, 'Mijoz',
              'Posilka yuborish va buyurtmalarni kuzatish'),
          const SizedBox(height: 14),
          _roleCard(context, true, Icons.delivery_dining, 'Kuryer',
              'Buyurtmalarni qabul qilish va yetkazish'),
          const SizedBox(height: 20),
          const Text('Tez. Ishonchli. Har doim siz bilan.',
              textAlign: TextAlign.center,
              style: TextStyle(fontStyle: FontStyle.italic)),
        ]),
      ),
    ))),
  );
}

class AdminRoleGate extends StatefulWidget {
  const AdminRoleGate({super.key});
  @override
  State<AdminRoleGate> createState() => _AdminRoleGateState();
}
class _AdminRoleGateState extends State<AdminRoleGate> {
  late Future<bool> _authorization;

  @override
  void initState() {
    super.initState();
    _authorization = _checkAdministrator();
  }

  Future<void> _retryAuthorization() async {
    setState(() => _authorization = _checkAdministrator());
  }

  Future<bool> _checkAdministrator() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return false;
    final membership = await client.rpc('get_my_admin_membership');
    if (membership is! List || membership.isEmpty) return false;
    final row = Map<String, dynamic>.from(membership.first as Map);
    return row['is_active'] == true &&
        ['super_admin', 'admin', 'operator', 'supervisor'].contains(row['staff_role']);
  }
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _authorization,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.data == true) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('NAZAR EXPRESS ADMIN',
                  style: TextStyle(fontWeight: FontWeight.w900)),
              actions: [
                PopupMenuButton<ThemeMode>(
                  tooltip: 'Tashqi ko‘rinish',
                  icon: const Icon(Icons.brightness_6_outlined),
                  onSelected: ThemePreferences.setMode,
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: ThemeMode.system,
                      child: Text('Avtomatik'),
                    ),
                    PopupMenuItem(
                      value: ThemeMode.light,
                      child: Text('Kunduzgi rejim'),
                    ),
                    PopupMenuItem(
                      value: ThemeMode.dark,
                      child: Text('Tungi rejim'),
                    ),
                  ],
                ),
                IconButton(
                  tooltip: 'Hisobdan chiqish',
                  onPressed: () => Supabase.instance.client.auth.signOut(),
                  icon: const Icon(Icons.logout),
                ),
              ],
            ),
            body: const AdminPage(),
          );
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Admin kirishi')),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.admin_panel_settings_outlined, size: 54),
                const SizedBox(height: 12),
                Text(
                  snapshot.hasError
                      ? 'Ruxsatni tekshirishda aloqa xatosi yuz berdi. Internetni tekshirib qayta urinib ko‘ring.'
                      : 'Bu ilova faqat faol administratorlar uchun. Administrator akkaunti bilan kiring.',
                  textAlign: TextAlign.center,
                ),
                if (snapshot.hasError) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _retryAuthorization,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Qayta tekshirish'),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Supabase.instance.client.auth.signOut(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Kirish oynasiga qaytish'),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

class SetupRequiredPage extends StatelessWidget {
  const SetupRequiredPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Supabase sozlamalari topilmadi. GitHub Actions Variables ichida '
            'SUPABASE_URL va SUPABASE_PUBLISHABLE_KEY qiymatlarini tekshiring.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, this.courierEntry = false, this.onBack});
  final bool courierEntry;
  final VoidCallback? onBack;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isRegister = false;
  bool _busy = false;
  bool _obscurePassword = true;
  String? _message;
  bool _isError = false;

  SupabaseClient get _client => Supabase.instance.client;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty || !text.contains('@') || !text.contains('.')) {
      return 'To‘g‘ri email manzilini kiriting';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if ((value ?? '').length < 8) {
      return 'Parol kamida 8 ta belgidan iborat bo‘lsin';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });

    try {
      if (_isRegister) {
        final response = await _client.auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
        );
        if (!mounted) return;
        if (response.session == null) {
          _showMessage(
            'Ro‘yxatdan o‘tish so‘rovi yuborildi. Emailingizni tekshirib, '
            'tasdiqlash havolasini oching.',
          );
        } else {
          _showMessage('Hisob yaratildi. Nazar Express’ga xush kelibsiz.');
        }
      } else {
        await _client.auth.signInWithPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
      }
    } on AuthException catch (error) {
      if (mounted) _showMessage(
        _friendlyError(error, fallback: 'Kirish amalga oshmadi. Email va parolni tekshiring.'),
        isError: true,
      );
    } catch (error) {
      if (mounted) {
        _showMessage(_friendlyError(error, fallback: 'So‘rov vaqtida xatolik yuz berdi.'), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (_validateEmail(email) != null) {
      _showMessage('Avval email manzilingizni to‘g‘ri kiriting.',
          isError: true);
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await _client.auth.resetPasswordForEmail(email);
      if (mounted) {
        _showMessage(
          'Parolni tiklash havolasi email manzilingizga yuborildi.',
        );
      }
    } on AuthException catch (error) {
      if (mounted) _showMessage(
        _friendlyError(error, fallback: 'Kirish amalga oshmadi. Email va parolni tekshiring.'),
        isError: true,
      );
    } catch (error) {
      if (mounted) {
        _showMessage(_friendlyError(error, fallback: 'So‘rov vaqtida xatolik yuz berdi.'), isError: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    setState(() {
      _message = message;
      _isError = isError;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.onBack != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          tooltip: 'Xizmat turini almashtirish',
                          onPressed: _busy ? null : widget.onBack,
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                      ),
                    SvgPicture.asset('assets/nazar_logo.svg', width: 120, height: 75),
                    const SizedBox(height: 12),
                    Text(
                      _isAdminBuild
                          ? 'NAZAR EXPRESS ADMIN'
                          : widget.courierEntry
                              ? 'KURYER KIRISHI'
                              : 'NAZAR EXPRESS',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 25, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isAdminBuild
                          ? 'Administrator akkaunti bilan kiring'
                          : _isRegister
                              ? (widget.courierEntry
                                  ? 'Kuryer hisobini yarating'
                                  : 'Mijoz hisobini yarating')
                              : (widget.courierEntry
                                  ? 'Kuryer sifatida kiring'
                                  : 'Mijoz sifatida kiring'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 19),
                    ),
                    const SizedBox(height: 26),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: _validateEmail,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscurePassword,
                      autofillHints: _isRegister
                          ? const [AutofillHints.newPassword]
                          : const [AutofillHints.password],
                      decoration: InputDecoration(
                        labelText: 'Parol',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword),
                          icon: Icon(_obscurePassword
                              ? Icons.visibility
                              : Icons.visibility_off),
                        ),
                      ),
                      validator: _validatePassword,
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    if (!_isRegister)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _busy ? null : _resetPassword,
                          child: const Text('Parolni unutdingizmi?'),
                        ),
                      )
                    else
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text(
                          'Ro‘yxatdan o‘tgach, email tasdiqlash talab qilinishi mumkin.',
                          style: TextStyle(color: Colors.black54),
                        ),
                      ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50)),
                      child: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : Text(_isRegister ? 'Ro‘yxatdan o‘tish' : 'Kirish'),
                    ),
                    if (!_isAdminBuild) TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _isRegister = !_isRegister;
                                _message = null;
                              }),
                      child: Text(_isRegister
                          ? 'Hisobingiz bormi? Kirish'
                          : 'Hisobingiz yo‘qmi? Ro‘yxatdan o‘tish'),
                    ),
                    if (_message != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _isError
                              ? Theme.of(context).colorScheme.errorContainer
                              : Theme.of(context).colorScheme.tertiaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _message!,
                          style: TextStyle(
                            color: _isError
                                ? Theme.of(context).colorScheme.onErrorContainer
                                : Theme.of(context).colorScheme.onTertiaryContainer,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    const Text(
                      'Hozircha email va parol orqali kirish ishlatiladi. '
                      'Telefon OTP keyinchalik haqiqiy SMS provayder ulangach '
                      'faollashtiriladi.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.initialCourierMode = false});
  final bool initialCourierMode;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;
  bool _checking = false;
  bool _connected = false;
  String _connectionMessage = 'Ulanish hali tekshirilmagan';
  late final ValueNotifier<bool> _courierMode =
      ValueNotifier<bool>(widget.initialCourierMode);
  bool _hasCourier = false;
  int _unreadNotificationCount = 0;

  SupabaseClient get _client => Supabase.instance.client;

  Future<void> _loadAccountMode() async {
    try {
      final uid = _client.auth.currentUser?.id;
      if (uid == null) return;
      final profile = await _client.from('profiles')
          .select('role, courier_enabled').eq('id', uid).single();
      if (!mounted) return;
      final isAdmin = profile['role'] == 'admin';
      setState(() {
        _hasCourier = profile['role'] == 'courier' ||
            profile['courier_enabled'] == true;
        // Admin huquqi bo‘lmasa, yashirin Admin sahifasida qolib ketmasin.
        if (!isAdmin && _tab > 3) _tab = 0;
      });
      final preferences = await SharedPreferences.getInstance();
      final savedCourierMode =
          preferences.getBool('nazar_courier_mode') ?? widget.initialCourierMode;
      _courierMode.value = savedCourierMode && _hasCourier;
    } catch (_) {
      // Profil yuklanmasa, mijoz ko‘rinishi saqlanadi.
    }
  }

  void _updateUnreadNotificationCount(int count) {
    if (mounted && _unreadNotificationCount != count) {
      setState(() => _unreadNotificationCount = count);
    }
  }

  void _setAppMode(bool courier) {
    if (!_hasCourier) return;
    _courierMode.value = courier;
    unawaited(_saveCourierModePreference(courier));
  }

  Future<void> _openCreateOrder() async {
    if (_courierMode.value) {
      setState(() => _tab = 1);
      return;
    }
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const CreateOrderPage()),
    );
    if (!mounted) return;
    if (created == true) {
      setState(() => _tab = 1);
    }
  }

  @override
  void dispose() {
    _courierMode.dispose();
    super.dispose();
  }

  Future<void> _checkConnection() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _connectionMessage = 'Supabase tekshirilmoqda...';
    });
    try {
      await _client
          .from('service_regions')
          .select('id')
          .limit(1)
          .timeout(const Duration(seconds: 12));
      if (!mounted) return;
      setState(() {
        _connected = true;
        _connectionMessage = 'Server bilan aloqa mavjud';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _connected = false;
        _connectionMessage = _friendlyError(
          error,
          fallback: 'Server bilan aloqa o‘rnatilmadi. Keyinroq qayta urinib ko‘ring.',
        );
      });
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkConnection();
      _loadAccountMode();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            SvgPicture.asset('assets/nazar_logo.svg', width: 32, height: 26),
            const SizedBox(width: 8),
            const Text('NAZAR EXPRESS',
                style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.5)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              avatar: Icon(
                _connected ? Icons.cloud_done : Icons.cloud_off,
                color: _connected ? Colors.green : Colors.orange,
              ),
              label: Text(_connected ? 'ONLINE' : 'ULANISH'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_hasCourier)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _courierMode,
                          builder: (context, isCourier, _) => SegmentedButton<bool>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment<bool>(
                                value: false,
                                icon: Icon(Icons.shopping_bag_outlined),
                                label: Text('Mijoz'),
                              ),
                              ButtonSegment<bool>(
                                value: true,
                                icon: Icon(Icons.delivery_dining),
                                label: Text('Kuryer'),
                              ),
                            ],
                            selected: {isCourier},
                            onSelectionChanged: (selection) =>
                                _setAppMode(selection.first),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: _courierMode,
                  builder: (context, isCourier, _) => isCourier
                      ? CourierDashboard(
                          connected: _connected,
                          message: _connectionMessage,
                          checking: _checking,
                          onCheck: _checkConnection,
                          onOpenOrders: () => setState(() => _tab = 1),
                          onOpenNotifications: () => setState(() => _tab = 2),
                          onOpenProfile: () => setState(() => _tab = 3),
                          onOpenMap: () => setState(() => _tab = 4),
                        )
                      : Dashboard(
                          connected: _connected,
                          message: _connectionMessage,
                          checking: _checking,
                          onCheck: _checkConnection,
                          courierMode: _courierMode,
                          onOpenOrders: () => setState(() => _tab = 1),
                          onCreateOrder: _openCreateOrder,
                        ),
                ),
                OrdersPage(courierMode: _courierMode),
                NotificationsPage(
                  onUnreadCountChanged: _updateUnreadNotificationCount,
                  onOpenOrders: () => setState(() => _tab = 1),
                ),
                ProfilePage(courierMode: _courierMode),
                const MapPage(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Bosh sahifa'),
          const NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2),
              label: 'Buyurtmalar'),
          NavigationDestination(
              icon: Badge(
                isLabelVisible: _unreadNotificationCount > 0,
                label: Text(_unreadNotificationCount > 99 ? '99+' : '$_unreadNotificationCount'),
                child: const Icon(Icons.notifications_none),
              ),
              selectedIcon: Badge(
                isLabelVisible: _unreadNotificationCount > 0,
                label: Text(_unreadNotificationCount > 99 ? '99+' : '$_unreadNotificationCount'),
                child: const Icon(Icons.notifications),
              ),
              label: 'Xabarlar'),
          const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil'),
          const NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map),
              label: 'Xarita'),
        ],
      ),
    );
  }
}

class Dashboard extends StatelessWidget {
  const Dashboard({
    super.key,
    required this.connected,
    required this.message,
    required this.checking,
    required this.onCheck,
    required this.courierMode,
    required this.onOpenOrders,
    required this.onCreateOrder,
  });

  final bool connected;
  final String message;
  final bool checking;
  final VoidCallback onCheck;
  final ValueNotifier<bool> courierMode;
  final VoidCallback onOpenOrders;
  final VoidCallback onCreateOrder;

  Widget _actionCard(BuildContext context, IconData icon, String title,
      String subtitle, VoidCallback onTap) {
    return Expanded(
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 30, color: const Color(0xFF1769D2)),
                const SizedBox(height: 10),
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: courierMode,
      builder: (context, isCourier, _) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF0B2454),
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                colors: [Color(0xFF0B2454), Color(0xFF1769D2)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SvgPicture.asset('assets/nazar_logo.svg', width: 92, height: 57),
                const SizedBox(height: 12),
                Text(
                  isCourier ? 'Buyurtmalarni tez va ishonchli yetkazing!' :
                    'Buyurtma bering — vaqtingizni tejang!',
                  style: const TextStyle(color: Colors.white,
                    fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  isCourier
                    ? 'Yangi jo‘natmalarni ko‘ring, qabul qiling va mijozga yetkazing.'
                    : 'Posilka va yuklaringizni O‘zbekiston bo‘ylab yuboring.',
                  style: const TextStyle(color: Color(0xFFE6ECF7), fontSize: 14),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: isCourier ? onOpenOrders : onCreateOrder,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0B2454),
                  ),
                  child: Text(isCourier ? 'Buyurtmalarni ko‘rish' : 'Buyurtma berish'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _actionCard(
                context,
                isCourier ? Icons.delivery_dining : Icons.inventory_2_outlined,
                isCourier ? 'Ochiq buyurtmalar' : 'Posilka yuborish',
                isCourier ? 'Yangi topshiriqlarni ko‘ring' : 'Jo‘natma yaratish',
                isCourier ? onOpenOrders : onCreateOrder,
              ),
              const SizedBox(width: 10),
              _actionCard(
                context,
                isCourier ? Icons.route_outlined : Icons.local_shipping_outlined,
                isCourier ? 'Yetkazmalarim' : 'Yuk tashish',
                isCourier ? 'Qabul qilingan buyurtmalar' : 'Yuk uchun buyurtma',
                onOpenOrders,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(connected ? Icons.cloud_done_outlined : Icons.cloud_off,
                      color: connected ? Colors.green : Colors.orange),
                    const SizedBox(width: 8),
                    const Text('Tizim holati',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                    const Spacer(),
                    Chip(label: Text(connected ? 'ONLINE' : 'TEKSHIRISH')),
                  ]),
                  const SizedBox(height: 8),
                  Text(message),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: checking ? null : onCheck,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Ulanishni tekshirish'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.shield_outlined,
                color: Color(0xFF1769D2)),
              title: const Text('Tez. Ishonchli. Har doim siz bilan.',
                style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(isCourier
                ? 'Mijoz va kuryer rejimlari bitta akkauntda ishlaydi.'
                : 'Buyurtmangiz holatini ilova orqali kuzatib boring.'),
            ),
          ),
        ],
      ),
    );
  }
}

class CourierDashboard extends StatelessWidget {
  const CourierDashboard({
    super.key,
    required this.connected,
    required this.message,
    required this.checking,
    required this.onCheck,
    required this.onOpenOrders,
    required this.onOpenNotifications,
    required this.onOpenProfile,
    required this.onOpenMap,
  });

  final bool connected;
  final String message;
  final bool checking;
  final VoidCallback onCheck;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenMap;

  Widget _toolCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, size: 28,
                    color: Theme.of(context).colorScheme.onPrimaryContainer),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0B2454), Color(0xFF1769D2)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SvgPicture.asset('assets/nazar_logo.svg', width: 104, height: 58),
            const SizedBox(height: 12),
            const Text('KURYER KABINETI',
              style: TextStyle(color: Colors.white,
                fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            const Text(
              'Buyurtmalarni ko‘ring, qabul qiling va yetkazishni tasdiqlang.',
              style: TextStyle(color: Color(0xFFE6ECF7), fontSize: 14)),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onOpenOrders,
              icon: const Icon(Icons.inventory_2_outlined),
              label: const Text('Buyurtmalarni ochish'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF0B2454),
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _toolCard(context,
        icon: Icons.assignment_outlined,
        title: 'Ochiq va mening buyurtmalarim',
        subtitle: 'Yangi buyurtmalarni qabul qilish va jarayonni boshqarish',
        onTap: onOpenOrders),
      _toolCard(context,
        icon: Icons.map_outlined,
        title: 'Xarita',
        subtitle: 'Yetkazish manzili va mavjud xarita vositalari',
        onTap: onOpenMap),
      _toolCard(context,
        icon: Icons.notifications_outlined,
        title: 'Xabarlar',
        subtitle: 'Buyurtma va tizim bildirishnomalari',
        onTap: onOpenNotifications),
      _toolCard(context,
        icon: Icons.toggle_on_outlined,
        title: 'Kuryer faolligi va profil',
        subtitle: 'Profil orqali faol holat va shaxsiy ma’lumotlarni boshqarish',
        onTap: onOpenProfile),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(connected ? Icons.cloud_done_outlined : Icons.cloud_off,
                  color: connected ? Colors.green : Colors.orange),
                const SizedBox(width: 8),
                const Expanded(child: Text('Tizim bilan aloqa',
                  style: TextStyle(fontWeight: FontWeight.w800))),
                Chip(label: Text(connected ? 'ONLINE' : 'TEKSHIRISH')),
              ]),
              const SizedBox(height: 8),
              Text(message),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: checking ? null : onCheck,
                icon: const Icon(Icons.refresh),
                label: Text(checking ? 'Tekshirilmoqda...' : 'Qayta tekshirish'),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key, required this.courierMode});
  final ValueNotifier<bool> courierMode;
  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  bool loading = true, busy = false;
  String? error;
  String role = 'customer';
  bool courierRegistered = false;
  bool courierAvailable = false;
  List<Map<String, dynamic>> orders = [];
  Map<String, Map<String, dynamic>> contacts = {};
  Map<String, List<Map<String, dynamic>>> events = {};
  RealtimeChannel? _ordersChannel;
  bool _loadingRequest = false;
  SupabaseClient get db => Supabase.instance.client;
  bool get isCourier => courierRegistered && widget.courierMode.value;

  @override
  void initState() {
    super.initState();
    widget.courierMode.addListener(_onModeChanged);
    _subscribeToOrderChanges();
    load();
  }

  void _subscribeToOrderChanges() {
    _ordersChannel = db
        .channel('orders-feed-' + (db.auth.currentUser?.id ?? 'guest'))
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          callback: (payload) {
            if (mounted) load();
          },
        )
        .subscribe();
  }

  @override
  void didUpdateWidget(covariant OrdersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courierMode != widget.courierMode) {
      oldWidget.courierMode.removeListener(_onModeChanged);
      widget.courierMode.addListener(_onModeChanged);
      load();
    }
  }

  @override
  void dispose() {
    widget.courierMode.removeListener(_onModeChanged);
    final channel = _ordersChannel;
    if (channel != null) {
      db.removeChannel(channel);
      _ordersChannel = null;
    }
    super.dispose();
  }

  void _onModeChanged() {
    if (mounted) {
      setState(() {});
      load();
    }
  }

  Future<void> load() async {
    if (!mounted || _loadingRequest) return;
    _loadingRequest = true;
    setState(() { loading = true; error = null; });
    try {
      final uid = db.auth.currentUser!.id;
      final p = await db.from('profiles').select('role, courier_enabled, is_available').eq('id', uid).maybeSingle();
      role = (p?['role'] as String?) ?? 'customer';
      courierRegistered = role == 'courier' || p?['courier_enabled'] == true;
      courierAvailable = p?['is_available'] == true;
      // Filtrlashni serverda bajaramiz: aks holda so‘nggi 100 ta
      // global buyurtma ichida foydalanuvchining buyurtmalari qolib ketishi mumkin.
      final select = db.from('orders').select(
        'id, tracking_code, customer_id, courier_id, pickup_address, destination_address, parcel_description, status, created_at');
      final dynamic filteredQuery = isCourier
          ? (courierAvailable
              ? select.or('courier_id.eq.$uid,and(status.eq.pending,courier_id.is.null)')
              : select.eq('courier_id', uid))
          : select.eq('customer_id', uid);
      final rows = await filteredQuery
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .limit(100);
      final list = List<Map<String, dynamic>>.from(rows);
      final ids = list.map((o) => o['id'] as String).toList();
      final cm = <String, Map<String, dynamic>>{};
      final em = <String, List<Map<String, dynamic>>>{};
      if (ids.isNotEmpty) {
        final cr = await db.rpc('get_order_contacts', params: {
          'p_order_ids': ids,
        });
        for (final c in cr) { cm[c['order_id'] as String] = Map<String, dynamic>.from(c); }
        final er = await db.from('order_events')
          .select('order_id, status, note, created_at')
          .inFilter('order_id', ids)
          .order('created_at', ascending: true);
        for (final event in er) {
          final key = event['order_id'] as String;
          (em[key] ??= []).add(Map<String, dynamic>.from(event));
        }
      }
      if (!mounted) return;
      setState(() { orders = list; contacts = cm; events = em; });
    } catch (e) {
      if (mounted) setState(() => error = _friendlyError(
        e,
        fallback: 'Buyurtmalarni yuklab bo‘lmadi. Sahifani yangilang.',
      ));
    } finally {
      _loadingRequest = false;
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> accept(String id) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final r = await db.rpc('accept_order', params: {'p_order_id': id});
      final data = Map<String, dynamic>.from(r as Map);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(data['success'] == true ? 'Buyurtma Sizga biriktirildi.' : (data['message'] ?? 'Buyurtma mavjud emas.').toString())));
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_friendlyError(
          e,
          fallback: 'Buyurtmani qabul qilib bo‘lmadi. Ro‘yxatni yangilang.',
        )),
      ));
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> advanceStatus(String id, String nextStatus) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final result = await db.rpc('advance_delivery_status', params: {
        'p_order_id': id,
        'p_next_status': nextStatus,
      });
      final data = Map<String, dynamic>.from(result as Map);
      if (data['success'] != true) throw Exception('Holat yangilanmadi');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Buyurtma holati yangilandi.')));
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Buyurtma holatini yangilab bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> confirmDeliveryCode(String id) async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Yetkazish kodini tasdiqlash'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 8,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: '8 belgili tasdiqlash kodi',
            hintText: 'Masalan: A1B2C3D4',
          ),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Bekor qilish'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Tasdiqlash'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code == null || !mounted) return;
    final normalized = code.trim().toUpperCase();
    if (!RegExp(r'^[0-9A-F]{8}
    if (busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buyurtmani bekor qilasizmi?'),
        content: const Text(
          'Buyurtma faqat kuryer jo‘natmani olib ketishidan oldin bekor qilinishi mumkin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ortga'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Bekor qilish'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => busy = true);
    try {
      final result = await db.rpc('customer_cancel_order', params: {
        'p_order_id': id,
      });
      final data = Map<String, dynamic>.from(result as Map);
      if (data['success'] != true) {
        throw Exception('Buyurtma bekor qilinmadi');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Buyurtma bekor qilindi.')),
        );
      }
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_friendlyError(
            e,
            fallback: 'Buyurtmani bekor qilib bo‘lmadi. Qayta urinib ko‘ring.',
          ))),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> newOrder() async {
    final done = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const CreateOrderPage()));
    if (done == true) await load();
  }

  String statusText(String s) => const {
    'pending':'Yangi buyurtma','assigned':'Kuryer biriktirilgan',
    'picked_up':'Jo‘natma olindi','in_transit':'Yo‘lda',
    'awaiting_confirmation':'Yetkazish yakunlanishi kutilmoqda',
    'completed':'Yakunlangan','cancelled':'Bekor qilingan','failed':'Yetkazilmadi'
  }[s] ?? s;

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 8), child: Row(children: [
      Expanded(child: Text(isCourier ? 'Buyurtmalar' : 'Mening buyurtmalarim', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
      IconButton(onPressed: loading ? null : load, tooltip: 'Yangilash', icon: const Icon(Icons.refresh)),
    ])),
    if (!isCourier && role != 'admin')
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: busy ? null : newOrder,
            icon: const Icon(Icons.add_shopping_cart_rounded),
            label: const Text('YANGI BUYURTMA YARATISH'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            ),
          ),
        ),
      ),
    Expanded(child: loading ? const Center(child: CircularProgressIndicator())
      : error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Yuklash xatosi: ' + error!, textAlign: TextAlign.center)))
      : orders.isEmpty ? Center(child: Text(isCourier ? 'Ochiq buyurtmalar hozircha yo‘q.' : 'Buyurtmalar yo‘q. Yangi tugmasini bosing.', textAlign: TextAlign.center))
      : RefreshIndicator(onRefresh: load, child: ListView.builder(
        padding: const EdgeInsets.all(12), itemCount: orders.length,
        itemBuilder: (context, i) {
          final o = orders[i]; final id = o['id'] as String;
          final c = contacts[id]; final s = (o['status'] ?? '').toString();
          final open = s == 'pending' && o['courier_id'] == null;
          return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text('Buyurtma ' + (o['tracking_code'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold))), Chip(label: Text(statusText(s)))]),
            _OrderText(label: 'Olib ketish', value: (o['pickup_address'] ?? '').toString()),
            _OrderText(label: 'Yetkazish', value: (o['destination_address'] ?? '').toString()),
            _OrderText(label: 'Jo‘natma', value: (o['parcel_description'] ?? '').toString()),
            if (c != null) ...[
              const Divider(),
              _OrderText(label: 'Jo‘natuvchi', value: c['sender_name'].toString() + ' • ' + c['sender_phone'].toString()),
              _OrderText(label: 'Qabul qiluvchi', value: c['recipient_name'].toString() + ' • ' + c['recipient_phone'].toString()),
            ],
            if ((events[id] ?? []).isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(left: 4),
                title: Text('Buyurtma tarixi (${events[id]!.length})',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
                children: [
                  for (final event in events[id]!)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.check_circle_outline,
                        color: Color(0xFF1769D2), size: 20),
                      title: Text(statusText((event['status'] ?? '').toString()),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      subtitle: Text([
                        if (DateTime.tryParse((event['created_at'] ?? '').toString()) != null)
                          DateTime.tryParse((event['created_at'] ?? '').toString())!.toLocal().toString().substring(0, 16),
                        if ((event['note'] ?? '').toString().trim().isNotEmpty)
                          (event['note'] ?? '').toString(),
                      ].join(' • '), style: const TextStyle(fontSize: 11)),
                    ),
                ],
              ),
            if (!isCourier &&
                o['customer_id'] == db.auth.currentUser?.id &&
                (s == 'pending' || s == 'assigned'))
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => cancelCustomerOrder(id),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Buyurtmani bekor qilish'),
                ),
              ),
            if (isCourier && open) SizedBox(width: double.infinity, child: FilledButton(
              onPressed: busy ? null : () => accept(id), child: const Text('Buyurtmani qabul qilish'))),
            if (isCourier && o['courier_id'] == db.auth.currentUser?.id && s == 'assigned')
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: busy ? null : () => advanceStatus(id, 'picked_up'),
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('Jo‘natmani oldim'))),
            if (isCourier && o['courier_id'] == db.auth.currentUser?.id && s == 'picked_up')
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: busy ? null : () => advanceStatus(id, 'in_transit'),
                icon: const Icon(Icons.local_shipping_outlined),
                label: const Text('Yo‘lga chiqdi'))),
            if (isCourier &&
                o['courier_id'] == db.auth.currentUser?.id &&
                s == 'in_transit')
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: busy ? null : () => advanceStatus(id, 'awaiting_confirmation'),
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('Qabul qiluvchiga topshirdim'))),
            if (isCourier &&
                o['courier_id'] == db.auth.currentUser?.id &&
                s == 'awaiting_confirmation')
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: busy ? null : () => confirmDeliveryCode(id),
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Tasdiqlash kodini kiritish'))),
          ])));
        },
      )),
    ),
  ]);
}

class _OrderText extends StatelessWidget {
  const _OrderText({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(label + ': ' + value));
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    this.onUnreadCountChanged,
    this.onOpenOrders,
  });
  final ValueChanged<int>? onUnreadCountChanged;
  final VoidCallback? onOpenOrders;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> with WidgetsBindingObserver {
  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  bool _loadingRequest = false;
  bool _reloadPending = false;
  RealtimeChannel? _notificationsChannel;
  SupabaseClient get _db => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _subscribeToNotifications();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  void _subscribeToNotifications() {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return;
    _notificationsChannel = _db
        .channel('notifications-feed-$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          callback: (_) {
            if (mounted) _load();
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final channel = _notificationsChannel;
    if (channel != null) {
      _db.removeChannel(channel);
      _notificationsChannel = null;
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    if (_busy || _loadingRequest) {
      _reloadPending = true;
      return;
    }
    _loadingRequest = true;
    setState(() { _loading = true; _error = null; });
    try {
      final user = _db.auth.currentUser;
      if (user == null) throw Exception('Avval tizimga kiring.');
      final rows = await _db.from('notifications')
          .select('id, order_id, title, body, is_read, created_at')
          .eq('recipient_id', user.id)
          .order('created_at', ascending: false)
          .limit(100);
      if (!mounted) return;
      setState(() {
        _items = List<Map<String, dynamic>>.from(rows);
      });
      widget.onUnreadCountChanged?.call(
        _items.where((item) => item['is_read'] != true).length,
      );
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(
        e,
        fallback: 'Ma’lumotlarni yuklab bo‘lmadi. Sahifani yangilang.',
      ));
    } finally {
      _loadingRequest = false;
      if (mounted) setState(() => _loading = false);
      if (mounted && _reloadPending) {
        _reloadPending = false;
        Future<void>.microtask(_load);
      }
    }
  }

  Future<void> _markRead(String id) async {
    if (_busy) return;
    final user = _db.auth.currentUser;
    if (user == null) return;
    setState(() => _busy = true);
    try {
      await _db.from('notifications')
          .update({'is_read': true})
          .eq('id', id)
          .eq('recipient_id', user.id);
      if (mounted) {
        setState(() {
          final i = _items.indexWhere((item) => item['id'] == id);
          if (i >= 0) _items[i]['is_read'] = true;
        });
        widget.onUnreadCountChanged?.call(
          _items.where((item) => item['is_read'] != true).length,
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Xabar holatini yangilab bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    } finally {
      if (mounted) setState(() => _busy = false);
      if (mounted && _reloadPending) {
        _reloadPending = false;
        await _load();
      }
    }
  }

  Future<void> _markAllRead() async {
    if (_busy) return;
    final user = _db.auth.currentUser;
    if (user == null) return;
    setState(() => _busy = true);
    try {
      await _db.from('notifications')
          .update({'is_read': true})
          .eq('recipient_id', user.id)
          .eq('is_read', false);
      if (mounted) {
        setState(() {
          for (final item in _items) { item['is_read'] = true; }
        });
        widget.onUnreadCountChanged?.call(0);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Xabarlarni yangilab bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    } finally {
      if (mounted) setState(() => _busy = false);
      if (mounted && _reloadPending) {
        _reloadPending = false;
        await _load();
      }
    }
  }

  String _dateLabel(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '';
    final local = date.toLocal();
    final two = (int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}.${two(local.month)}.${local.year}  ${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((item) => item['is_read'] != true).length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 8),
          child: Row(children: [
            const Expanded(child: Text('Xabarlar',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
            if (unread > 0)
              TextButton(
                onPressed: _busy ? null : _markAllRead,
                child: const Text('Barchasini o‘qish')),
            IconButton(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
              tooltip: 'Yangilash',
            ),
          ]),
        ),
        if (unread > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('O‘qilmagan xabarlar: $unread',
                style: const TextStyle(color: Color(0xFF1769D2),
                  fontWeight: FontWeight.w700)),
            ),
          ),
        Expanded(
          child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('Xabarlarni yuklash xatosi: $_error')))
              : _items.isEmpty
                ? const Center(child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.notifications_none, size: 52,
                          color: Colors.black38),
                        SizedBox(height: 12),
                        Text('Hozircha xabarlar yo‘q',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                        SizedBox(height: 4),
                        Text('Yangi buyurtmalar haqida xabarlar shu yerda ko‘rinadi.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54)),
                      ],
                    ),
                  ))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final read = item['is_read'] == true;
                      return Card(
                        color: read ? null : const Color(0xFFEAF2FF),
                        child: ListTile(
                          leading: Icon(
                            read ? Icons.notifications_none : Icons.notifications_active,
                            color: read ? Colors.black54 : const Color(0xFF1769D2)),
                          title: Text((item['title'] ?? 'Xabar').toString(),
                            style: TextStyle(fontWeight:
                              read ? FontWeight.w500 : FontWeight.w800)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text((item['body'] ?? '').toString()),
                              const SizedBox(height: 6),
                              Text(_dateLabel(item['created_at']),
                                style: const TextStyle(fontSize: 11,
                                  color: Colors.black54)),
                            ],
                          ),
                          trailing: read ? null : const Icon(
                            Icons.circle, size: 10, color: Color(0xFF1769D2)),
                          onTap: () async {
                            if (!read) await _markRead(item['id'].toString());
                            if (mounted) widget.onOpenOrders?.call();
                          },
                        ),
                      );
                    },
                  ),
        ),
      ],
    );
  }
}

class CreateOrderPage extends StatefulWidget {
  const CreateOrderPage({super.key});
  @override
  State<CreateOrderPage> createState() => _CreateOrderPageState();
}

class _CreateOrderPageState extends State<CreateOrderPage> {
  final form = GlobalKey<FormState>();
  final pickup = TextEditingController(), destination = TextEditingController();
  final description = TextEditingController(), sender = TextEditingController();
  final senderPhone = TextEditingController(), recipient = TextEditingController();
  final recipientPhone = TextEditingController(), weight = TextEditingController();
  bool saving = false;
  bool _loadingAreas = true;
  bool _quoting = false;
  String? _areaError;
  String? _quoteError;
  String? _pickupRegionId;
  String? _pickupCityId;
  String? _destinationRegionId;
  int? _quotedPrice;
  List<Map<String, dynamic>> _regions = [];

  SupabaseClient get _db => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    weight.addListener(_clearQuote);
    _loadServiceAreas();
  }

  void _clearQuote() {
    if (_quotedPrice != null || _quoteError != null) {
      setState(() {
        _quotedPrice = null;
        _quoteError = null;
      });
    }
  }

  Future<void> _loadServiceAreas() async {
    try {
      final regions = await _db.from('service_regions')
          .select('id, name_uz, name_ru, code')
          .eq('is_active', true).order('name_uz');
      final cities = await _db.from('service_cities')
          .select('id, region_id, name_uz, is_active')
          .eq('is_active', true).order('name_uz');
      final regionRows = List<Map<String, dynamic>>.from(regions);
      final cityRows = List<Map<String, dynamic>>.from(cities);
      final originRegion = regionRows.firstWhere(
        (r) => r['code'] == 'QA', orElse: () => <String, dynamic>{});
      if (originRegion.isEmpty) {
        throw Exception('Qashqadaryo xizmati hali sozlanmagan.');
      }
      final originCity = cityRows.firstWhere((c) =>
        c['region_id'].toString() == originRegion['id'].toString() &&
        c['name_uz'].toString().toLowerCase().contains('qarshi'),
        orElse: () => <String, dynamic>{});
      if (originCity.isEmpty) {
        throw Exception('Qarshi jo‘natish shahri xizmat hududida topilmadi.');
      }
      if (!mounted) return;
      setState(() {
        _regions = regionRows;
        _pickupRegionId = originRegion['id'].toString();
        _pickupCityId = originCity['id'].toString();
        _loadingAreas = false;
        _areaError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingAreas = false;
        _areaError = _friendlyError(
          e,
          fallback: 'Xizmat hududlarini yuklab bo‘lmadi. Keyinroq urinib ko‘ring.',
        );
      });
    }
  }

  @override
  void dispose() {
    weight.removeListener(_clearQuote);
    for (final c in [pickup, destination, description, sender, senderPhone,
      recipient, recipientPhone, weight]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget field(TextEditingController c, String label, IconData icon,
      {TextInputType? type, bool optional = false, String? hint,
       int? maxLength, String? Function(String?)? validate}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: c, keyboardType: type, maxLength: maxLength,
      textCapitalization: type == TextInputType.phone || type == TextInputType.number
          ? TextCapitalization.none : TextCapitalization.sentences,
      validator: validate ?? (optional ? null :
        (v) => (v?.trim().isNotEmpty ?? false) ? null : 'Bu maydonni to‘ldiring'),
      decoration: InputDecoration(
        labelText: label, hintText: hint,
        prefixIcon: Icon(icon, color: Theme.of(context).colorScheme.primary),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
      ),
    ),
  );

  Widget _section(String title, String subtitle, IconData icon,
      List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 40, height: 40,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: Theme.of(context).colorScheme.onPrimaryContainer)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ])),
        ]),
        const SizedBox(height: 16),
        ...children,
      ]),
    ),
  );

  String _money(int value) {
    final digits = value.toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(' ');
      out.write(digits[i]);
    }
    return out.toString();
  }

  Future<void> _calculateQuote() async {
    if (_loadingAreas || _pickupCityId == null || _destinationRegionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Avval yetkazish hududini tanlang.')));
      return;
    }
    final grams = int.tryParse(weight.text.trim());
    if (grams == null || grams < 1 || grams > 100000) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Og‘irlik 1–100000 gramm oralig‘ida bo‘lishi kerak.')));
      return;
    }
    setState(() { _quoting = true; _quoteError = null; _quotedPrice = null; });
    try {
      final result = await _db.rpc('quote_delivery_price', params: {
        'p_origin_city_id': _pickupCityId,
        'p_destination_region_id': _destinationRegionId,
        'p_weight_grams': grams,
      });
      final data = Map<String, dynamic>.from(result as Map);
      final amount = int.tryParse(data['price_uzs'].toString());
      if (amount == null || amount < 0) {
        throw Exception('Narx hisob-kitobi noto‘g‘ri natija qaytardi.');
      }
      if (!mounted) return;
      setState(() { _quotedPrice = amount; _quoteError = null; });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _quoteError = _friendlyError(
          e,
          fallback: 'Yetkazish narxini hisoblab bo‘lmadi. Hudud va vaznni tekshiring.',
        );
        _quotedPrice = null;
      });
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Future<void> save() async {
    if (!form.currentState!.validate() || saving) return;
    if (_pickupRegionId == null || _pickupCityId == null || _destinationRegionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Xizmat hududlari yuklanmagan yoki tanlanmagan.')));
      return;
    }
    if (_quotedPrice == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Avval yetkazish narxini hisoblang.')));
      return;
    }
    setState(() => saving = true);
    try {
      final grams = int.parse(weight.text.trim());
      final r = await _db.rpc('create_order', params: {
        'p_pickup_address': pickup.text.trim(),
        'p_destination_address': destination.text.trim(),
        'p_parcel_description': description.text.trim(),
        'p_sender_name': sender.text.trim(),
        'p_sender_phone': senderPhone.text.trim(),
        'p_recipient_name': recipient.text.trim(),
        'p_recipient_phone': recipientPhone.text.trim(),
        'p_weight_grams': grams,
        'p_pickup_region_id': _pickupRegionId,
        'p_pickup_city_id': _pickupCityId,
        'p_destination_region_id': _destinationRegionId,
      });
      final data = Map<String, dynamic>.from(r as Map);
      if (data['success'] != true) throw Exception('Buyurtma yaratilmadi');
      if (!mounted) return;
      final finalPrice = int.tryParse(data['price_uzs'].toString()) ?? _quotedPrice!;
      await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Buyurtma yaratildi'),
        content: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Kuzatuv raqami:'),
            SelectableText(data['tracking_code'].toString(),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            const SizedBox(height: 14),
            const Text('Hisoblangan yetkazish narxi:'),
            Text('${_money(finalPrice)} so‘m',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
          ]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx),
          child: const Text('Yopish'))],
      ));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Buyurtma yaratilmadi. Ma’lumotlarni tekshirib qayta urinib ko‘ring.',
        ))));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Yangi buyurtma',
      style: TextStyle(fontWeight: FontWeight.w800))),
    body: Form(key: form, child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(18), margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(colors: [Color(0xFF0B2454), Color(0xFF1769D2)],
              begin: Alignment.topLeft, end: Alignment.bottomRight)),
          child: const Row(children: [
            Icon(Icons.local_shipping_outlined, color: Colors.white, size: 38),
            SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Jo‘natmangizni yuboring', style: TextStyle(color: Colors.white,
                fontSize: 18, fontWeight: FontWeight.w800)),
              SizedBox(height: 4),
              Text('Ma’lumotlarni kiriting — kuryer topamiz.',
                style: TextStyle(color: Color(0xFFE6ECF7))),
            ])),
          ]),
        ),
        _section('Jo‘natma yo‘nalishi',
          'Boshlanish manzili Qarshi. Yetkazish hududini tanlang.',
          Icons.route_outlined, [
            if (_loadingAreas) const Padding(
              padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator()),
            if (_areaError != null) Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('Xizmat hududlarini yuklash xatosi: $_areaError',
                style: const TextStyle(color: Colors.red))),
            if (!_loadingAreas && _pickupCityId != null) const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.trip_origin, color: Color(0xFF1769D2)),
              title: Text('Qarshi shahri, Qashqadaryo'),
              subtitle: Text('Boshlang‘ich xizmat manzili')),
            DropdownButtonFormField<String>(
              value: _destinationRegionId,
              decoration: const InputDecoration(labelText: 'Yetkazish viloyati yoki hududi',
                prefixIcon: Icon(Icons.map_outlined)),
              items: _regions.map((region) => DropdownMenuItem<String>(
                value: region['id'].toString(),
                child: Text((region['name_uz'] ?? '').toString()))).toList(),
              onChanged: _loadingAreas ? null : (value) {
                setState(() { _destinationRegionId = value; _quotedPrice = null; _quoteError = null; });
              },
              validator: (value) => value == null ? 'Yetkazish hududini tanlang' : null,
            ),
            const SizedBox(height: 12),
            field(pickup, 'Olib ketish manzili', Icons.trip_origin, maxLength: 300,
              validate: (v) => (v?.trim().length ?? 0) >= 5
                ? null : 'Manzil kamida 5 ta belgidan iborat bo‘lsin',
              hint: 'Masalan: Qarshi shahri, Mustaqillik ko‘chasi'),
            field(destination, 'Yetkazish manzili (shahar/tuman va ko‘cha)',
              Icons.location_on_outlined, maxLength: 300,
              validate: (v) => (v?.trim().length ?? 0) >= 5
                ? null : 'Manzil kamida 5 ta belgidan iborat bo‘lsin',
              hint: 'Masalan: Samarqand shahri, Registon ko‘chasi'),
            field(description, 'Jo‘natma tavsifi', Icons.inventory_2_outlined, maxLength: 500,
              validate: (v) => (v?.trim().length ?? 0) >= 2
                ? null : 'Tavsif kamida 2 ta belgidan iborat bo‘lsin',
              hint: 'Masalan: Hujjatlar, kiyim-kechak'),
            field(weight, 'Og‘irligi (gramm)', Icons.scale_outlined,
              type: TextInputType.number,
              validate: (v) {
                final grams = int.tryParse((v ?? '').trim());
                return grams != null && grams >= 1 && grams <= 100000
                  ? null : 'Og‘irlik 1–100000 gramm oralig‘ida bo‘lishi kerak';
              }, hint: 'Masalan: 1500'),
            OutlinedButton.icon(
              onPressed: _quoting ? null : _calculateQuote,
              icon: _quoting ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.calculate_outlined),
              label: Text(_quoting ? 'Narx hisoblanmoqda...' : 'Narxni hisoblash')),
            if (_quotedPrice != null)
              Card(
                color: const Color(0xFFEAF2FF),
                child: ListTile(
                  leading: const Icon(Icons.payments_outlined,
                    color: Color(0xFF1769D2)),
                  title: const Text('Yetkazish narxi'),
                  trailing: Text(
                    '${_money(_quotedPrice!)} so‘m',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            if (_quoteError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Narx hisoblanmadi: $_quoteError',
                  style: const TextStyle(color: Colors.red),
                ),
              ),
          ]),
        _section('Jo‘natuvchi', 'Jo‘natmani topshiradigan shaxs',
          Icons.person_outline, [
            field(sender, 'Ism-familiya', Icons.badge_outlined, maxLength: 100,
              validate: (v) => (v?.trim().length ?? 0) >= 2
                ? null : 'Ism-familiya kamida 2 ta belgidan iborat bo‘lsin'),
            field(senderPhone, 'Telefon raqami', Icons.phone,
              type: TextInputType.phone, maxLength: 30,
              validate: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                return digits.length >= 9 && digits.length <= 15
                  ? null : 'Telefon raqami 9–15 ta raqamdan iborat bo‘lsin';
              }, hint: '+998 90 123 45 67'),
          ]),
        _section('Qabul qiluvchi', 'Jo‘natmani qabul qiladigan shaxs',
          Icons.person_pin_circle_outlined, [
            field(recipient, 'Ism-familiya', Icons.person, maxLength: 100,
              validate: (v) => (v?.trim().length ?? 0) >= 2
                ? null : 'Ism-familiya kamida 2 ta belgidan iborat bo‘lsin'),
            field(recipientPhone, 'Telefon raqami', Icons.phone_android,
              type: TextInputType.phone, maxLength: 30,
              validate: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                return digits.length >= 9 && digits.length <= 15
                  ? null : 'Telefon raqami 9–15 ta raqamdan iborat bo‘lsin';
              }, hint: '+998 90 123 45 67'),
          ]),
        Container(
          padding: const EdgeInsets.all(14), margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(color: const Color(0xFFEAF2FF),
            borderRadius: BorderRadius.circular(16)),
          child: const Row(children: [
            Icon(Icons.verified_user_outlined, color: Color(0xFF1769D2)),
            SizedBox(width: 10),
            Expanded(child: Text(
              'Buyurtma ma’lumotlari xavfsiz saqlanadi. Narx serverda qayta tekshiriladi va buyurtmaga biriktiriladi.',
              style: TextStyle(fontSize: 12, color: Color(0xFF263B5C)))),
          ]),
        ),
        FilledButton.icon(
          onPressed: saving ? null : save,
          icon: saving ? const SizedBox(width: 18, height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.send_rounded),
          label: Text(saving ? 'Yuborilmoqda...' : 'Buyurtmani yaratish'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
        ),
      ],
    )),
  );
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.courierMode});
  final ValueNotifier<bool> courierMode;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  bool _available = false;
  bool _hasCourier = false;
  bool _telegramBusy = false;
  bool _telegramLinked = false;
  String _role = 'customer';
  String _review = 'pending';
  String? _error;
  SupabaseClient get _db => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });
    try {
      final uid = _db.auth.currentUser!.id;
      final p = await _db.from('profiles')
          .select('role, courier_enabled, full_name, phone, city, courier_review, is_available')
          .eq('id', uid).single();
      if (!mounted) return;
      setState(() {
        _role = (p['role'] ?? 'customer').toString();
        _hasCourier = _role == 'courier' || p['courier_enabled'] == true;
        _review = (p['courier_review'] ?? 'pending').toString();
        _available = p['is_available'] == true;
        _name.text = (p['full_name'] ?? '').toString();
        _phone.text = (p['phone'] ?? '').toString();
        _city.text = (p['city'] ?? '').toString();
      });
      await _refreshTelegramStatus();
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(
        e,
        fallback: 'Ma’lumotlarni yuklab bo‘lmadi. Sahifani yangilang.',
      ));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshTelegramStatus() async {
    try {
      final response = await _db.functions.invoke(
        'telegram-link',
        body: {'action': 'status'},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      if (mounted && response.status >= 200 && response.status < 300 && data['ok'] == true) {
        setState(() => _telegramLinked = data['linked'] == true);
      }
    } catch (_) {
      // Telegram is optional; profile access must continue if its function is not configured.
    }
  }

  Future<void> _createTelegramLink() async {
    if (_telegramBusy) return;
    setState(() => _telegramBusy = true);
    try {
      final response = await _db.functions.invoke(
        'telegram-link',
        body: {'action': 'create_link'},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final link = data['deep_link']?.toString() ?? '';
      if (response.status < 200 || response.status >= 300 ||
          data['ok'] != true || !link.startsWith('https://t.me/')) {
        throw Exception(data['error'] ?? 'Telegram havolasini yaratib bo‘lmadi.');
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Telegram’ni bog‘lash'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Havola 10 daqiqa amal qiladi. Uni Telegram’da ochib, botdagi Start tugmasini bosing.'),
              const SizedBox(height: 12),
              SelectableText(link),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Yopish'),
            ),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: link));
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Telegram havolasi nusxalandi.')),
                );
              },
              icon: const Icon(Icons.copy),
              label: const Text('Havolani nusxalash'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          error,
          fallback: 'Telegram akkauntini bog‘lab bo‘lmadi. Qayta urinib ko‘ring.',
        ))),
      );
    } finally {
      if (mounted) setState(() => _telegramBusy = false);
    }
  }

  Future<void> _unlinkTelegram() async {
    if (_telegramBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Telegramni uzish'),
        content: const Text('Telegram orqali buyurtma xabarlari kelishi to‘xtaydi. Davom etasizmi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Uzish')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _telegramBusy = true);
    try {
      final response = await _db.functions.invoke(
        'telegram-link',
        body: {'action': 'unlink'},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      if (response.status < 200 || response.status >= 300 || data['ok'] != true) {
        throw Exception(data['error'] ?? 'Telegram akkauntini uzib bo‘lmadi.');
      }
      if (mounted) {
        setState(() => _telegramLinked = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Telegram akkaunti uzildi.')),
        );
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          error,
          fallback: 'Telegram akkauntini uzib bo‘lmadi. Qayta urinib ko‘ring.',
        ))),
      );
    } finally {
      if (mounted) setState(() => _telegramBusy = false);
    }
  }

  Future<void> _saveProfile() async {
    if (_busy) return;
    final nameLength = _name.text.trim().length;
    final phoneDigits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (nameLength < 2 || nameLength > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ism-familiya 2–100 belgi oralig‘ida bo‘lishi kerak.')),
      );
      return;
    }
    if (_phone.text.trim().isNotEmpty &&
        (phoneDigits.length < 9 || phoneDigits.length > 15)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Telefon raqami 9–15 ta raqamdan iborat bo‘lsin.')),
      );
      return;
    }
    if (_city.text.trim().isNotEmpty &&
        (_city.text.trim().length < 2 || _city.text.trim().length > 100)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Shahar nomi 2–100 belgi oralig‘ida bo‘lsin.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _db.rpc('update_my_profile', params: {
        'p_full_name': _name.text.trim(),
        'p_phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        'p_city': _city.text.trim().isEmpty ? null : _city.text.trim(),
      });
      final data = Map<String, dynamic>.from(result as Map);
      if (data['success'] != true) throw Exception('Profil saqlanmadi');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil ma’lumotlari saqlandi.')),
        );
      }
      await _loadProfile();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_friendlyError(
            e,
            fallback: 'Profil ma’lumotlarini saqlab bo‘lmadi. Qayta urinib ko‘ring.',
          ))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _registerCourier() async {
    if (_busy) return;
    final nameLength = _name.text.trim().length;
    final phoneDigits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    final cityLength = _city.text.trim().length;
    if (nameLength < 2 || nameLength > 100 ||
        phoneDigits.length < 9 || phoneDigits.length > 15 ||
        cityLength < 2 || cityLength > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ism va shahar 2–100 belgi, telefon esa 9–15 raqam bo‘lishi kerak.')));
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await _db.rpc('register_as_courier', params: {
        'p_full_name': _name.text.trim(),
        'p_phone': _phone.text.trim(),
        'p_city': _city.text.trim(),
      });
      final data = Map<String, dynamic>.from(r as Map);
      if (data['success'] != true) throw Exception('Kuryer ro‘yxati yaratilmadi');
      _hasCourier = true;
      widget.courierMode.value = true;
      unawaited(_saveCourierModePreference(true));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kuryer profili yaratildi. Endi faol holatni yoqing.')));
      await _loadProfile();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Kuryer profilini yaratib bo‘lmadi. Ma’lumotlarni tekshiring.',
        ))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setAvailability(bool value) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _db.rpc('set_courier_availability', params: {'p_available': value});
      if (mounted) setState(() => _available = value);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(value
          ? 'Siz faol kuryersiz. Ochiq buyurtmalar ko‘rinadi.'
          : 'Kuryer faoliyati vaqtincha to‘xtatildi.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Kuryer holatini o‘zgartirib bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _db.auth.currentUser;
    final isCourier = _hasCourier && widget.courierMode.value;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text('Profil',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Card(child: ListTile(
          leading: const Icon(Icons.person_outline),
          title: Text(user?.email ?? 'Foydalanuvchi'),
          subtitle: Text('Hisob turi: ' + (_role == 'admin'
              ? 'Administrator'
              : (_hasCourier || _role == 'courier') ? 'Kuryer + Mijoz' : 'Mijoz')),
        )),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: ThemePreferences.mode,
              builder: (context, mode, _) => DropdownButtonFormField<ThemeMode>(
                value: mode,
                decoration: const InputDecoration(
                  labelText: 'Tashqi ko‘rinish',
                  prefixIcon: Icon(Icons.brightness_6_outlined),
                  border: InputBorder.none,
                ),
                items: const [
                  DropdownMenuItem(
                    value: ThemeMode.system,
                    child: Text('Avtomatik (telefon sozlamasi)'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.light,
                    child: Text('Kunduzgi rejim'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.dark,
                    child: Text('Tungi rejim'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) ThemePreferences.setMode(value);
                },
              ),
            ),
          ),
        ),
        if (!_loading && _error == null) ...[
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.telegram, color: Color(0xFF229ED9), size: 30),
              title: Text(_telegramLinked ? 'Telegram akkaunti ulangan' : 'Telegram akkauntini bog‘lash',
                style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(_telegramLinked
                ? 'Buyurtma bildirishnomalari Telegram’ga yuboriladi.'
                : 'Buyurtma bildirishnomalarini Telegram orqali olish uchun.'),
              trailing: _telegramBusy
                ? const SizedBox(width: 22, height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'Ulanish holatini tekshirish',
                      onPressed: _refreshTelegramStatus,
                      icon: const Icon(Icons.refresh),
                    ),
                    if (_telegramLinked)
                      IconButton(
                        tooltip: 'Telegramni uzish',
                        onPressed: _unlinkTelegram,
                        icon: const Icon(Icons.link_off),
                      )
                    else
                      const Icon(Icons.link),
                  ]),
              onTap: _telegramBusy || _telegramLinked ? null : _createTelegramLink,
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Shaxsiy ma’lumotlar',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _name,
                    maxLength: 100,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Ism-familiya',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _phone,
                    maxLength: 30,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Telefon raqami',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _city,
                    maxLength: 100,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Shahar',
                      prefixIcon: Icon(Icons.location_city_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : _saveProfile,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Ma’lumotlarni saqlash'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (!_loading && _error == null && !isCourier && _role != 'admin') ...[
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => Navigator.push<bool>(
              context,
              MaterialPageRoute(builder: (_) => const CreateOrderPage()),
            ),
            icon: const Icon(Icons.add_shopping_cart_rounded),
            label: const Text('Yangi buyurtma yaratish'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
            ),
          ),
        ],
        if (_loading) const Center(child: Padding(
          padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
        else if (_error != null) Card(child: Padding(
          padding: const EdgeInsets.all(14), child: Text('Profilni yuklash xatosi: $_error')))
        else if (_role == 'customer' && !_hasCourier) ...[
          const SizedBox(height: 14),
          const Text('Kuryer bo‘lish',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('Mijoz akkauntingiz saqlanadi. Kuryer xizmatlari ham shu akkauntga qo‘shiladi.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _registerCourier,
            icon: _busy ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)) : const Icon(Icons.local_shipping_outlined),
            label: Text(_busy ? 'Saqlanmoqda...' : 'Kuryer sifatida ro‘yxatdan o‘tish'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50))),
        ] else if (isCourier) ...[
          const SizedBox(height: 14),
          Card(child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Kuryer kabineti', style: TextStyle(fontSize:19,fontWeight:FontWeight.w800)),
              const SizedBox(height: 8),
              Text('Ko‘rib chiqish holati: ' + (_review == 'approved' ? 'Tasdiqlangan' : _review == 'rejected' ? 'Rad etilgan' : 'Kutilmoqda')),
              const SizedBox(height: 6),
              const Text('Ochiq buyurtmalarni ko‘rish va qabul qilish uchun faol holatni yoqing. Administrator tasdig‘i kutilayotgan bo‘lsa ham faol kuryer buyurtmalarni ko‘ra oladi.'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Kuryer faol'),
                subtitle: Text(_available ? 'Ochiq buyurtmalarni qabul qilishingiz mumkin' : 'Hozir buyurtmalar ko‘rinmaydi'),
                value: _available,
                onChanged: _busy ? null : _setAvailability,
              ),
            ]),
          )),
        ] else if (_role == 'courier' && !isCourier) ...[
          const SizedBox(height: 14),
          const Card(
            child: ListTile(
              leading: Icon(Icons.shopping_bag_outlined, color: Color(0xFF1A73E8)),
              title: Text('Mijoz rejimi'),
              subtitle: Text('Buyurtma berish va jo‘natmalaringizni kuzatish uchun Buyurtmalar bo‘limiga o‘ting.'),
            ),
          ),
        ],
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: () async { await _db.auth.signOut(); },
          icon: const Icon(Icons.logout),
          label: const Text('Hisobdan chiqish'),
        ),
      ],
    );
  }
}


class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> with WidgetsBindingObserver {
  SupabaseClient get _db => Supabase.instance.client;
  bool _loading = true;
  bool _loadingRequest = false;
  bool _authorized = false;
  String? _error;
  List<Map<String, dynamic>> _couriers = [];
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _regions = [];
  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> _tariffs = [];
  String _orderSearch = '';
  String _orderStatusFilter = 'all';
  bool _loadingMoreOrders = false;
  bool _hasMoreOrders = true;
  String _staffRole = '';
  List<Map<String, dynamic>> _staff = [];
  List<Map<String, dynamic>> _allProfiles = [];
  List<Map<String, dynamic>> _auditLogs = [];
  List<Map<String, dynamic>> _deletedOrders = [];
  Map<String, dynamic> _summary = {};

  bool get _canManageOrders => const ['super_admin', 'admin', 'operator'].contains(_staffRole);
  bool get _canReviewCouriers => const ['super_admin', 'admin'].contains(_staffRole);
  bool get _canManageCatalog => const ['super_admin', 'admin'].contains(_staffRole);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted || _loadingRequest) return;
    _loadingRequest = true;
    setState(() { _loading = true; _authorized = false; _error = null; _couriers = []; _orders = []; _regions = []; _cities = []; _tariffs = []; _staff = []; _allProfiles = []; _auditLogs = []; _deletedOrders = []; _summary = {}; });
    try {
      // Himoya ikki qatlamli: tab mijoz/kuryerga ko‘rinmaydi,
      // sahifaning o‘zi ham serverdagi rolni qayta tekshiradi.
      final uid = _db.auth.currentUser?.id;
      if (uid == null) {
        throw Exception('Admin panel uchun tizimga kiring.');
      }
      // Serverdagi admin_memberships jadvali yagona vakolat manbai.
      // profiles.role mijoz/kuryer profili bilan bog‘liq bo‘lishi mumkin;
      // shu sababli uni administrator vakolatini aniqlashda ishlatmaymiz.
      final membership = await _db.rpc('get_my_admin_membership');
      final membershipRows = membership is List ? membership : [];
      final myMembership = membershipRows.isEmpty
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(membershipRows.first as Map);
      final role = (myMembership['staff_role'] ?? '').toString();
      const allowedRoles = ['super_admin', 'admin', 'operator', 'supervisor'];
      if (myMembership['is_active'] != true || !allowedRoles.contains(role)) {
        if (mounted) {
          setState(() {
            _authorized = false;
            _staffRole = '';
            _error = 'Faol administrator vakolati topilmadi.';
            _couriers = [];
            _orders = [];
            _regions = [];
            _tariffs = [];
            _staff = [];
            _allProfiles = [];
            _auditLogs = [];
            _deletedOrders = [];
            _summary = {};
          });
        }
        return;
      }
      if (mounted) setState(() {
        _authorized = true;
        _staffRole = role;
      });
      final results = await Future.wait<dynamic>([
        _db.from('profiles')
          .select('id, full_name, phone, city, courier_review, is_available, created_at')
          .or('role.eq.courier,courier_enabled.eq.true')
          .order('created_at', ascending: false)
          .limit(50),
        _db.from('orders')
          .select('id, status, tracking_code, created_at, price_uzs, customer_id, courier_id, pickup_address, destination_address, parcel_description, weight_grams')
          .order('created_at', ascending: false)
          .limit(100),
        _db.from('service_regions')
          .select('id, name_uz, name_ru, code, is_active')
          .order('name_uz'),
        _db.from('tariffs')
          .select('id, name, route_type, origin_region_id, origin_city_id, destination_region_id, base_price_uzs, included_weight_grams, extra_kg_price_uzs, is_active')
          .order('name'),
        // Staff directory is Super Admin-only. Do not let a denied staff query
        // block the entire dashboard for regular admins/operators.
        _staffRole == 'super_admin'
            ? _db.from('admin_memberships').select('user_id, staff_role, is_active, created_at').order('created_at', ascending: false)
            : Future.value(<Map<String, dynamic>>[]),
        _staffRole == 'super_admin'
            ? _db.from('profiles').select('id, full_name, phone, city, role').order('full_name')
            : Future.value(<Map<String, dynamic>>[]),
        _db.rpc('admin_dashboard_summary'),
        _db.from('service_cities').select('id, region_id, name_uz, name_ru, is_active').order('name_uz'),
      ]);
      List<Map<String, dynamic>> auditRows = [];
      List<Map<String, dynamic>> deletedRows = [];
      if (_staffRole == 'super_admin') {
        final deleted = await _db.rpc('super_admin_list_deleted_orders');
        if (deleted is List) deletedRows = List<Map<String, dynamic>>.from(deleted);
        final rows = await _db.from('admin_audit_logs')
            .select('action, target_user_id, details, created_at')
            .order('created_at', ascending: false)
            .limit(100);
        auditRows = List<Map<String, dynamic>>.from(rows);
      }
      if (!mounted) return;
      setState(() {
        _couriers = List<Map<String, dynamic>>.from(results[0] as List);
        _orders = List<Map<String, dynamic>>.from(results[1] as List);
        _hasMoreOrders = (results[1] as List).length == 100;
        _regions = List<Map<String, dynamic>>.from(results[2] as List);
        _tariffs = List<Map<String, dynamic>>.from(results[3] as List);
        _staff = List<Map<String, dynamic>>.from(results[4] as List);
        _allProfiles = List<Map<String, dynamic>>.from(results[5] as List);
        _summary = Map<String, dynamic>.from(results[6] as Map);
        _cities = List<Map<String, dynamic>>.from(results[7] as List);
        _auditLogs = auditRows;
        _deletedOrders = deletedRows;
      });
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(
        e,
        fallback: 'Ma’lumotlarni yuklab bo‘lmadi. Sahifani yangilang.',
      ));
    } finally {
      _loadingRequest = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _restoreOrder(Map<String, dynamic> order) async {
    if (_staffRole != 'super_admin') return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buyurtmani tiklash'),
        content: Text('“${order['tracking_code'] ?? 'Buyurtma'}” tarixga qaytarilsinmi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Tiklash')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _db.rpc('super_admin_restore_order', params: {'p_order_id': order['id'].toString()});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Buyurtma tarixi tiklandi.')));
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
        e,
        fallback: 'Buyurtma tarixini tiklab bo‘lmadi. Qayta urinib ko‘ring.',
      ))));
    }
  }

  Future<void> _manageStaff([Map<String, dynamic>? staff]) async {
    if (_staffRole != 'super_admin') return;
    final currentId = staff?['user_id']?.toString();
    String? selectedId = currentId;
    String selectedRole = (staff?['staff_role'] ?? 'admin').toString();
    bool active = staff?['is_active'] != false;
    final candidates = _allProfiles.where((p) => p['id']?.toString() != _db.auth.currentUser?.id && (staff != null || !_staff.any((s) => s['user_id'].toString() == p['id'].toString()))).toList();
    if (staff == null && candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tayinlash uchun boshqa foydalanuvchi topilmadi. Avval u ilovada ro‘yxatdan o‘tsin.')));
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(staff == null ? 'Xodim tayinlash' : 'Xodim vakolatini tahrirlash'),
          content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (staff == null) DropdownButtonFormField<String>(
              value: selectedId, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Foydalanuvchi'),
              items: candidates.map((p) => DropdownMenuItem<String>(value: p['id'].toString(), child: Text('${p['full_name'] ?? 'Ismsiz'} • ${p['phone'] ?? 'telefon yo‘q'}'))).toList(),
              onChanged: (v) => setDialogState(() => selectedId = v),
            ) else ListTile(contentPadding: EdgeInsets.zero, title: Text((staff['full_name'] ?? staff['user_id']).toString()), subtitle: Text((staff['phone'] ?? '').toString())),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: selectedRole, decoration: const InputDecoration(labelText: 'Lavozim'),
              items: const [DropdownMenuItem(value: 'admin', child: Text('Administrator')), DropdownMenuItem(value: 'operator', child: Text('Operator')), DropdownMenuItem(value: 'supervisor', child: Text('Nazoratchi'))],
              onChanged: (v) => setDialogState(() => selectedRole = v ?? 'admin'),
            ),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: active, onChanged: (v) => setDialogState(() => active = v), title: const Text('Akkaunt faol')),
          ])),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Bekor qilish')), FilledButton(onPressed: selectedId == null ? null : () => Navigator.pop(dialogContext, true), child: const Text('Saqlash'))],
        ),
      ),
    );
    if (saved != true || selectedId == null || !mounted) return;
    try {
      await _db.rpc('super_admin_manage_staff', params: {'p_user_id': selectedId, 'p_staff_role': selectedRole, 'p_is_active': active});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Xodim vakolati saqlandi.')));
      await _load();
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
      e,
      fallback: 'Xodim vakolatini saqlab bo‘lmadi. Qayta urinib ko‘ring.',
    )))); }
  }
  Future<void> _loadMoreOrders() async {
    if (!_authorized || _loadingMoreOrders || !_hasMoreOrders || !mounted) return;
    setState(() => _loadingMoreOrders = true);
    try {
      final start = _orders.length;
      final rows = await _db.from('orders')
          .select('id, status, tracking_code, created_at, price_uzs, customer_id, courier_id, pickup_address, destination_address, parcel_description, weight_grams')
          .order('created_at', ascending: false)
          .range(start, start + 99);
      if (!mounted) return;
      final existingIds = _orders.map((order) => order['id'].toString()).toSet();
      final additions = List<Map<String, dynamic>>.from(rows)
          .where((order) => !existingIds.contains(order['id'].toString()))
          .toList();
      setState(() {
        _orders = [..._orders, ...additions];
        _hasMoreOrders = rows.length == 100;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_friendlyError(
            e,
            fallback: 'Keyingi buyurtmalarni yuklab bo‘lmadi. Qayta urinib ko‘ring.',
          ))),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingMoreOrders = false);
    }
  }

  Future<void> _manageOrder(Map<String, dynamic> order) async {
    if (!_authorized) return;
    final orderId = order['id'].toString();
    Map<String, dynamic>? contacts;
    List<Map<String, dynamic>> history = [];
    try {
      final contactRows = await _db.rpc('get_order_contacts', params: {
        'p_order_ids': [orderId],
      });
      contacts = (contactRows as List).isEmpty
          ? null
          : Map<String, dynamic>.from(contactRows.first as Map);
    } catch (_) {
      contacts = null;
    }
    try {
      final rows = await _db.from('order_events')
          .select('status, note, created_at')
          .eq('order_id', orderId)
          .order('created_at', ascending: false)
          .limit(30);
      history = List<Map<String, dynamic>>.from(rows);
    } catch (_) {
      history = [];
    }
    if (!mounted) return;

    String? selectedCourier = order['courier_id']?.toString();
    final note = TextEditingController();
    final currentStatus = (order['status'] ?? '').toString();
    final canManage = _canManageOrders && (currentStatus == 'pending' || currentStatus == 'assigned');
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Buyurtma: ${order['tracking_code'] ?? ''}'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Holati: ${_statusLabel(currentStatus)}',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  const Text('Yo‘nalish', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text('Olish: ${order['pickup_address'] ?? 'Ko‘rsatilmagan'}'),
                  Text('Yetkazish: ${order['destination_address'] ?? 'Ko‘rsatilmagan'}'),
                  const SizedBox(height: 10),
                  const Text('Jo‘natma', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text((order['parcel_description'] ?? 'Tavsif yo‘q').toString()),
                  Text('Vazn: ${order['weight_grams'] == null ? 'Ko‘rsatilmagan' : '${order['weight_grams']} g'}'),
                  const SizedBox(height: 10),
                  const Text('Aloqa ma’lumotlari', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text('Jo‘natuvchi: ${contacts?['sender_name'] ?? '—'} • ${contacts?['sender_phone'] ?? '—'}'),
                  Text('Qabul qiluvchi: ${contacts?['recipient_name'] ?? '—'} • ${contacts?['recipient_phone'] ?? '—'}'),
                  const SizedBox(height: 12),
                  const Text('Buyurtma tarixi', style: TextStyle(fontWeight: FontWeight.w800)),
                  if (history.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text('Hozircha tarix yozuvlari yo‘q.'),
                    ),
                  for (final event in history)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.circle, size: 9, color: Color(0xFF1769D2)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_statusLabel((event['status'] ?? '').toString()),
                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                                if ((event['note'] ?? '').toString().trim().isNotEmpty)
                                  Text(event['note'].toString()),
                                Text(
                                  DateTime.tryParse((event['created_at'] ?? '').toString())
                                      ?.toLocal().toString().substring(0, 16) ?? '',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (canManage) ...[
                    const Text('Kuryer biriktirish', style: TextStyle(fontWeight: FontWeight.w800)),
                    DropdownButtonFormField<String>(
                      value: selectedCourier,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Kuryerni tanlang'),
                      items: _couriers.map((courier) => DropdownMenuItem<String>(
                        value: courier['id'].toString(),
                        child: Text((courier['full_name'] ?? 'Kuryer').toString()),
                      )).toList(),
                      onChanged: (value) => setDialogState(() => selectedCourier = value),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: note,
                      maxLength: 300,
                      decoration: const InputDecoration(
                        labelText: 'Izoh (ixtiyoriy)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ] else
                    Text(_canManageOrders ? 'Bu buyurtma yakuniy holatda. O‘zgartirish mumkin emas.' : 'Sizda buyurtmani o‘zgartirish vakolati yo‘q. Tafsilotlar faqat ko‘rish uchun.',
                      style: TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Yopish'),
            ),
            if (canManage) ...[
              FilledButton.tonal(
                onPressed: selectedCourier == null ? null : () => Navigator.pop(dialogContext, 'assign'),
                child: const Text('Biriktirish'),
              ),
              if (_canReviewCouriers) ...[
                OutlinedButton(
                  onPressed: () => Navigator.pop(dialogContext, 'cancel'),
                  child: const Text('Bekor qilish'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, 'fail'),
                  child: const Text('Muvaffaqiyatsiz'),
                ),
              ],
            ],
            if (_staffRole == 'super_admin')
              TextButton.icon(
                onPressed: () => Navigator.pop(dialogContext, 'delete_history'),
                icon: const Icon(Icons.delete_forever_outlined, color: Colors.red),
                label: const Text('Tarixdan o‘chirish', style: TextStyle(color: Colors.red)),
              ),
          ],
        ),
      ),
    );

    if (action == null || !mounted) {
      note.dispose();
      return;
    }
    try {
      if (action == 'delete_history') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (confirmContext) => AlertDialog(
            title: const Text('Buyurtma tarixini o‘chirish'),
            content: const Text(
              'Ushbu buyurtma mijoz, kuryer va odatiy administratorlar tarixidan yashiriladi. '
              'Audit jurnali saqlanadi. Bu amalni faqat Super Admin bajarishi mumkin.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(confirmContext, false),
                child: const Text('Bekor qilish'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(confirmContext, true),
                child: const Text('O‘chirish'),
              ),
            ],
          ),
        );
        if (confirmed != true) return;
        await _db.rpc('super_admin_delete_order', params: {
          'p_order_id': orderId,
          'p_reason': note.text.trim().isEmpty ? null : note.text.trim(),
        });
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Buyurtma tarixi Super Admin tomonidan yashirildi. Audit yozuvi saqlandi.')),
        );
        await _load();
        return;
      }
      final result = await _db.rpc('admin_manage_order', params: {
        'p_order_id': orderId,
        'p_action': action,
        'p_courier_id': action == 'assign' ? selectedCourier : null,
        'p_note': note.text.trim().isEmpty ? null : note.text.trim(),
      });
      if (!mounted) return;
      final data = result is Map ? result : <String, dynamic>{};
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(data['success'] == true
          ? 'Buyurtma yangilandi.'
          : 'Buyurtma holati yangilanmadi.'),
      ));
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Buyurtmani yangilab bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    } finally {
      note.dispose();
    }
  }

  Future<void> _setCourierAvailability(Map<String, dynamic> courier, bool available) async {
    if (!_canReviewCouriers) return;
    try {
      await _db.rpc('admin_set_courier_availability', params: {
        'p_profile_id': courier['id'].toString(),
        'p_available': available,
        'p_note': 'Admin panel orqali o‘zgartirildi',
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(available ? 'Kuryer faollashtirildi.' : 'Kuryer vaqtincha oflayn qilindi.'),
      ));
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Kuryer holatini o‘zgartirib bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    }
  }

  Future<void> _reviewCourier(String id, String review) async {
    if (!_canReviewCouriers) return;
    try {
      await _db.rpc('admin_set_courier_review', params: {
        'p_profile_id': id,
        'p_review': review,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(review == 'approved'
          ? 'Kuryer tasdiqlandi.'
          : review == 'rejected' ? 'Kuryer rad etildi.' : 'Holat yangilandi.'),
      ));
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Amal bajarilmadi. Ruxsat va internet aloqasini tekshiring.',
        ))));
    }
  }

  Future<void> _editRegion([Map<String, dynamic>? region]) async {
    if (!_canManageCatalog) return;
    final nameUz = TextEditingController(text: (region?['name_uz'] ?? '').toString());
    final nameRu = TextEditingController(text: (region?['name_ru'] ?? '').toString());
    final code = TextEditingController(text: (region?['code'] ?? '').toString());
    bool active = region?['is_active'] == true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(region == null ? 'Xizmat hududini qo‘shish' : 'Hududni tahrirlash'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameUz, decoration: const InputDecoration(labelText: 'Hudud nomi (o‘zbekcha)')),
            TextField(controller: nameRu, decoration: const InputDecoration(labelText: 'Hudud nomi (ruscha)')),
            TextField(controller: code, decoration: const InputDecoration(labelText: 'Kod (ixtiyoriy)')),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: active,
              onChanged: (value) => setDialogState(() => active = value),
              title: const Text('Xizmat faol')),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Bekor qilish')),
            FilledButton(onPressed: () {
              if (nameUz.text.trim().isEmpty || nameRu.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('O‘zbekcha va ruscha nomlarni kiriting.')));
                return;
              }
              Navigator.pop(dialogContext, true);
            }, child: const Text('Saqlash')),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) {
      nameUz.dispose(); nameRu.dispose(); code.dispose();
      return;
    }
    try {
      final values = {
        'name_uz': nameUz.text.trim(),
        'name_ru': nameRu.text.trim(),
        'code': code.text.trim().isEmpty ? null : code.text.trim(),
        'is_active': active,
      };
      if (region == null) {
        await _db.from('service_regions').insert(values);
      } else {
        await _db.from('service_regions').update(values).eq('id', region['id']);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Xizmat hududi saqlandi.')));
        await _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
        e,
        fallback: 'Xizmat hududini saqlab bo‘lmadi. Ma’lumotlarni tekshiring.',
      ))));
    } finally {
      nameUz.dispose(); nameRu.dispose(); code.dispose();
    }
  }

  String _regionNameForCity(Map<String, dynamic> city) {
    for (final region in _regions) {
      if (region['id']?.toString() == city['region_id']?.toString()) {
        return (region['name_uz'] ?? '').toString();
      }
    }
    return 'Hudud topilmadi';
  }

  Future<void> _editCity([Map<String, dynamic>? city]) async {
    if (!_canManageCatalog) return;
    if (_regions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Avval xizmat hududini qo‘shing.')));
      return;
    }
    final nameUz = TextEditingController(text: (city?['name_uz'] ?? '').toString());
    final nameRu = TextEditingController(text: (city?['name_ru'] ?? '').toString());
    String? regionId = city?['region_id']?.toString() ?? _regions.first['id'].toString();
    bool active = city?['is_active'] == true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(city == null ? 'Shahar qo‘shish' : 'Shaharni tahrirlash'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameUz, decoration: const InputDecoration(labelText: 'Shahar nomi (o‘zbekcha)')),
            TextField(controller: nameRu, decoration: const InputDecoration(labelText: 'Shahar nomi (ruscha)')),
            DropdownButtonFormField<String>(
              value: regionId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Xizmat hududi'),
              items: _regions.map((region) => DropdownMenuItem<String>(
                value: region['id'].toString(),
                child: Text((region['name_uz'] ?? '').toString()),
              )).toList(),
              onChanged: (value) => setDialogState(() => regionId = value),
            ),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: active,
              onChanged: (value) => setDialogState(() => active = value),
              title: const Text('Shahar xizmati faol')),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Bekor qilish')),
            FilledButton(onPressed: () {
              if (nameUz.text.trim().isEmpty || nameRu.text.trim().isEmpty || regionId == null) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Barcha maydonlarni to‘ldiring.')));
                return;
              }
              Navigator.pop(dialogContext, true);
            }, child: const Text('Saqlash')),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) {
      nameUz.dispose(); nameRu.dispose();
      return;
    }
    try {
      final values = {'name_uz': nameUz.text.trim(), 'name_ru': nameRu.text.trim(), 'region_id': regionId, 'is_active': active};
      if (city == null) {
        await _db.from('service_cities').insert(values);
      } else {
        await _db.from('service_cities').update(values).eq('id', city['id']);
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Shahar saqlandi.')));
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
        e,
        fallback: 'Shaharni saqlab bo‘lmadi. Ma’lumotlarni tekshiring.',
      ))));
    } finally {
      nameUz.dispose(); nameRu.dispose();
    }
  }

  Future<void> _setCityActive(Map<String, dynamic> city, bool active) async {
    if (!_canManageCatalog) return;
    try {
      await _db.from('service_cities').update({'is_active': active}).eq('id', city['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Shahar holatini o‘zgartirib bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    }
  }

  String _cityNameForId(dynamic id) {
    if (id == null) return 'Shahar tanlanmagan';
    final city = _cities.firstWhere(
      (item) => item['id'].toString() == id.toString(),
      orElse: () => <String, dynamic>{});
    return (city['name_uz'] ?? 'Shahar topilmadi').toString();
  }

  String _regionNameForId(dynamic id) {
    if (id == null) return 'Hudud tanlanmagan';
    final region = _regions.firstWhere(
      (item) => item['id'].toString() == id.toString(),
      orElse: () => <String, dynamic>{});
    return (region['name_uz'] ?? 'Hudud topilmadi').toString();
  }

  Future<void> _editTariff([Map<String, dynamic>? tariff]) async {
    if (!_canManageCatalog) return;
    final activeCities = _cities.where((city) => city['is_active'] == true).toList();
    final activeRegions = _regions.where((region) => region['is_active'] == true).toList();
    if (activeCities.isEmpty || activeRegions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Avval faol xizmat shahri va hududlarini kiriting.')));
      return;
    }

    final name = TextEditingController(text: (tariff?['name'] ?? '').toString());
    String? originCityId = tariff?['origin_city_id']?.toString();
    if (!activeCities.any((city) => city['id'].toString() == originCityId)) {
      final qarshi = activeCities.where((city) =>
        city['name_uz'].toString().toLowerCase().contains('qarshi')).toList();
      originCityId = (qarshi.isNotEmpty ? qarshi.first : activeCities.first)['id'].toString();
    }
    String? destinationRegionId = tariff?['destination_region_id']?.toString();
    if (!activeRegions.any((region) => region['id'].toString() == destinationRegionId)) {
      destinationRegionId = activeRegions.first['id'].toString();
    }
    final price = TextEditingController(text: (tariff?['base_price_uzs'] ?? '').toString());
    final included = TextEditingController(text: (tariff?['included_weight_grams'] ?? 1000).toString());
    final extra = TextEditingController(text: (tariff?['extra_kg_price_uzs'] ?? 0).toString());
    bool active = tariff?['is_active'] == true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(tariff == null ? 'Yo‘nalish tarifi qo‘shish' : 'Yo‘nalish tarifini tahrirlash'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              value: originCityId, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Jo‘natish shahri'),
              items: activeCities.map((city) => DropdownMenuItem<String>(
                value: city['id'].toString(),
                child: Text('${city['name_uz']} — ${_regionNameForId(city['region_id'])}'),
              )).toList(),
              onChanged: (value) => setDialogState(() => originCityId = value),
            ),
            DropdownButtonFormField<String>(
              value: destinationRegionId, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Yetkazish hududi'),
              items: activeRegions.map((region) => DropdownMenuItem<String>(
                value: region['id'].toString(),
                child: Text((region['name_uz'] ?? '').toString()),
              )).toList(),
              onChanged: (value) => setDialogState(() => destinationRegionId = value),
            ),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Tarif nomi')),
            TextField(controller: price, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Boshlang‘ich narx (so‘m)')),
            TextField(controller: included, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Narx ichidagi vazn (gramm)')),
            TextField(controller: extra, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Har boshlangan qo‘shimcha 1 kg narxi (so‘m)')),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: active,
              onChanged: (value) => setDialogState(() => active = value),
              title: const Text('Tarif faol')),
            const SizedBox(height: 4),
            const Text('Narx ichidagi vazndan oshgan har bir boshlangan 1 kg uchun qo‘shimcha haq qo‘shiladi.',
              style: TextStyle(fontSize: 12, color: Colors.black54)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Bekor qilish')),
            FilledButton(onPressed: () {
              final p = int.tryParse(price.text.trim());
              final w = int.tryParse(included.text.trim());
              final x = int.tryParse(extra.text.trim());
              if (originCityId == null || destinationRegionId == null ||
                  p == null || p < 0 || w == null || w <= 0 || x == null || x < 0) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Yo‘nalish, narx va vazn ma’lumotlarini tekshiring.')));
                return;
              }
              Navigator.pop(dialogContext, true);
            }, child: const Text('Saqlash')),
          ],
        ),
      ),
    );

    if (saved != true || !mounted) {
      name.dispose(); price.dispose(); included.dispose(); extra.dispose();
      return;
    }
    try {
      final originCity = activeCities.firstWhere(
        (city) => city['id'].toString() == originCityId);
      final destinationRegion = activeRegions.firstWhere(
        (region) => region['id'].toString() == destinationRegionId);
      final generatedName = '${originCity['name_uz']} → ${destinationRegion['name_uz']}';
      final values = {
        'name': name.text.trim().isEmpty ? generatedName : name.text.trim(),
        'route_type': 'inter_city',
        'origin_region_id': originCity['region_id'],
        'origin_city_id': originCityId,
        'destination_region_id': destinationRegionId,
        'base_price_uzs': int.parse(price.text.trim()),
        'included_weight_grams': int.parse(included.text.trim()),
        'extra_kg_price_uzs': int.parse(extra.text.trim()),
        'is_active': active,
      };
      if (tariff == null) {
        await _db.from('tariffs').insert(values);
      } else {
        await _db.from('tariffs').update(values).eq('id', tariff['id']);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Yo‘nalish tarifi saqlandi.')));
        await _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Tarifni saqlab bo‘lmadi. Narx va vazn qiymatlarini tekshiring.',
        ))));
    } finally {
      name.dispose(); price.dispose(); included.dispose(); extra.dispose();
    }
  }

  Future<void> _setRegionActive(Map<String, dynamic> region, bool active) async {
    if (!_canManageCatalog) return;
    try {
      await _db.from('service_regions').update({'is_active': active}).eq('id', region['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Hudud holatini o‘zgartirib bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    }
  }

  Future<void> _setTariffActive(Map<String, dynamic> tariff, bool active) async {
    if (!_canManageCatalog) return;
    try {
      await _db.from('tariffs').update({'is_active': active}).eq('id', tariff['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Tarif holatini o‘zgartirib bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    }
  }

  Widget _metric(String title, String value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(icon, size: 28, color: const Color(0xFF1769D2)),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
                ),
              ),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ],
          )),
        ]),
      ),
    );
  }

  String _statusLabel(String value) {
    const labels = {
      'pending': 'Yangi',
      'assigned': 'Kuryer biriktirilgan',
      'picked_up': 'Olib ketildi',
      'in_transit': 'Yo‘lda',
      'awaiting_confirmation': 'Yakunlash kutilmoqda',
      'completed': 'Yakunlangan',
      'cancelled': 'Bekor qilingan',
      'failed': 'Muvaffaqiyatsiz',
    };
    return labels[value] ?? value;
  }

  String _money(dynamic value) {
    final amount = int.tryParse((value ?? 0).toString()) ?? 0;
    final digits = amount.abs().toString();
    final grouped = digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ' ',
    );
    return amount < 0 ? '-$grouped' : grouped;
  }

  @override
  Widget build(BuildContext context) {
    final pending = _couriers.where((c) => c['courier_review'] == 'pending').toList();
    final visibleOrders = _orders.where((order) {
      final status = (order['status'] ?? '').toString();
      final query = _orderSearch.trim().toLowerCase();
      final searchable = [
        order['tracking_code'],
        order['pickup_address'],
        order['destination_address'],
        order['parcel_description'],
      ].map((value) => (value ?? '').toString().toLowerCase()).join(' ');
      final matchesSearch = query.isEmpty || searchable.contains(query);
      final matchesStatus = _orderStatusFilter == 'all' || status == _orderStatusFilter;
      return matchesSearch && matchesStatus;
    }).toList();

    if (!_loading && !_authorized) {
      return Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.lock_outline, size: 42),
                SizedBox(height: 10),
                Text('Bu bo‘lim faqat administrator uchun.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      );
    }
    if (_loading && !_authorized) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            const Expanded(child: Text('Administrator paneli',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900))),
            IconButton(onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh), tooltip: 'Yangilash'),
          ]),
          const Text('Nazar Express boshqaruv markazi'),
          if (_staffRole == 'super_admin' || _staffRole == 'admin')
            const TelegramAdminCard(),
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Qiymatlar yakunlangan buyurtmalardagi narxlar yig‘indisi. '
              'Haqiqiy to‘lov qabul qilinganini bu ko‘rsatkich tasdiqlamaydi.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          Padding(padding: const EdgeInsets.only(top: 6), child: Text('Vakolat: ${{'super_admin': 'Super Admin', 'admin': 'Administrator', 'operator': 'Operator', 'supervisor': 'Nazoratchi'}[_staffRole] ?? 'Noma’lum'}', style: const TextStyle(fontWeight: FontWeight.w700))),
          if (_error != null) Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(padding: const EdgeInsets.all(12),
              child: Text('Ma’lumot yuklanmadi: $_error')),
          ),
          if (_loading) const LinearProgressIndicator(),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.45,
            children: [
              _metric('Jami kuryer', '${_summary['total_couriers'] ?? _couriers.length}', Icons.delivery_dining),
              _metric('Onlayn kuryer', '${_summary['available_couriers'] ?? 0}', Icons.wifi_tethering),
              _metric('Tasdiq kutmoqda', '${_summary['pending_couriers'] ?? pending.length}', Icons.pending_actions),
              _metric('Jami buyurtma', '${_summary['total_orders'] ?? _orders.length}', Icons.inventory_2_outlined),
              _metric('Yangi buyurtma', '${_summary['new_orders'] ?? 0}', Icons.fiber_new_outlined),
              _metric('Faol buyurtma', '${_summary['active_orders'] ?? 0}', Icons.local_shipping_outlined),
              _metric('Yakunlangan buyurtma', '${_summary['completed_orders'] ?? 0}', Icons.task_alt),
              _metric(
                'Yakunlangan qiymat',
                '${_money(_summary['completed_order_value_uzs'])} so‘m',
                Icons.payments_outlined,
              ),
              _metric(
                'Bugungi yakunlangan qiymat',
                '${_money(_summary['today_completed_order_value_uzs'])} so‘m',
                Icons.today_outlined,
              ),
              _metric(
                'Oylik yakunlangan qiymat',
                '${_money(_summary['month_completed_order_value_uzs'])} so‘m',
                Icons.calendar_month_outlined,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (['super_admin', 'admin', 'supervisor'].contains(_staffRole)) ...[
            ExpansionTile(
              leading: const Icon(Icons.groups_outlined),
              title: Text('Kuryerlar ro‘yxati (${_couriers.length} ta, oxirgi 50)'),
              children: [for (final courier in _couriers)
                ListTile(
                  leading: Icon(courier['is_available'] == true ? Icons.wifi : Icons.wifi_off, color: courier['is_available'] == true ? Colors.green : Colors.grey),
                  title: Text((courier['full_name'] ?? 'Ismsiz kuryer').toString()),
                  subtitle: Text('${courier['city'] ?? 'Shahar yo‘q'} • ${courier['phone'] ?? 'Telefon yo‘q'} • ${{'pending': 'Tekshiruvda', 'approved': 'Tasdiqlangan', 'rejected': 'Rad etilgan'}[courier['courier_review']] ?? 'Noma’lum'}'),
                  trailing: _canReviewCouriers
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
                          Switch(
                            value: courier['is_available'] == true,
                            onChanged: courier['courier_review'] == 'rejected'
                                ? null
                                : (value) => _setCourierAvailability(courier, value),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Kuryer vakolatini boshqarish',
                            onSelected: (value) => _reviewCourier(
                              courier['id'].toString(),
                              value,
                            ),
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'approved',
                                child: Text('Tasdiqlash / ruxsatni tiklash'),
                              ),
                              PopupMenuItem(
                                value: 'pending',
                                child: Text('Tekshiruvga qaytarish'),
                              ),
                              PopupMenuItem(
                                value: 'rejected',
                                child: Text('Rad etish / bloklash'),
                              ),
                            ],
                          ),
                        ])
                      : Text(courier['is_available'] == true ? 'Onlayn' : 'Oflayn'),
                ),
              ],
            ),
          ],
          if (_canReviewCouriers) ...[
          const Text('Kuryerlarni tekshirish',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          if (pending.isEmpty)
            const Card(child: ListTile(
              leading: Icon(Icons.verified_outlined, color: Colors.green),
              title: Text('Tasdiq kutayotgan kuryer yo‘q'),
            )),
          for (final courier in pending)
            Card(child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((courier['full_name'] ?? 'Ismsiz kuryer').toString(),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
                Text([
                  if ((courier['city'] ?? '').toString().isNotEmpty) courier['city'].toString(),
                  if ((courier['phone'] ?? '').toString().isNotEmpty) courier['phone'].toString(),
                ].join(' • ')),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(
                    onPressed: () => _reviewCourier(courier['id'].toString(), 'rejected'),
                    icon: const Icon(Icons.close), label: const Text('Rad etish'))),
                  const SizedBox(width: 8),
                  Expanded(child: FilledButton.icon(
                    onPressed: () => _reviewCourier(courier['id'].toString(), 'approved'),
                    icon: const Icon(Icons.check), label: const Text('Tasdiqlash'))),
                ]),
              ]),
            )),
          ],
          const SizedBox(height: 12),
          const Text('Buyurtmalarni boshqarish',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Trek-kod, manzil yoki jo‘natma bo‘yicha qidirish',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
              filled: true,
            ),
            onChanged: (value) => setState(() => _orderSearch = value),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _orderStatusFilter,
            decoration: const InputDecoration(
              labelText: 'Buyurtma holati',
              border: OutlineInputBorder(),
              filled: true,
            ),
            items: const [
              DropdownMenuItem(value: 'all', child: Text('Barcha holatlar')),
              DropdownMenuItem(value: 'pending', child: Text('Yangi')),
              DropdownMenuItem(value: 'assigned', child: Text('Kuryer biriktirilgan')),
              DropdownMenuItem(value: 'picked_up', child: Text('Olib ketildi')),
              DropdownMenuItem(value: 'in_transit', child: Text('Yo‘lda')),
              DropdownMenuItem(value: 'awaiting_confirmation', child: Text('Yakunlash kutilmoqda')),
              DropdownMenuItem(value: 'completed', child: Text('Yakunlangan')),
              DropdownMenuItem(value: 'cancelled', child: Text('Bekor qilingan')),
              DropdownMenuItem(value: 'failed', child: Text('Muvaffaqiyatsiz')),
            ],
            onChanged: (value) => setState(() => _orderStatusFilter = value ?? 'all'),
          ),
          const SizedBox(height: 6),
          Text('Topildi: ${visibleOrders.length} ta',
            style: Theme.of(context).textTheme.bodySmall),
          if (_orders.isEmpty) const Card(child: ListTile(
            title: Text('Hozircha buyurtmalar yo‘q'))),
          if (_orders.isNotEmpty && visibleOrders.isEmpty)
            const Card(child: ListTile(
              leading: Icon(Icons.search_off),
              title: Text('Mos buyurtma topilmadi'),
              subtitle: Text('Qidiruv so‘zini yoki holat filtrini o‘zgartiring.'),
            )),
          for (final order in visibleOrders.take(50))
            Card(child: ListTile(
              onTap: () => _manageOrder(order),
              leading: const Icon(Icons.local_shipping_outlined),
              title: Text((order['tracking_code'] ?? 'Buyurtma').toString()),
              subtitle: Text('${_statusLabel((order['status'] ?? '').toString())} • Batafsil ko‘rish'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('${order['price_uzs'] ?? 0} so‘m'),
                const Icon(Icons.chevron_right),
              ]),
            )),
          if (visibleOrders.length > 50)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Ro‘yxatda dastlabki 50 ta mos buyurtma ko‘rsatilmoqda.'),
            ),
          if (_hasMoreOrders || _loadingMoreOrders)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: OutlinedButton.icon(
                onPressed: _loadingMoreOrders ? null : _loadMoreOrders,
                icon: _loadingMoreOrders
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.expand_more),
                label: Text(_loadingMoreOrders
                    ? 'Yuklanmoqda...'
                    : 'Yana 100 ta buyurtmani yuklash'),
              ),
            ),
          if (_staffRole == 'super_admin') ...[
            const SizedBox(height: 12),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                leading: const Icon(Icons.security_outlined),
                title: const Text('Xavfsizlik va audit jurnali',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                subtitle: const Text('O‘chirilgan buyurtmalar va administrator amallari'),
                tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('O‘chirilgan buyurtmalar',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 6),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Faqat Super Admin ko‘radi. Kerakli buyurtmani tarixga qaytarish mumkin.'),
                  ),
                  if (_deletedOrders.isEmpty)
                    const Card(child: ListTile(title: Text('O‘chirilgan buyurtmalar yo‘q.'))),
                  for (final deletedOrder in _deletedOrders)
                    Card(child: ListTile(
                      leading: const Icon(Icons.restore_from_trash_outlined),
                      title: Text((deletedOrder['tracking_code'] ?? 'Buyurtma').toString()),
                      subtitle: Text('O‘chirilgan: ${DateTime.tryParse((deletedOrder['deleted_at'] ?? '').toString())?.toLocal().toString().substring(0, 16) ?? ''} • Sabab: ${deletedOrder['deletion_reason'] ?? 'Ko‘rsatilmagan'}'),
                      trailing: IconButton(tooltip: 'Tiklash', onPressed: () => _restoreOrder(deletedOrder), icon: const Icon(Icons.restore)),
                    )),
                  const SizedBox(height: 12),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Audit jurnali',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 6),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Oxirgi 100 ta imtiyozli amal. Bu yozuvlar faqat Super Adminga ko‘rinadi.'),
                  ),
                  if (_auditLogs.isEmpty)
                    const Card(child: ListTile(title: Text('Audit yozuvlari hozircha yo‘q.'))),
                  for (final log in _auditLogs)
                    Card(child: ListTile(
                      leading: const Icon(Icons.history),
                      title: Text((log['action'] ?? 'Amal').toString()),
                      subtitle: Text('${DateTime.tryParse((log['created_at'] ?? '').toString())?.toLocal().toString().substring(0, 16) ?? ''} • ${log['target_user_id'] == null ? 'Tizim yozuvi' : 'Maqsadli foydalanuvchi'}'),
                      onTap: () => showDialog<void>(context: context, builder: (context) => AlertDialog(title: Text((log['action'] ?? 'Audit').toString()), content: SingleChildScrollView(child: SelectableText((log['details'] ?? {}).toString())), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Yopish'))])),
                    )),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [const Expanded(child: Text('Xodimlarni boshqarish', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))), FilledButton.tonalIcon(onPressed: () => _manageStaff(), icon: const Icon(Icons.person_add_alt_1), label: const Text('Tayinlash'))]),
            const Text('Faqat oldindan ro‘yxatdan o‘tgan foydalanuvchilar xodim etib tayinlanadi.'),
            if (_staff.isEmpty) const Card(child: ListTile(title: Text('Hozircha boshqa xodim tayinlanmagan.'))),
            for (final member in _staff) Builder(builder: (context) {
              Map<String, dynamic>? profile;
              for (final candidate in _allProfiles) { if (candidate['id']?.toString() == member['user_id']?.toString()) { profile = candidate; break; } }
              final label = {'admin': 'Administrator', 'operator': 'Operator', 'supervisor': 'Nazoratchi', 'super_admin': 'Super Admin'}[member['staff_role']] ?? member['staff_role'].toString();
              return Card(child: ListTile(leading: Icon(member['is_active'] == true ? Icons.verified_user_outlined : Icons.block, color: member['is_active'] == true ? Colors.green : Colors.grey), title: Text((profile?['full_name'] ?? 'Foydalanuvchi').toString()), subtitle: Text('$label • ${profile?['phone'] ?? ''} • ${member['is_active'] == true ? 'Faol' : 'Bloklangan'}'), trailing: member['staff_role'] == 'super_admin' ? const Icon(Icons.shield) : IconButton(tooltip: 'Tahrirlash', onPressed: () => _manageStaff({...member, 'full_name': profile?['full_name'], 'phone': profile?['phone']}), icon: const Icon(Icons.edit_outlined))));
            }),
          ],
          const SizedBox(height: 12),
          Row(children: [
            const Expanded(child: Text('Xizmat hududlari',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            if (_canManageCatalog) FilledButton.tonalIcon(onPressed: () => _editRegion(),
              icon: const Icon(Icons.add), label: const Text('Qo‘shish')), 
          ]),
          if (_regions.isEmpty)
            const Card(child: ListTile(title: Text('Hozircha xizmat hududlari kiritilmagan.'))),
          for (final region in _regions)
            Card(child: ListTile(
              title: Text((region['name_uz'] ?? '').toString()),
              subtitle: Text('${region['name_ru'] ?? ''} • ${region['code'] ?? 'Kod yo‘q'} • ${region['is_active'] == true ? 'Faol' : 'Nofaol'}'),
              trailing: _canManageCatalog ? Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Tahrirlash', onPressed: () => _editRegion(region), icon: const Icon(Icons.edit_outlined)),
                Switch(value: region['is_active'] == true, onChanged: (value) => _setRegionActive(region, value)),
              ]) : null,
            )), 
          const SizedBox(height: 12),
          Row(children: [
            const Expanded(child: Text('Shaharlar va tumanlar',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            if (_canManageCatalog) FilledButton.tonalIcon(onPressed: () => _editCity(),
              icon: const Icon(Icons.add), label: const Text('Qo‘shish')),
          ]),
          if (_cities.isEmpty)
            const Card(child: ListTile(title: Text('Hozircha shaharlar kiritilmagan.'))),
          for (final city in _cities)
            Card(child: ListTile(
              title: Text((city['name_uz'] ?? '').toString()),
              subtitle: Text('${city['name_ru'] ?? ''} • ${_regionNameForCity(city)} • ${city['is_active'] == true ? 'Faol' : 'Nofaol'}'),
              trailing: _canManageCatalog ? Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Tahrirlash', onPressed: () => _editCity(city), icon: const Icon(Icons.edit_outlined)),
                Switch(value: city['is_active'] == true, onChanged: (value) => _setCityActive(city, value)),
              ]) : null,
            )),
          const SizedBox(height: 12),
          Row(children: [
            const Expanded(child: Text('Tariflar',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            if (_canManageCatalog) FilledButton.tonalIcon(onPressed: () => _editTariff(),
              icon: const Icon(Icons.add), label: const Text('Qo‘shish')), 
          ]),
          if (_tariffs.isEmpty)
            const Card(child: ListTile(title: Text('Hozircha tariflar kiritilmagan.'))),
          for (final tariff in _tariffs)
            Card(child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              leading: const Icon(Icons.payments_outlined),
              title: Text((tariff['name'] ?? '').toString()),
              subtitle: Text('${_cityNameForId(tariff['origin_city_id'])} → ${_regionNameForId(tariff['destination_region_id'])} • ${tariff['base_price_uzs'] ?? 0} so‘m / ${tariff['included_weight_grams'] ?? 1000} g • qo‘shimcha ${tariff['extra_kg_price_uzs'] ?? 0} so‘m / boshlangan kg'),
              trailing: _canManageCatalog ? SizedBox(width: 112,
                child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  IconButton(tooltip: 'Tahrirlash', onPressed: () => _editTariff(tariff), icon: const Icon(Icons.edit_outlined)),
                  Switch(value: tariff['is_active'] == true, onChanged: (value) => _setTariffActive(tariff, value)),
                ]),
              ) : null,
            )),
        ],
      ),
    );
  }
}


class TelegramAdminCard extends StatefulWidget {
  const TelegramAdminCard({super.key});
  @override
  State<TelegramAdminCard> createState() => _TelegramAdminCardState();
}

class _TelegramAdminCardState extends State<TelegramAdminCard> {
  final _chatId = TextEditingController();
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _status;
  Map<String, dynamic> _settings = {
    'notify_new_order': true,
    'notify_courier_assigned': true,
    'notify_order_completed': true,
    'notify_order_progress': true,
  };
  Map<String, dynamic> _queue = {};
  List<dynamic> _logs = [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _chatId.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _call(String action, [Map<String, dynamic> extra = const {}]) async {
    final response = await Supabase.instance.client.functions.invoke(
      'nazar-telegram-admin',
      body: {'action': action, ...extra},
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    if (response.status < 200 || response.status >= 300 || data['ok'] != true) {
      throw Exception(data['error'] ?? 'Telegram so‘rovi bajarilmadi.');
    }
    return data;
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      final results = await Future.wait([_call('status'), _call('get_settings')]);
      if (!mounted) return;
      setState(() {
        _status = results[0];
        _settings = Map<String, dynamic>.from(results[1]['settings'] as Map);
        _queue = Map<String, dynamic>.from(results[1]['queue'] as Map? ?? {});
        _logs = List<dynamic>.from(results[1]['logs'] as List? ?? []);
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(String action, [Map<String, dynamic> extra = const {}]) async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      final result = await _call(action, extra);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result['message']?.toString() ?? 'Bajarildi.')),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) await _refresh();
  }

  Future<void> _saveSettings() async => _run('save_settings', _settings);

  @override
  Widget build(BuildContext context) {
    final bot = _status?['bot'] as Map?;
    final webhook = _status?['webhook'] as Map?;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.telegram, size: 28, color: Color(0xFF229ED9)),
            const SizedBox(width: 10),
            const Expanded(child: Text('Telegram bot boshqaruvi',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            IconButton(onPressed: _busy ? null : _refresh,
              tooltip: 'Holatni yangilash', icon: const Icon(Icons.refresh)),
          ]),
          if (_busy) const LinearProgressIndicator(),
          if (bot != null) ...[
            Text('Bot: @${bot['username'] ?? 'noma’lum'}'),
            Text('Webhook: ${webhook?['configured'] == true ? 'Ulangan' : 'Ulanmagan'}'),
            Text('Kutilayotgan Telegram yangilanishlari: ${webhook?['pending_updates'] ?? 0}'),
            if (webhook?['last_error_message'] != null)
              Text('Oxirgi xato: ${webhook?['last_error_message']}',
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ] else const Text('Bot holati hali tekshirilmagan.'),
          if (_error != null) Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _run('register_webhook'),
            icon: const Icon(Icons.link), label: const Text('Webhookni qayta ulash')),
          const Divider(),
          const Text('Sinov xabari', style: TextStyle(fontWeight: FontWeight.w700)),
          TextField(controller: _chatId, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Telegram chat ID')),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : () => _run('test_message', {'chat_id': _chatId.text.trim()}),
            icon: const Icon(Icons.send), label: const Text('Sinov xabarini yuborish')),
          const Divider(),
          const Text('Bildirishnoma sozlamalari', style: TextStyle(fontWeight: FontWeight.w700)),
          for (final item in const [
            ('notify_new_order', 'Yangi buyurtma — kuryerlarga'),
            ('notify_courier_assigned', 'Kuryer biriktirildi — mijozga'),
            ('notify_order_progress', 'Buyurtma holati o‘zgardi — mijozga'),
            ('notify_order_completed', 'Buyurtma yakunlandi — mijozga'),
          ])
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.$2),
              value: _settings[item.$1] == true,
              onChanged: _busy ? null : (value) => setState(() => _settings[item.$1] = value),
            ),
          Align(alignment: Alignment.centerRight,
            child: FilledButton(onPressed: _busy ? null : _saveSettings,
              child: const Text('Sozlamalarni saqlash'))),
          if (_queue.isNotEmpty) ...[
            const Divider(),
            const Text('Telegram yetkazish navbati', style: TextStyle(fontWeight: FontWeight.w700)),
            Text('Navbatda: ${_queue['pending'] ?? 0} • Jarayonda: ${_queue['processing'] ?? 0}'),
            Text('Yuborildi: ${_queue['sent'] ?? 0} • Xatolik: ${_queue['failed'] ?? 0} • O‘tkazib yuborildi: ${_queue['skipped'] ?? 0}'),
            OutlinedButton.icon(
              onPressed: _busy || (_queue['failed'] ?? 0) == 0
                ? null : () => _run('retry_failed'),
              icon: const Icon(Icons.replay),
              label: const Text('Xatolikdagi xabarlarni qayta yuborish'),
            ),
          ],
          const Divider(),
          const Text('Oxirgi boshqaruv amallari', style: TextStyle(fontWeight: FontWeight.w700)),
          if (_logs.isEmpty) const Text('Hozircha jurnal yozuvlari yo‘q.'),
          for (final entry in _logs.take(8))
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(entry['success'] == true ? Icons.check_circle_outline : Icons.error_outline),
              title: Text(entry['action']?.toString() ?? 'Amal'),
              subtitle: Text(entry['created_at']?.toString() ?? ''),
            ),
        ]),
      ),
    );
  }
}
).hasMatch(normalized)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kod 8 ta harf yoki raqamdan iborat bo‘lishi kerak.')),
      );
      return;
    }
    if (busy) return;
    setState(() => busy = true);
    try {
      final result = await db.rpc('confirm_delivery_code', params: {
        'p_order_id': id,
        'p_code': normalized,
      });
      final data = Map<String, dynamic>.from(result as Map);
      if (data['success'] != true) {
        throw Exception((data['message'] ?? 'Tasdiqlash kodi qabul qilinmadi.').toString());
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Yetkazib berish tasdiqlandi. Buyurtma yakunlandi.')),
        );
      }
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_friendlyError(
            e,
            fallback: 'Tasdiqlash kodi tekshirilmadi. Kodni tekshirib qayta urinib ko‘ring.',
          ))),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> cancelCustomerOrder(String id) async {
    if (busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buyurtmani bekor qilasizmi?'),
        content: const Text(
          'Buyurtma faqat kuryer jo‘natmani olib ketishidan oldin bekor qilinishi mumkin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ortga'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Bekor qilish'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => busy = true);
    try {
      final result = await db.rpc('customer_cancel_order', params: {
        'p_order_id': id,
      });
      final data = Map<String, dynamic>.from(result as Map);
      if (data['success'] != true) {
        throw Exception('Buyurtma bekor qilinmadi');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Buyurtma bekor qilindi.')),
        );
      }
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_friendlyError(
            e,
            fallback: 'Buyurtmani bekor qilib bo‘lmadi. Qayta urinib ko‘ring.',
          ))),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> newOrder() async {
    final done = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const CreateOrderPage()));
    if (done == true) await load();
  }

  String statusText(String s) => const {
    'pending':'Yangi buyurtma','assigned':'Kuryer biriktirilgan',
    'picked_up':'Jo‘natma olindi','in_transit':'Yo‘lda',
    'awaiting_confirmation':'Yetkazish yakunlanishi kutilmoqda',
    'completed':'Yakunlangan','cancelled':'Bekor qilingan','failed':'Yetkazilmadi'
  }[s] ?? s;

  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 8), child: Row(children: [
      Expanded(child: Text(isCourier ? 'Buyurtmalar' : 'Mening buyurtmalarim', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
      IconButton(onPressed: loading ? null : load, tooltip: 'Yangilash', icon: const Icon(Icons.refresh)),
    ])),
    if (!isCourier && role != 'admin')
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: busy ? null : newOrder,
            icon: const Icon(Icons.add_shopping_cart_rounded),
            label: const Text('YANGI BUYURTMA YARATISH'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            ),
          ),
        ),
      ),
    Expanded(child: loading ? const Center(child: CircularProgressIndicator())
      : error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Yuklash xatosi: ' + error!, textAlign: TextAlign.center)))
      : orders.isEmpty ? Center(child: Text(isCourier ? 'Ochiq buyurtmalar hozircha yo‘q.' : 'Buyurtmalar yo‘q. Yangi tugmasini bosing.', textAlign: TextAlign.center))
      : RefreshIndicator(onRefresh: load, child: ListView.builder(
        padding: const EdgeInsets.all(12), itemCount: orders.length,
        itemBuilder: (context, i) {
          final o = orders[i]; final id = o['id'] as String;
          final c = contacts[id]; final s = (o['status'] ?? '').toString();
          final open = s == 'pending' && o['courier_id'] == null;
          return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text('Buyurtma ' + (o['tracking_code'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold))), Chip(label: Text(statusText(s)))]),
            _OrderText(label: 'Olib ketish', value: (o['pickup_address'] ?? '').toString()),
            _OrderText(label: 'Yetkazish', value: (o['destination_address'] ?? '').toString()),
            _OrderText(label: 'Jo‘natma', value: (o['parcel_description'] ?? '').toString()),
            if (c != null) ...[
              const Divider(),
              _OrderText(label: 'Jo‘natuvchi', value: c['sender_name'].toString() + ' • ' + c['sender_phone'].toString()),
              _OrderText(label: 'Qabul qiluvchi', value: c['recipient_name'].toString() + ' • ' + c['recipient_phone'].toString()),
            ],
            if ((events[id] ?? []).isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(left: 4),
                title: Text('Buyurtma tarixi (${events[id]!.length})',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
                children: [
                  for (final event in events[id]!)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.check_circle_outline,
                        color: Color(0xFF1769D2), size: 20),
                      title: Text(statusText((event['status'] ?? '').toString()),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      subtitle: Text([
                        if (DateTime.tryParse((event['created_at'] ?? '').toString()) != null)
                          DateTime.tryParse((event['created_at'] ?? '').toString())!.toLocal().toString().substring(0, 16),
                        if ((event['note'] ?? '').toString().trim().isNotEmpty)
                          (event['note'] ?? '').toString(),
                      ].join(' • '), style: const TextStyle(fontSize: 11)),
                    ),
                ],
              ),
            if (!isCourier &&
                o['customer_id'] == db.auth.currentUser?.id &&
                (s == 'pending' || s == 'assigned'))
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => cancelCustomerOrder(id),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Buyurtmani bekor qilish'),
                ),
              ),
            if (isCourier && open) SizedBox(width: double.infinity, child: FilledButton(
              onPressed: busy ? null : () => accept(id), child: const Text('Buyurtmani qabul qilish'))),
            if (isCourier && o['courier_id'] == db.auth.currentUser?.id && s == 'assigned')
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: busy ? null : () => advanceStatus(id, 'picked_up'),
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('Jo‘natmani oldim'))),
            if (isCourier && o['courier_id'] == db.auth.currentUser?.id && s == 'picked_up')
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: busy ? null : () => advanceStatus(id, 'in_transit'),
                icon: const Icon(Icons.local_shipping_outlined),
                label: const Text('Yo‘lga chiqdi'))),
            if (isCourier &&
                o['courier_id'] == db.auth.currentUser?.id &&
                s == 'in_transit')
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: busy ? null : () => advanceStatus(id, 'awaiting_confirmation'),
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('Qabul qiluvchiga topshirdim'))),
            if (isCourier &&
                o['courier_id'] == db.auth.currentUser?.id &&
                s == 'awaiting_confirmation')
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: busy ? null : () => confirmDeliveryCode(id),
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Tasdiqlash kodini kiritish'))),
          ])));
        },
      )),
    ),
  ]);
}

class _OrderText extends StatelessWidget {
  const _OrderText({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(label + ': ' + value));
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    this.onUnreadCountChanged,
    this.onOpenOrders,
  });
  final ValueChanged<int>? onUnreadCountChanged;
  final VoidCallback? onOpenOrders;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> with WidgetsBindingObserver {
  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  bool _loadingRequest = false;
  bool _reloadPending = false;
  RealtimeChannel? _notificationsChannel;
  SupabaseClient get _db => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _subscribeToNotifications();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  void _subscribeToNotifications() {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return;
    _notificationsChannel = _db
        .channel('notifications-feed-$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          callback: (_) {
            if (mounted) _load();
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final channel = _notificationsChannel;
    if (channel != null) {
      _db.removeChannel(channel);
      _notificationsChannel = null;
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    if (_busy || _loadingRequest) {
      _reloadPending = true;
      return;
    }
    _loadingRequest = true;
    setState(() { _loading = true; _error = null; });
    try {
      final user = _db.auth.currentUser;
      if (user == null) throw Exception('Avval tizimga kiring.');
      final rows = await _db.from('notifications')
          .select('id, order_id, title, body, is_read, created_at')
          .eq('recipient_id', user.id)
          .order('created_at', ascending: false)
          .limit(100);
      if (!mounted) return;
      setState(() {
        _items = List<Map<String, dynamic>>.from(rows);
      });
      widget.onUnreadCountChanged?.call(
        _items.where((item) => item['is_read'] != true).length,
      );
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(
        e,
        fallback: 'Ma’lumotlarni yuklab bo‘lmadi. Sahifani yangilang.',
      ));
    } finally {
      _loadingRequest = false;
      if (mounted) setState(() => _loading = false);
      if (mounted && _reloadPending) {
        _reloadPending = false;
        Future<void>.microtask(_load);
      }
    }
  }

  Future<void> _markRead(String id) async {
    if (_busy) return;
    final user = _db.auth.currentUser;
    if (user == null) return;
    setState(() => _busy = true);
    try {
      await _db.from('notifications')
          .update({'is_read': true})
          .eq('id', id)
          .eq('recipient_id', user.id);
      if (mounted) {
        setState(() {
          final i = _items.indexWhere((item) => item['id'] == id);
          if (i >= 0) _items[i]['is_read'] = true;
        });
        widget.onUnreadCountChanged?.call(
          _items.where((item) => item['is_read'] != true).length,
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Xabar holatini yangilab bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    } finally {
      if (mounted) setState(() => _busy = false);
      if (mounted && _reloadPending) {
        _reloadPending = false;
        await _load();
      }
    }
  }

  Future<void> _markAllRead() async {
    if (_busy) return;
    final user = _db.auth.currentUser;
    if (user == null) return;
    setState(() => _busy = true);
    try {
      await _db.from('notifications')
          .update({'is_read': true})
          .eq('recipient_id', user.id)
          .eq('is_read', false);
      if (mounted) {
        setState(() {
          for (final item in _items) { item['is_read'] = true; }
        });
        widget.onUnreadCountChanged?.call(0);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Xabarlarni yangilab bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    } finally {
      if (mounted) setState(() => _busy = false);
      if (mounted && _reloadPending) {
        _reloadPending = false;
        await _load();
      }
    }
  }

  String _dateLabel(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '';
    final local = date.toLocal();
    final two = (int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}.${two(local.month)}.${local.year}  ${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((item) => item['is_read'] != true).length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 8),
          child: Row(children: [
            const Expanded(child: Text('Xabarlar',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
            if (unread > 0)
              TextButton(
                onPressed: _busy ? null : _markAllRead,
                child: const Text('Barchasini o‘qish')),
            IconButton(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
              tooltip: 'Yangilash',
            ),
          ]),
        ),
        if (unread > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('O‘qilmagan xabarlar: $unread',
                style: const TextStyle(color: Color(0xFF1769D2),
                  fontWeight: FontWeight.w700)),
            ),
          ),
        Expanded(
          child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('Xabarlarni yuklash xatosi: $_error')))
              : _items.isEmpty
                ? const Center(child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.notifications_none, size: 52,
                          color: Colors.black38),
                        SizedBox(height: 12),
                        Text('Hozircha xabarlar yo‘q',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                        SizedBox(height: 4),
                        Text('Yangi buyurtmalar haqida xabarlar shu yerda ko‘rinadi.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54)),
                      ],
                    ),
                  ))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final read = item['is_read'] == true;
                      return Card(
                        color: read ? null : const Color(0xFFEAF2FF),
                        child: ListTile(
                          leading: Icon(
                            read ? Icons.notifications_none : Icons.notifications_active,
                            color: read ? Colors.black54 : const Color(0xFF1769D2)),
                          title: Text((item['title'] ?? 'Xabar').toString(),
                            style: TextStyle(fontWeight:
                              read ? FontWeight.w500 : FontWeight.w800)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text((item['body'] ?? '').toString()),
                              const SizedBox(height: 6),
                              Text(_dateLabel(item['created_at']),
                                style: const TextStyle(fontSize: 11,
                                  color: Colors.black54)),
                            ],
                          ),
                          trailing: read ? null : const Icon(
                            Icons.circle, size: 10, color: Color(0xFF1769D2)),
                          onTap: () async {
                            if (!read) await _markRead(item['id'].toString());
                            if (mounted) widget.onOpenOrders?.call();
                          },
                        ),
                      );
                    },
                  ),
        ),
      ],
    );
  }
}

class CreateOrderPage extends StatefulWidget {
  const CreateOrderPage({super.key});
  @override
  State<CreateOrderPage> createState() => _CreateOrderPageState();
}

class _CreateOrderPageState extends State<CreateOrderPage> {
  final form = GlobalKey<FormState>();
  final pickup = TextEditingController(), destination = TextEditingController();
  final description = TextEditingController(), sender = TextEditingController();
  final senderPhone = TextEditingController(), recipient = TextEditingController();
  final recipientPhone = TextEditingController(), weight = TextEditingController();
  bool saving = false;
  bool _loadingAreas = true;
  bool _quoting = false;
  String? _areaError;
  String? _quoteError;
  String? _pickupRegionId;
  String? _pickupCityId;
  String? _destinationRegionId;
  int? _quotedPrice;
  List<Map<String, dynamic>> _regions = [];

  SupabaseClient get _db => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    weight.addListener(_clearQuote);
    _loadServiceAreas();
  }

  void _clearQuote() {
    if (_quotedPrice != null || _quoteError != null) {
      setState(() {
        _quotedPrice = null;
        _quoteError = null;
      });
    }
  }

  Future<void> _loadServiceAreas() async {
    try {
      final regions = await _db.from('service_regions')
          .select('id, name_uz, name_ru, code')
          .eq('is_active', true).order('name_uz');
      final cities = await _db.from('service_cities')
          .select('id, region_id, name_uz, is_active')
          .eq('is_active', true).order('name_uz');
      final regionRows = List<Map<String, dynamic>>.from(regions);
      final cityRows = List<Map<String, dynamic>>.from(cities);
      final originRegion = regionRows.firstWhere(
        (r) => r['code'] == 'QA', orElse: () => <String, dynamic>{});
      if (originRegion.isEmpty) {
        throw Exception('Qashqadaryo xizmati hali sozlanmagan.');
      }
      final originCity = cityRows.firstWhere((c) =>
        c['region_id'].toString() == originRegion['id'].toString() &&
        c['name_uz'].toString().toLowerCase().contains('qarshi'),
        orElse: () => <String, dynamic>{});
      if (originCity.isEmpty) {
        throw Exception('Qarshi jo‘natish shahri xizmat hududida topilmadi.');
      }
      if (!mounted) return;
      setState(() {
        _regions = regionRows;
        _pickupRegionId = originRegion['id'].toString();
        _pickupCityId = originCity['id'].toString();
        _loadingAreas = false;
        _areaError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingAreas = false;
        _areaError = _friendlyError(
          e,
          fallback: 'Xizmat hududlarini yuklab bo‘lmadi. Keyinroq urinib ko‘ring.',
        );
      });
    }
  }

  @override
  void dispose() {
    weight.removeListener(_clearQuote);
    for (final c in [pickup, destination, description, sender, senderPhone,
      recipient, recipientPhone, weight]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget field(TextEditingController c, String label, IconData icon,
      {TextInputType? type, bool optional = false, String? hint,
       int? maxLength, String? Function(String?)? validate}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: c, keyboardType: type, maxLength: maxLength,
      textCapitalization: type == TextInputType.phone || type == TextInputType.number
          ? TextCapitalization.none : TextCapitalization.sentences,
      validator: validate ?? (optional ? null :
        (v) => (v?.trim().isNotEmpty ?? false) ? null : 'Bu maydonni to‘ldiring'),
      decoration: InputDecoration(
        labelText: label, hintText: hint,
        prefixIcon: Icon(icon, color: Theme.of(context).colorScheme.primary),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
      ),
    ),
  );

  Widget _section(String title, String subtitle, IconData icon,
      List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 40, height: 40,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: Theme.of(context).colorScheme.onPrimaryContainer)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ])),
        ]),
        const SizedBox(height: 16),
        ...children,
      ]),
    ),
  );

  String _money(int value) {
    final digits = value.toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(' ');
      out.write(digits[i]);
    }
    return out.toString();
  }

  Future<void> _calculateQuote() async {
    if (_loadingAreas || _pickupCityId == null || _destinationRegionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Avval yetkazish hududini tanlang.')));
      return;
    }
    final grams = int.tryParse(weight.text.trim());
    if (grams == null || grams < 1 || grams > 100000) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Og‘irlik 1–100000 gramm oralig‘ida bo‘lishi kerak.')));
      return;
    }
    setState(() { _quoting = true; _quoteError = null; _quotedPrice = null; });
    try {
      final result = await _db.rpc('quote_delivery_price', params: {
        'p_origin_city_id': _pickupCityId,
        'p_destination_region_id': _destinationRegionId,
        'p_weight_grams': grams,
      });
      final data = Map<String, dynamic>.from(result as Map);
      final amount = int.tryParse(data['price_uzs'].toString());
      if (amount == null || amount < 0) {
        throw Exception('Narx hisob-kitobi noto‘g‘ri natija qaytardi.');
      }
      if (!mounted) return;
      setState(() { _quotedPrice = amount; _quoteError = null; });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _quoteError = _friendlyError(
          e,
          fallback: 'Yetkazish narxini hisoblab bo‘lmadi. Hudud va vaznni tekshiring.',
        );
        _quotedPrice = null;
      });
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Future<void> save() async {
    if (!form.currentState!.validate() || saving) return;
    if (_pickupRegionId == null || _pickupCityId == null || _destinationRegionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Xizmat hududlari yuklanmagan yoki tanlanmagan.')));
      return;
    }
    if (_quotedPrice == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Avval yetkazish narxini hisoblang.')));
      return;
    }
    setState(() => saving = true);
    try {
      final grams = int.parse(weight.text.trim());
      final r = await _db.rpc('create_order', params: {
        'p_pickup_address': pickup.text.trim(),
        'p_destination_address': destination.text.trim(),
        'p_parcel_description': description.text.trim(),
        'p_sender_name': sender.text.trim(),
        'p_sender_phone': senderPhone.text.trim(),
        'p_recipient_name': recipient.text.trim(),
        'p_recipient_phone': recipientPhone.text.trim(),
        'p_weight_grams': grams,
        'p_pickup_region_id': _pickupRegionId,
        'p_pickup_city_id': _pickupCityId,
        'p_destination_region_id': _destinationRegionId,
      });
      final data = Map<String, dynamic>.from(r as Map);
      if (data['success'] != true) throw Exception('Buyurtma yaratilmadi');
      if (!mounted) return;
      final finalPrice = int.tryParse(data['price_uzs'].toString()) ?? _quotedPrice!;
      await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Buyurtma yaratildi'),
        content: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Kuzatuv raqami:'),
            SelectableText(data['tracking_code'].toString(),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            const SizedBox(height: 14),
            const Text('Hisoblangan yetkazish narxi:'),
            Text('${_money(finalPrice)} so‘m',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
          ]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx),
          child: const Text('Yopish'))],
      ));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Buyurtma yaratilmadi. Ma’lumotlarni tekshirib qayta urinib ko‘ring.',
        ))));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Yangi buyurtma',
      style: TextStyle(fontWeight: FontWeight.w800))),
    body: Form(key: form, child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(18), margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(colors: [Color(0xFF0B2454), Color(0xFF1769D2)],
              begin: Alignment.topLeft, end: Alignment.bottomRight)),
          child: const Row(children: [
            Icon(Icons.local_shipping_outlined, color: Colors.white, size: 38),
            SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Jo‘natmangizni yuboring', style: TextStyle(color: Colors.white,
                fontSize: 18, fontWeight: FontWeight.w800)),
              SizedBox(height: 4),
              Text('Ma’lumotlarni kiriting — kuryer topamiz.',
                style: TextStyle(color: Color(0xFFE6ECF7))),
            ])),
          ]),
        ),
        _section('Jo‘natma yo‘nalishi',
          'Boshlanish manzili Qarshi. Yetkazish hududini tanlang.',
          Icons.route_outlined, [
            if (_loadingAreas) const Padding(
              padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator()),
            if (_areaError != null) Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('Xizmat hududlarini yuklash xatosi: $_areaError',
                style: const TextStyle(color: Colors.red))),
            if (!_loadingAreas && _pickupCityId != null) const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.trip_origin, color: Color(0xFF1769D2)),
              title: Text('Qarshi shahri, Qashqadaryo'),
              subtitle: Text('Boshlang‘ich xizmat manzili')),
            DropdownButtonFormField<String>(
              value: _destinationRegionId,
              decoration: const InputDecoration(labelText: 'Yetkazish viloyati yoki hududi',
                prefixIcon: Icon(Icons.map_outlined)),
              items: _regions.map((region) => DropdownMenuItem<String>(
                value: region['id'].toString(),
                child: Text((region['name_uz'] ?? '').toString()))).toList(),
              onChanged: _loadingAreas ? null : (value) {
                setState(() { _destinationRegionId = value; _quotedPrice = null; _quoteError = null; });
              },
              validator: (value) => value == null ? 'Yetkazish hududini tanlang' : null,
            ),
            const SizedBox(height: 12),
            field(pickup, 'Olib ketish manzili', Icons.trip_origin, maxLength: 300,
              validate: (v) => (v?.trim().length ?? 0) >= 5
                ? null : 'Manzil kamida 5 ta belgidan iborat bo‘lsin',
              hint: 'Masalan: Qarshi shahri, Mustaqillik ko‘chasi'),
            field(destination, 'Yetkazish manzili (shahar/tuman va ko‘cha)',
              Icons.location_on_outlined, maxLength: 300,
              validate: (v) => (v?.trim().length ?? 0) >= 5
                ? null : 'Manzil kamida 5 ta belgidan iborat bo‘lsin',
              hint: 'Masalan: Samarqand shahri, Registon ko‘chasi'),
            field(description, 'Jo‘natma tavsifi', Icons.inventory_2_outlined, maxLength: 500,
              validate: (v) => (v?.trim().length ?? 0) >= 2
                ? null : 'Tavsif kamida 2 ta belgidan iborat bo‘lsin',
              hint: 'Masalan: Hujjatlar, kiyim-kechak'),
            field(weight, 'Og‘irligi (gramm)', Icons.scale_outlined,
              type: TextInputType.number,
              validate: (v) {
                final grams = int.tryParse((v ?? '').trim());
                return grams != null && grams >= 1 && grams <= 100000
                  ? null : 'Og‘irlik 1–100000 gramm oralig‘ida bo‘lishi kerak';
              }, hint: 'Masalan: 1500'),
            OutlinedButton.icon(
              onPressed: _quoting ? null : _calculateQuote,
              icon: _quoting ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.calculate_outlined),
              label: Text(_quoting ? 'Narx hisoblanmoqda...' : 'Narxni hisoblash')),
            if (_quotedPrice != null)
              Card(
                color: const Color(0xFFEAF2FF),
                child: ListTile(
                  leading: const Icon(Icons.payments_outlined,
                    color: Color(0xFF1769D2)),
                  title: const Text('Yetkazish narxi'),
                  trailing: Text(
                    '${_money(_quotedPrice!)} so‘m',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            if (_quoteError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Narx hisoblanmadi: $_quoteError',
                  style: const TextStyle(color: Colors.red),
                ),
              ),
          ]),
        _section('Jo‘natuvchi', 'Jo‘natmani topshiradigan shaxs',
          Icons.person_outline, [
            field(sender, 'Ism-familiya', Icons.badge_outlined, maxLength: 100,
              validate: (v) => (v?.trim().length ?? 0) >= 2
                ? null : 'Ism-familiya kamida 2 ta belgidan iborat bo‘lsin'),
            field(senderPhone, 'Telefon raqami', Icons.phone,
              type: TextInputType.phone, maxLength: 30,
              validate: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                return digits.length >= 9 && digits.length <= 15
                  ? null : 'Telefon raqami 9–15 ta raqamdan iborat bo‘lsin';
              }, hint: '+998 90 123 45 67'),
          ]),
        _section('Qabul qiluvchi', 'Jo‘natmani qabul qiladigan shaxs',
          Icons.person_pin_circle_outlined, [
            field(recipient, 'Ism-familiya', Icons.person, maxLength: 100,
              validate: (v) => (v?.trim().length ?? 0) >= 2
                ? null : 'Ism-familiya kamida 2 ta belgidan iborat bo‘lsin'),
            field(recipientPhone, 'Telefon raqami', Icons.phone_android,
              type: TextInputType.phone, maxLength: 30,
              validate: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                return digits.length >= 9 && digits.length <= 15
                  ? null : 'Telefon raqami 9–15 ta raqamdan iborat bo‘lsin';
              }, hint: '+998 90 123 45 67'),
          ]),
        Container(
          padding: const EdgeInsets.all(14), margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(color: const Color(0xFFEAF2FF),
            borderRadius: BorderRadius.circular(16)),
          child: const Row(children: [
            Icon(Icons.verified_user_outlined, color: Color(0xFF1769D2)),
            SizedBox(width: 10),
            Expanded(child: Text(
              'Buyurtma ma’lumotlari xavfsiz saqlanadi. Narx serverda qayta tekshiriladi va buyurtmaga biriktiriladi.',
              style: TextStyle(fontSize: 12, color: Color(0xFF263B5C)))),
          ]),
        ),
        FilledButton.icon(
          onPressed: saving ? null : save,
          icon: saving ? const SizedBox(width: 18, height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.send_rounded),
          label: Text(saving ? 'Yuborilmoqda...' : 'Buyurtmani yaratish'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
        ),
      ],
    )),
  );
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.courierMode});
  final ValueNotifier<bool> courierMode;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  bool _available = false;
  bool _hasCourier = false;
  bool _telegramBusy = false;
  bool _telegramLinked = false;
  String _role = 'customer';
  String _review = 'pending';
  String? _error;
  SupabaseClient get _db => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });
    try {
      final uid = _db.auth.currentUser!.id;
      final p = await _db.from('profiles')
          .select('role, courier_enabled, full_name, phone, city, courier_review, is_available')
          .eq('id', uid).single();
      if (!mounted) return;
      setState(() {
        _role = (p['role'] ?? 'customer').toString();
        _hasCourier = _role == 'courier' || p['courier_enabled'] == true;
        _review = (p['courier_review'] ?? 'pending').toString();
        _available = p['is_available'] == true;
        _name.text = (p['full_name'] ?? '').toString();
        _phone.text = (p['phone'] ?? '').toString();
        _city.text = (p['city'] ?? '').toString();
      });
      await _refreshTelegramStatus();
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(
        e,
        fallback: 'Ma’lumotlarni yuklab bo‘lmadi. Sahifani yangilang.',
      ));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshTelegramStatus() async {
    try {
      final response = await _db.functions.invoke(
        'telegram-link',
        body: {'action': 'status'},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      if (mounted && response.status >= 200 && response.status < 300 && data['ok'] == true) {
        setState(() => _telegramLinked = data['linked'] == true);
      }
    } catch (_) {
      // Telegram is optional; profile access must continue if its function is not configured.
    }
  }

  Future<void> _createTelegramLink() async {
    if (_telegramBusy) return;
    setState(() => _telegramBusy = true);
    try {
      final response = await _db.functions.invoke(
        'telegram-link',
        body: {'action': 'create_link'},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final link = data['deep_link']?.toString() ?? '';
      if (response.status < 200 || response.status >= 300 ||
          data['ok'] != true || !link.startsWith('https://t.me/')) {
        throw Exception(data['error'] ?? 'Telegram havolasini yaratib bo‘lmadi.');
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Telegram’ni bog‘lash'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Havola 10 daqiqa amal qiladi. Uni Telegram’da ochib, botdagi Start tugmasini bosing.'),
              const SizedBox(height: 12),
              SelectableText(link),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Yopish'),
            ),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: link));
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Telegram havolasi nusxalandi.')),
                );
              },
              icon: const Icon(Icons.copy),
              label: const Text('Havolani nusxalash'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          error,
          fallback: 'Telegram akkauntini bog‘lab bo‘lmadi. Qayta urinib ko‘ring.',
        ))),
      );
    } finally {
      if (mounted) setState(() => _telegramBusy = false);
    }
  }

  Future<void> _unlinkTelegram() async {
    if (_telegramBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Telegramni uzish'),
        content: const Text('Telegram orqali buyurtma xabarlari kelishi to‘xtaydi. Davom etasizmi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Uzish')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _telegramBusy = true);
    try {
      final response = await _db.functions.invoke(
        'telegram-link',
        body: {'action': 'unlink'},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      if (response.status < 200 || response.status >= 300 || data['ok'] != true) {
        throw Exception(data['error'] ?? 'Telegram akkauntini uzib bo‘lmadi.');
      }
      if (mounted) {
        setState(() => _telegramLinked = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Telegram akkaunti uzildi.')),
        );
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          error,
          fallback: 'Telegram akkauntini uzib bo‘lmadi. Qayta urinib ko‘ring.',
        ))),
      );
    } finally {
      if (mounted) setState(() => _telegramBusy = false);
    }
  }

  Future<void> _saveProfile() async {
    if (_busy) return;
    final nameLength = _name.text.trim().length;
    final phoneDigits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (nameLength < 2 || nameLength > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ism-familiya 2–100 belgi oralig‘ida bo‘lishi kerak.')),
      );
      return;
    }
    if (_phone.text.trim().isNotEmpty &&
        (phoneDigits.length < 9 || phoneDigits.length > 15)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Telefon raqami 9–15 ta raqamdan iborat bo‘lsin.')),
      );
      return;
    }
    if (_city.text.trim().isNotEmpty &&
        (_city.text.trim().length < 2 || _city.text.trim().length > 100)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Shahar nomi 2–100 belgi oralig‘ida bo‘lsin.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _db.rpc('update_my_profile', params: {
        'p_full_name': _name.text.trim(),
        'p_phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        'p_city': _city.text.trim().isEmpty ? null : _city.text.trim(),
      });
      final data = Map<String, dynamic>.from(result as Map);
      if (data['success'] != true) throw Exception('Profil saqlanmadi');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil ma’lumotlari saqlandi.')),
        );
      }
      await _loadProfile();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_friendlyError(
            e,
            fallback: 'Profil ma’lumotlarini saqlab bo‘lmadi. Qayta urinib ko‘ring.',
          ))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _registerCourier() async {
    if (_busy) return;
    final nameLength = _name.text.trim().length;
    final phoneDigits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    final cityLength = _city.text.trim().length;
    if (nameLength < 2 || nameLength > 100 ||
        phoneDigits.length < 9 || phoneDigits.length > 15 ||
        cityLength < 2 || cityLength > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ism va shahar 2–100 belgi, telefon esa 9–15 raqam bo‘lishi kerak.')));
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await _db.rpc('register_as_courier', params: {
        'p_full_name': _name.text.trim(),
        'p_phone': _phone.text.trim(),
        'p_city': _city.text.trim(),
      });
      final data = Map<String, dynamic>.from(r as Map);
      if (data['success'] != true) throw Exception('Kuryer ro‘yxati yaratilmadi');
      _hasCourier = true;
      widget.courierMode.value = true;
      unawaited(_saveCourierModePreference(true));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kuryer profili yaratildi. Endi faol holatni yoqing.')));
      await _loadProfile();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Kuryer profilini yaratib bo‘lmadi. Ma’lumotlarni tekshiring.',
        ))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setAvailability(bool value) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _db.rpc('set_courier_availability', params: {'p_available': value});
      if (mounted) setState(() => _available = value);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(value
          ? 'Siz faol kuryersiz. Ochiq buyurtmalar ko‘rinadi.'
          : 'Kuryer faoliyati vaqtincha to‘xtatildi.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Kuryer holatini o‘zgartirib bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _db.auth.currentUser;
    final isCourier = _hasCourier && widget.courierMode.value;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text('Profil',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Card(child: ListTile(
          leading: const Icon(Icons.person_outline),
          title: Text(user?.email ?? 'Foydalanuvchi'),
          subtitle: Text('Hisob turi: ' + (_role == 'admin'
              ? 'Administrator'
              : (_hasCourier || _role == 'courier') ? 'Kuryer + Mijoz' : 'Mijoz')),
        )),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: ThemePreferences.mode,
              builder: (context, mode, _) => DropdownButtonFormField<ThemeMode>(
                value: mode,
                decoration: const InputDecoration(
                  labelText: 'Tashqi ko‘rinish',
                  prefixIcon: Icon(Icons.brightness_6_outlined),
                  border: InputBorder.none,
                ),
                items: const [
                  DropdownMenuItem(
                    value: ThemeMode.system,
                    child: Text('Avtomatik (telefon sozlamasi)'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.light,
                    child: Text('Kunduzgi rejim'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.dark,
                    child: Text('Tungi rejim'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) ThemePreferences.setMode(value);
                },
              ),
            ),
          ),
        ),
        if (!_loading && _error == null) ...[
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.telegram, color: Color(0xFF229ED9), size: 30),
              title: Text(_telegramLinked ? 'Telegram akkaunti ulangan' : 'Telegram akkauntini bog‘lash',
                style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(_telegramLinked
                ? 'Buyurtma bildirishnomalari Telegram’ga yuboriladi.'
                : 'Buyurtma bildirishnomalarini Telegram orqali olish uchun.'),
              trailing: _telegramBusy
                ? const SizedBox(width: 22, height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'Ulanish holatini tekshirish',
                      onPressed: _refreshTelegramStatus,
                      icon: const Icon(Icons.refresh),
                    ),
                    if (_telegramLinked)
                      IconButton(
                        tooltip: 'Telegramni uzish',
                        onPressed: _unlinkTelegram,
                        icon: const Icon(Icons.link_off),
                      )
                    else
                      const Icon(Icons.link),
                  ]),
              onTap: _telegramBusy || _telegramLinked ? null : _createTelegramLink,
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Shaxsiy ma’lumotlar',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _name,
                    maxLength: 100,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Ism-familiya',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _phone,
                    maxLength: 30,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Telefon raqami',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _city,
                    maxLength: 100,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Shahar',
                      prefixIcon: Icon(Icons.location_city_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : _saveProfile,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Ma’lumotlarni saqlash'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (!_loading && _error == null && !isCourier && _role != 'admin') ...[
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => Navigator.push<bool>(
              context,
              MaterialPageRoute(builder: (_) => const CreateOrderPage()),
            ),
            icon: const Icon(Icons.add_shopping_cart_rounded),
            label: const Text('Yangi buyurtma yaratish'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
            ),
          ),
        ],
        if (_loading) const Center(child: Padding(
          padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
        else if (_error != null) Card(child: Padding(
          padding: const EdgeInsets.all(14), child: Text('Profilni yuklash xatosi: $_error')))
        else if (_role == 'customer' && !_hasCourier) ...[
          const SizedBox(height: 14),
          const Text('Kuryer bo‘lish',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('Mijoz akkauntingiz saqlanadi. Kuryer xizmatlari ham shu akkauntga qo‘shiladi.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _registerCourier,
            icon: _busy ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)) : const Icon(Icons.local_shipping_outlined),
            label: Text(_busy ? 'Saqlanmoqda...' : 'Kuryer sifatida ro‘yxatdan o‘tish'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50))),
        ] else if (isCourier) ...[
          const SizedBox(height: 14),
          Card(child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Kuryer kabineti', style: TextStyle(fontSize:19,fontWeight:FontWeight.w800)),
              const SizedBox(height: 8),
              Text('Ko‘rib chiqish holati: ' + (_review == 'approved' ? 'Tasdiqlangan' : _review == 'rejected' ? 'Rad etilgan' : 'Kutilmoqda')),
              const SizedBox(height: 6),
              const Text('Ochiq buyurtmalarni ko‘rish va qabul qilish uchun faol holatni yoqing. Administrator tasdig‘i kutilayotgan bo‘lsa ham faol kuryer buyurtmalarni ko‘ra oladi.'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Kuryer faol'),
                subtitle: Text(_available ? 'Ochiq buyurtmalarni qabul qilishingiz mumkin' : 'Hozir buyurtmalar ko‘rinmaydi'),
                value: _available,
                onChanged: _busy ? null : _setAvailability,
              ),
            ]),
          )),
        ] else if (_role == 'courier' && !isCourier) ...[
          const SizedBox(height: 14),
          const Card(
            child: ListTile(
              leading: Icon(Icons.shopping_bag_outlined, color: Color(0xFF1A73E8)),
              title: Text('Mijoz rejimi'),
              subtitle: Text('Buyurtma berish va jo‘natmalaringizni kuzatish uchun Buyurtmalar bo‘limiga o‘ting.'),
            ),
          ),
        ],
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: () async { await _db.auth.signOut(); },
          icon: const Icon(Icons.logout),
          label: const Text('Hisobdan chiqish'),
        ),
      ],
    );
  }
}


class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> with WidgetsBindingObserver {
  SupabaseClient get _db => Supabase.instance.client;
  bool _loading = true;
  bool _loadingRequest = false;
  bool _authorized = false;
  String? _error;
  List<Map<String, dynamic>> _couriers = [];
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _regions = [];
  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> _tariffs = [];
  String _orderSearch = '';
  String _orderStatusFilter = 'all';
  bool _loadingMoreOrders = false;
  bool _hasMoreOrders = true;
  String _staffRole = '';
  List<Map<String, dynamic>> _staff = [];
  List<Map<String, dynamic>> _allProfiles = [];
  List<Map<String, dynamic>> _auditLogs = [];
  List<Map<String, dynamic>> _deletedOrders = [];
  Map<String, dynamic> _summary = {};

  bool get _canManageOrders => const ['super_admin', 'admin', 'operator'].contains(_staffRole);
  bool get _canReviewCouriers => const ['super_admin', 'admin'].contains(_staffRole);
  bool get _canManageCatalog => const ['super_admin', 'admin'].contains(_staffRole);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted || _loadingRequest) return;
    _loadingRequest = true;
    setState(() { _loading = true; _authorized = false; _error = null; _couriers = []; _orders = []; _regions = []; _cities = []; _tariffs = []; _staff = []; _allProfiles = []; _auditLogs = []; _deletedOrders = []; _summary = {}; });
    try {
      // Himoya ikki qatlamli: tab mijoz/kuryerga ko‘rinmaydi,
      // sahifaning o‘zi ham serverdagi rolni qayta tekshiradi.
      final uid = _db.auth.currentUser?.id;
      if (uid == null) {
        throw Exception('Admin panel uchun tizimga kiring.');
      }
      // Serverdagi admin_memberships jadvali yagona vakolat manbai.
      // profiles.role mijoz/kuryer profili bilan bog‘liq bo‘lishi mumkin;
      // shu sababli uni administrator vakolatini aniqlashda ishlatmaymiz.
      final membership = await _db.rpc('get_my_admin_membership');
      final membershipRows = membership is List ? membership : [];
      final myMembership = membershipRows.isEmpty
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(membershipRows.first as Map);
      final role = (myMembership['staff_role'] ?? '').toString();
      const allowedRoles = ['super_admin', 'admin', 'operator', 'supervisor'];
      if (myMembership['is_active'] != true || !allowedRoles.contains(role)) {
        if (mounted) {
          setState(() {
            _authorized = false;
            _staffRole = '';
            _error = 'Faol administrator vakolati topilmadi.';
            _couriers = [];
            _orders = [];
            _regions = [];
            _tariffs = [];
            _staff = [];
            _allProfiles = [];
            _auditLogs = [];
            _deletedOrders = [];
            _summary = {};
          });
        }
        return;
      }
      if (mounted) setState(() {
        _authorized = true;
        _staffRole = role;
      });
      final results = await Future.wait<dynamic>([
        _db.from('profiles')
          .select('id, full_name, phone, city, courier_review, is_available, created_at')
          .or('role.eq.courier,courier_enabled.eq.true')
          .order('created_at', ascending: false)
          .limit(50),
        _db.from('orders')
          .select('id, status, tracking_code, created_at, price_uzs, customer_id, courier_id, pickup_address, destination_address, parcel_description, weight_grams')
          .order('created_at', ascending: false)
          .limit(100),
        _db.from('service_regions')
          .select('id, name_uz, name_ru, code, is_active')
          .order('name_uz'),
        _db.from('tariffs')
          .select('id, name, route_type, origin_region_id, origin_city_id, destination_region_id, base_price_uzs, included_weight_grams, extra_kg_price_uzs, is_active')
          .order('name'),
        // Staff directory is Super Admin-only. Do not let a denied staff query
        // block the entire dashboard for regular admins/operators.
        _staffRole == 'super_admin'
            ? _db.from('admin_memberships').select('user_id, staff_role, is_active, created_at').order('created_at', ascending: false)
            : Future.value(<Map<String, dynamic>>[]),
        _staffRole == 'super_admin'
            ? _db.from('profiles').select('id, full_name, phone, city, role').order('full_name')
            : Future.value(<Map<String, dynamic>>[]),
        _db.rpc('admin_dashboard_summary'),
        _db.from('service_cities').select('id, region_id, name_uz, name_ru, is_active').order('name_uz'),
      ]);
      List<Map<String, dynamic>> auditRows = [];
      List<Map<String, dynamic>> deletedRows = [];
      if (_staffRole == 'super_admin') {
        final deleted = await _db.rpc('super_admin_list_deleted_orders');
        if (deleted is List) deletedRows = List<Map<String, dynamic>>.from(deleted);
        final rows = await _db.from('admin_audit_logs')
            .select('action, target_user_id, details, created_at')
            .order('created_at', ascending: false)
            .limit(100);
        auditRows = List<Map<String, dynamic>>.from(rows);
      }
      if (!mounted) return;
      setState(() {
        _couriers = List<Map<String, dynamic>>.from(results[0] as List);
        _orders = List<Map<String, dynamic>>.from(results[1] as List);
        _hasMoreOrders = (results[1] as List).length == 100;
        _regions = List<Map<String, dynamic>>.from(results[2] as List);
        _tariffs = List<Map<String, dynamic>>.from(results[3] as List);
        _staff = List<Map<String, dynamic>>.from(results[4] as List);
        _allProfiles = List<Map<String, dynamic>>.from(results[5] as List);
        _summary = Map<String, dynamic>.from(results[6] as Map);
        _cities = List<Map<String, dynamic>>.from(results[7] as List);
        _auditLogs = auditRows;
        _deletedOrders = deletedRows;
      });
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(
        e,
        fallback: 'Ma’lumotlarni yuklab bo‘lmadi. Sahifani yangilang.',
      ));
    } finally {
      _loadingRequest = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _restoreOrder(Map<String, dynamic> order) async {
    if (_staffRole != 'super_admin') return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buyurtmani tiklash'),
        content: Text('“${order['tracking_code'] ?? 'Buyurtma'}” tarixga qaytarilsinmi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Tiklash')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _db.rpc('super_admin_restore_order', params: {'p_order_id': order['id'].toString()});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Buyurtma tarixi tiklandi.')));
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
        e,
        fallback: 'Buyurtma tarixini tiklab bo‘lmadi. Qayta urinib ko‘ring.',
      ))));
    }
  }

  Future<void> _manageStaff([Map<String, dynamic>? staff]) async {
    if (_staffRole != 'super_admin') return;
    final currentId = staff?['user_id']?.toString();
    String? selectedId = currentId;
    String selectedRole = (staff?['staff_role'] ?? 'admin').toString();
    bool active = staff?['is_active'] != false;
    final candidates = _allProfiles.where((p) => p['id']?.toString() != _db.auth.currentUser?.id && (staff != null || !_staff.any((s) => s['user_id'].toString() == p['id'].toString()))).toList();
    if (staff == null && candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tayinlash uchun boshqa foydalanuvchi topilmadi. Avval u ilovada ro‘yxatdan o‘tsin.')));
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(staff == null ? 'Xodim tayinlash' : 'Xodim vakolatini tahrirlash'),
          content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (staff == null) DropdownButtonFormField<String>(
              value: selectedId, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Foydalanuvchi'),
              items: candidates.map((p) => DropdownMenuItem<String>(value: p['id'].toString(), child: Text('${p['full_name'] ?? 'Ismsiz'} • ${p['phone'] ?? 'telefon yo‘q'}'))).toList(),
              onChanged: (v) => setDialogState(() => selectedId = v),
            ) else ListTile(contentPadding: EdgeInsets.zero, title: Text((staff['full_name'] ?? staff['user_id']).toString()), subtitle: Text((staff['phone'] ?? '').toString())),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: selectedRole, decoration: const InputDecoration(labelText: 'Lavozim'),
              items: const [DropdownMenuItem(value: 'admin', child: Text('Administrator')), DropdownMenuItem(value: 'operator', child: Text('Operator')), DropdownMenuItem(value: 'supervisor', child: Text('Nazoratchi'))],
              onChanged: (v) => setDialogState(() => selectedRole = v ?? 'admin'),
            ),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: active, onChanged: (v) => setDialogState(() => active = v), title: const Text('Akkaunt faol')),
          ])),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Bekor qilish')), FilledButton(onPressed: selectedId == null ? null : () => Navigator.pop(dialogContext, true), child: const Text('Saqlash'))],
        ),
      ),
    );
    if (saved != true || selectedId == null || !mounted) return;
    try {
      await _db.rpc('super_admin_manage_staff', params: {'p_user_id': selectedId, 'p_staff_role': selectedRole, 'p_is_active': active});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Xodim vakolati saqlandi.')));
      await _load();
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
      e,
      fallback: 'Xodim vakolatini saqlab bo‘lmadi. Qayta urinib ko‘ring.',
    )))); }
  }
  Future<void> _loadMoreOrders() async {
    if (!_authorized || _loadingMoreOrders || !_hasMoreOrders || !mounted) return;
    setState(() => _loadingMoreOrders = true);
    try {
      final start = _orders.length;
      final rows = await _db.from('orders')
          .select('id, status, tracking_code, created_at, price_uzs, customer_id, courier_id, pickup_address, destination_address, parcel_description, weight_grams')
          .order('created_at', ascending: false)
          .range(start, start + 99);
      if (!mounted) return;
      final existingIds = _orders.map((order) => order['id'].toString()).toSet();
      final additions = List<Map<String, dynamic>>.from(rows)
          .where((order) => !existingIds.contains(order['id'].toString()))
          .toList();
      setState(() {
        _orders = [..._orders, ...additions];
        _hasMoreOrders = rows.length == 100;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_friendlyError(
            e,
            fallback: 'Keyingi buyurtmalarni yuklab bo‘lmadi. Qayta urinib ko‘ring.',
          ))),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingMoreOrders = false);
    }
  }

  Future<void> _manageOrder(Map<String, dynamic> order) async {
    if (!_authorized) return;
    final orderId = order['id'].toString();
    Map<String, dynamic>? contacts;
    List<Map<String, dynamic>> history = [];
    try {
      final contactRows = await _db.rpc('get_order_contacts', params: {
        'p_order_ids': [orderId],
      });
      contacts = (contactRows as List).isEmpty
          ? null
          : Map<String, dynamic>.from(contactRows.first as Map);
    } catch (_) {
      contacts = null;
    }
    try {
      final rows = await _db.from('order_events')
          .select('status, note, created_at')
          .eq('order_id', orderId)
          .order('created_at', ascending: false)
          .limit(30);
      history = List<Map<String, dynamic>>.from(rows);
    } catch (_) {
      history = [];
    }
    if (!mounted) return;

    String? selectedCourier = order['courier_id']?.toString();
    final note = TextEditingController();
    final currentStatus = (order['status'] ?? '').toString();
    final canManage = _canManageOrders && (currentStatus == 'pending' || currentStatus == 'assigned');
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Buyurtma: ${order['tracking_code'] ?? ''}'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Holati: ${_statusLabel(currentStatus)}',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  const Text('Yo‘nalish', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text('Olish: ${order['pickup_address'] ?? 'Ko‘rsatilmagan'}'),
                  Text('Yetkazish: ${order['destination_address'] ?? 'Ko‘rsatilmagan'}'),
                  const SizedBox(height: 10),
                  const Text('Jo‘natma', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text((order['parcel_description'] ?? 'Tavsif yo‘q').toString()),
                  Text('Vazn: ${order['weight_grams'] == null ? 'Ko‘rsatilmagan' : '${order['weight_grams']} g'}'),
                  const SizedBox(height: 10),
                  const Text('Aloqa ma’lumotlari', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text('Jo‘natuvchi: ${contacts?['sender_name'] ?? '—'} • ${contacts?['sender_phone'] ?? '—'}'),
                  Text('Qabul qiluvchi: ${contacts?['recipient_name'] ?? '—'} • ${contacts?['recipient_phone'] ?? '—'}'),
                  const SizedBox(height: 12),
                  const Text('Buyurtma tarixi', style: TextStyle(fontWeight: FontWeight.w800)),
                  if (history.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text('Hozircha tarix yozuvlari yo‘q.'),
                    ),
                  for (final event in history)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.circle, size: 9, color: Color(0xFF1769D2)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_statusLabel((event['status'] ?? '').toString()),
                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                                if ((event['note'] ?? '').toString().trim().isNotEmpty)
                                  Text(event['note'].toString()),
                                Text(
                                  DateTime.tryParse((event['created_at'] ?? '').toString())
                                      ?.toLocal().toString().substring(0, 16) ?? '',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (canManage) ...[
                    const Text('Kuryer biriktirish', style: TextStyle(fontWeight: FontWeight.w800)),
                    DropdownButtonFormField<String>(
                      value: selectedCourier,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Kuryerni tanlang'),
                      items: _couriers.map((courier) => DropdownMenuItem<String>(
                        value: courier['id'].toString(),
                        child: Text((courier['full_name'] ?? 'Kuryer').toString()),
                      )).toList(),
                      onChanged: (value) => setDialogState(() => selectedCourier = value),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: note,
                      maxLength: 300,
                      decoration: const InputDecoration(
                        labelText: 'Izoh (ixtiyoriy)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ] else
                    Text(_canManageOrders ? 'Bu buyurtma yakuniy holatda. O‘zgartirish mumkin emas.' : 'Sizda buyurtmani o‘zgartirish vakolati yo‘q. Tafsilotlar faqat ko‘rish uchun.',
                      style: TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Yopish'),
            ),
            if (canManage) ...[
              FilledButton.tonal(
                onPressed: selectedCourier == null ? null : () => Navigator.pop(dialogContext, 'assign'),
                child: const Text('Biriktirish'),
              ),
              if (_canReviewCouriers) ...[
                OutlinedButton(
                  onPressed: () => Navigator.pop(dialogContext, 'cancel'),
                  child: const Text('Bekor qilish'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, 'fail'),
                  child: const Text('Muvaffaqiyatsiz'),
                ),
              ],
            ],
            if (_staffRole == 'super_admin')
              TextButton.icon(
                onPressed: () => Navigator.pop(dialogContext, 'delete_history'),
                icon: const Icon(Icons.delete_forever_outlined, color: Colors.red),
                label: const Text('Tarixdan o‘chirish', style: TextStyle(color: Colors.red)),
              ),
          ],
        ),
      ),
    );

    if (action == null || !mounted) {
      note.dispose();
      return;
    }
    try {
      if (action == 'delete_history') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (confirmContext) => AlertDialog(
            title: const Text('Buyurtma tarixini o‘chirish'),
            content: const Text(
              'Ushbu buyurtma mijoz, kuryer va odatiy administratorlar tarixidan yashiriladi. '
              'Audit jurnali saqlanadi. Bu amalni faqat Super Admin bajarishi mumkin.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(confirmContext, false),
                child: const Text('Bekor qilish'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(confirmContext, true),
                child: const Text('O‘chirish'),
              ),
            ],
          ),
        );
        if (confirmed != true) return;
        await _db.rpc('super_admin_delete_order', params: {
          'p_order_id': orderId,
          'p_reason': note.text.trim().isEmpty ? null : note.text.trim(),
        });
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Buyurtma tarixi Super Admin tomonidan yashirildi. Audit yozuvi saqlandi.')),
        );
        await _load();
        return;
      }
      final result = await _db.rpc('admin_manage_order', params: {
        'p_order_id': orderId,
        'p_action': action,
        'p_courier_id': action == 'assign' ? selectedCourier : null,
        'p_note': note.text.trim().isEmpty ? null : note.text.trim(),
      });
      if (!mounted) return;
      final data = result is Map ? result : <String, dynamic>{};
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(data['success'] == true
          ? 'Buyurtma yangilandi.'
          : 'Buyurtma holati yangilanmadi.'),
      ));
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Buyurtmani yangilab bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    } finally {
      note.dispose();
    }
  }

  Future<void> _setCourierAvailability(Map<String, dynamic> courier, bool available) async {
    if (!_canReviewCouriers) return;
    try {
      await _db.rpc('admin_set_courier_availability', params: {
        'p_profile_id': courier['id'].toString(),
        'p_available': available,
        'p_note': 'Admin panel orqali o‘zgartirildi',
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(available ? 'Kuryer faollashtirildi.' : 'Kuryer vaqtincha oflayn qilindi.'),
      ));
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Kuryer holatini o‘zgartirib bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    }
  }

  Future<void> _reviewCourier(String id, String review) async {
    if (!_canReviewCouriers) return;
    try {
      await _db.rpc('admin_set_courier_review', params: {
        'p_profile_id': id,
        'p_review': review,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(review == 'approved'
          ? 'Kuryer tasdiqlandi.'
          : review == 'rejected' ? 'Kuryer rad etildi.' : 'Holat yangilandi.'),
      ));
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Amal bajarilmadi. Ruxsat va internet aloqasini tekshiring.',
        ))));
    }
  }

  Future<void> _editRegion([Map<String, dynamic>? region]) async {
    if (!_canManageCatalog) return;
    final nameUz = TextEditingController(text: (region?['name_uz'] ?? '').toString());
    final nameRu = TextEditingController(text: (region?['name_ru'] ?? '').toString());
    final code = TextEditingController(text: (region?['code'] ?? '').toString());
    bool active = region?['is_active'] == true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(region == null ? 'Xizmat hududini qo‘shish' : 'Hududni tahrirlash'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameUz, decoration: const InputDecoration(labelText: 'Hudud nomi (o‘zbekcha)')),
            TextField(controller: nameRu, decoration: const InputDecoration(labelText: 'Hudud nomi (ruscha)')),
            TextField(controller: code, decoration: const InputDecoration(labelText: 'Kod (ixtiyoriy)')),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: active,
              onChanged: (value) => setDialogState(() => active = value),
              title: const Text('Xizmat faol')),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Bekor qilish')),
            FilledButton(onPressed: () {
              if (nameUz.text.trim().isEmpty || nameRu.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('O‘zbekcha va ruscha nomlarni kiriting.')));
                return;
              }
              Navigator.pop(dialogContext, true);
            }, child: const Text('Saqlash')),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) {
      nameUz.dispose(); nameRu.dispose(); code.dispose();
      return;
    }
    try {
      final values = {
        'name_uz': nameUz.text.trim(),
        'name_ru': nameRu.text.trim(),
        'code': code.text.trim().isEmpty ? null : code.text.trim(),
        'is_active': active,
      };
      if (region == null) {
        await _db.from('service_regions').insert(values);
      } else {
        await _db.from('service_regions').update(values).eq('id', region['id']);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Xizmat hududi saqlandi.')));
        await _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
        e,
        fallback: 'Xizmat hududini saqlab bo‘lmadi. Ma’lumotlarni tekshiring.',
      ))));
    } finally {
      nameUz.dispose(); nameRu.dispose(); code.dispose();
    }
  }

  String _regionNameForCity(Map<String, dynamic> city) {
    for (final region in _regions) {
      if (region['id']?.toString() == city['region_id']?.toString()) {
        return (region['name_uz'] ?? '').toString();
      }
    }
    return 'Hudud topilmadi';
  }

  Future<void> _editCity([Map<String, dynamic>? city]) async {
    if (!_canManageCatalog) return;
    if (_regions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Avval xizmat hududini qo‘shing.')));
      return;
    }
    final nameUz = TextEditingController(text: (city?['name_uz'] ?? '').toString());
    final nameRu = TextEditingController(text: (city?['name_ru'] ?? '').toString());
    String? regionId = city?['region_id']?.toString() ?? _regions.first['id'].toString();
    bool active = city?['is_active'] == true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(city == null ? 'Shahar qo‘shish' : 'Shaharni tahrirlash'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameUz, decoration: const InputDecoration(labelText: 'Shahar nomi (o‘zbekcha)')),
            TextField(controller: nameRu, decoration: const InputDecoration(labelText: 'Shahar nomi (ruscha)')),
            DropdownButtonFormField<String>(
              value: regionId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Xizmat hududi'),
              items: _regions.map((region) => DropdownMenuItem<String>(
                value: region['id'].toString(),
                child: Text((region['name_uz'] ?? '').toString()),
              )).toList(),
              onChanged: (value) => setDialogState(() => regionId = value),
            ),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: active,
              onChanged: (value) => setDialogState(() => active = value),
              title: const Text('Shahar xizmati faol')),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Bekor qilish')),
            FilledButton(onPressed: () {
              if (nameUz.text.trim().isEmpty || nameRu.text.trim().isEmpty || regionId == null) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Barcha maydonlarni to‘ldiring.')));
                return;
              }
              Navigator.pop(dialogContext, true);
            }, child: const Text('Saqlash')),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) {
      nameUz.dispose(); nameRu.dispose();
      return;
    }
    try {
      final values = {'name_uz': nameUz.text.trim(), 'name_ru': nameRu.text.trim(), 'region_id': regionId, 'is_active': active};
      if (city == null) {
        await _db.from('service_cities').insert(values);
      } else {
        await _db.from('service_cities').update(values).eq('id', city['id']);
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Shahar saqlandi.')));
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
        e,
        fallback: 'Shaharni saqlab bo‘lmadi. Ma’lumotlarni tekshiring.',
      ))));
    } finally {
      nameUz.dispose(); nameRu.dispose();
    }
  }

  Future<void> _setCityActive(Map<String, dynamic> city, bool active) async {
    if (!_canManageCatalog) return;
    try {
      await _db.from('service_cities').update({'is_active': active}).eq('id', city['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Shahar holatini o‘zgartirib bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    }
  }

  String _cityNameForId(dynamic id) {
    if (id == null) return 'Shahar tanlanmagan';
    final city = _cities.firstWhere(
      (item) => item['id'].toString() == id.toString(),
      orElse: () => <String, dynamic>{});
    return (city['name_uz'] ?? 'Shahar topilmadi').toString();
  }

  String _regionNameForId(dynamic id) {
    if (id == null) return 'Hudud tanlanmagan';
    final region = _regions.firstWhere(
      (item) => item['id'].toString() == id.toString(),
      orElse: () => <String, dynamic>{});
    return (region['name_uz'] ?? 'Hudud topilmadi').toString();
  }

  Future<void> _editTariff([Map<String, dynamic>? tariff]) async {
    if (!_canManageCatalog) return;
    final activeCities = _cities.where((city) => city['is_active'] == true).toList();
    final activeRegions = _regions.where((region) => region['is_active'] == true).toList();
    if (activeCities.isEmpty || activeRegions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Avval faol xizmat shahri va hududlarini kiriting.')));
      return;
    }

    final name = TextEditingController(text: (tariff?['name'] ?? '').toString());
    String? originCityId = tariff?['origin_city_id']?.toString();
    if (!activeCities.any((city) => city['id'].toString() == originCityId)) {
      final qarshi = activeCities.where((city) =>
        city['name_uz'].toString().toLowerCase().contains('qarshi')).toList();
      originCityId = (qarshi.isNotEmpty ? qarshi.first : activeCities.first)['id'].toString();
    }
    String? destinationRegionId = tariff?['destination_region_id']?.toString();
    if (!activeRegions.any((region) => region['id'].toString() == destinationRegionId)) {
      destinationRegionId = activeRegions.first['id'].toString();
    }
    final price = TextEditingController(text: (tariff?['base_price_uzs'] ?? '').toString());
    final included = TextEditingController(text: (tariff?['included_weight_grams'] ?? 1000).toString());
    final extra = TextEditingController(text: (tariff?['extra_kg_price_uzs'] ?? 0).toString());
    bool active = tariff?['is_active'] == true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(tariff == null ? 'Yo‘nalish tarifi qo‘shish' : 'Yo‘nalish tarifini tahrirlash'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              value: originCityId, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Jo‘natish shahri'),
              items: activeCities.map((city) => DropdownMenuItem<String>(
                value: city['id'].toString(),
                child: Text('${city['name_uz']} — ${_regionNameForId(city['region_id'])}'),
              )).toList(),
              onChanged: (value) => setDialogState(() => originCityId = value),
            ),
            DropdownButtonFormField<String>(
              value: destinationRegionId, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Yetkazish hududi'),
              items: activeRegions.map((region) => DropdownMenuItem<String>(
                value: region['id'].toString(),
                child: Text((region['name_uz'] ?? '').toString()),
              )).toList(),
              onChanged: (value) => setDialogState(() => destinationRegionId = value),
            ),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Tarif nomi')),
            TextField(controller: price, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Boshlang‘ich narx (so‘m)')),
            TextField(controller: included, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Narx ichidagi vazn (gramm)')),
            TextField(controller: extra, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Har boshlangan qo‘shimcha 1 kg narxi (so‘m)')),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: active,
              onChanged: (value) => setDialogState(() => active = value),
              title: const Text('Tarif faol')),
            const SizedBox(height: 4),
            const Text('Narx ichidagi vazndan oshgan har bir boshlangan 1 kg uchun qo‘shimcha haq qo‘shiladi.',
              style: TextStyle(fontSize: 12, color: Colors.black54)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Bekor qilish')),
            FilledButton(onPressed: () {
              final p = int.tryParse(price.text.trim());
              final w = int.tryParse(included.text.trim());
              final x = int.tryParse(extra.text.trim());
              if (originCityId == null || destinationRegionId == null ||
                  p == null || p < 0 || w == null || w <= 0 || x == null || x < 0) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Yo‘nalish, narx va vazn ma’lumotlarini tekshiring.')));
                return;
              }
              Navigator.pop(dialogContext, true);
            }, child: const Text('Saqlash')),
          ],
        ),
      ),
    );

    if (saved != true || !mounted) {
      name.dispose(); price.dispose(); included.dispose(); extra.dispose();
      return;
    }
    try {
      final originCity = activeCities.firstWhere(
        (city) => city['id'].toString() == originCityId);
      final destinationRegion = activeRegions.firstWhere(
        (region) => region['id'].toString() == destinationRegionId);
      final generatedName = '${originCity['name_uz']} → ${destinationRegion['name_uz']}';
      final values = {
        'name': name.text.trim().isEmpty ? generatedName : name.text.trim(),
        'route_type': 'inter_city',
        'origin_region_id': originCity['region_id'],
        'origin_city_id': originCityId,
        'destination_region_id': destinationRegionId,
        'base_price_uzs': int.parse(price.text.trim()),
        'included_weight_grams': int.parse(included.text.trim()),
        'extra_kg_price_uzs': int.parse(extra.text.trim()),
        'is_active': active,
      };
      if (tariff == null) {
        await _db.from('tariffs').insert(values);
      } else {
        await _db.from('tariffs').update(values).eq('id', tariff['id']);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Yo‘nalish tarifi saqlandi.')));
        await _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Tarifni saqlab bo‘lmadi. Narx va vazn qiymatlarini tekshiring.',
        ))));
    } finally {
      name.dispose(); price.dispose(); included.dispose(); extra.dispose();
    }
  }

  Future<void> _setRegionActive(Map<String, dynamic> region, bool active) async {
    if (!_canManageCatalog) return;
    try {
      await _db.from('service_regions').update({'is_active': active}).eq('id', region['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Hudud holatini o‘zgartirib bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    }
  }

  Future<void> _setTariffActive(Map<String, dynamic> tariff, bool active) async {
    if (!_canManageCatalog) return;
    try {
      await _db.from('tariffs').update({'is_active': active}).eq('id', tariff['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(
          e,
          fallback: 'Tarif holatini o‘zgartirib bo‘lmadi. Qayta urinib ko‘ring.',
        ))));
    }
  }

  Widget _metric(String title, String value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(icon, size: 28, color: const Color(0xFF1769D2)),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
                ),
              ),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ],
          )),
        ]),
      ),
    );
  }

  String _statusLabel(String value) {
    const labels = {
      'pending': 'Yangi',
      'assigned': 'Kuryer biriktirilgan',
      'picked_up': 'Olib ketildi',
      'in_transit': 'Yo‘lda',
      'awaiting_confirmation': 'Yakunlash kutilmoqda',
      'completed': 'Yakunlangan',
      'cancelled': 'Bekor qilingan',
      'failed': 'Muvaffaqiyatsiz',
    };
    return labels[value] ?? value;
  }

  String _money(dynamic value) {
    final amount = int.tryParse((value ?? 0).toString()) ?? 0;
    final digits = amount.abs().toString();
    final grouped = digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ' ',
    );
    return amount < 0 ? '-$grouped' : grouped;
  }

  @override
  Widget build(BuildContext context) {
    final pending = _couriers.where((c) => c['courier_review'] == 'pending').toList();
    final visibleOrders = _orders.where((order) {
      final status = (order['status'] ?? '').toString();
      final query = _orderSearch.trim().toLowerCase();
      final searchable = [
        order['tracking_code'],
        order['pickup_address'],
        order['destination_address'],
        order['parcel_description'],
      ].map((value) => (value ?? '').toString().toLowerCase()).join(' ');
      final matchesSearch = query.isEmpty || searchable.contains(query);
      final matchesStatus = _orderStatusFilter == 'all' || status == _orderStatusFilter;
      return matchesSearch && matchesStatus;
    }).toList();

    if (!_loading && !_authorized) {
      return Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.lock_outline, size: 42),
                SizedBox(height: 10),
                Text('Bu bo‘lim faqat administrator uchun.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      );
    }
    if (_loading && !_authorized) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            const Expanded(child: Text('Administrator paneli',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900))),
            IconButton(onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh), tooltip: 'Yangilash'),
          ]),
          const Text('Nazar Express boshqaruv markazi'),
          if (_staffRole == 'super_admin' || _staffRole == 'admin')
            const TelegramAdminCard(),
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Qiymatlar yakunlangan buyurtmalardagi narxlar yig‘indisi. '
              'Haqiqiy to‘lov qabul qilinganini bu ko‘rsatkich tasdiqlamaydi.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          Padding(padding: const EdgeInsets.only(top: 6), child: Text('Vakolat: ${{'super_admin': 'Super Admin', 'admin': 'Administrator', 'operator': 'Operator', 'supervisor': 'Nazoratchi'}[_staffRole] ?? 'Noma’lum'}', style: const TextStyle(fontWeight: FontWeight.w700))),
          if (_error != null) Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(padding: const EdgeInsets.all(12),
              child: Text('Ma’lumot yuklanmadi: $_error')),
          ),
          if (_loading) const LinearProgressIndicator(),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.45,
            children: [
              _metric('Jami kuryer', '${_summary['total_couriers'] ?? _couriers.length}', Icons.delivery_dining),
              _metric('Onlayn kuryer', '${_summary['available_couriers'] ?? 0}', Icons.wifi_tethering),
              _metric('Tasdiq kutmoqda', '${_summary['pending_couriers'] ?? pending.length}', Icons.pending_actions),
              _metric('Jami buyurtma', '${_summary['total_orders'] ?? _orders.length}', Icons.inventory_2_outlined),
              _metric('Yangi buyurtma', '${_summary['new_orders'] ?? 0}', Icons.fiber_new_outlined),
              _metric('Faol buyurtma', '${_summary['active_orders'] ?? 0}', Icons.local_shipping_outlined),
              _metric('Yakunlangan buyurtma', '${_summary['completed_orders'] ?? 0}', Icons.task_alt),
              _metric(
                'Yakunlangan qiymat',
                '${_money(_summary['completed_order_value_uzs'])} so‘m',
                Icons.payments_outlined,
              ),
              _metric(
                'Bugungi yakunlangan qiymat',
                '${_money(_summary['today_completed_order_value_uzs'])} so‘m',
                Icons.today_outlined,
              ),
              _metric(
                'Oylik yakunlangan qiymat',
                '${_money(_summary['month_completed_order_value_uzs'])} so‘m',
                Icons.calendar_month_outlined,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (['super_admin', 'admin', 'supervisor'].contains(_staffRole)) ...[
            ExpansionTile(
              leading: const Icon(Icons.groups_outlined),
              title: Text('Kuryerlar ro‘yxati (${_couriers.length} ta, oxirgi 50)'),
              children: [for (final courier in _couriers)
                ListTile(
                  leading: Icon(courier['is_available'] == true ? Icons.wifi : Icons.wifi_off, color: courier['is_available'] == true ? Colors.green : Colors.grey),
                  title: Text((courier['full_name'] ?? 'Ismsiz kuryer').toString()),
                  subtitle: Text('${courier['city'] ?? 'Shahar yo‘q'} • ${courier['phone'] ?? 'Telefon yo‘q'} • ${{'pending': 'Tekshiruvda', 'approved': 'Tasdiqlangan', 'rejected': 'Rad etilgan'}[courier['courier_review']] ?? 'Noma’lum'}'),
                  trailing: _canReviewCouriers
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
                          Switch(
                            value: courier['is_available'] == true,
                            onChanged: courier['courier_review'] == 'rejected'
                                ? null
                                : (value) => _setCourierAvailability(courier, value),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Kuryer vakolatini boshqarish',
                            onSelected: (value) => _reviewCourier(
                              courier['id'].toString(),
                              value,
                            ),
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'approved',
                                child: Text('Tasdiqlash / ruxsatni tiklash'),
                              ),
                              PopupMenuItem(
                                value: 'pending',
                                child: Text('Tekshiruvga qaytarish'),
                              ),
                              PopupMenuItem(
                                value: 'rejected',
                                child: Text('Rad etish / bloklash'),
                              ),
                            ],
                          ),
                        ])
                      : Text(courier['is_available'] == true ? 'Onlayn' : 'Oflayn'),
                ),
              ],
            ),
          ],
          if (_canReviewCouriers) ...[
          const Text('Kuryerlarni tekshirish',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          if (pending.isEmpty)
            const Card(child: ListTile(
              leading: Icon(Icons.verified_outlined, color: Colors.green),
              title: Text('Tasdiq kutayotgan kuryer yo‘q'),
            )),
          for (final courier in pending)
            Card(child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((courier['full_name'] ?? 'Ismsiz kuryer').toString(),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
                Text([
                  if ((courier['city'] ?? '').toString().isNotEmpty) courier['city'].toString(),
                  if ((courier['phone'] ?? '').toString().isNotEmpty) courier['phone'].toString(),
                ].join(' • ')),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(
                    onPressed: () => _reviewCourier(courier['id'].toString(), 'rejected'),
                    icon: const Icon(Icons.close), label: const Text('Rad etish'))),
                  const SizedBox(width: 8),
                  Expanded(child: FilledButton.icon(
                    onPressed: () => _reviewCourier(courier['id'].toString(), 'approved'),
                    icon: const Icon(Icons.check), label: const Text('Tasdiqlash'))),
                ]),
              ]),
            )),
          ],
          const SizedBox(height: 12),
          const Text('Buyurtmalarni boshqarish',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Trek-kod, manzil yoki jo‘natma bo‘yicha qidirish',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
              filled: true,
            ),
            onChanged: (value) => setState(() => _orderSearch = value),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _orderStatusFilter,
            decoration: const InputDecoration(
              labelText: 'Buyurtma holati',
              border: OutlineInputBorder(),
              filled: true,
            ),
            items: const [
              DropdownMenuItem(value: 'all', child: Text('Barcha holatlar')),
              DropdownMenuItem(value: 'pending', child: Text('Yangi')),
              DropdownMenuItem(value: 'assigned', child: Text('Kuryer biriktirilgan')),
              DropdownMenuItem(value: 'picked_up', child: Text('Olib ketildi')),
              DropdownMenuItem(value: 'in_transit', child: Text('Yo‘lda')),
              DropdownMenuItem(value: 'awaiting_confirmation', child: Text('Yakunlash kutilmoqda')),
              DropdownMenuItem(value: 'completed', child: Text('Yakunlangan')),
              DropdownMenuItem(value: 'cancelled', child: Text('Bekor qilingan')),
              DropdownMenuItem(value: 'failed', child: Text('Muvaffaqiyatsiz')),
            ],
            onChanged: (value) => setState(() => _orderStatusFilter = value ?? 'all'),
          ),
          const SizedBox(height: 6),
          Text('Topildi: ${visibleOrders.length} ta',
            style: Theme.of(context).textTheme.bodySmall),
          if (_orders.isEmpty) const Card(child: ListTile(
            title: Text('Hozircha buyurtmalar yo‘q'))),
          if (_orders.isNotEmpty && visibleOrders.isEmpty)
            const Card(child: ListTile(
              leading: Icon(Icons.search_off),
              title: Text('Mos buyurtma topilmadi'),
              subtitle: Text('Qidiruv so‘zini yoki holat filtrini o‘zgartiring.'),
            )),
          for (final order in visibleOrders.take(50))
            Card(child: ListTile(
              onTap: () => _manageOrder(order),
              leading: const Icon(Icons.local_shipping_outlined),
              title: Text((order['tracking_code'] ?? 'Buyurtma').toString()),
              subtitle: Text('${_statusLabel((order['status'] ?? '').toString())} • Batafsil ko‘rish'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('${order['price_uzs'] ?? 0} so‘m'),
                const Icon(Icons.chevron_right),
              ]),
            )),
          if (visibleOrders.length > 50)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Ro‘yxatda dastlabki 50 ta mos buyurtma ko‘rsatilmoqda.'),
            ),
          if (_hasMoreOrders || _loadingMoreOrders)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: OutlinedButton.icon(
                onPressed: _loadingMoreOrders ? null : _loadMoreOrders,
                icon: _loadingMoreOrders
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.expand_more),
                label: Text(_loadingMoreOrders
                    ? 'Yuklanmoqda...'
                    : 'Yana 100 ta buyurtmani yuklash'),
              ),
            ),
          if (_staffRole == 'super_admin') ...[
            const SizedBox(height: 12),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                leading: const Icon(Icons.security_outlined),
                title: const Text('Xavfsizlik va audit jurnali',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                subtitle: const Text('O‘chirilgan buyurtmalar va administrator amallari'),
                tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('O‘chirilgan buyurtmalar',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 6),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Faqat Super Admin ko‘radi. Kerakli buyurtmani tarixga qaytarish mumkin.'),
                  ),
                  if (_deletedOrders.isEmpty)
                    const Card(child: ListTile(title: Text('O‘chirilgan buyurtmalar yo‘q.'))),
                  for (final deletedOrder in _deletedOrders)
                    Card(child: ListTile(
                      leading: const Icon(Icons.restore_from_trash_outlined),
                      title: Text((deletedOrder['tracking_code'] ?? 'Buyurtma').toString()),
                      subtitle: Text('O‘chirilgan: ${DateTime.tryParse((deletedOrder['deleted_at'] ?? '').toString())?.toLocal().toString().substring(0, 16) ?? ''} • Sabab: ${deletedOrder['deletion_reason'] ?? 'Ko‘rsatilmagan'}'),
                      trailing: IconButton(tooltip: 'Tiklash', onPressed: () => _restoreOrder(deletedOrder), icon: const Icon(Icons.restore)),
                    )),
                  const SizedBox(height: 12),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Audit jurnali',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 6),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Oxirgi 100 ta imtiyozli amal. Bu yozuvlar faqat Super Adminga ko‘rinadi.'),
                  ),
                  if (_auditLogs.isEmpty)
                    const Card(child: ListTile(title: Text('Audit yozuvlari hozircha yo‘q.'))),
                  for (final log in _auditLogs)
                    Card(child: ListTile(
                      leading: const Icon(Icons.history),
                      title: Text((log['action'] ?? 'Amal').toString()),
                      subtitle: Text('${DateTime.tryParse((log['created_at'] ?? '').toString())?.toLocal().toString().substring(0, 16) ?? ''} • ${log['target_user_id'] == null ? 'Tizim yozuvi' : 'Maqsadli foydalanuvchi'}'),
                      onTap: () => showDialog<void>(context: context, builder: (context) => AlertDialog(title: Text((log['action'] ?? 'Audit').toString()), content: SingleChildScrollView(child: SelectableText((log['details'] ?? {}).toString())), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Yopish'))])),
                    )),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [const Expanded(child: Text('Xodimlarni boshqarish', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))), FilledButton.tonalIcon(onPressed: () => _manageStaff(), icon: const Icon(Icons.person_add_alt_1), label: const Text('Tayinlash'))]),
            const Text('Faqat oldindan ro‘yxatdan o‘tgan foydalanuvchilar xodim etib tayinlanadi.'),
            if (_staff.isEmpty) const Card(child: ListTile(title: Text('Hozircha boshqa xodim tayinlanmagan.'))),
            for (final member in _staff) Builder(builder: (context) {
              Map<String, dynamic>? profile;
              for (final candidate in _allProfiles) { if (candidate['id']?.toString() == member['user_id']?.toString()) { profile = candidate; break; } }
              final label = {'admin': 'Administrator', 'operator': 'Operator', 'supervisor': 'Nazoratchi', 'super_admin': 'Super Admin'}[member['staff_role']] ?? member['staff_role'].toString();
              return Card(child: ListTile(leading: Icon(member['is_active'] == true ? Icons.verified_user_outlined : Icons.block, color: member['is_active'] == true ? Colors.green : Colors.grey), title: Text((profile?['full_name'] ?? 'Foydalanuvchi').toString()), subtitle: Text('$label • ${profile?['phone'] ?? ''} • ${member['is_active'] == true ? 'Faol' : 'Bloklangan'}'), trailing: member['staff_role'] == 'super_admin' ? const Icon(Icons.shield) : IconButton(tooltip: 'Tahrirlash', onPressed: () => _manageStaff({...member, 'full_name': profile?['full_name'], 'phone': profile?['phone']}), icon: const Icon(Icons.edit_outlined))));
            }),
          ],
          const SizedBox(height: 12),
          Row(children: [
            const Expanded(child: Text('Xizmat hududlari',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            if (_canManageCatalog) FilledButton.tonalIcon(onPressed: () => _editRegion(),
              icon: const Icon(Icons.add), label: const Text('Qo‘shish')), 
          ]),
          if (_regions.isEmpty)
            const Card(child: ListTile(title: Text('Hozircha xizmat hududlari kiritilmagan.'))),
          for (final region in _regions)
            Card(child: ListTile(
              title: Text((region['name_uz'] ?? '').toString()),
              subtitle: Text('${region['name_ru'] ?? ''} • ${region['code'] ?? 'Kod yo‘q'} • ${region['is_active'] == true ? 'Faol' : 'Nofaol'}'),
              trailing: _canManageCatalog ? Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Tahrirlash', onPressed: () => _editRegion(region), icon: const Icon(Icons.edit_outlined)),
                Switch(value: region['is_active'] == true, onChanged: (value) => _setRegionActive(region, value)),
              ]) : null,
            )), 
          const SizedBox(height: 12),
          Row(children: [
            const Expanded(child: Text('Shaharlar va tumanlar',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            if (_canManageCatalog) FilledButton.tonalIcon(onPressed: () => _editCity(),
              icon: const Icon(Icons.add), label: const Text('Qo‘shish')),
          ]),
          if (_cities.isEmpty)
            const Card(child: ListTile(title: Text('Hozircha shaharlar kiritilmagan.'))),
          for (final city in _cities)
            Card(child: ListTile(
              title: Text((city['name_uz'] ?? '').toString()),
              subtitle: Text('${city['name_ru'] ?? ''} • ${_regionNameForCity(city)} • ${city['is_active'] == true ? 'Faol' : 'Nofaol'}'),
              trailing: _canManageCatalog ? Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Tahrirlash', onPressed: () => _editCity(city), icon: const Icon(Icons.edit_outlined)),
                Switch(value: city['is_active'] == true, onChanged: (value) => _setCityActive(city, value)),
              ]) : null,
            )),
          const SizedBox(height: 12),
          Row(children: [
            const Expanded(child: Text('Tariflar',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            if (_canManageCatalog) FilledButton.tonalIcon(onPressed: () => _editTariff(),
              icon: const Icon(Icons.add), label: const Text('Qo‘shish')), 
          ]),
          if (_tariffs.isEmpty)
            const Card(child: ListTile(title: Text('Hozircha tariflar kiritilmagan.'))),
          for (final tariff in _tariffs)
            Card(child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              leading: const Icon(Icons.payments_outlined),
              title: Text((tariff['name'] ?? '').toString()),
              subtitle: Text('${_cityNameForId(tariff['origin_city_id'])} → ${_regionNameForId(tariff['destination_region_id'])} • ${tariff['base_price_uzs'] ?? 0} so‘m / ${tariff['included_weight_grams'] ?? 1000} g • qo‘shimcha ${tariff['extra_kg_price_uzs'] ?? 0} so‘m / boshlangan kg'),
              trailing: _canManageCatalog ? SizedBox(width: 112,
                child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  IconButton(tooltip: 'Tahrirlash', onPressed: () => _editTariff(tariff), icon: const Icon(Icons.edit_outlined)),
                  Switch(value: tariff['is_active'] == true, onChanged: (value) => _setTariffActive(tariff, value)),
                ]),
              ) : null,
            )),
        ],
      ),
    );
  }
}


class TelegramAdminCard extends StatefulWidget {
  const TelegramAdminCard({super.key});
  @override
  State<TelegramAdminCard> createState() => _TelegramAdminCardState();
}

class _TelegramAdminCardState extends State<TelegramAdminCard> {
  final _chatId = TextEditingController();
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _status;
  Map<String, dynamic> _settings = {
    'notify_new_order': true,
    'notify_courier_assigned': true,
    'notify_order_completed': true,
    'notify_order_progress': true,
  };
  Map<String, dynamic> _queue = {};
  List<dynamic> _logs = [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _chatId.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _call(String action, [Map<String, dynamic> extra = const {}]) async {
    final response = await Supabase.instance.client.functions.invoke(
      'nazar-telegram-admin',
      body: {'action': action, ...extra},
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    if (response.status < 200 || response.status >= 300 || data['ok'] != true) {
      throw Exception(data['error'] ?? 'Telegram so‘rovi bajarilmadi.');
    }
    return data;
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      final results = await Future.wait([_call('status'), _call('get_settings')]);
      if (!mounted) return;
      setState(() {
        _status = results[0];
        _settings = Map<String, dynamic>.from(results[1]['settings'] as Map);
        _queue = Map<String, dynamic>.from(results[1]['queue'] as Map? ?? {});
        _logs = List<dynamic>.from(results[1]['logs'] as List? ?? []);
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(String action, [Map<String, dynamic> extra = const {}]) async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      final result = await _call(action, extra);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result['message']?.toString() ?? 'Bajarildi.')),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) await _refresh();
  }

  Future<void> _saveSettings() async => _run('save_settings', _settings);

  @override
  Widget build(BuildContext context) {
    final bot = _status?['bot'] as Map?;
    final webhook = _status?['webhook'] as Map?;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.telegram, size: 28, color: Color(0xFF229ED9)),
            const SizedBox(width: 10),
            const Expanded(child: Text('Telegram bot boshqaruvi',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            IconButton(onPressed: _busy ? null : _refresh,
              tooltip: 'Holatni yangilash', icon: const Icon(Icons.refresh)),
          ]),
          if (_busy) const LinearProgressIndicator(),
          if (bot != null) ...[
            Text('Bot: @${bot['username'] ?? 'noma’lum'}'),
            Text('Webhook: ${webhook?['configured'] == true ? 'Ulangan' : 'Ulanmagan'}'),
            Text('Kutilayotgan Telegram yangilanishlari: ${webhook?['pending_updates'] ?? 0}'),
            if (webhook?['last_error_message'] != null)
              Text('Oxirgi xato: ${webhook?['last_error_message']}',
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ] else const Text('Bot holati hali tekshirilmagan.'),
          if (_error != null) Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _run('register_webhook'),
            icon: const Icon(Icons.link), label: const Text('Webhookni qayta ulash')),
          const Divider(),
          const Text('Sinov xabari', style: TextStyle(fontWeight: FontWeight.w700)),
          TextField(controller: _chatId, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Telegram chat ID')),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : () => _run('test_message', {'chat_id': _chatId.text.trim()}),
            icon: const Icon(Icons.send), label: const Text('Sinov xabarini yuborish')),
          const Divider(),
          const Text('Bildirishnoma sozlamalari', style: TextStyle(fontWeight: FontWeight.w700)),
          for (final item in const [
            ('notify_new_order', 'Yangi buyurtma — kuryerlarga'),
            ('notify_courier_assigned', 'Kuryer biriktirildi — mijozga'),
            ('notify_order_progress', 'Buyurtma holati o‘zgardi — mijozga'),
            ('notify_order_completed', 'Buyurtma yakunlandi — mijozga'),
          ])
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.$2),
              value: _settings[item.$1] == true,
              onChanged: _busy ? null : (value) => setState(() => _settings[item.$1] = value),
            ),
          Align(alignment: Alignment.centerRight,
            child: FilledButton(onPressed: _busy ? null : _saveSettings,
              child: const Text('Sozlamalarni saqlash'))),
          if (_queue.isNotEmpty) ...[
            const Divider(),
            const Text('Telegram yetkazish navbati', style: TextStyle(fontWeight: FontWeight.w700)),
            Text('Navbatda: ${_queue['pending'] ?? 0} • Jarayonda: ${_queue['processing'] ?? 0}'),
            Text('Yuborildi: ${_queue['sent'] ?? 0} • Xatolik: ${_queue['failed'] ?? 0} • O‘tkazib yuborildi: ${_queue['skipped'] ?? 0}'),
            OutlinedButton.icon(
              onPressed: _busy || (_queue['failed'] ?? 0) == 0
                ? null : () => _run('retry_failed'),
              icon: const Icon(Icons.replay),
              label: const Text('Xatolikdagi xabarlarni qayta yuborish'),
            ),
          ],
          const Divider(),
          const Text('Oxirgi boshqaruv amallari', style: TextStyle(fontWeight: FontWeight.w700)),
          if (_logs.isEmpty) const Text('Hozircha jurnal yozuvlari yo‘q.'),
          for (final entry in _logs.take(8))
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(entry['success'] == true ? Icons.check_circle_outline : Icons.error_outline),
              title: Text(entry['action']?.toString() ?? 'Amal'),
              subtitle: Text(entry['created_at']?.toString() ?? ''),
            ),
        ]),
      ),
    );
  }
}
