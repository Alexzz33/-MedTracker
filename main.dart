import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

// ==================== MODELS ====================

class DoctorVisit {
  final int? id;
  final String userId;
  final String date;
  final String specialist;
  final String diagnosis;
  final String recommendations;

  DoctorVisit({
    this.id,
    required this.userId,
    required this.date,
    required this.specialist,
    required this.diagnosis,
    required this.recommendations,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'userId': userId,
    'date': date,
    'specialist': specialist,
    'diagnosis': diagnosis,
    'recommendations': recommendations,
  };

  factory DoctorVisit.fromMap(Map<String, dynamic> map) => DoctorVisit(
    id: map['id'] as int?,
    userId: map['userId'] as String,
    date: map['date'] as String,
    specialist: map['specialist'] as String,
    diagnosis: map['diagnosis'] as String,
    recommendations: map['recommendations'] as String,
  );
}

// ==================== DATABASE ====================

class DatabaseHelper {
  DatabaseHelper._init();
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }
    _database = await _initDB('med_tracker_v3.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, filePath);
    return openDatabase(path, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE visits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId TEXT NOT NULL,
        date TEXT NOT NULL,
        specialist TEXT NOT NULL,
        diagnosis TEXT NOT NULL,
        recommendations TEXT NOT NULL
      )
    ''');
  }

  Future<int> create(DoctorVisit visit) async {
    final db = await database;
    return db.insert('visits', visit.toMap());
  }

  Future<List<DoctorVisit>> readVisitsForUser(String userId) async {
    final db = await database;
    final rows = await db.query(
      'visits',
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'date DESC',
    );
    return rows.map((r) => DoctorVisit.fromMap(r)).toList();
  }

  Future<int> update(DoctorVisit visit) async {
    final db = await database;
    return db.update('visits', visit.toMap(),
        where: 'id = ?', whereArgs: [visit.id]);
  }

  Future<int> delete(int id) async {
    final db = await database;
    return db.delete('visits', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteUserData(String userId) async {
    final db = await database;
    await db.delete('visits', where: 'userId = ?', whereArgs: [userId]);
  }
}

// ==================== PROVIDER ====================

class UserProvider extends ChangeNotifier {
  String? _currentUserId;
  List<DoctorVisit> _visits = [];
  List<DoctorVisit> _filtered = [];
  bool _isLoading = false;

  List<DoctorVisit> get visits => _filtered;
  bool get isLoading => _isLoading;
  String? get currentUserId => _currentUserId;

  void setUser(String userId) {
    _currentUserId = userId;
    notifyListeners();
    fetchVisits();
  }

  void logout() {
    _currentUserId = null;
    _visits = [];
    _filtered = [];
    notifyListeners();
  }

  Future<void> fetchVisits() async {
    if (_currentUserId == null) {
      return;
    }
    _isLoading = true;
    notifyListeners();
    _visits = await DatabaseHelper.instance.readVisitsForUser(_currentUserId!);
    _filtered = _visits;
    _isLoading = false;
    notifyListeners();
  }

  void searchVisits(String query) {
    if (query.isEmpty) {
      _filtered = _visits;
    } else {
      final q = query.toLowerCase();
      _filtered = _visits
          .where((v) =>
      v.specialist.toLowerCase().contains(q) ||
          v.diagnosis.toLowerCase().contains(q))
          .toList();
    }
    notifyListeners();
  }

  Future<void> addVisit(DoctorVisit v) async {
    await DatabaseHelper.instance.create(v);
    await fetchVisits();
  }

  Future<void> updateVisit(DoctorVisit v) async {
    await DatabaseHelper.instance.update(v);
    await fetchVisits();
  }

  Future<void> deleteVisit(int id) async {
    await DatabaseHelper.instance.delete(id);
    await fetchVisits();
  }

  Future<void> deleteCurrentAccount() async {
    if (_currentUserId == null) {
      return;
    }
    await DatabaseHelper.instance.deleteUserData(_currentUserId!);
    logout();
  }
}

// ==================== APP & THEME ====================

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => UserProvider(),
      child: const MedicalApp(),
    ),
  );
}

class AppColors {
  static const primary = Color(0xFF00BFA5);
  static const secondary = Color(0xFFE0F2F1);
  static const darkText = Color(0xFF263238);
  static const lightText = Color(0xFF78909C);
  static const bg = Color(0xFFF5F7FA);
  static const error = Color(0xFFEF5350);
}

class MedicalApp extends StatelessWidget {
  const MedicalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'МедТрекер',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.bg,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
              color: AppColors.darkText,
              fontSize: 20,
              fontWeight: FontWeight.bold),
          iconTheme: IconThemeData(color: AppColors.darkText),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.primary, width: 2),
          ),
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle:
            const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      ),
      home: const AuthCheck(),
    );
  }
}

// ==================== SCREENS ====================

class AuthCheck extends StatefulWidget {
  const AuthCheck({super.key});
  @override
  State<AuthCheck> createState() => _AuthCheckState();
}

class _AuthCheckState extends State<AuthCheck> {
  bool _isChecking = true;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    final prefs = await SharedPreferences.getInstance();
    final lastUser = prefs.getString('active_user');
    if (mounted) {
      if (lastUser != null && lastUser.isNotEmpty) {
        context.read<UserProvider>().setUser(lastUser);
      }
      setState(() {
        _isChecking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final user = context.watch<UserProvider>().currentUserId;
    return user != null ? const HomePage() : const LoginPage();
  }
}

class AuthBackground extends StatelessWidget {
  final Widget child;
  const AuthBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Container(
            height: MediaQuery.of(context).size.height * 0.4,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, Color(0xFF80CBC4)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(40),
                bottomRight: Radius.circular(40),
              ),
            ),
          ),
          SafeArea(child: child),
        ],
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _loginController = TextEditingController();
  final _passController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _loading = true;
    });
    final login = _loginController.text.trim();
    final pass = _passController.text.trim();
    final prefs = await SharedPreferences.getInstance();
    final savedPass = prefs.getString('pass_$login');
    await Future.delayed(const Duration(milliseconds: 600));

    if (!mounted) {
      return;
    }
    if (savedPass != null && savedPass == pass) {
      await prefs.setString('active_user', login);
      if (!mounted) {
        return;
      }
      context.read<UserProvider>().setUser(login);
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => const HomePage()));
    } else {
      setState(() {
        _loading = false;
      });
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Помилка входу. Перевірте дані.'),
            backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthBackground(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Icon(Icons.favorite_border_rounded,
                  size: 80, color: Colors.white),
              const SizedBox(height: 10),
              const Text("МедТрекер",
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 50),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    )
                  ],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      Text("З поверненням!",
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppColors.darkText)),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _loginController,
                        decoration: const InputDecoration(
                            hintText: 'Ваш Логін',
                            prefixIcon: Icon(Icons.person_outline,
                                color: AppColors.primary)),
                        validator: (v) => v!.isEmpty ? 'Введіть логін' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passController,
                        obscureText: true,
                        decoration: const InputDecoration(
                            hintText: 'Пароль',
                            prefixIcon: Icon(Icons.lock_outline,
                                color: AppColors.primary)),
                        validator: (v) => v!.isEmpty ? 'Введіть пароль' : null,
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _loading ? null : _handleLogin,
                          child: _loading
                              ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                              : const Text('Увійти'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const RegisterPage())),
                        child: const Text('Створити новий акаунт',
                            style: TextStyle(color: AppColors.lightText)),
                      )
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _loginController = TextEditingController();
  final _passController = TextEditingController();
  final _pass2Controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final login = _loginController.text.trim();
    final pass = _passController.text.trim();
    final prefs = await SharedPreferences.getInstance();

    if (prefs.containsKey('pass_$login')) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Логін зайнятий'), backgroundColor: AppColors.error));
      return;
    }
    await prefs.setString('pass_$login', pass);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Акаунт створено!'),
        backgroundColor: AppColors.primary));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AuthBackground(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.pop(context)),
              ),
              const Text("Реєстрація",
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 30),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 10))
                  ],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _loginController,
                        decoration: const InputDecoration(
                            hintText: 'Логін',
                            prefixIcon: Icon(Icons.person_add_outlined,
                                color: AppColors.primary)),
                        validator: (v) =>
                        v!.length < 3 ? 'Занадто короткий' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passController,
                        obscureText: true,
                        decoration: const InputDecoration(
                            hintText: 'Пароль',
                            prefixIcon: Icon(Icons.lock_outline,
                                color: AppColors.primary)),
                        validator: (v) =>
                        v!.length < 4 ? 'Мінімум 4 символи' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _pass2Controller,
                        obscureText: true,
                        decoration: const InputDecoration(
                            hintText: 'Повторіть пароль',
                            prefixIcon: Icon(Icons.verified_user_outlined,
                                color: AppColors.primary)),
                        validator: (v) => v != _passController.text
                            ? 'Не співпадають'
                            : null,
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                            onPressed: _handleRegister,
                            child: const Text('Зареєструватись')),
                      ),
                    ],
                  ),
                ),
              ),
            ],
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
  final _searchController = TextEditingController();

  Future<void> _handleLogout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('active_user');
    if (!mounted) {
      return;
    }
    context.read<UserProvider>().logout();
    Navigator.pushAndRemoveUntil(context,
        MaterialPageRoute(builder: (_) => const LoginPage()), (route) => false);
  }

  Future<void> _handleDeleteAccount() async {
    final provider = context.read<UserProvider>();
    final prefs = await SharedPreferences.getInstance();
    final currentUser = provider.currentUserId;
    await provider.deleteCurrentAccount();
    if (currentUser != null) {
      await prefs.remove('pass_$currentUser');
      await prefs.remove('active_user');
    }
    if (!mounted) {
      return;
    }
    Navigator.pushAndRemoveUntil(context,
        MaterialPageRoute(builder: (_) => const LoginPage()), (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UserProvider>();
    final username = provider.currentUserId ?? 'Гість';

    return Scaffold(
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(24, 60, 24, 30),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30)),
              boxShadow: [
                BoxShadow(
                    color: Color(0x0D000000),
                    blurRadius: 10,
                    offset: Offset(0, 5))
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Вітаємо,",
                            style: TextStyle(
                                fontSize: 16, color: AppColors.lightText)),
                        Text(username,
                            style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: AppColors.darkText)),
                      ],
                    ),
                    PopupMenuButton<String>(
                      icon:
                      const Icon(Icons.settings, color: AppColors.darkText),
                      onSelected: (val) {
                        if (val == 'logout') {
                          _handleLogout();
                        }
                        if (val == 'delete') {
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Видалити акаунт?'),
                              content: const Text('Це незворотня дія.'),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Скасувати')),
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _handleDeleteAccount();
                                  },
                                  child: const Text('Видалити',
                                      style: TextStyle(color: Colors.red)),
                                ),
                              ],
                            ),
                          );
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                            value: 'logout',
                            child: Row(children: [
                              Icon(Icons.exit_to_app, size: 18),
                              SizedBox(width: 8),
                              Text('Вийти')
                            ])),
                        const PopupMenuItem(
                            value: 'delete',
                            child: Row(children: [
                              Icon(Icons.delete_outline,
                                  color: Colors.red, size: 18),
                              SizedBox(width: 8),
                              Text('Видалити акаунт',
                                  style: TextStyle(color: Colors.red))
                            ])),
                      ],
                    )
                  ],
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _searchController,
                  onChanged: provider.searchVisits,
                  decoration: InputDecoration(
                    hintText: 'Пошук лікаря, діагнозу...',
                    prefixIcon:
                    const Icon(Icons.search, color: AppColors.lightText),
                    fillColor: AppColors.bg,
                    contentPadding: const EdgeInsets.symmetric(
                        vertical: 12, horizontal: 16),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: provider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : provider.visits.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.calendar_month_outlined,
                      size: 64,
                      color: AppColors.primary
                          .withValues(alpha: 0.3)),
                  const SizedBox(height: 16),
                  const Text("Записів ще немає",
                      style: TextStyle(
                          color: AppColors.lightText, fontSize: 16)),
                ],
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: provider.visits.length,
              itemBuilder: (ctx, i) =>
                  VisitCard(visit: provider.visits[i]),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const EditVisitPage())),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}

class VisitCard extends StatelessWidget {
  final DoctorVisit visit;
  const VisitCard({super.key, required this.visit});

  @override
  Widget build(BuildContext context) {
    DateTime dateObj;
    try {
      dateObj = DateFormat('yyyy-MM-dd HH:mm').parse(visit.date);
    } catch (_) {
      dateObj = DateTime.now();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: const Color(0x08000000),
              blurRadius: 12,
              offset: const Offset(0, 4))
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => EditVisitPage(visit: visit))),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.secondary,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text(DateFormat('dd').format(dateObj),
                          style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary)),
                      Text(DateFormat('MMM').format(dateObj).toUpperCase(),
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary)),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(visit.specialist,
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.darkText)),
                      const SizedBox(height: 4),
                      Text(visit.diagnosis,
                          style: const TextStyle(
                              fontSize: 14, color: AppColors.lightText),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Text(DateFormat('HH:mm').format(dateObj),
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade400)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: AppColors.lightText),
                  onPressed: () {
                    context.read<UserProvider>().deleteVisit(visit.id!);
                  },
                )
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EditVisitPage extends StatefulWidget {
  final DoctorVisit? visit;
  const EditVisitPage({super.key, this.visit});
  @override
  State<EditVisitPage> createState() => _EditVisitPageState();
}

class _EditVisitPageState extends State<EditVisitPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _specController;
  late TextEditingController _diagController;
  late TextEditingController _recController;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _specController =
        TextEditingController(text: widget.visit?.specialist ?? '');
    _diagController = TextEditingController(text: widget.visit?.diagnosis ?? '');
    _recController =
        TextEditingController(text: widget.visit?.recommendations ?? '');
    if (widget.visit != null) {
      try {
        _selectedDate =
            DateFormat('yyyy-MM-dd HH:mm').parse(widget.visit!.date);
      } catch (_) {}
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final provider = context.read<UserProvider>();
    final userId = provider.currentUserId;
    if (userId == null) {
      return;
    }
    final visit = DoctorVisit(
      id: widget.visit?.id,
      userId: userId,
      date: DateFormat('yyyy-MM-dd HH:mm').format(_selectedDate),
      specialist: _specController.text,
      diagnosis: _diagController.text,
      recommendations: _recController.text,
    );
    if (widget.visit == null) {
      await provider.addVisit(visit);
    } else {
      await provider.updateVisit(visit);
    }
    if (!mounted) {
      return;
    }
    Navigator.pop(context);
  }

  Future<void> _pickDateTime() async {
    final d = await showDatePicker(
        context: context,
        initialDate: _selectedDate,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100));
    if (d == null) {
      return;
    }
    if (!mounted) {
      return;
    }
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_selectedDate));
    if (t == null) {
      return;
    }
    setState(() {
      _selectedDate = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(widget.visit == null ? 'Новий візит' : 'Редагування'),
        leading: IconButton(
            icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("Деталі візиту",
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkText)),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: _pickDateTime,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.event, color: AppColors.primary),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Дата та час",
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.lightText)),
                          Text(
                              DateFormat('dd MMMM yyyy, HH:mm')
                                  .format(_selectedDate),
                              style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.darkText)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _specController,
                decoration: const InputDecoration(
                    labelText: 'Лікар / Спеціальність',
                    floatingLabelBehavior: FloatingLabelBehavior.auto),
                validator: (v) => v!.isEmpty ? 'Обов\'язкове поле' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _diagController,
                decoration: const InputDecoration(
                    labelText: 'Причина / Діагноз',
                    floatingLabelBehavior: FloatingLabelBehavior.auto),
                validator: (v) => v!.isEmpty ? 'Обов\'язкове поле' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _recController,
                maxLines: 4,
                decoration: const InputDecoration(
                    labelText: 'Рекомендації та замітки',
                    alignLabelWithHint: true,
                    floatingLabelBehavior: FloatingLabelBehavior.auto),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                    onPressed: _save, child: const Text('Зберегти запис')),
              )
            ],
          ),
        ),
      ),
    );
  }
}