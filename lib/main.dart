import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// ==========================================
// 1. CONFIG & API SERVICE
// ==========================================

class AppConfig {
  // YOUR COMPUTER IP (Keep this updated)
  static const String baseUrl = 'http://10.183.243.193:8000/api';

  // DESIGN CONSTANTS
  static const Color primaryColor = Color(0xFF4F46E5); // Indigo 600
  static const Color secondaryColor = Color(0xFF10B981); // Emerald 500
  static const Color bgColor = Color(0xFFF8FAFC); // Slate 50
  static const Color cardColor = Colors.white;
  static const Color textColor = Color(0xFF1E293B); // Slate 800
}

class ApiService {
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token');
  }

  static Future<Map<String, String>> getHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // --- Auth & Profile ---
  static Future<http.Response> login(String username, String password) async {
    final url = Uri.parse('${AppConfig.baseUrl}/login/');
    try {
      return await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      );
    } catch (e) {
      throw Exception('Erreur réseau: Vérifiez votre IP ou votre serveur ($e)');
    }
  }

  static Future<Map<String, dynamic>> fetchUserProfile() async {
    final url = Uri.parse('${AppConfig.baseUrl}/student/profile/');
    final headers = await getHeaders();
    final response = await http.get(url, headers: headers);
    if (response.statusCode == 200) return jsonDecode(response.body);
    throw Exception('Erreur chargement profil');
  }

  static Future<bool> updateUserProfile(Map<String, String> data) async {
    final url = Uri.parse('${AppConfig.baseUrl}/student/profile/');
    final headers = await getHeaders();
    final response = await http.patch(url, headers: headers, body: jsonEncode(data));
    return response.statusCode == 200;
  }

  // --- Dashboard Data ---
  static Future<Map<String, dynamic>> fetchDashboardStats() async {
    final url = Uri.parse('${AppConfig.baseUrl}/student/stats/');
    final headers = await getHeaders();
    final response = await http.get(url, headers: headers);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data['internship_id'] != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('internship_id', data['internship_id']);
      }
      return data;
    }
    return {'missions_count': 0, 'attendance_rate': 0};
  }

  static Future<List<dynamic>> fetchMissions() async {
    final url = Uri.parse('${AppConfig.baseUrl}/missions/');
    final headers = await getHeaders();
    final response = await http.get(url, headers: headers);
    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    return [];
  }

  static Future<List<dynamic>> fetchReports() async {
    final url = Uri.parse('${AppConfig.baseUrl}/student/reports/');
    final headers = await getHeaders();
    final response = await http.get(url, headers: headers);
    if (response.statusCode == 200) return jsonDecode(response.body);
    return [];
  }

  static Future<List<dynamic>> fetchAttendanceHistory() async {
    final url = Uri.parse('${AppConfig.baseUrl}/student/attendance/');
    final headers = await getHeaders();
    final response = await http.get(url, headers: headers);
    if (response.statusCode == 200) return jsonDecode(response.body);
    return [];
  }

  static Future<bool> checkIn() async {
    final url = Uri.parse('${AppConfig.baseUrl}/attendance/check-in/');
    final headers = await getHeaders();
    final prefs = await SharedPreferences.getInstance();

    int? internshipId = prefs.getInt('internship_id');
    if (internshipId == null) {
      await fetchDashboardStats(); // Retry fetch
      internshipId = prefs.getInt('internship_id');
    }
    if (internshipId == null) throw Exception("ID de stage introuvable.");

    final body = jsonEncode({
      'internship': internshipId,
      'work_date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      'check_in_time': DateTime.now().toIso8601String(),
      'is_location_verified': true
    });

    final response = await http.post(url, headers: headers, body: body);
    if (response.statusCode == 201) return true;
    if (response.statusCode == 400) throw Exception("Déjà pointé aujourd'hui.");
    throw Exception("Erreur serveur: ${response.statusCode}");
  }
}

// ==========================================
// 2. MAIN APP SETUP & THEME
// ==========================================

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR', null);
  runApp(const StageTrackApp());
}

