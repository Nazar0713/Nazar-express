import 'package:flutter/material.dart';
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

  String? startupError;
  if (configured) {
    try {
      await Supabase.initialize(url: _supabaseUrl, anonKey: _supabaseKey);
    } catch (error, stackTrace) {
      startupError = '$error';
      debugPrint('Nazar Express startup: Supabase initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  try {
    final preferences = await SharedPreferences.getInstance();
    ThemePreferences.mode.value = _themeModeFromString(
      preferences.getString('nazar_theme_mode'),
    );
  } catch (error, stackTrace) {
    debugPrint('Nazar Express startup: preferences unavailable: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
  runApp(NazarExpressApp(
    configured: configured,
    startupError: startupError,
  ));
}

/// Checks whether an authenticated account has an active staff membership.
bool canEnterAdminPanel({
  required String staffRole,
  required bool isActive,
}) {
  const allowedRoles = {'super_admin', 'admin', 'operator', 'supervisor'};
  return isActive && allowedRoles.contains(staffRole.trim().toLowerCase());
}

/// Checks whether a profile may enter the app area selected before sign-in.
/// Courier profiles may use both areas; customer profiles need courier_enabled
/// before entering the courier area. Staff and unknown roles are rejected.
bool canEnterSelectedAppRole({
  required String profileRole,
  required bool courierEnabled,
  required bool courierEntry,
}) {
  final role = profileRole.trim().toLowerCase();
  if (role == 'courier') return true;
  if (role == 'customer') return !courierEntry || courierEnabled;
  return false;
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
  const NazarExpressApp({
    super.key,
    required this.configured,
    this.startupError,
  });
  final bool configured;
  final String? startupError;

  ThemeData _lightTheme() {
    const green = Color(0xFF39FF14), greenDark = Color(0xFF00B83F);
    const canvas = Color(0xFF031407), surface = Color(0xFF071F0D), border = Color(0xFF145C27);
    final scheme = ColorScheme.fromSeed(seedColor: greenDark, brightness: Brightness.dark).copyWith(
      primary: green, onPrimary: const Color(0xFF031407), secondary: const Color(0xFF8CFF55),
      onSecondary: const Color(0xFF031407), surface: surface, onSurface: const Color(0xFFF3FFF0),
      surfaceContainerHighest: const Color(0xFF0B2A13), outline: border, error: const Color(0xFFFF5B62));
    return _nazarTheme(scheme, canvas, surface, border, green);
  }

  ThemeData _darkTheme() {
    const green = Color(0xFF39FF14), canvas = Color(0xFF031407);
    const surface = Color(0xFF071F0D), border = Color(0xFF145C27);
    final scheme = ColorScheme.fromSeed(seedColor: green, brightness: Brightness.dark).copyWith(
      primary: green, onPrimary: const Color(0xFF031407), secondary: const Color(0xFF8CFF55),
      onSecondary: const Color(0xFF031407), surface: surface, onSurface: const Color(0xFFF3FFF0),
      surfaceContainerHighest: const Color(0xFF0B2A13), outline: border, error: const Color(0xFFFF5B62));
    return _nazarTheme(scheme, canvas, surface, border, green);
  }

  ThemeData _nazarTheme(ColorScheme scheme, Color canvas, Color surface, Color border, Color accent) {
    final text = Typography.material2021().white.apply(bodyColor: const Color(0xFFE7F8E4), displayColor: const Color(0xFFF5FFF2));
    return ThemeData(
      brightness: Brightness.dark, colorScheme: scheme, scaffoldBackgroundColor: canvas,
      useMaterial3: true, visualDensity: VisualDensity.standard, textTheme: text,
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF041A09), foregroundColor: Color(0xFFF4FFF1),
        surfaceTintColor: Colors.transparent, elevation: 0, centerTitle: false,
        titleTextStyle: TextStyle(color: Color(0xFFF4FFF1), fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -.2)),
      cardTheme: CardThemeData(color: surface, surfaceTintColor: Colors.transparent, elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 7), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: border, width: 1.1))),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14), backgroundColor: const Color(0xFF13C943),
        foregroundColor: const Color(0xFF031407), disabledBackgroundColor: const Color(0xFF24432B),
        disabledForegroundColor: const Color(0xFF9CB49D), textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12), foregroundColor: accent, side: BorderSide(color: border, width: 1.2),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)))),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: accent, textStyle: const TextStyle(fontWeight: FontWeight.w700))),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: accent)),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: const Color(0xFF092411),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelStyle: const TextStyle(color: Color(0xFFB5D9B0), fontSize: 14), hintStyle: const TextStyle(color: Color(0xFF88A98A), fontSize: 14),
        prefixIconColor: accent, border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: accent, width: 1.7)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Color(0xFFFF5B62)))),
      navigationBarTheme: NavigationBarThemeData(height: 72, backgroundColor: const Color(0xFF041A09), surfaceTintColor: Colors.transparent,
        indicatorColor: const Color(0xFF164D20),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(fontSize: 11, fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? accent : const Color(0xFF9AB59B))),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(color: states.contains(WidgetState.selected) ? accent : const Color(0xFF9AB59B)))),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(backgroundColor: Color(0xFF041A09), selectedItemColor: Color(0xFF39FF14), unselectedItemColor: Color(0xFF9AB59B), type: BottomNavigationBarType.fixed, elevation: 0),
      chipTheme: ChipThemeData(backgroundColor: const Color(0xFF0B2A13), selectedColor: const Color(0xFF164D20), side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      switchTheme: SwitchThemeData(thumbColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? accent : const Color(0xFF8AA18B)),
        trackColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? const Color(0xFF176D2C) : const Color(0xFF344638))),
      dividerTheme: DividerThemeData(color: border, thickness: 1),
      dialogTheme: DialogThemeData(backgroundColor: surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: border))),
      snackBarTheme: SnackBarThemeData(backgroundColor: const Color(0xFF10351A), contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: accent, linearTrackColor: const Color(0xFF204329)), dividerColor: border);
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
        home: !configured
            ? const SetupRequiredPage()
            : startupError != null
                ? StartupErrorPage(message: startupError!)
                : const AuthGate(),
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
          if (snapshot.data?.event == AuthChangeEvent.signedOut && _showLogin) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _showLogin) {
                setState(() {
                  _showLogin = false;
                  _courierEntry = false;
                });
              }
            });
          }
          if (_isAdminBuild) return const AuthPage();
          if (!_showLogin) {
            return RoleSelectionPage(onSelect: (courier) => setState(() {
              _courierEntry = courier;
              _showLogin = true;
            }));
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

  Widget _roleCard(
    BuildContext context,
    bool courier,
    IconData icon,
    String title,
    String subtitle,
  ) {
    final color = courier
        ? Theme.of(context).colorScheme.secondary
        : Theme.of(context).colorScheme.primary;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onSelect(courier),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: color.withOpacity(.11),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, size: 30, color: color),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.arrow_forward_rounded,
                color: Theme.of(context).colorScheme.primary),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 30, 22, 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text(
                      'YETKAZIB BERISH XIZMATI',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Center(
                  child: SvgPicture.asset(
                    'assets/nazar_logo.svg',
                    width: 178,
                    height: 112,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'NAZAR EXPRESS',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .6,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tez, ishonchli va qulay yetkazib berish.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'Qanday foydalanasiz?',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                _roleCard(
                  context,
                  false,
                  Icons.inventory_2_outlined,
                  'Mijoz',
                  'Posilka yuboring va buyurtmalaringizni kuzating.',
                ),
                const SizedBox(height: 12),
                _roleCard(
                  context,
                  true,
                  Icons.delivery_dining_rounded,
                  'Kuryer',
                  'Buyurtmalarni qabul qiling va yetkazib daromad oling.',
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.verified_user_outlined,
                      size: 16,
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        'Xavfsiz va nazorat qilinadigan xizmat',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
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
                      ? 'Admin ruxsatini tekshirishda xatolik: ${snapshot.error}'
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

class StartupErrorPage extends StatelessWidget {
  const StartupErrorPage({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 56),
                const SizedBox(height: 16),
                const Text(
                  'Ilova ishga tushishida server sozlamasi xatosi',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                SelectableText(message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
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
      if (mounted) _showMessage(error.message, isError: true);
    } catch (error) {
      if (mounted) {
        _showMessage('Kutilmagan xatolik: $error', isError: true);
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
      if (mounted) _showMessage(error.message, isError: true);
    } catch (error) {
      if (mounted) {
        _showMessage('Kutilmagan xatolik: $error', isError: true);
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
                      widget.courierEntry ? 'KURYER KIRISHI' : 'NAZAR EXPRESS',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 25, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isRegister
                          ? (widget.courierEntry ? 'Kuryer hisobini yarating' : 'Mijoz hisobini yarating')
                          : (widget.courierEntry ? 'Kuryer sifatida kiring' : 'Mijoz sifatida kiring'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 19),
                    ),
                    if (widget.courierEntry) ...[
                      const SizedBox(height: 14),
                      const Text(
                        'Yangi kuryer bo‘lsangiz, avval Mijoz bo‘limidan hisob yarating. '
                        'Keyin Profil bo‘limida “Kuryer sifatida ro‘yxatdan o‘tish” orqali '
                        'ariza yuboring. Ariza tasdiqlangach, hisobdan chiqib Kuryer bo‘limini tanlang.',
                        textAlign: TextAlign.center,
                      ),
                    ],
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
                    if (!_isAdminBuild && !widget.courierEntry) TextButton(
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
                              ? const Color(0xFFFFEBEE)
                              : const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(_message!),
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
  bool _accountLoading = true;
  bool _accountAllowed = false;
  String _connectionMessage = 'Ulanish hali tekshirilmagan';
  late final ValueNotifier<bool> _courierMode =
      ValueNotifier<bool>(widget.initialCourierMode);

  SupabaseClient get _client => Supabase.instance.client;

  Future<void> _loadAccountMode() async {
    try {
      final uid = _client.auth.currentUser?.id;
      if (uid == null) {
        if (mounted) setState(() => _accountLoading = false);
        return;
      }
      final profile = await _client.from('profiles')
          .select('role, courier_enabled').eq('id', uid).single();
      if (!mounted) return;
      final role = (profile['role'] ?? '').toString();
      final isAdmin = role.trim().toLowerCase() == 'admin';
      final roleMatches = canEnterSelectedAppRole(
        profileRole: role,
        courierEnabled: profile['courier_enabled'] == true,
        courierEntry: widget.initialCourierMode,
      );
      setState(() {
        _accountAllowed = roleMatches;
        _accountLoading = false;
        if (!isAdmin && _tab > 3) _tab = 0;
      });
      _courierMode.value = widget.initialCourierMode;
    } catch (_) {
      if (mounted) {
        setState(() {
          _accountAllowed = false;
          _accountLoading = false;
        });
      }
    }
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
        _connectionMessage = 'Supabase bilan aloqa mavjud';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _connected = false;
        _connectionMessage = 'Ulanish xatosi: $error';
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
      body: _accountLoading
          ? const Center(child: CircularProgressIndicator())
          : !_accountAllowed
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_outline, size: 48),
                        const SizedBox(height: 12),
                        Text(
                          widget.initialCourierMode
                              ? 'Bu hisob kuryer hisobiga tegishli emas. Kuryer hisobingiz bilan kiring.'
                              : 'Bu hisob mijoz hisobiga tegishli emas. Mijoz hisobingiz bilan kiring.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => _client.auth.signOut(),
                          icon: const Icon(Icons.logout),
                          label: const Text('Hisobdan chiqish'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
        children: [
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                Dashboard(
                  connected: _connected,
                  message: _connectionMessage,
                  checking: _checking,
                  onCheck: _checkConnection,
                  courierMode: _courierMode,
                  onOpenOrders: () => setState(() => _tab = 1),
                  onCreateOrder: _openCreateOrder,
                ),
                OrdersPage(courierMode: _courierMode),
                const NotificationsPage(),
                ProfilePage(courierMode: _courierMode),
                const MapPage(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _accountAllowed && !_accountLoading
          ? NavigationBar(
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
          const NavigationDestination(
              icon: Icon(Icons.notifications_none),
              selectedIcon: Icon(Icons.notifications),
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
      )
          : null,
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

  Widget _actionCard(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    final color = Theme.of(context).colorScheme.primary;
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
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withOpacity(.10),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, size: 23, color: color),
                ),
                const SizedBox(height: 12),
                Text(title, style: const TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 14)),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    height: 1.3,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Icon(Icons.arrow_forward_rounded, size: 18, color: color),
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                colors: [Color(0xFF06210D), Color(0xFF087A2B), Color(0xFF13C943)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -34,
                  top: -34,
                  child: Container(
                    width: 132,
                    height: 132,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(.07),
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SvgPicture.asset('assets/nazar_logo.svg',
                          width: 72, height: 46),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(.13),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'NAZAR EXPRESS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      isCourier
                          ? 'Har bir yetkazma — yangi imkoniyat.'
                          : 'Yuboring. Kuzating. Xotirjam bo‘ling.',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        height: 1.18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isCourier
                          ? 'Yangi topshiriqlarni ko‘ring, qabul qiling va mijozga yetkazing.'
                          : 'Posilka va yuklaringizni qulay tarzda yetkazib bering.',
                      style: const TextStyle(
                        color: Color(0xFFE6ECF7),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: isCourier ? onOpenOrders : onCreateOrder,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF39FF14),
                        foregroundColor: const Color(0xFF031407),
                      ),
                      icon: Icon(isCourier
                          ? Icons.assignment_outlined
                          : Icons.add_box_outlined),
                      label: Text(isCourier
                          ? 'Buyurtmalarni ko‘rish'
                          : 'Buyurtma berish'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _actionCard(
                context,
                isCourier ? Icons.delivery_dining : Icons.inventory_2_outlined,
                isCourier ? 'Ochiq buyurtmalar' : 'Posilka yuborish',
                isCourier ? 'Yangi topshiriqlar' : 'Jo‘natma yaratish',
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
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: (connected ? Colors.green : Colors.orange)
                              .withOpacity(.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          connected ? Icons.cloud_done_outlined : Icons.cloud_off,
                          color: connected ? Colors.green : Colors.orange,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text('Tizim holati',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                      Chip(label: Text(connected ? 'ONLINE' : 'TEKSHIRISH')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: checking ? null : onCheck,
                    icon: checking
                        ? const SizedBox(
                            width: 16, height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.refresh_rounded),
                    label: const Text('Ulanishni tekshirish'),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 6),
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.shield_outlined,
                  color: Theme.of(context).colorScheme.primary),
              ),
              title: const Text(
                'Tez. Ishonchli. Har doim siz bilan.',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(isCourier
                  ? 'Kuryer bo‘limi faqat tasdiqlangan kuryer hisobiga ochiladi.'
                  : 'Buyurtmangiz holatini ilova orqali kuzatib boring.'),
            ),
          ),
        ],
      ),
    );
  }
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
      final p = await db.from('profiles').select('role, courier_enabled').eq('id', uid).maybeSingle();
      role = (p?['role'] as String?) ?? 'customer';
      courierRegistered = role == 'courier' || p?['courier_enabled'] == true;
      // Filtrlashni serverda bajaramiz: aks holda so‘nggi 100 ta
      // global buyurtma ichida foydalanuvchining buyurtmalari qolib ketishi mumkin.
      final select = db.from('orders').select(
        'id, tracking_code, customer_id, courier_id, pickup_address, destination_address, parcel_description, status, created_at');
      final dynamic filteredQuery = isCourier
          ? select.or('courier_id.eq.$uid,and(status.eq.pending,courier_id.is.null)')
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
        final cr = await db.from('order_contacts')
          .select('order_id, sender_name, recipient_name')
          .inFilter('order_id', ids);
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
      if (mounted) setState(() => error = e.toString());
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Xatolik: ' + e.toString())));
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
        SnackBar(content: Text('Holatni yangilash xatosi: $e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> confirmDelivery(String id) async {
    if (busy) return;
    final codeController = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yetkazib berishni tasdiqlash'),
        content: TextField(
          controller: codeController,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          maxLength: 8,
          decoration: const InputDecoration(
            labelText: 'Qabul qiluvchining 8 belgili kodi',
            hintText: 'Masalan: 1A2B3C4D',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(ctx, codeController.text.trim()), child: const Text('Tasdiqlash')),
        ],
      ),
    );
    codeController.dispose();
    if (code == null || code.trim().isEmpty || !mounted) return;
    setState(() => busy = true);
    try {
      final result = await db.rpc('confirm_delivery_code', params: {
        'p_order_id': id,
        'p_code': code.trim().toUpperCase(),
      });
      final data = Map<String, dynamic>.from(result as Map);
      if (data['success'] != true) {
        throw Exception((data['message'] ?? 'Tasdiqlash amalga oshmadi').toString());
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yetkazib berish tasdiqlandi.')));
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tasdiqlash xatosi: $e')));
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
          SnackBar(content: Text('Bekor qilish xatosi: $e')),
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
    'awaiting_confirmation':'Yetkazish tasdig‘i kutilmoqda',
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
              _OrderText(label: 'Jo‘natuvchi', value: (c['sender_name'] ?? '—').toString()),
              _OrderText(label: 'Qabul qiluvchi', value: (c['recipient_name'] ?? '—').toString()),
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
                        color: Color(0xFF39FF14), size: 20),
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
            if (isCourier && o['courier_id'] == db.auth.currentUser?.id && s == 'in_transit')
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: busy ? null : () => advanceStatus(id, 'awaiting_confirmation'),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Qabul qiluvchiga topshirildi'))),
            if (isCourier && o['courier_id'] == db.auth.currentUser?.id && s == 'awaiting_confirmation')
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: busy ? null : () => confirmDelivery(id),
                icon: const Icon(Icons.password_outlined),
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
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  bool _loadingRequest = false;
  RealtimeChannel? _notificationsChannel;
  SupabaseClient get _db => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _load();
    _subscribeToNotifications();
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
    final channel = _notificationsChannel;
    if (channel != null) {
      _db.removeChannel(channel);
      _notificationsChannel = null;
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted || _busy || _loadingRequest) return;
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
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      _loadingRequest = false;
      if (mounted) setState(() => _loading = false);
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
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Xabarni yangilash xatosi: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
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
      if (mounted) setState(() {
        for (final item in _items) { item['is_read'] = true; }
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Xabarlarni yangilash xatosi: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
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
                style: const TextStyle(color: Color(0xFF39FF14),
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
                            color: read ? Colors.black54 : const Color(0xFF39FF14)),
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
                            Icons.circle, size: 10, color: Color(0xFF39FF14)),
                          onTap: read ? null : () => _markRead(item['id'].toString()),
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

  @override
  void dispose() {
    for (final c in [pickup,destination,description,sender,senderPhone,recipient,recipientPhone,weight]) { c.dispose(); }
    super.dispose();
  }

  Widget field(TextEditingController c, String label, IconData icon,
      {TextInputType? type, bool optional = false, String? hint,
       int? maxLength, String? Function(String?)? validate}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: c,
      keyboardType: type,
      maxLength: maxLength,
      textCapitalization: type == TextInputType.phone ||
              type == TextInputType.number
          ? TextCapitalization.none
          : TextCapitalization.sentences,
      validator: validate ?? (optional
          ? null
          : (v) => (v?.trim().isNotEmpty ?? false)
              ? null
              : 'Bu maydonni to‘ldiring'),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: Theme.of(context).colorScheme.primary),
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ),
    ),
  );

  Widget _section(String title, String subtitle, IconData icon,
      List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
              ],
            )),
          ]),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );

  Future<void> save() async {
    if (!form.currentState!.validate() || saving) return;
    setState(() => saving = true);
    try {
      final grams = weight.text.trim().isEmpty ? null : int.tryParse(weight.text.trim());
      if (weight.text.trim().isNotEmpty && (grams == null || grams < 1 || grams > 100000)) {
        throw Exception('Og‘irlik grammda 1–100000 oralig‘ida bo‘lishi kerak.');
      }
      final r = await Supabase.instance.client.rpc('create_order', params: {
        'p_pickup_address':pickup.text.trim(),
        'p_destination_address':destination.text.trim(),
        'p_parcel_description':description.text.trim(),
        'p_sender_name':sender.text.trim(),
        'p_sender_phone':senderPhone.text.trim(),
        'p_recipient_name':recipient.text.trim(),
        'p_recipient_phone':recipientPhone.text.trim(),
        'p_weight_grams':grams,
      });
      final data = Map<String, dynamic>.from(r as Map);
      if (data['success'] != true) throw Exception('Buyurtma yaratilmadi');
      if (!mounted) return;
      await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Buyurtma yaratildi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Kuzatuv raqami:'),
            SelectableText(data['tracking_code'].toString(),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            const SizedBox(height: 14),
            const Text('Qabul qiluvchiga yetkazish tasdiqlash kodini bering:'),
            SelectableText((data['delivery_code'] ?? '').toString(),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20, letterSpacing: 2)),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Yopish'))]));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Xatolik: ' + e.toString())));
    } finally { if (mounted) setState(() => saving = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Yangi buyurtma',
        style: TextStyle(fontWeight: FontWeight.w800)),
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                colors: [Color(0xFF0B2454), Color(0xFF39FF14)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Row(children: [
              Icon(Icons.local_shipping_outlined,
                color: Colors.white, size: 38),
              SizedBox(width: 14),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Jo‘natmangizni yuboring',
                    style: TextStyle(color: Colors.white,
                      fontSize: 18, fontWeight: FontWeight.w800)),
                  SizedBox(height: 4),
                  Text('Ma’lumotlarni kiriting — kuryer topamiz.',
                    style: TextStyle(color: Color(0xFFE6ECF7))),
                ],
              )),
            ]),
          ),
          _section(
            'Jo‘natma yo‘nalishi',
            'Qayerdan olib, qayerga yetkazish kerak?',
            Icons.route_outlined,
            [
              field(pickup, 'Olib ketish manzili', Icons.trip_origin,
                maxLength: 300,
                validate: (v) => (v?.trim().length ?? 0) >= 5
                    ? null : 'Manzil kamida 5 ta belgidan iborat bo‘lsin',
                hint: 'Masalan: Toshkent, Chilonzor 12'),
              field(destination, 'Yetkazish manzili',
                Icons.location_on_outlined, maxLength: 300,
                validate: (v) => (v?.trim().length ?? 0) >= 5
                    ? null : 'Manzil kamida 5 ta belgidan iborat bo‘lsin',
                hint: 'Masalan: Toshkent, Yunusobod 4'),
              field(description, 'Jo‘natma tavsifi',
                Icons.inventory_2_outlined, maxLength: 500,
                validate: (v) => (v?.trim().length ?? 0) >= 2
                    ? null : 'Tavsif kamida 2 ta belgidan iborat bo‘lsin',
                hint: 'Masalan: Hujjatlar, kiyim-kechak'),
              field(weight, 'Og‘irligi (gramm, ixtiyoriy)',
                Icons.scale_outlined,
                type: TextInputType.number, optional: true,
                hint: 'Masalan: 1500'),
            ],
          ),
          _section(
            'Jo‘natuvchi',
            'Jo‘natmani topshiradigan shaxs',
            Icons.person_outline,
            [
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
            ],
          ),
          _section(
            'Qabul qiluvchi',
            'Jo‘natmani qabul qiladigan shaxs',
            Icons.person_pin_circle_outlined,
            [
              field(recipient, 'Ism-familiya', Icons.person, maxLength: 100,
                validate: (v) => (v?.trim().length ?? 0) >= 2
                    ? null : 'Ism-familiya kamida 2 ta belgidan iborat bo‘lsin'),
              field(recipientPhone, 'Telefon raqami',
                Icons.phone_android, type: TextInputType.phone, maxLength: 30,
                validate: (v) {
                  final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                  return digits.length >= 9 && digits.length <= 15
                      ? null : 'Telefon raqami 9–15 ta raqamdan iborat bo‘lsin';
                }, hint: '+998 90 123 45 67'),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(children: [
              Icon(Icons.verified_user_outlined,
                color: Theme.of(context).colorScheme.primary),
              SizedBox(width: 10),
              Expanded(child: Text(
                'Buyurtma ma’lumotlari xavfsiz saqlanadi. '
                'Kuzatuv raqami buyurtma yaratilgach beriladi.',
                style: TextStyle(fontSize: 12,
                  color: Theme.of(context).colorScheme.onPrimaryContainer),
              )),
            ]),
          ),
          FilledButton.icon(
            onPressed: saving ? null : save,
            icon: saving
              ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.send_rounded),
            label: Text(saving
              ? 'Yuborilmoqda...'
              : 'Buyurtmani yaratish'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ],
      ),
    ),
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
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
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
          SnackBar(content: Text('Profilni saqlash xatosi: $e')),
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kuryer profili yaratildi. Endi hisobdan chiqing va tashqi oynadan Kuryer bo‘limini tanlang.')));
      await _loadProfile();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ro‘yxatdan o‘tish xatosi: $e')));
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
        SnackBar(content: Text('Holatni o‘zgartirish xatosi: $e')));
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
              : _role == 'courier' ? 'Kuryer'
              : _hasCourier ? 'Mijoz (kuryer ruxsati mavjud)' : 'Mijoz')),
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
          const Text('Kuryer sifatida ro‘yxatdan o‘tish uchun ariza yuboring. Tasdiqlangach, hisobdan chiqib tashqi tanlovdan Kuryer bo‘limini tanlang.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _registerCourier,
            icon: _busy ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)) : const Icon(Icons.local_shipping_outlined),
            label: Text(_busy ? 'Saqlanmoqda...' : 'Kuryer sifatida ro‘yxatdan o‘tish'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50))),
        ] else if (_hasCourier && !isCourier && _role != 'admin') ...[
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Kuryer profilingiz mavjud',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Kuryer bo‘limiga kirish uchun hisobdan chiqing va '
                    'kirishdan oldingi tanlovda Kuryer ni tanlang. '
                    'Ilova ichida mijoz va kuryer rejimlarini almashtirib bo‘lmaydi.',
                  ),
                ],
              ),
            ),
          ),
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
              leading: Icon(Icons.shopping_bag_outlined, color: Color(0xFF39FF14)),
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
      final membership = await _db.rpc('get_my_admin_membership');
      final membershipRows = membership is List ? membership : [];
      final myMembership = membershipRows.isEmpty
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(membershipRows.first as Map);
      final staffRole = (myMembership['staff_role'] ?? '').toString();
      final membershipActive = myMembership['is_active'] == true;
      if (!canEnterAdminPanel(
        staffRole: staffRole,
        isActive: membershipActive,
      )) {
        if (mounted) {
          setState(() {
            _authorized = false;
            _error = 'Faol administrator vakolati topilmadi.';
            _couriers = [];
            _orders = [];
            _regions = [];
            _tariffs = [];
            _staffRole = '';
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _authorized = true;
          _staffRole = staffRole.trim().toLowerCase();
        });
      }
      final results = await Future.wait<dynamic>([
        _db.from('profiles')
          .select('id, full_name, phone, city, courier_review, is_available, created_at')
          .eq('courier_enabled', true)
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
          .select('id, name, route_type, base_price_uzs, included_weight_grams, extra_kg_price_uzs, is_active')
          .order('name'),
        _db.from('admin_memberships').select('user_id, staff_role, is_active, created_at').order('created_at', ascending: false),
        _db.from('profiles').select('id, full_name, phone, city, role').order('full_name'),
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
      if (mounted) setState(() => _error = e.toString());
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Tiklash amalga oshmadi: $e')));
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
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Xodimni saqlab bo‘lmadi: $e'))); }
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
          SnackBar(content: Text('Keyingi buyurtmalar yuklanmadi: $e')),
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
      final result = await _db.rpc(
        'admin_get_order_contact_details',
        params: {'p_order_id': orderId},
      );
      contacts = result is Map
          ? Map<String, dynamic>.from(result)
          : null;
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
                          const Icon(Icons.circle, size: 9, color: Color(0xFF39FF14)),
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
        SnackBar(content: Text('Buyurtmani yangilab bo‘lmadi: $e')));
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
        SnackBar(content: Text('Kuryer holatini o‘zgartirib bo‘lmadi: $e')));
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
        SnackBar(content: Text('Amal bajarilmadi: $e')));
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hududni saqlab bo‘lmadi: $e')));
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Shaharni saqlab bo‘lmadi: $e')));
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Shahar holatini o‘zgartirib bo‘lmadi: $e')));
    }
  }

  Future<void> _editTariff([Map<String, dynamic>? tariff]) async {
    if (!_canManageCatalog) return;
    final name = TextEditingController(text: (tariff?['name'] ?? '').toString());
    final route = TextEditingController(text: (tariff?['route_type'] ?? '').toString());
    final price = TextEditingController(text: (tariff?['base_price_uzs'] ?? '').toString());
    final included = TextEditingController(text: (tariff?['included_weight_grams'] ?? 1000).toString());
    final extra = TextEditingController(text: (tariff?['extra_kg_price_uzs'] ?? 0).toString());
    bool active = tariff?['is_active'] == true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(tariff == null ? 'Tarif qo‘shish' : 'Tarifni tahrirlash'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Tarif nomi')),
            TextField(controller: route, decoration: const InputDecoration(labelText: 'Yo‘nalish turi (masalan, city/intercity)')),
            TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Boshlang‘ich narx (so‘m)')),
            TextField(controller: included, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Narx ichidagi vazn (gramm)')),
            TextField(controller: extra, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qo‘shimcha 1 kg narxi (so‘m)')),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: active,
              onChanged: (value) => setDialogState(() => active = value),
              title: const Text('Tarif faol')),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Bekor qilish')),
            FilledButton(onPressed: () {
              final p = int.tryParse(price.text.trim());
              final w = int.tryParse(included.text.trim());
              final x = int.tryParse(extra.text.trim());
              if (name.text.trim().isEmpty || route.text.trim().isEmpty ||
                  p == null || p < 0 || w == null || w <= 0 || x == null || x < 0) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ma’lumotlarni tekshiring. Narxlar manfiy bo‘lmasin, vazn 0 dan katta bo‘lsin.')));
                return;
              }
              Navigator.pop(dialogContext, true);
            }, child: const Text('Saqlash')),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) {
      name.dispose(); route.dispose(); price.dispose(); included.dispose(); extra.dispose();
      return;
    }
    try {
      final values = {
        'name': name.text.trim(),
        'route_type': route.text.trim(),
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
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tarif saqlandi.')));
        await _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Tarifni saqlab bo‘lmadi: $e')));
    } finally {
      name.dispose(); route.dispose(); price.dispose(); included.dispose(); extra.dispose();
    }
  }

  Future<void> _setRegionActive(Map<String, dynamic> region, bool active) async {
    if (!_canManageCatalog) return;
    try {
      await _db.from('service_regions').update({'is_active': active}).eq('id', region['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hudud holatini o‘zgartirib bo‘lmadi: $e')));
    }
  }

  Future<void> _setTariffActive(Map<String, dynamic> tariff, bool active) async {
    if (!_canManageCatalog) return;
    try {
      await _db.from('tariffs').update({'is_active': active}).eq('id', tariff['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Tarif holatini o‘zgartirib bo‘lmadi: $e')));
    }
  }

  Widget _metric(String title, String value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(icon, size: 28, color: const Color(0xFF39FF14)),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
              Text(title, style: const TextStyle(fontSize: 12)),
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
      'awaiting_confirmation': 'Tasdiq kutilmoqda',
      'completed': 'Yakunlangan',
      'cancelled': 'Bekor qilingan',
      'failed': 'Muvaffaqiyatsiz',
    };
    return labels[value] ?? value;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final metricColumns = screenWidth >= 1200 ? 4 : screenWidth >= 760 ? 3 : 2;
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
          Card(
            clipBehavior: Clip.antiAlias,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [Color(0xFF06210D), Color(0xFF087A2B), Color(0xFF13C943)],
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
              child: Row(children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(.22),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF8CFF55).withOpacity(.6)),
                  ),
                  child: const Icon(Icons.delivery_dining, color: Color(0xFF8CFF55), size: 31),
                ),
                const SizedBox(width: 14),
                const Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('NAZAR EXPRESS', style: TextStyle(
                      color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
                    SizedBox(height: 3),
                    Text('Administrator paneli', style: TextStyle(
                      color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
                    Text('Boshqaruv va nazorat markazi', style: TextStyle(
                      color: Color(0xFFE5FFE1), fontSize: 12)),
                  ],
                )),
                IconButton(
                  onPressed: _loading ? null : _load,
                  tooltip: 'Yangilash',
                  style: IconButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.black.withOpacity(.18),
                  ),
                  icon: const Icon(Icons.refresh),
                ),
              ]),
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
            crossAxisCount: metricColumns,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: screenWidth >= 1200 ? 2.8 : screenWidth >= 760 ? 2.5 : 2.45,
            children: [
              _metric('Jami kuryer', '${_summary['total_couriers'] ?? _couriers.length}', Icons.delivery_dining),
              _metric('Onlayn kuryer', '${_summary['available_couriers'] ?? 0}', Icons.wifi_tethering),
              _metric('Tasdiq kutmoqda', '${_summary['pending_couriers'] ?? pending.length}', Icons.pending_actions),
              _metric('Jami buyurtma', '${_summary['total_orders'] ?? _orders.length}', Icons.inventory_2_outlined),
              _metric('Yangi buyurtma', '${_summary['new_orders'] ?? 0}', Icons.fiber_new_outlined),
              _metric('Faol buyurtma', '${_summary['active_orders'] ?? 0}', Icons.local_shipping_outlined),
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
                      ? Switch(value: courier['is_available'] == true, onChanged: (value) => _setCourierAvailability(courier, value))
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
              DropdownMenuItem(value: 'awaiting_confirmation', child: Text('Tasdiq kutilmoqda')),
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
              subtitle: Text('${tariff['route_type'] ?? ''} • ${tariff['included_weight_grams'] ?? 1000} g ichida • qo‘shimcha ${tariff['extra_kg_price_uzs'] ?? 0} so‘m/kg'),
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