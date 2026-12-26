import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final configured = _supabaseUrl.startsWith('https://') && _supabaseKey.isNotEmpty;
  if (configured) {
    await Supabase.initialize(url: _supabaseUrl, anonKey: _supabaseKey);
  }
  runApp(AdminApp(configured: configured));
}

ThemeData _adminBrandTheme() {
  const forest = Color(0xFF001B08);
  const panel = Color(0xFF062B10);
  const neon = Color(0xFF39FF14);
  const mutedGreen = Color(0xFF83C98A);
  const white = Color(0xFFF4FFF5);
  final scheme = ColorScheme.fromSeed(
    seedColor: neon,
    brightness: Brightness.dark,
  ).copyWith(
    primary: neon,
    onPrimary: forest,
    secondary: const Color(0xFF20C84B),
    onSecondary: white,
    surface: panel,
    onSurface: white,
    error: const Color(0xFFFF6B6B),
  );
  return ThemeData(
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: forest,
    appBarTheme: const AppBarTheme(
      backgroundColor: forest,
      foregroundColor: white,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: panel,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFF176B2A)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF0B3516),
      labelStyle: const TextStyle(color: mutedGreen),
      hintStyle: const TextStyle(color: mutedGreen),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFF176B2A)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFF176B2A)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: neon, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: neon,
        foregroundColor: forest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: neon,
        side: const BorderSide(color: Color(0xFF2CBF43)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFF176B2A)),
    useMaterial3: true,
  );
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key, required this.configured});
  final bool configured;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Nazar Express Admin',
    debugShowCheckedModeBanner: false,
    theme: _adminBrandTheme(),
    darkTheme: _adminBrandTheme(),
    home: !configured ? const _SetupPage() : const _AdminAuthGate(),
  );
}

class _SetupPage extends StatelessWidget {
  const _SetupPage();
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(child: Padding(
      padding: EdgeInsets.all(24),
      child: Text('Supabase sozlamalari topilmadi. GitHub Actions Variables ichida SUPABASE_URL va SUPABASE_PUBLISHABLE_KEY qiymatlarini tekshiring.', textAlign: TextAlign.center),
    )),
  );
}

class _AdminAuthGate extends StatefulWidget {
  const _AdminAuthGate();
  @override
  State<_AdminAuthGate> createState() => _AdminAuthGateState();
}

class _AdminAuthGateState extends State<_AdminAuthGate> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Kirishda xatolik yuz berdi. Qayta urinib ko‘ring.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final user = Supabase.instance.client.auth.currentUser;
        if (user != null) return const _AdminAuthorizationGate();
        return Scaffold(
          body: Center(child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.admin_panel_settings_outlined, size: 58),
                  const SizedBox(height: 12),
                  const Text('NAZAR EXPRESS ADMIN', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  const Text('Administrator hisobiga kiring'),
                  const SizedBox(height: 22),
                  TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
                  const SizedBox(height: 12),
                  TextField(controller: _password, obscureText: true, onSubmitted: (_) => _signIn(), decoration: const InputDecoration(labelText: 'Parol', border: OutlineInputBorder())),
                  if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
                  const SizedBox(height: 16),
                  SizedBox(width: double.infinity, child: FilledButton(
                    onPressed: _busy ? null : _signIn,
                    child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Kirish'),
                  )),
                ]),
              )),
            ),
          )),
        );
      },
    );
  }
}

class _AdminAuthorizationGate extends StatefulWidget {
  const _AdminAuthorizationGate();
  @override
  State<_AdminAuthorizationGate> createState() => _AdminAuthorizationGateState();
}

class _AdminAuthorizationGateState extends State<_AdminAuthorizationGate> {
  late Future<bool> _authorization;
  @override
  void initState() {
    super.initState();
    _authorization = _check();
  }

  Future<bool> _check() async {
    final result = await Supabase.instance.client.rpc('get_my_admin_membership');
    if (result is! List || result.isEmpty) return false;
    final row = Map<String, dynamic>.from(result.first as Map);
    return row['is_active'] == true &&
      ['super_admin', 'admin', 'operator', 'supervisor'].contains(row['staff_role']);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _authorization,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.data == true) return const _AdminHome();
      return Scaffold(body: Center(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_outline, size: 52),
          const SizedBox(height: 12),
          const Text('Bu ilova faqat faol administratorlar uchun.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => Supabase.instance.client.auth.signOut(),
            icon: const Icon(Icons.logout),
            label: const Text('Hisobdan chiqish'),
          ),
        ]),
      )));
    },
  );
}

class _AdminHome extends StatelessWidget {
  const _AdminHome();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('NAZAR EXPRESS ADMIN', style: TextStyle(fontWeight: FontWeight.w900)),
      actions: [IconButton(
        tooltip: 'Hisobdan chiqish',
        onPressed: () => Supabase.instance.client.auth.signOut(),
        icon: const Icon(Icons.logout),
      )],
    ),
    body: const AdminPage(),
  );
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
      // Admin vakolati profiles.role orqali emas, faqat serverdagi
      // faol admin_memberships yozuvi orqali belgilanadi.
      final membership = await _db.rpc('get_my_admin_membership');
      final membershipRows = membership is List ? membership : [];
      final myMembership = membershipRows.isEmpty ? <String, dynamic>{} : Map<String, dynamic>.from(membershipRows.first as Map);
      if (myMembership['is_active'] != true) {
        if (mounted) setState(() { _authorized = false; _error = 'Faol administrator vakolati topilmadi.'; _couriers = []; _orders = []; _regions = []; _tariffs = []; });
        return;
      }
      if (mounted) setState(() { _authorized = true; _staffRole = (myMembership['staff_role'] ?? '').toString(); });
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
      final contactResult = await _db.rpc(
        'admin_get_order_contact_details',
        params: {'p_order_id': orderId},
      );
      contacts = contactResult is Map
          ? Map<String, dynamic>.from(contactResult)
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
          Icon(icon, size: 28, color: const Color(0xFF1769D2)),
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