class StageTrackApp extends StatelessWidget {
  const StageTrackApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StageTrack',
      debugShowCheckedModeBanner: false,
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: AppConfig.bgColor,
        primaryColor: AppConfig.primaryColor,
        fontFamily: 'Roboto', // Default flutter font, works well
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppConfig.primaryColor,
          primary: AppConfig.primaryColor,
          secondary: AppConfig.secondaryColor,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(color: AppConfig.textColor, fontSize: 20, fontWeight: FontWeight.w800),
          iconTheme: IconThemeData(color: AppConfig.textColor),
        ),
        cardTheme: CardTheme(
          color: Colors.white,
          elevation: 0, // Flat design
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade200),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.grey.shade50,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppConfig.primaryColor, width: 2)),
          contentPadding: const EdgeInsets.all(16),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppConfig.primaryColor,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
      ),
      home: const AuthCheckWrapper(),
    );
  }
}

// ==========================================
// 3. AUTH & LOGIN
// ==========================================

class AuthCheckWrapper extends StatelessWidget {
  const AuthCheckWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: ApiService.getToken(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return snapshot.data != null ? const MainContainer() : const LoginPage();
      },
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  Future<void> _handleLogin() async {
    setState(() => _isLoading = true);
    try {
      final response = await ApiService.login(_usernameController.text, _passwordController.text);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['role'] != 'Student') throw Exception("Accès réservé aux étudiants.");

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('access_token', data['access']);
        await prefs.setString('username', data['username']);

        if (mounted) {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const MainContainer()));
        }
      } else {
        throw Exception('Identifiants incorrects.');
      }
    } catch (e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceAll("Exception: ", "")), backgroundColor: Colors.red));
    } finally {
      if(mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 80,
                width: 80,
                decoration: BoxDecoration(color: AppConfig.primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                child: const Icon(Icons.school_rounded, size: 40, color: AppConfig.primaryColor),
              ),
              const SizedBox(height: 32),
              const Text('Bienvenue', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: AppConfig.textColor)),
              const Text('Connectez-vous à votre espace', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
              const SizedBox(height: 40),
              TextField(controller: _usernameController, decoration: const InputDecoration(labelText: 'Identifiant', prefixIcon: Icon(Icons.person_outline))),
              const SizedBox(height: 16),
              TextField(controller: _passwordController, obscureText: true, decoration: const InputDecoration(labelText: 'Mot de passe', prefixIcon: Icon(Icons.lock_outline))),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _handleLogin,
                child: _isLoading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Se connecter'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// 4. MAIN NAV CONTAINER
// ==========================================

class MainContainer extends StatefulWidget {
  const MainContainer({Key? key}) : super(key: key);

  @override
  State<MainContainer> createState() => _MainContainerState();
}

class _MainContainerState extends State<MainContainer> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      const DashboardHome(),
      const MissionsPage(),
      const WeeklyReportsPage(),
      const AttendancePage(),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.shade200)),
        ),
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: (i) => setState(() => _selectedIndex = i),
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          elevation: 0,
          selectedItemColor: AppConfig.primaryColor,
          unselectedItemColor: Colors.grey.shade400,
          showUnselectedLabels: true,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.grid_view_rounded), label: 'Accueil'),
            BottomNavigationBarItem(icon: Icon(Icons.task_alt_rounded), label: 'Missions'),
            BottomNavigationBarItem(icon: Icon(Icons.folder_open_rounded), label: 'Rapports'),
            BottomNavigationBarItem(icon: Icon(Icons.place_rounded), label: 'Présence'),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 5. DASHBOARD (SaaS Style)
// ==========================================

class DashboardHome extends StatefulWidget {
  const DashboardHome({super.key});

  @override
  State<DashboardHome> createState() => _DashboardHomeState();
}

