
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final configured = _supabaseUrl.startsWith('https://') &&
      _supabaseKey.isNotEmpty;

  if (configured) {
    await Supabase.initialize(
      url: _supabaseUrl,
      anonKey: _supabaseKey,
    );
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
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A73E8),
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F8FC),
        useMaterial3: true,
      ),
      home: HomePage(configured: configured),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.configured});
  final bool configured;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  bool checking = false;
  bool connected = false;
  String message = 'Ulanish hali tekshirilmagan';

  SupabaseClient? get client =>
      widget.configured ? Supabase.instance.client : null;

  Future<void> checkConnection() async {
    if (!widget.configured || checking) return;

    setState(() {
      checking = true;
      message = 'Supabase tekshirilmoqda...';
    });

    Object? lastError;
    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        await client!
            .from('service_regions')
            .select('id')
            .limit(1)
            .timeout(const Duration(seconds: 12));

        if (!mounted) return;
        setState(() {
          connected = true;
          message = 'Supabase bilan aloqa mavjud';
          checking = false;
        });
        return;
      } catch (error) {
        lastError = error;
        if (attempt < 3) {
          await Future.delayed(Duration(seconds: attempt * 2));
        }
      }
    }

    if (!mounted) return;
    setState(() {
      connected = false;
      checking = false;
      message =
          'Supabase serveriga ulanib bo‘lmadi. Internet/DNS aloqasini tekshiring va qayta urinib ko‘ring.';
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.configured) {
      WidgetsBinding.instance.addPostFrameCallback((_) => checkConnection());
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = client?.auth.currentSession;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'NAZAR EXPRESS',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              avatar: Icon(
                connected ? Icons.cloud_done : Icons.cloud_off,
                color: connected ? Colors.green : Colors.orange,
              ),
              label: Text(connected ? 'ONLINE' : 'ULANISH'),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: tab,
        children: [
          Dashboard(
            configured: widget.configured,
            connected: connected,
            message: message,
            checking: checking,
            onCheck: checkConnection,
          ),
          OrdersPage(session: session),
          ProfilePage(
            configured: widget.configured,
            session: session,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Bosh sahifa',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Buyurtmalar',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class Dashboard extends StatelessWidget {
  const Dashboard({
    super.key,
    required this.configured,
    required this.connected,
    required this.message,
    required this.checking,
    required this.onCheck,
  });

  final bool configured;
  final bool connected;
  final String message;
  final bool checking;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text(
          'Masofalarni yaqinlashtiramiz',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'O‘zbekiston bo‘ylab jo‘natmalar uchun yagona platforma.',
        ),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Supabase backend',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  configured
                      ? message
                      : 'Ulanish kalitlari hali sozlanmagan.',
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: checking || !configured ? null : onCheck,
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
            leading: Icon(
              Icons.local_shipping_outlined,
              color: Color(0xFF1A73E8),
            ),
            title: Text('Yangi jo‘natma'),
            subtitle: Text(
              'Buyurtma yaratish keyingi bosqichda ulanadi.',
            ),
          ),
        ),
        const SizedBox(height: 14),
        const InfoNotice(
          text: 'SMS orqali kirish haqiqiy SMS provayder sozlangach faollashtiriladi.',
        ),
      ],
    );
  }
}

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key, required this.session});
  final Session? session;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text(
          'Buyurtmalar',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.inventory_2, color: Color(0xFF1A73E8)),
            title: Text(
              session == null ? 'Kirish talab qilinadi' : 'Buyurtmalar',
            ),
            subtitle: Text(
              session == null
                  ? 'Buyurtmalar uchun akkaunt kerak.'
                  : 'Buyurtmalar oqimi keyingi bosqichda ulanadi.',
            ),
          ),
        ),
      ],
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.configured,
    required this.session,
  });

  final bool configured;
  final Session? session;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text(
          'Profil',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(
              session == null ? 'Tizimga kiritilmagan' : 'Akkaunt ulangan',
            ),
            subtitle: Text(
              configured ? 'Supabase sozlangan' : 'Backend sozlanmagan',
            ),
          ),
        ),
      ],
    );
  }
}

class InfoNotice extends StatelessWidget {
  const InfoNotice({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Color(0xFF9A6700)),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
