import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final configured =
      _supabaseUrl.startsWith('https://') && _supabaseKey.isNotEmpty;

  if (configured) {
    await Supabase.initialize(url: _supabaseUrl, anonKey: _supabaseKey);
  }

  runApp(NazarExpressApp(configured: configured));
}

class NazarExpressApp extends StatelessWidget {
  const NazarExpressApp({super.key, required this.configured});
  final bool configured;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Nazar Express',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A73E8)),
        scaffoldBackgroundColor: const Color(0xFFF5F8FC),
        useMaterial3: true,
      ),
      home: configured
          ? const AuthGate()
          : const SetupRequiredPage(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = auth.currentSession;
        if (session == null) return const AuthPage();
        return const HomePage();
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
  const AuthPage({super.key});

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
                    const Icon(Icons.local_shipping_rounded,
                        size: 58, color: Color(0xFF1A73E8)),
                    const SizedBox(height: 12),
                    const Text(
                      'NAZAR EXPRESS',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 25, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isRegister
                          ? 'Yangi hisob yarating'
                          : 'Hisobingizga kiring',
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
                    TextButton(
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
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;
  bool _checking = false;
  bool _connected = false;
  String _connectionMessage = 'Ulanish hali tekshirilmagan';

  SupabaseClient get _client => Supabase.instance.client;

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkConnection());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('NAZAR EXPRESS',
            style: TextStyle(fontWeight: FontWeight.w800)),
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
      body: IndexedStack(
        index: _tab,
        children: [
          Dashboard(
            connected: _connected,
            message: _connectionMessage,
            checking: _checking,
            onCheck: _checkConnection,
          ),
          const OrdersPage(),
          const ProfilePage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Bosh sahifa'),
          NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2),
              label: 'Buyurtmalar'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil'),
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
  });

  final bool connected;
  final String message;
  final bool checking;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text('Masofalarni yaqinlashtiramiz',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text('O‘zbekiston bo‘ylab jo‘natmalar uchun yagona platforma.'),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Supabase backend',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(message),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: checking ? null : onCheck,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Ulanishni tekshirish'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Card(
          child: ListTile(
            leading: Icon(Icons.local_shipping_outlined,
                color: Color(0xFF1A73E8)),
            title: Text('Yangi jo‘natma'),
            subtitle: Text('Buyurtma yaratish navbatdagi bosqichda ulanadi.'),
          ),
        ),
      ],
    );
  }
}

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'Buyurtmalar bo‘limi keyingi bosqichda Supabase bilan ulanadi.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text('Profil',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(user?.email ?? 'Foydalanuvchi'),
            subtitle: const Text('Supabase hisobingiz'),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            await Supabase.instance.client.auth.signOut();
          },
          icon: const Icon(Icons.logout),
          label: const Text('Hisobdan chiqish'),
        ),
      ],
    );
  }
}