class _DashboardHomeState extends State<DashboardHome> {
  Map<String, dynamic> stats = {'missions_count': 0, 'attendance_rate': 0};
  String _username = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _username = prefs.getString('username') ?? 'Étudiant');
    try {
      final data = await ApiService.fetchDashboardStats();
      if(mounted) setState(() { stats = data; _isLoading = false; });
    } catch (e) {
      if(mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    double progress = (stats['missions_count'] / 20).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const CircleAvatar(backgroundColor: AppConfig.primaryColor, radius: 16, child: Icon(Icons.person, size: 20, color: Colors.white)),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Bonjour, $_username", style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black)),
                const Text("Bon retour !", style: TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfilePage())),
          )
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => _loadData(),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Main Progress Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF4338CA)]),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: const Color(0xFF4F46E5).withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Progression du Stage", style: TextStyle(color: Colors.white70, fontSize: 14)),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("${(progress * 100).toInt()}%", style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                          child: const Text("En bonne voie", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                        )
                      ],
                    ),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(value: progress, minHeight: 8, backgroundColor: Colors.black12, color: Colors.white),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
              const Text("Vue d'ensemble", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(child: _StatTile(icon: Icons.check_circle_outline, color: Colors.blue, label: "Missions", value: "${stats['missions_count']}")),
                  const SizedBox(width: 16),
                  Expanded(child: _StatTile(icon: Icons.access_time, color: Colors.orange, label: "Présence", value: "${stats['attendance_rate']}%")),
                ],
              ),

              const SizedBox(height: 24),
              const Text("Actions Rapides", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              _QuickAction(icon: Icons.qr_code_scanner, title: "Scanner QR Code", subtitle: "Pour valider la présence", onTap: () {}),
              _QuickAction(icon: Icons.add_circle_outline, title: "Nouveau Rapport", subtitle: "Rédiger le bilan hebdo", onTap: () {}),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label, value;
  const _StatTile({required this.icon, required this.color, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 16),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _QuickAction({required this.icon, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: AppConfig.textColor),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
      ),
    );
  }
}

// ==========================================
// 6. PROFILE PAGE (NEW FEATURE)
// ==========================================

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController(); // Optional new password

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final data = await ApiService.fetchUserProfile();
      if(mounted) {
        setState(() {
          _firstNameCtrl.text = data['first_name'] ?? '';
          _lastNameCtrl.text = data['last_name'] ?? '';
          _emailCtrl.text = data['email'] ?? '';
          _isLoading = false;
        });
      }
    } catch (e) {
      if(mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Impossible de charger le profil")));
      }
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    Map<String, String> data = {
      'first_name': _firstNameCtrl.text,
      'last_name': _lastNameCtrl.text,
      'email': _emailCtrl.text,
    };

    if (_passwordCtrl.text.isNotEmpty) {
      data['password'] = _passwordCtrl.text;
    }

    try {
      bool success = await ApiService.updateUserProfile(data);
      if (success) {
        if(mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Profil mis à jour !"), backgroundColor: Colors.green));
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Erreur lors de la mise à jour"), backgroundColor: Colors.red));
    } finally {
      if(mounted) setState(() => _isSaving = false);
    }
  }

  void _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if(mounted) {
      Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginPage()), (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Mon Profil")),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Stack(
                  children: [
                    const CircleAvatar(
                      radius: 50,
                      backgroundColor: Color(0xFFE0E7FF),
                      child: Icon(Icons.person, size: 50, color: AppConfig.primaryColor),
                    ),
                    Positioned(
                      bottom: 0, right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(color: AppConfig.primaryColor, shape: BoxShape.circle),
                        child: const Icon(Icons.edit, color: Colors.white, size: 16),
                      ),
                    )
                  ],
                ),
              ),
              const SizedBox(height: 30),
              const Text("Informations Personnelles", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: TextFormField(
                    controller: _firstNameCtrl,
                    decoration: const InputDecoration(labelText: "Prénom"),
                    validator: (v) => v!.isEmpty ? "Requis" : null,
                  )),
                  const SizedBox(width: 16),
                  Expanded(child: TextFormField(
                    controller: _lastNameCtrl,
                    decoration: const InputDecoration(labelText: "Nom"),
                    validator: (v) => v!.isEmpty ? "Requis" : null,
                  )),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailCtrl,
                decoration: const InputDecoration(labelText: "Email", prefixIcon: Icon(Icons.email_outlined)),
                validator: (v) => v!.contains("@") ? null : "Email invalide",
              ),
              const SizedBox(height: 30),
              const Text("Sécurité", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: "Nouveau mot de passe (optionnel)",
                    prefixIcon: Icon(Icons.lock_outline),
                    helperText: "Laissez vide pour conserver l'actuel"
                ),
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _saveProfile,
                  child: _isSaving ? const CircularProgressIndicator(color: Colors.white) : const Text("Enregistrer les modifications"),
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: TextButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout, color: Colors.red),
                  label: const Text("Se déconnecter", style: TextStyle(color: Colors.red)),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// 7. OTHER PAGES (Missions, Reports, Attendance)
// ==========================================

class MissionsPage extends StatelessWidget {
  const MissionsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Missions")),
      body: FutureBuilder<List<dynamic>>(
        future: ApiService.fetchMissions(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          if (snapshot.data!.isEmpty) return _EmptyState(icon: Icons.task, text: "Aucune mission assignée.");

          return ListView.separated(
            padding: const EdgeInsets.all(20),
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemCount: snapshot.data!.length,
            itemBuilder: (ctx, i) {
              final m = snapshot.data![i];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: Text(m['title'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                          _StatusChip(status: m['status']),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(m['description'] ?? '', style: TextStyle(color: Colors.grey.shade600)),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class WeeklyReportsPage extends StatelessWidget {
  const WeeklyReportsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Rapports")),
      body: FutureBuilder<List<dynamic>>(
        future: ApiService.fetchReports(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          if (snapshot.data!.isEmpty) return _EmptyState(icon: Icons.folder_open, text: "Aucun rapport.");

          return ListView.separated(
            padding: const EdgeInsets.all(20),
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemCount: snapshot.data!.length,
            itemBuilder: (ctx, i) {
              final r = snapshot.data![i];
              return Card(
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.article_outlined, color: Colors.blue),
                  ),
                  title: Text("Semaine du ${r['week_start_date']}", style: const TextStyle(fontWeight: FontWeight.bold)),
                  trailing: r['teacher_grade'] != null
                      ? Text("${r['teacher_grade']}/20", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppConfig.primaryColor))
                      : const Text("--/20", style: TextStyle(color: Colors.grey)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key});
  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  bool _isLoading = false;
  Future<List<dynamic>>? _historyFuture;

  @override
  void initState() {
    super.initState();
    _historyFuture = ApiService.fetchAttendanceHistory();
  }

  void _checkIn() async {
    setState(() => _isLoading = true);
    try {
      await ApiService.checkIn();
      if(mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Pointage réussi !"), backgroundColor: Colors.green));
        setState(() => _historyFuture = ApiService.fetchAttendanceHistory());
      }
    } catch (e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceAll("Exception: ", "")), backgroundColor: Colors.red));
    } finally {
      if(mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Présence")),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Check In Button
            SizedBox(
              width: double.infinity,
              height: 140,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isLoading ? Colors.grey : AppConfig.secondaryColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                onPressed: _isLoading ? null : _checkIn,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if(_isLoading)
                      const CircularProgressIndicator(color: Colors.white)
                    else ...[
                      const Icon(Icons.fingerprint, size: 48),
                      const SizedBox(height: 8),
                      const Text("POINTER ARRIVÉE", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    ]
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Align(alignment: Alignment.centerLeft, child: Text("Historique", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<List<dynamic>>(
                future: _historyFuture,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                  if (snapshot.data!.isEmpty) return _EmptyState(icon: Icons.history, text: "Aucun historique");

                  return ListView.separated(
                    itemCount: snapshot.data!.length,
                    separatorBuilder: (_,__) => const SizedBox(height: 10),
                    itemBuilder: (ctx, i) {
                      final item = snapshot.data![i];
                      return Card(
                        child: ListTile(
                          leading: Icon(Icons.check_circle, color: item['status'] == 'PRESENT' ? Colors.green : Colors.grey),
                          title: Text(item['work_date']),
                          subtitle: Text(item['check_in_time'] != null
                              ? "Heure: ${item['check_in_time'].toString().substring(11, 16)}"
                              : "Non validé"),
                        ),
                      );
                    },
                  );
                },
              ),
            )
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 8. HELPERS & WIDGETS
// ==========================================

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const _EmptyState({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 48, color: Colors.grey.shade300), const SizedBox(height: 16), Text(text, style: TextStyle(color: Colors.grey.shade400))]));
}

class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});
  @override
  Widget build(BuildContext context) {
    Color c = Colors.grey;
    String t = status;
    if(status == 'COMPLETED') { c = Colors.green; t = "Terminé"; }
    if(status == 'IN_PROGRESS') { c = Colors.blue; t = "En cours"; }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
      child: Text(t, style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 10)),
    );
  }
}