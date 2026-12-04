import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:camera/camera.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

const String geminiApiKey = 'AQ.Ab8RN6Jd3GD7DQ3vDSJ6pzfWHa4vTH2Buh6abtU0pty_YZY8iQ';

const Color kPrimaryBlue = Color(0xFF1565C0);
const Color kBrightBlue = Color(0xFF1976D2);
const Color kTealColor = Color(0xFF00897B);
const Color kSoftBg = Color(0xFFF3F7FB);
const Color kCardTint = Color(0xFFEAF2FA);
const Color kEmergencyRed = Color(0xFFE53935);
class AppLang {
  static final ValueNotifier<bool> isUrdu = ValueNotifier<bool>(false);
  static double voiceSpeed = 0.5;
  static bool visualAlerts = true;

  static String t(String en, String ur) => isUrdu.value ? ur : en;
}
String tr(String en, String ur) => AppLang.t(en, ur);
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const DeafCareApp());
}

class DeafCareApp extends StatelessWidget {
  const DeafCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DeafCare Connect',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: kBrightBlue,
        scaffoldBackgroundColor: kSoftBg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kBrightBlue,
          primary: kBrightBlue,
          secondary: kTealColor,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: kSoftBg,
          foregroundColor: Color(0xFF102A43),
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Color(0xFF102A43),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        useMaterial3: true,
      ),
      builder: (context, child) {
        return Container(
          color: const Color(0xFFD9E2EC),
          alignment: Alignment.center,
          child: Container(
            width: 393,
            height: 852,
            decoration: BoxDecoration(
              color: kSoftBg,
              borderRadius: BorderRadius.circular(32),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: child!,
            ),
          ),
        );
      },
      home: const SplashScreen(),
    );
  }
}
class AppDataStore {
  static String currentUserId = 'patient_abdullah_01';
  static String currentPatientName = 'Abdullah';
  static String currentPatientEmail = 'abdullah@deafcare.com';
  static String currentPatientPhone = '+92 300 1234567';
  static String currentPatientAge = '23';
  static String currentPatientGender = 'Male';

  static String currentDoctorId = 'doctor_ahmed_01';
  static String currentDoctorName = 'Dr. Ahmed Khan';
  static String currentDoctorEmail = 'doctor@deafcare.com';
  static String currentDoctorSpecialization = 'General Physician';
  static bool doctorAvailable = true;

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static Future<void> saveUserProfile({
    required String role,
    required String name,
    required String email,
    String phone = '+92 300 1234567',
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (role == 'patient') {
      currentUserId = uid ?? 'patient_abdullah_01';
      currentPatientName = name;
      currentPatientEmail = email;
      currentPatientPhone = phone;
      await _db.collection('users').doc(currentUserId).set({
        'user_id': currentUserId,
        'name': name,
        'email': email,
        'phone': phone,
        'role': 'patient',
        'created_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } else {
      currentDoctorId = uid ?? 'doctor_ahmed_01';
      currentDoctorName = name;
      currentDoctorEmail = email;
      await _db.collection('users').doc(currentDoctorId).set({
        'user_id': currentDoctorId,
        'name': name,
        'email': email,
        'role': 'doctor',
        'created_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }

  static Future<void> submitComplaintToFirestore({
    required String symptom,
    required String duration,
    required String severity,
    required String generatedText,
  }) async {
    final docRef = _db.collection('complaints').doc();
    await docRef.set({
      'complaint_id': docRef.id,
      'patient_id': currentUserId,
      'patient_name': currentPatientName,
      'patient_age': currentPatientAge,
      'patient_gender': currentPatientGender,
      'symptom': symptom,
      'duration': duration,
      'severity': severity,
      'generated_text': generatedText,
      'status': 'New',
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> sendDoctorQuestions({
    required String complaintId,
    required String symptom,
    required List<String> questions,
  }) async {
    for (final q in questions) {
      final qRef = _db.collection('doctor_questions').doc();
      await qRef.set({
        'question_id': qRef.id,
        'complaint_id': complaintId,
        'symptom': symptom,
        'question_text': q,
        'sent_at': FieldValue.serverTimestamp(),
      });
    }
    if (complaintId.isNotEmpty) {
      await _db.collection('complaints').doc(complaintId).update({
        'status': 'Questions Sent',
      });
    }
  }

  static Future<void> savePatientAnswer({
    required String complaintId,
    required String question,
    required String answer,
  }) async {
    final aRef = _db.collection('patient_answers').doc();
    await aRef.set({
      'answer_id': aRef.id,
      'complaint_id': complaintId,
      'patient_name': currentPatientName,
      'question_text': question,
      'answer_text': answer,
      'answered_at': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> saveVisitRecord({
    required String complaintId,
    required String patientName,
    required String symptom,
    required String duration,
    required String severity,
    required String diagnosis,
    required String prescription,
  }) async {
    final vRef = _db.collection('visit_records').doc();
    await vRef.set({
      'visit_id': vRef.id,
      'complaint_id': complaintId,
      'doctor_id': currentDoctorId,
      'doctor_name': currentDoctorName,
      'patient_name': patientName,
      'symptom': symptom,
      'duration': duration,
      'severity': severity,
      'diagnosis': diagnosis,
      'prescription': prescription,
      'visit_date': FieldValue.serverTimestamp(),
    });
    if (complaintId.isNotEmpty) {
      await _db.collection('complaints').doc(complaintId).update({
        'status': 'Completed',
      });
    }
  }
}
// 1. SPLASH SCREEN
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE3F2FD),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 16)],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.asset(
                    'assets/logo.jpg',
                    width: 115,
                    height: 115,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(
                      width: 115,
                      height: 115,
                      child: Icon(Icons.favorite, size: 70, color: kBrightBlue),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'DeafCare\nConnect',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0D47A1),
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Better Communication\nBetter Healthcare',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: Color(0xFF334E68),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kBrightBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const OnboardingScreen()),
                  ),
                  child: const Text(
                    'Get Started',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
/// 2. ONBOARDING SCREEN
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _index = 0;
  final List _pages = [
    {
      'title': 'Healthcare\nfor Everyone',
      'desc': 'We help you communicate with doctors easily, even if you are deaf or hard of hearing.',
      'icon': Icons.sign_language,
    },
    {
      'title': 'Visual Symptom\nSelection',
      'desc': 'Tap symptoms, duration, and severity visually without needing spoken words.',
      'icon': Icons.medical_services_outlined,
    },
    {
      'title': 'Instant Doctor\nConnection',
      'desc': 'Send clear AI-assisted notes and answer doctor questions with one tap.',
      'icon': Icons.chat_bubble_outline,
    },
  ];

  @override
  Widget build(BuildContext context) {
    final item = _pages[_index];
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 190,
                height: 190,
                decoration: const BoxDecoration(
                  color: Color(0xFFE3F2FD),
                  shape: BoxShape.circle,
                ),
                child: Icon(item['icon'] as IconData, size: 92, color: kBrightBlue),
              ),
              const SizedBox(height: 36),
              Text(
                item['title'].toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF102A43),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                item['desc'].toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFF627D98), height: 1.5),
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: List.generate(
                      _pages.length,
                      (i) => Container(
                        margin: const EdgeInsets.only(right: 6),
                        width: _index == i ? 18 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _index == i ? kBrightBlue : Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  FloatingActionButton(
                    backgroundColor: kBrightBlue,
                    foregroundColor: Colors.white,
                    onPressed: () {
                      if (_index < 2) {
                        setState(() => _index++);
                      } else {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(builder: (_) => const RoleSelectionScreen()),
                        );
                      }
                    },
                    child: const Icon(Icons.arrow_forward),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}// 3. ROLE SELECTION SCREEN
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Database & Workflow',
            icon: const Icon(Icons.account_tree_outlined, color: kBrightBlue),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SystemArchitectureScreen()),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Welcome to', style: TextStyle(fontSize: 16, color: Color(0xFF486581))),
            const Text(
              'DeafCare Connect',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF102A43)),
            ),
            const SizedBox(height: 8),
            const Text('Choose your role', style: TextStyle(fontSize: 14, color: Color(0xFF627D98))),
            const SizedBox(height: 32),
            _roleBanner(
              title: 'Patient',
              subtitle: 'I need healthcare support',
              icon: Icons.person,
              color: kTealColor,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientLoginScreen())),
            ),
            const SizedBox(height: 18),
            _roleBanner(
              title: 'Doctor',
              subtitle: 'I want to help patients',
              icon: Icons.medical_services,
              color: kBrightBlue,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DoctorLoginScreen())),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roleBanner({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: color.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 6))],
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: Colors.white,
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold)),
                const SizedBox(height: 3),
                Text(subtitle, style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 13)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// 4. CREATE PATIENT ACCOUNT
class PatientSignUpScreen extends StatefulWidget {
  const PatientSignUpScreen({super.key});
  @override
  State<PatientSignUpScreen> createState() => _PatientSignUpScreenState();
}

class _PatientSignUpScreenState extends State<PatientSignUpScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  Future<void> _signUp() async {
    final name = _nameCtrl.text.trim().isEmpty ? 'Abdullah' : _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim().isEmpty ? 'abdullah@deafcare.com' : _emailCtrl.text.trim();
    final phone = _phoneCtrl.text.trim().isEmpty ? '+92 300 1234567' : _phoneCtrl.text.trim();
    final password = _passCtrl.text.trim();
    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password must be at least 6 characters'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    try {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      await AppDataStore.saveUserProfile(
        role: 'patient',
        name: name,
        email: email,
        phone: phone,
      );
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const PatientMainShell()),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Could not create account'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, title: const Text('Create Patient Account')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            _input(_nameCtrl, 'Full Name', Icons.person_outline),
            const SizedBox(height: 14),
            _input(_phoneCtrl, 'Phone Number', Icons.phone_outlined),
            const SizedBox(height: 14),
            _input(_emailCtrl, 'Email Address', Icons.email_outlined),
            const SizedBox(height: 14),
            _input(_passCtrl, 'Password', Icons.lock_outline, obscure: true),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _signUp,
                child: const Text('Sign Up', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Already have an account? Log In', style: TextStyle(color: kBrightBlue)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _input(TextEditingController c, String label, IconData icon, {bool obscure = false}) {
    return TextField(
      controller: c,
      obscureText: obscure,
      decoration: InputDecoration(
        hintText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF627D98)),
        filled: true,
        fillColor: kSoftBg,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      ),
    );
  }
}

// 5. PATIENT LOGIN SCREEN
class PatientLoginScreen extends StatefulWidget {
  const PatientLoginScreen({super.key});
  @override
  State<PatientLoginScreen> createState() => _PatientLoginScreenState();
}

class _PatientLoginScreenState extends State<PatientLoginScreen> {
  final _emailCtrl = TextEditingController(text: 'abdullah@deafcare.com');
  final _passCtrl = TextEditingController(text: '123456');
  bool _obscure = true;

  Future<void> _login() async {
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text.trim();
    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both email and password')),
      );
      return;
    }
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      await AppDataStore.saveUserProfile(
        role: 'patient',
        name: AppDataStore.currentPatientName,
        email: email,
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const PatientMainShell()),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Invalid email or password'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Welcome Back', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF102A43))),
            const SizedBox(height: 6),
            const Text('Login to your account', style: TextStyle(color: Color(0xFF627D98))),
            const SizedBox(height: 28),
            TextField(
              controller: _emailCtrl,
              decoration: InputDecoration(
                hintText: 'Email or Phone',
                prefixIcon: const Icon(Icons.person_outline),
                filled: true,
                fillColor: kSoftBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _passCtrl,
              obscureText: _obscure,
              decoration: InputDecoration(
                hintText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
                filled: true,
                fillColor: kSoftBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _login,
                child: const Text('Log In', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordScreen())),
                child: const Text('Forgot Password?', style: TextStyle(color: kBrightBlue, fontSize: 13)),
              ),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientSignUpScreen())),
              child: const Text("Don't have an account? Sign Up", style: TextStyle(color: kBrightBlue)),
            ),
          ],
        ),
      ),
    );
  }
}

// 6. PATIENT MAIN SHELL
class PatientMainShell extends StatefulWidget {
  const PatientMainShell({super.key});
  @override
  State<PatientMainShell> createState() => _PatientMainShellState();
}

class _PatientMainShellState extends State<PatientMainShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final screens = const [
      PatientDashboardScreen(),
      PatientHistoryScreen(),
      PatientMessagesScreen(),
      PatientProfileScreen(),
    ];
    return Scaffold(
      body: screens[_tab],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        selectedItemColor: kBrightBlue,
        unselectedItemColor: const Color(0xFF627D98),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        onTap: (i) => setState(() => _tab = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'History'),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), activeIcon: Icon(Icons.chat_bubble), label: 'Messages'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), activeIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

// 7. PATIENT HOME DASHBOARD
class PatientDashboardScreen extends StatelessWidget {
  const PatientDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kSoftBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hello, ${AppDataStore.currentPatientName}',
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF102A43)),
                      ),
                      const SizedBox(height: 4),
                      const Text('How can we help you today?', style: TextStyle(color: Color(0xFF627D98), fontSize: 14)),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Sign Language Camera',
                    icon: const Icon(Icons.videocam_outlined, color: kBrightBlue, size: 28),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SignCameraScreen())),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio: 1.25,
                children: [
                  _homeCard(context, 'My Profile', Icons.person, kBrightBlue, () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientProfileScreen()));
                  }),
                  _homeCard(context, 'Select\nSymptoms', Icons.access_time_filled, kTealColor, () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const SelectSymptomScreen()));
                  }),
                  _homeCard(context, 'My Complaints', Icons.verified_user, kTealColor, () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientHistoryScreen()));
                  }),
                  _homeCard(context, 'Messages', Icons.mail, kBrightBlue, () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientMessagesScreen()));
                  }),
                ],
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EmergencyHelpScreen())),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  decoration: BoxDecoration(
                    color: kEmergencyRed,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: kEmergencyRed.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))],
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.notifications_active, color: Colors.white, size: 28),
                      SizedBox(height: 4),
                      Text('Emergency', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _miniToolBtn(context, 'Sign Camera', Icons.sign_language, () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const SignCameraScreen()));
                    }),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _miniToolBtn(context, 'Text-to-Speech', Icons.volume_up, () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const TextToSpeechScreen()));
                    }),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _miniToolBtn(context, 'Quick Talk', Icons.chat, () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const QuickCommunicationScreen()));
                    }),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _homeCard(BuildContext context, String title, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 3))],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 32, color: color),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Color(0xFF102A43)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniToolBtn(BuildContext context, String label, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD9E2EC)),
        ),
        child: Column(
          children: [
            Icon(icon, color: kBrightBlue, size: 22),
            const SizedBox(height: 4),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

// 8. SELECT SYMPTOM SCREEN
class SelectSymptomScreen extends StatefulWidget {
  const SelectSymptomScreen({super.key});
  @override
  State<SelectSymptomScreen> createState() => _SelectSymptomScreenState();
}

class _SelectSymptomScreenState extends State<SelectSymptomScreen> {
  final List<String> _symptoms = [
    'Headache',
    'Fever',
    'Cough',
    'Sore Throat',
    'Stomach Pain',
    'Shortness of Breath',
  ];
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final filtered = _symptoms.where((s) => s.toLowerCase().contains(_search.toLowerCase())).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Select Symptom')),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search symptoms...',
                prefixIcon: const Icon(Icons.search, color: Color(0xFF627D98)),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: ListView(
                children: [
                  ...filtered.map((sym) => Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(color: kCardTint, borderRadius: BorderRadius.circular(12)),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: kTealColor.withOpacity(0.15),
                            child: const Icon(Icons.personal_injury, color: kTealColor, size: 20),
                          ),
                          title: Text(sym, style: const TextStyle(fontWeight: FontWeight.w600)),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => SymptomDurationScreen(symptom: sym)),
                          ),
                        ),
                      )),
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(color: kCardTint, borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: kTealColor.withOpacity(0.15),
                        child: const Icon(Icons.add_circle_outline, color: kTealColor, size: 20),
                      ),
                      title: const Text('Other Sign / Symptom', style: TextStyle(fontWeight: FontWeight.w600)),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const OtherSymptomScreen()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 9. OTHER SIGN / SYMPTOM SCREEN
class OtherSymptomScreen extends StatefulWidget {
  const OtherSymptomScreen({super.key});
  @override
  State<OtherSymptomScreen> createState() => _OtherSymptomScreenState();
}

class _OtherSymptomScreenState extends State<OtherSymptomScreen> {
  final _ctrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Other Sign/Symptom')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Describe your symptom', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            TextField(
              controller: _ctrl,
              maxLines: 6,
              decoration: InputDecoration(
                hintText: 'Type here...',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  final text = _ctrl.text.trim().isEmpty ? 'General Discomfort' : _ctrl.text.trim();
                  Navigator.push(context, MaterialPageRoute(builder: (_) => SymptomDurationScreen(symptom: text)));
                },
                child: const Text('Next', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 10. SYMPTOM DURATION SCREEN
class SymptomDurationScreen extends StatefulWidget {
  final String symptom;
  const SymptomDurationScreen({super.key, required this.symptom});
  @override
  State<SymptomDurationScreen> createState() => _SymptomDurationScreenState();
}

class _SymptomDurationScreenState extends State<SymptomDurationScreen> {
  String _selected = '3 days';
  final List<String> _options = ['1 day', '3 days', '1 week'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Symptom Duration')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('For how long have you had\nthis symptom?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 18),
            ..._options.map((opt) {
              final active = _selected == opt;
              return GestureDetector(
                onTap: () => setState(() => _selected = opt),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  decoration: BoxDecoration(
                    color: active ? kCardTint : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: active ? kBrightBlue : Colors.transparent, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Icon(active ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: kBrightBlue),
                      const SizedBox(width: 12),
                      Text(opt, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              );
            }),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SymptomSeverityScreen(symptom: widget.symptom, duration: _selected),
                  ),
                ),
                child: const Text('Next', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 11. SYMPTOM SEVERITY SCREEN
class SymptomSeverityScreen extends StatefulWidget {
  final String symptom, duration;
  const SymptomSeverityScreen({super.key, required this.symptom, required this.duration});
  @override
  State<SymptomSeverityScreen> createState() => _SymptomSeverityScreenState();
}

class _SymptomSeverityScreenState extends State<SymptomSeverityScreen> {
  String _severity = 'Moderate';

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> levels = [
      {'label': 'Mild', 'color': kTealColor, 'icon': Icons.sentiment_satisfied_alt},
      {'label': 'Moderate', 'color': Colors.amber.shade700, 'icon': Icons.sentiment_neutral},
      {'label': 'Severe', 'color': kEmergencyRed, 'icon': Icons.sentiment_very_dissatisfied},
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Symptom Severity')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('How severe is your symptom?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 18),
            ...levels.map((lvl) {
              final label = lvl['label'].toString();
              final active = _severity == label;
              return GestureDetector(
                onTap: () => setState(() => _severity = label),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  decoration: BoxDecoration(
                    color: active ? kCardTint : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: active ? kBrightBlue : Colors.transparent, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: lvl['color'] as Color,
                        child: Icon(lvl['icon'] as IconData, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 14),
                      Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      if (active) const Icon(Icons.check_circle, color: kTealColor),
                    ],
                  ),
                ),
              );
            }),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReviewComplaintScreen(
                      symptom: widget.symptom,
                      duration: widget.duration,
                      severity: _severity,
                    ),
                  ),
                ),
                child: const Text('Next', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 12. REVIEW YOUR COMPLAINT SCREEN
class ReviewComplaintScreen extends StatefulWidget {
  final String symptom, duration, severity;
  const ReviewComplaintScreen({super.key, required this.symptom, required this.duration, required this.severity});
  @override
  State<ReviewComplaintScreen> createState() => _ReviewComplaintScreenState();
}

class _ReviewComplaintScreenState extends State<ReviewComplaintScreen> {
  late String _generatedText;

  @override
  void initState() {
    super.initState();
    _generatedText =
        'Patient is experiencing ${widget.symptom.toLowerCase()} for the last ${widget.duration} with ${widget.severity.toLowerCase()} severity. No other symptoms reported.';
    _enhanceWithGemini();
  }

  Future<void> _enhanceWithGemini() async {
    if (geminiApiKey == 'YOUR_GEMINI_API_KEY_HERE') return;
    try {
      final res = await http.post(
        Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$geminiApiKey'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {
                  'text': 'Write a concise 2-sentence medical complaint note. Symptom: ${widget.symptom}, Duration: ${widget.duration}, Severity: ${widget.severity}.'
                }
              ]
            }
          ]
        }),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final aiText = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
        if (aiText != null && mounted) setState(() => _generatedText = aiText.trim());
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Review Your Complaint')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _row('Symptom:', widget.symptom),
                  const SizedBox(height: 10),
                  _row('Duration:', widget.duration),
                  const SizedBox(height: 10),
                  _row('Severity:', widget.severity),
                  const Divider(height: 28),
                  const Text('Generated Complaint', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 8),
                  Text(_generatedText, style: const TextStyle(color: Color(0xFF486581), height: 1.5)),
                ],
              ),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SendToDoctorScreen(
                      symptom: widget.symptom,
                      duration: widget.duration,
                      severity: widget.severity,
                      generatedText: _generatedText,
                    ),
                  ),
                ),
                child: const Text('Next', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String k, String v) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(k, style: const TextStyle(color: Color(0xFF627D98))),
        Text(v, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF102A43))),
      ],
    );
  }
}

// 13. SEND TO DOCTOR SCREEN
class SendToDoctorScreen extends StatefulWidget {
  final String symptom, duration, severity, generatedText;
  const SendToDoctorScreen({
    super.key,
    required this.symptom,
    required this.duration,
    required this.severity,
    required this.generatedText,
  });
  @override
  State<SendToDoctorScreen> createState() => _SendToDoctorScreenState();
}

class _SendToDoctorScreenState extends State<SendToDoctorScreen> {
  bool _sending = false;

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      await AppDataStore.submitComplaintToFirestore(
        symptom: widget.symptom,
        duration: widget.duration,
        severity: widget.severity,
        generatedText: widget.generatedText,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Complaint Sent to Doctor & Saved in Firestore!'), backgroundColor: kTealColor),
      );
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const PatientMainShell()), (r) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: kEmergencyRed));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Send to Doctor')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(),
            Container(
              padding: const EdgeInsets.all(28),
              decoration: const BoxDecoration(color: Color(0xFFE3F2FD), shape: BoxShape.circle),
              child: const Icon(Icons.send_rounded, size: 78, color: kBrightBlue),
            ),
            const SizedBox(height: 24),
            const Text(
              'Your complaint is ready\nto be sent to the doctor.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Color(0xFF334E68), height: 1.4),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _sending ? null : _send,
                child: Text(_sending ? 'Sending...' : 'Send to Doctor', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Edit', style: TextStyle(color: kBrightBlue, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

// 14. QUICK COMMUNICATION SCREEN
class QuickCommunicationScreen extends StatelessWidget {
  const QuickCommunicationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quick Communication')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(radius: 36, backgroundColor: kBrightBlue, child: Icon(Icons.more_horiz, color: Colors.white, size: 36)),
                SizedBox(width: 16),
                CircleAvatar(radius: 36, backgroundColor: Color(0xFFE3F2FD), child: Icon(Icons.medical_services, color: kBrightBlue, size: 36)),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Need to talk to a doctor\nright now?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Color(0xFF102A43)),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TextToSpeechScreen())),
                child: const Text('Call / Chat Now', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientMessagesScreen())),
              child: const Text('or send a message', style: TextStyle(color: kBrightBlue)),
            ),
          ],
        ),
      ),
    );
  }
}

// 15. EMERGENCY HELP SCREEN
class EmergencyHelpScreen extends StatelessWidget {
  const EmergencyHelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDECEA),
      appBar: AppBar(backgroundColor: const Color(0xFFFDECEA)),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 42,
              backgroundColor: kEmergencyRed.withOpacity(0.15),
              child: const Icon(Icons.notifications_active, size: 48, color: kEmergencyRed),
            ),
            const SizedBox(height: 18),
            const Text('Emergency Help', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: kEmergencyRed)),
            const SizedBox(height: 10),
            const Text(
              'If you are in a serious situation,\nplease seek immediate medical help.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF334E68), height: 1.4),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kEmergencyRed,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
onPressed: () async {
          await FirebaseFirestore.instance.collection('complaints').add({
            'patient_id': FirebaseAuth.instance.currentUser?.uid ?? '',
            'patient_email': FirebaseAuth.instance.currentUser?.email ?? '',
            'symptom': 'EMERGENCY ALERT (1122)',
            'duration': 'Immediate',
            'severity': 'Critical',
            'status': 'Emergency',
            'summary': 'Patient triggered urgent Emergency Help alert.',
            'is_viewed': false,
            'created_at': FieldValue.serverTimestamp(),
          });
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Emergency Alert Sent to Doctor & 1122!'),
              backgroundColor: kEmergencyRed,
            ),
          );
        },
                child: const Text('Call Emergency Services', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: BorderSide(color: Colors.grey.shade300),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('I am Safe', style: TextStyle(color: Color(0xFF102A43), fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
class SignCameraScreen extends StatefulWidget {
  const SignCameraScreen({super.key});
  @override
  State<SignCameraScreen> createState() => _SignCameraScreenState();
}


class _SignCameraScreenState extends State<SignCameraScreen> {
  CameraController? _controller;
  final FlutterTts _tts = FlutterTts();

  bool _isConversationRunning = false;
  bool _isDetecting = false;
  bool _isAudioEnabled = true;
  String? _workingModel;
  Timer? _videoLoopTimer;

  double _boxTop = 0.18;
  double _boxLeft = 0.18;
  double _boxWidth = 0.64;
  double _boxHeight = 0.64;

  String _status = 'Ready • Tap Start Live Video Conversation';
  String _englishText = 'Press the button below to start live sign conversation';
  String _urduText = 'Live ishaaron ki baat-cheet shuru karne ke liye button dabayein';
  final List _conversationHistory = [];

  @override
  void initState() {
    super.initState();
    _initCam();
    _initTts();
  }

  Future<void> _initCam() async {
    try {
      final cams = await availableCameras();
      if (cams.isNotEmpty) {
        final selectedCam = cams.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.front,
          orElse: () => cams.first,
        );
        _controller = CameraController(
          selectedCam,
          ResolutionPreset.medium,
          enableAudio: false,
        );
        await _controller!.initialize();
        if (mounted) setState(() {});
      } else {
        if (mounted) {
          setState(() => _status = 'Allow camera permission in Chrome');
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'Allow camera permission in Chrome');
      }
    }
  }

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.48);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
    } catch (_) {}
  }

  Future<void> _speakSentence(String text) async {
    if (!_isAudioEnabled || text.trim().isEmpty) return;
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {}
  }

void _toggleLiveConversation() {
    if (_isConversationRunning) {
      _videoLoopTimer?.cancel();
      _tts.stop();
      setState(() {
        _isConversationRunning = false;
        _status = 'Conversation Paused';
      });
    } else {
      _speakSentence('Live sign tracking started');

      setState(() {
        _isConversationRunning = true;
        _status = 'Connecting to AI...';
        _englishText = 'Watching your signs...';
        _urduText = 'Aap ke ishaare detect ho rahe hain...';
      });

      _analyzeLiveFrame();
      _videoLoopTimer = Timer.periodic(const Duration(seconds: 4), (_) {
        _analyzeLiveFrame();
      });
    }
  }

  Future<List<String>> _getAvailableModels(String cleanKey) async {
    final orderedModels = <String>[];

    if (_workingModel != null && _workingModel!.isNotEmpty) {
      orderedModels.add(_workingModel!);
    }

    try {
      final listUrl = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models?key=$cleanKey',
      );
      final res = await http.get(listUrl);
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final models = (decoded['models'] as List?) ?? [];
        final flashModels = <String>[];
        final otherModels = <String>[];

        for (final m in models) {
          final methods = (m['supportedGenerationMethods'] as List?) ?? [];
          final name = (m['name'] ?? '').toString().replaceFirst('models/', '');

          if (methods.contains('generateContent') &&
              !name.contains('tts') &&
              !name.contains('audio') &&
              !name.contains('image') &&
              !name.contains('thinking') &&
              !name.contains('embedding') &&
              !name.contains('aqa') &&
              !name.contains('veo') &&
              !name.contains('imagen')) {
            if (name.contains('flash')) {
              flashModels.add(name);
            } else if (name.contains('pro')) {
              otherModels.add(name);
            }
          }
        }

        for (final name in [...flashModels, ...otherModels]) {
          if (!orderedModels.contains(name)) {
            orderedModels.add(name);
          }
        }
      }
    } catch (_) {}

    const backups = [
      'gemini-2.5-flash',
      'gemini-2.5-flash-lite',
      'gemini-2.0-flash',
      'gemini-2.0-flash-lite',
    ];
    for (final b in backups) {
      if (!orderedModels.contains(b)) {
        orderedModels.add(b);
      }
    }

    return orderedModels;
  }

  Future<void> _analyzeLiveFrame() async {
    if (_controller == null ||
        !_controller!.value.isInitialized ||
        _isDetecting ||
        !_isConversationRunning) {
      return;
    }

    _isDetecting = true;

    try {
      final XFile photo = await _controller!.takePicture();
      final bytes = await photo.readAsBytes();
      final base64Image = base64Encode(bytes);
      final cleanKey = geminiApiKey.trim();
      final candidateModels = await _getAvailableModels(cleanKey);

      final recentContext = _conversationHistory
          .take(4)
          .map((item) => item['en'])
          .join(' -> ');

      final prompt = '''
You are the real-time AI Sign Language & Medical Gesture Interpreter for DeafCare Connect.
Analyze this live camera frame of a person communicating using hand signs, facial expressions, or body gestures.
Recent conversation context: "$recentContext"

Return ONLY a JSON object with this exact structure:
{
  "has_sign": true,
  "box": [0.15, 0.20, 0.85, 0.80],
  "english": "Sentence describing what the person is signing",
  "urdu": "Simple Roman Urdu translation"
}

Rules:
1. "box" must be [ymin, xmin, ymax, xmax] decimals between 0.05 and 0.95 tightly around the person's moving hand(s) and upper body so the box moves as they move left, right, up, or down.
2. If the person is not making a clear sign yet, set "has_sign": false, but STILL update "box" coordinates around the person in the frame!
''';

      final requestBody = jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt},
              {
                'inline_data': {
                  'mime_type': 'image/jpeg',
                  'data': base64Image,
                }
              }
            ]
          }
        ],
        'generationConfig': {
          'temperature': 0.2,
          'responseMimeType': 'application/json',
        },
      });

      bool success = false;
      String lastError = 'No available AI model responded';

      for (final modelName in candidateModels) {
        if (!mounted || !_isConversationRunning) break;

        final uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$modelName:generateContent?key=$cleanKey',
        );

        final response = await http.post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: requestBody,
        );

        if (!mounted) return;

        if (response.statusCode == 200) {
          _workingModel = modelName;
          final body = jsonDecode(response.body);
          String raw =
              body['candidates'][0]['content']['parts'][0]['text'] ?? '';
          raw = raw.replaceAll('```json', '').replaceAll('```', '').trim();

          final parsed = jsonDecode(raw);
          final bool hasSign = parsed['has_sign'] == true;
          final List<dynamic> box = parsed['box'] ?? [0.18, 0.18, 0.82, 0.82];

          setState(() {
            final double ymin = (box[0] as num).toDouble().clamp(0.05, 0.65);
            final double xmin = (box[1] as num).toDouble().clamp(0.05, 0.65);
            final double ymax =
                (box[2] as num).toDouble().clamp(ymin + 0.22, 0.95);
            final double xmax =
                (box[3] as num).toDouble().clamp(xmin + 0.22, 0.95);

            _boxTop = ymin;
            _boxLeft = xmin;
            _boxHeight = ymax - ymin;
            _boxWidth = xmax - xmin;

            if (hasSign) {
              final String newEn = (parsed['english'] ?? '').toString().trim();
              final String newUr = (parsed['urdu'] ?? '').toString().trim();

              _status = 'Sign Detected ($modelName)';

              if (newEn.isNotEmpty && newEn != _englishText) {
                _englishText = newEn;
                _urduText = newUr;
                _conversationHistory.insert(0, {'en': newEn, 'ur': newUr});
                _speakSentence(newEn);
              }
            } else {
              _status = 'Tracking Active ($modelName)';
            }
          });

          success = true;
          break;
        } else {
          try {
            final errBody = jsonDecode(response.body);
            lastError =
                '[$modelName] ${errBody['error']?['message'] ?? 'HTTP ${response.statusCode}'}';
          } catch (_) {
            lastError = '[$modelName] HTTP ${response.statusCode}';
          }

          if (response.statusCode == 429 ||
              response.statusCode == 404 ||
              response.statusCode == 503) {
            continue;
          } else {
            break;
          }
        }
      }

      if (!success && mounted && _isConversationRunning) {
        setState(() {
          _status = 'All AI Versions Busy';
          _englishText = lastError;
          _urduText = 'Thori der baad dubara koshish karein';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = 'Frame Error';
          _englishText = e.toString();
        });
      }
    } finally {
      _isDetecting = false;
    }
  }
  @override
  void dispose() {
    _videoLoopTimer?.cancel();
    _controller?.dispose();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isReady = _controller != null && _controller!.value.isInitialized;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Live Sign Conversation',
          style: TextStyle(
            color: Color(0xFF0F2942),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          if (_conversationHistory.isNotEmpty)
            IconButton(
              tooltip: 'Clear Conversation',
              icon: const Icon(Icons.delete_sweep, color: Colors.redAccent),
              onPressed: () {
                setState(() {
                  _conversationHistory.clear();
                  _englishText = 'Conversation cleared. Ready for new signs...';
                  _urduText = 'Nayi baat-cheet ke liye tayyar...';
                });
              },
            ),
          IconButton(
            tooltip: _isAudioEnabled ? 'Mute Voice' : 'Unmute Voice',
            icon: Icon(
              _isAudioEnabled ? Icons.volume_up : Icons.volume_off,
              color: _isAudioEnabled ? kTealColor : Colors.grey,
            ),
            onPressed: () {
              setState(() => _isAudioEnabled = !_isAudioEnabled);
              if (!_isAudioEnabled) _tts.stop();
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          children: [
            Expanded(
              flex: 5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: double.infinity,
                  color: Colors.black,
                  child: !isReady
                      ? Center(
                          child: Text(
                            _status,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final maxW = constraints.maxWidth;
                            final maxH = constraints.maxHeight;

                            return Stack(
                              children: [
                                Positioned.fill(
                                  child: CameraPreview(_controller!),
                                ),
                                if (_isConversationRunning)
                                  Positioned(
                                    top: 12,
                                    left: 12,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: Colors.red.shade600,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.fiber_manual_record,
                                              color: Colors.white, size: 12),
                                          SizedBox(width: 6),
                                          Text(
                                            'LIVE AI TRACKING',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                AnimatedPositioned(
                                  duration: const Duration(milliseconds: 450),
                                  curve: Curves.easeOutCubic,
                                  top: _boxTop * maxH,
                                  left: _boxLeft * maxW,
                                  width: _boxWidth * maxW,
                                  height: _boxHeight * maxH,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: _isConversationRunning
                                            ? const Color(0xFF00E676)
                                            : kTealColor,
                                        width: 3,
                                      ),
                                      borderRadius: BorderRadius.circular(16),
                                      color: const Color(0x1400E676),
                                    ),
                                    child: Align(
                                      alignment: Alignment.topLeft,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: kTealColor,
                                          borderRadius: const BorderRadius.only(
                                            topLeft: Radius.circular(12),
                                            bottomRight: Radius.circular(10),
                                          ),
                                        ),
                                        child: Text(
                                          _status,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFD0E2F2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'LIVE TEXT & VOICE OUTPUT',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: kPrimaryBlue,
                          letterSpacing: 0.6,
                        ),
                      ),
                      InkWell(
                        onTap: () => _speakSentence(_englishText),
                        child: Row(
                          children: [
                            Icon(Icons.volume_up, size: 18, color: kTealColor),
                            const SizedBox(width: 4),
                            Text(
                              'Speak Again',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: kTealColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _englishText,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F2942),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _urduText,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF4A6572),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (_conversationHistory.isNotEmpty)
              Expanded(
                flex: 2,
                child: ListView.builder(
                  itemCount: _conversationHistory.length,
                  itemBuilder: (context, index) {
                    final item = _conversationHistory[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F1FA),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item['en']}  (${item['ur']})',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF0F2942),
                              ),
                            ),
                          ),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: Icon(Icons.play_circle_fill,
                                color: kPrimaryBlue, size: 22),
                            onPressed: () => _speakSentence(item['en'] ?? ''),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isConversationRunning
                      ? Colors.red.shade600
                      : kPrimaryBlue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _toggleLiveConversation,
                icon: Icon(
                  _isConversationRunning ? Icons.stop_circle : Icons.videocam,
                  color: Colors.white,
                ),
                label: Text(
                  _isConversationRunning
                      ? 'Stop Live Conversation'
                      : 'Start Live Video Conversation',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 17. TEXT TO SPEECH SCREEN
class TextToSpeechScreen extends StatefulWidget {
  const TextToSpeechScreen({super.key});
  @override
  State<TextToSpeechScreen> createState() => _TextToSpeechScreenState();
}

class _TextToSpeechScreenState extends State<TextToSpeechScreen> {
  final _ctrl = TextEditingController(
    text: 'Please take your medicine and rest. If the pain increases, contact your doctor.',
  );
  final _tts = FlutterTts();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Text-to-Speech')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: TextField(
                controller: _ctrl,
                maxLines: 4,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, height: 1.5),
                decoration: const InputDecoration(border: InputBorder.none),
              ),
            ),
            const SizedBox(height: 36),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(icon: const Icon(Icons.skip_previous, size: 32, color: Color(0xFF102A43)), onPressed: () => _tts.stop()),
                const SizedBox(width: 20),
                GestureDetector(
                  onTap: () => _tts.speak(_ctrl.text),
                  child: const CircleAvatar(
                    radius: 34,
                    backgroundColor: kBrightBlue,
                    child: Icon(Icons.play_arrow, size: 38, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 20),
                IconButton(icon: const Icon(Icons.skip_next, size: 32, color: Color(0xFF102A43)), onPressed: () => _tts.speak(_ctrl.text)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// 18. PATIENT HISTORY & COMPLAINTS
class PatientHistoryScreen extends StatelessWidget {
  const PatientHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Complaints')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('complaints').orderBy('created_at', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('No complaints submitted yet.'));
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
           itemBuilder: (ctx, i) {
          final d = docs[i].data() as Map<String, dynamic>;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: ListTile(
              onTap: () {
                final details = (d['summary'] ?? d['description'] ?? d['notes'] ?? '').toString();
                showDialog(
                  context: ctx,
                  builder: (dialogCtx) => AlertDialog(
                    title: Text((d['symptom'] ?? 'Complaint Details').toString()),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Duration: ${d['duration'] ?? 'N/A'}'),
                        const SizedBox(height: 6),
                        Text('Severity: ${d['severity'] ?? 'N/A'}'),
                        const SizedBox(height: 6),
                        Text('Status: ${d['status'] ?? 'New'}'),
                        if (details.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text('Details:\n$details'),
                        ],
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () {
                          docs[i].reference.delete();
                          Navigator.pop(dialogCtx);
                        },
                        child: const Text('Delete', style: TextStyle(color: Colors.red)),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(dialogCtx),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                );
              },
              leading: const CircleAvatar(
                backgroundColor: kCardTint,
                child: Icon(Icons.description, color: Colors.teal),
              ),
              title: Text(
                (d['symptom'] ?? '').toString(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('${d['duration']} • ${d['severity']}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    (d['status'] ?? 'New').toString(),
                    style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.w600),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => docs[i].reference.delete(),
                  ),
                ],
              ),
            ), // ListTile
          ); // Container
        },
          );
        },
      ),
    );
  }
}

// 19. PATIENT MESSAGES / DOCTOR QUESTIONS
class PatientMessagesScreen extends StatelessWidget {
  const PatientMessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Doctor Questions')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('doctor_questions')
            .orderBy('sent_at', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('No questions from doctor yet.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final d = docs[i].data() as Map<String, dynamic>;
              final q = (d['question_text'] ?? '').toString();
              final cid = (d['complaint_id'] ?? '').toString();
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            q,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                            size: 22,
                          ),
                          onPressed: () async {
                            await docs[i].reference.delete();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Question deleted'),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kTealColor,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () async {
                            await AppDataStore.savePatientAnswer(
                              complaintId: cid,
                              question: q,
                              answer: 'Yes',
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Answer saved')),
                              );
                            }
                          },
                          child: const Text('Yes'),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            await AppDataStore.savePatientAnswer(
                              complaintId: cid,
                              question: q,
                              answer: 'No',
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Answer saved')),
                              );
                            }
                          },
                          child: const Text('No'),
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.edit_note, size: 18),
                          label: const Text('Type Answer'),
                          onPressed: () async {
                            final ctrl = TextEditingController();
                            final ans = await showDialog<String>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Type Your Answer'),
                                content: TextField(
                                  controller: ctrl,
                                  autofocus: true,
                                  decoration: const InputDecoration(
                                    hintText: 'e.g. Yesterday morning',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Cancel'),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: kTealColor,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () =>
                                        Navigator.pop(ctx, ctrl.text.trim()),
                                    child: const Text('Send'),
                                  ),
                                ],
                              ),
                            );
                            if (ans != null && ans.isNotEmpty) {
                              await AppDataStore.savePatientAnswer(
                                complaintId: cid,
                                question: q,
                                answer: ans,
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Answer sent: $ans'),
                                  ),
                                );
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
// 20. PATIENT PROFILE SCREEN
class PatientProfileScreen extends StatefulWidget {
  const PatientProfileScreen({super.key});

  @override
  State<PatientProfileScreen> createState() => _PatientProfileScreenState();
}

class _PatientProfileScreenState extends State<PatientProfileScreen> {
  String _name = AppDataStore.currentPatientName;
  String _phone = '+92 300 0000000';
  String _city = 'Islamabad';
  String _bloodGroup = 'O+';
  String _allergies = 'None';
  String _emergencyContact = '+92 300 1112233';
  double _voiceSpeed = 0.5;
  bool _visualAlerts = true;

  void _showMsg(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _openEditProfile() {
    final nameCtrl = TextEditingController(text: _name);
    final phoneCtrl = TextEditingController(text: _phone);
    final cityCtrl = TextEditingController(text: _city);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(labelText: 'Phone Number'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: cityCtrl,
                decoration: const InputDecoration(labelText: 'City'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final updatedName = nameCtrl.text.trim();
              if (updatedName.isNotEmpty) {
                setState(() {
                  _name = updatedName;
                  _phone = phoneCtrl.text.trim();
                  _city = cityCtrl.text.trim();
                });
                await FirebaseAuth.instance.currentUser?.updateDisplayName(updatedName);
              }
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              _showMsg('Profile updated successfully');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _openMedicalId() {
    final bloodCtrl = TextEditingController(text: _bloodGroup);
    final allergyCtrl = TextEditingController(text: _allergies);
    final emergencyCtrl = TextEditingController(text: _emergencyContact);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Medical & Emergency ID'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Blood Group: $_bloodGroup  |  Emergency: $_emergencyContact',
                  style: const TextStyle(color: kEmergencyRed, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bloodCtrl,
                decoration: const InputDecoration(labelText: 'Blood Group (e.g. O+, A+)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: allergyCtrl,
                decoration: const InputDecoration(labelText: 'Allergies / Medical Notes'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emergencyCtrl,
                decoration: const InputDecoration(labelText: 'Emergency Contact Number'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _bloodGroup = bloodCtrl.text.trim().isEmpty ? 'O+' : bloodCtrl.text.trim();
                _allergies = allergyCtrl.text.trim().isEmpty ? 'None' : allergyCtrl.text.trim();
                _emergencyContact = emergencyCtrl.text.trim();
              });
              Navigator.pop(ctx);
              _showMsg('Medical ID saved');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _openVisitHistory() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('My Visit Records & History'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.medical_services_outlined, color: kBrightBlue),
              title: const Text('General Checkup • Dr. Ahmed'),
              subtitle: Text('Patient: $_name'),
            ),
            const Divider(),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.sign_language, color: Color(0xFF0D9488)),
              title: Text('Live Sign Translation Session'),
              subtitle: Text('Subtitles + Audio Active'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openAccessibilitySettings() {
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Voice & Accessibility Settings'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Speaker Speed: ${_voiceSpeed.toStringAsFixed(1)}x'),
              Slider(
                value: _voiceSpeed,
                min: 0.2,
                max: 1.0,
                divisions: 8,
                onChanged: (val) {
                  setDialogState(() => _voiceSpeed = val);
                  setState(() {});
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Visual Flash Alerts'),
                value: _visualAlerts,
                onChanged: (val) {
                  setDialogState(() => _visualAlerts = val);
                  setState(() {});
                },
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _showMsg('Settings saved');
              },
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendPasswordReset() async {
    final email = AppDataStore.currentPatientEmail.trim();
    if (email.isEmpty) {
      _showMsg('No email found');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      _showMsg('Password reset link sent to $email');
    } catch (e) {
      _showMsg('Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const CircleAvatar(radius: 40, backgroundColor: kCardTint, child: Icon(Icons.person, size: 42, color: kBrightBlue)),
            const SizedBox(height: 12),
            Text(_name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            Text(AppDataStore.currentPatientEmail, style: const TextStyle(color: Color(0xFF627D98))),
            const SizedBox(height: 4),
            Text('$_city  •  Blood: $_bloodGroup', style: const TextStyle(fontSize: 13, color: kBrightBlue, fontWeight: FontWeight.w600)),
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.person_outline, color: kBrightBlue),
                    title: const Text('Edit Profile'),
                    subtitle: Text('$_phone • $_city'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openEditProfile,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.medical_information_outlined, color: kEmergencyRed),
                    title: const Text('Medical & Emergency ID'),
                    subtitle: Text('Blood: $_bloodGroup • $_emergencyContact'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openMedicalId,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.history, color: Color(0xFF0D9488)),
                    title: const Text('My Visit Records & History'),
                    subtitle: const Text('Consultations & sign logs'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openVisitHistory,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.record_voice_over_outlined, color: Color(0xFF7C3AED)),
                    title: const Text('Voice & Accessibility Settings'),
                    subtitle: Text('Speed: ${_voiceSpeed.toStringAsFixed(1)}x'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openAccessibilitySettings,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.lock_reset, color: Color(0xFFD97706)),
                    title: const Text('Change Password'),
                    subtitle: const Text('Send password reset email'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _sendPasswordReset,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.swap_horiz, color: kBrightBlue),
                    title: const Text('Switch to Doctor Portal'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const RoleSelectionScreen()), (r) => false),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.logout, color: kEmergencyRed),
                    title: const Text('Logout'),
                    onTap: () async {
                      await FirebaseAuth.instance.signOut();
                      if (!context.mounted) return;
                      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const RoleSelectionScreen()), (r) => false);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 21. DOCTOR LOGIN SCREEN
class DoctorLoginScreen extends StatefulWidget {
  const DoctorLoginScreen({super.key});
  @override
  State<DoctorLoginScreen> createState() => _DoctorLoginScreenState();
}

class _DoctorLoginScreenState extends State<DoctorLoginScreen> {
  final _emailCtrl = TextEditingController(text: 'doctor@deafcare.com');
  final _passCtrl = TextEditingController(text: '123456');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, title: const Text('Doctor Login')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircleAvatar(radius: 38, backgroundColor: Color(0xFFE3F2FD), child: Icon(Icons.medical_services, size: 40, color: kBrightBlue)),
            const SizedBox(height: 24),
            TextField(
              controller: _emailCtrl,
              decoration: InputDecoration(
                hintText: 'Email',
                prefixIcon: const Icon(Icons.person_outline),
                filled: true,
                fillColor: kSoftBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _passCtrl,
              obscureText: true,
              decoration: InputDecoration(
                hintText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                filled: true,
                fillColor: kSoftBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () async {
            final email = _emailCtrl.text.trim();
            final password = _passCtrl.text.trim();
            if (email.isEmpty || password.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Please enter both email and password'),
                ),
              );
              return;
            }
            try {
              await FirebaseAuth.instance.signInWithEmailAndPassword(
                email: email,
                password: password,
              );
              await AppDataStore.saveUserProfile(
                role: 'doctor',
                name: AppDataStore.currentDoctorName,
                email: email,
              );
              if (context.mounted) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const DoctorMainShell()),
                );
              }
            } on FirebaseAuthException catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(e.message ?? 'Invalid email or password'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }
          },
                    child: const Text('Log In', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(height: 12),
               TextButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
              );
            },
            child: const Text('Forgot Password?', style: TextStyle(color: kBrightBlue, fontSize: 13)),
          ),
        ],
      ), // Column
    ), // Padding
  ); // Scaffold
  }
}

// 22. DOCTOR MAIN SHELL
class DoctorMainShell extends StatefulWidget {
  const DoctorMainShell({super.key});
  @override
  State<DoctorMainShell> createState() => _DoctorMainShellState();
}

class _DoctorMainShellState extends State<DoctorMainShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = const [
      DoctorDashboardScreen(),
      DoctorPatientsListScreen(),
      DoctorPatientAnswersScreen(),
      DoctorProfileScreen(),
    ];
    return Scaffold(
      body: pages[_tab],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        selectedItemColor: kBrightBlue,
        unselectedItemColor: const Color(0xFF627D98),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        onTap: (i) => setState(() => _tab = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.people_outline), activeIcon: Icon(Icons.people), label: 'Patients'),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), activeIcon: Icon(Icons.chat_bubble), label: 'Messages'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), activeIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

// 23. DOCTOR DASHBOARD
class DoctorDashboardScreen extends StatelessWidget {
  const DoctorDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kSoftBg,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(22, 48, 22, 26),
            decoration: const BoxDecoration(
              color: kBrightBlue,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hello, ${AppDataStore.currentDoctorName}',
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text('Manage your patients', style: TextStyle(color: Colors.white70, fontSize: 14)),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('complaints').snapshots(),
              builder: (context, snapshot) {
                final count = snapshot.hasData
                ? snapshot.data!.docs.where((d) => (d.data() as Map<String, dynamic>)['is_viewed'] != true).length
                : 0;
                return GridView.count(
                  padding: const EdgeInsets.all(20),
                  crossAxisCount: 2,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 1.15,
                  children: [
                    _docTile(
                      context,
                      title: 'New Complaints',
                      icon: Icons.assignment_late_outlined,
                      color: kBrightBlue,
                      badge: count > 0 ? '$count' : null,
                      onTap: () async {
                if (snapshot.hasData) {
                  for (final doc in snapshot.data!.docs) {
                    await doc.reference.update({'is_viewed': true});
                  }
                }
                if (!context.mounted) return; Navigator.push(context, MaterialPageRoute(builder: (_) => const DoctorPatientsListScreen()));

                      }
                    ),
                    _docTile(
                      context,
                      title: 'My Patients',
                      icon: Icons.people,
                      color: kBrightBlue,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DoctorPatientsListScreen())),
                    ),
                    _docTile(
                      context,
                      title: 'Questions',
                      icon: Icons.chat_bubble,
                      color: kTealColor,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PredefinedQuestionsScreen(complaintId: '', symptom: 'General')),
                      ),
                    ),
                    _docTile(
                      context,
                      title: 'Profile',
                      icon: Icons.person,
                      color: kBrightBlue,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DoctorProfileScreen())),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _docTile(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color color,
    String? badge,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 34, color: color),
                if (badge != null)
                  Positioned(
                    right: -8,
                    top: -6,
                    child: CircleAvatar(
                      radius: 10,
                      backgroundColor: kEmergencyRed,
                      child: Text(badge, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Color(0xFF102A43))),
          ],
        ),
      ),
    );
  }
}

// 24. DOCTOR PATIENTS / COMPLAINTS LIST
class DoctorPatientsListScreen extends StatelessWidget {
  const DoctorPatientsListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Patient Signs & Symptoms')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('complaints').orderBy('created_at', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('No patient complaints yet.'));
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final data = docs[i].data() as Map<String, dynamic>;
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: kCardTint, child: Icon(Icons.person, color: kBrightBlue)),
                  title: Text('${data['patient_name'] ?? 'Patient'} • ${data['symptom'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${data['duration']} • ${data['severity']}'),
                  trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => docs[i].reference.delete(),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PatientComplaintDetailScreen(complaintId: docs[i].id, data: data),
                    ),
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

// 25. PATIENT COMPLAINT DETAIL SCREEN
class PatientComplaintDetailScreen extends StatelessWidget {
  final String complaintId;
  final Map<String, dynamic> data;
  const PatientComplaintDetailScreen({super.key, required this.complaintId, required this.data});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Patient Complaint')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(radius: 24, backgroundColor: kCardTint, child: Icon(Icons.person, color: kBrightBlue)),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text((data['patient_name'] ?? 'Patient').toString(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          Text('Age ${data['patient_age'] ?? '23'} • ${data['patient_gender'] ?? 'Male'}', style: const TextStyle(color: Color(0xFF627D98), fontSize: 13)),
                        ],
                      ),
                    ],
                  ),
                  const Divider(height: 28),
                  const Text('Complaint Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 12),
                  _detailRow('Symptom:', (data['symptom'] ?? '').toString()),
                  const SizedBox(height: 8),
                  _detailRow('Duration:', (data['duration'] ?? '').toString()),
                  const SizedBox(height: 8),
                  _detailRow('Severity:', (data['severity'] ?? '').toString()),
                  const SizedBox(height: 12),
                  Text((data['generated_text'] ?? '').toString(), style: const TextStyle(color: Color(0xFF486581), fontSize: 13)),
                ],
              ),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PredefinedQuestionsScreen(
                      complaintId: complaintId,
                      symptom: (data['symptom'] ?? '').toString(),
                    ),
                  ),
                ),
                child: const Text('Send Pre-defined Questions', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => VisitRecordScreen(
                      complaintId: complaintId,
                      patientName: (data['patient_name'] ?? 'Patient').toString(),
                      symptom: (data['symptom'] ?? '').toString(),
                      duration: (data['duration'] ?? '').toString(),
                      severity: (data['severity'] ?? '').toString(),
                    ),
                  ),
                ),
                child: const Text('Create Visit Record'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String k, String v) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(k, style: const TextStyle(color: Color(0xFF627D98))),
        Text(v, style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }
}

// 26. PRE-DEFINED QUESTIONS SCREEN
class PredefinedQuestionsScreen extends StatefulWidget {
  final String complaintId, symptom;
  const PredefinedQuestionsScreen({super.key, required this.complaintId, required this.symptom});
  @override
  State<PredefinedQuestionsScreen> createState() => _PredefinedQuestionsScreenState();
}

class _PredefinedQuestionsScreenState extends State<PredefinedQuestionsScreen> {
  final _customCtrl = TextEditingController();
  final Map<String, bool> _questions = {
    'When did the symptoms start?': true,
    'Is the pain constant?': true,
    'Do you have fever?': true,
    'Any other symptoms?': true,
    'Are you taking any medicine?': false,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pre-defined Questions')),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                children: [
                  ..._questions.keys.map((q) => Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                        child: CheckboxListTile(
                          activeColor: kBrightBlue,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(q, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                          value: _questions[q],
                          onChanged: (v) => setState(() => _questions[q] = v!),
                        ),
                      )),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _customCtrl,
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () async {
                  final list = _questions.entries.where((e) => e.value).map((e) => e.key).toList();
                  if (_customCtrl.text.trim().isNotEmpty) list.add(_customCtrl.text.trim());
                  await AppDataStore.sendDoctorQuestions(
                    complaintId: widget.complaintId,
                    symptom: widget.symptom,
                    questions: list,
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Questions sent to Patient!')));
                    Navigator.pop(context);
                  }
                },
                child: const Text('Send to Patient', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 27. PATIENT ANSWERS SCREEN (With Audio Player Bar)
class DoctorPatientAnswersScreen extends StatelessWidget {
  const DoctorPatientAnswersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tts = FlutterTts();
    return Scaffold(
      appBar: AppBar(title: const Text('Patient Answers')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('patient_answers').orderBy('answered_at', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('No patient answers yet.'));
          return ListView.builder(
            padding: const EdgeInsets.all(18),
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final d = docs[i].data() as Map<String, dynamic>;
              final ans = (d['answer_text'] ?? '').toString();
              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: kCardTint, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Q: ${d['question_text'] ?? ''}', style: const TextStyle(fontSize: 12, color: Color(0xFF627D98))),
                    const SizedBox(height: 6),
                    Text(ans, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF102A43))),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => tts.speak(ans),
                          child: const CircleAvatar(
                            radius: 18,
                            backgroundColor: kBrightBlue,
                            child: Icon(Icons.play_arrow, color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: LinearProgressIndicator(
                            value: 0.35,
                            backgroundColor: Colors.white,
                            color: kBrightBlue,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text('00:12', style: TextStyle(fontSize: 12, color: Color(0xFF627D98))),
                        IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 22),
                  onPressed: () async {
                    await docs[i].reference.delete();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Answer deleted')),
                      );
                    }
                  },
                ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// 28. VISIT RECORD SCREEN
class VisitRecordScreen extends StatefulWidget {
  final String complaintId, patientName, symptom, duration, severity;
  const VisitRecordScreen({
    super.key,
    required this.complaintId,
    required this.patientName,
    required this.symptom,
    required this.duration,
    required this.severity,
  });
  @override
  State<VisitRecordScreen> createState() => _VisitRecordScreenState();
}

class _VisitRecordScreenState extends State<VisitRecordScreen> {
  final _diagCtrl = TextEditingController();
  final _prescCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Visit Record')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.patientName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Divider(height: 24),
                  const Text('Summary', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('Symptoms: ${widget.symptom}'),
                  Text('Duration: ${widget.duration}'),
                  Text('Severity: ${widget.severity}'),
                  Text('Doctor: ${AppDataStore.currentDoctorName}'),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _diagCtrl,
                    decoration: InputDecoration(
                      hintText: 'Enter Diagnosis...',
                      filled: true,
                      fillColor: kSoftBg,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _prescCtrl,
                    decoration: InputDecoration(
                      hintText: 'Enter Prescription / Notes...',
                      filled: true,
                      fillColor: kSoftBg,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () async {
                  await AppDataStore.saveVisitRecord(
                    complaintId: widget.complaintId,
                    patientName: widget.patientName,
                    symptom: widget.symptom,
                    duration: widget.duration,
                    severity: widget.severity,
                    diagnosis: _diagCtrl.text,
                    prescription: _prescCtrl.text,
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Visit Record Saved!')));
                    Navigator.pop(context);
                  }
                },
                child: const Text('Save Visit Record', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 29. DOCTOR PROFILE SCREEN
class DoctorProfileScreen extends StatefulWidget {
  const DoctorProfileScreen({super.key});
  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Doctor Profile')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              children: [
                const CircleAvatar(radius: 30, backgroundColor: kCardTint, child: Icon(Icons.medical_services, color: kBrightBlue, size: 30)),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppDataStore.currentDoctorName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    Text(AppDataStore.currentDoctorSpecialization, style: const TextStyle(color: Color(0xFF627D98))),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  ListTile(
                leading: const Icon(Icons.person, color: kBrightBlue),
                title: const Text('My Profile'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('My Profile')),
                      body: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CircleAvatar(
                                radius: 36,
                                backgroundColor: kCardTint,
                                child: Icon(
                                  Icons.medical_services,
                                  size: 36,
                                  color: kBrightBlue,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                AppDataStore.currentDoctorName,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                AppDataStore.currentDoctorSpecialization,
                                style: const TextStyle(color: Colors.grey),
                              ),
                              const Divider(height: 28),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.email_outlined, color: kBrightBlue),
                                title: const Text('Email'),
                                subtitle: Text(
                                  FirebaseAuth.instance.currentUser?.email ?? 'doctor@deafcare.com',
                                ),
                              ),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.check_circle_outline, color: kTealColor),
                                title: const Text('Status'),
                                subtitle: Text(
                                  AppDataStore.doctorAvailable ? 'Available for Patients' : 'Unavailable',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.event_available, color: kBrightBlue),
                    title: const Text('Availability'),
                    value: AppDataStore.doctorAvailable,
                    onChanged: (v) => setState(() => AppDataStore.doctorAvailable = v),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.account_tree, color: kBrightBlue),
                    title: const Text('Database & Workflow'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SystemArchitectureScreen())),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.logout, color: kEmergencyRed),
                    title: const Text('Logout'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                await FirebaseAuth.instance.signOut();
                if (!context.mounted) return; Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const RoleSelectionScreen()), (r) => false);
              
                    },
                  ),
                ],
              ),
), // Container
          ],
        ), // Column
      ), // Padding
    ); // Scaffold
  }
}

// 30. DATABASE STRUCTURE & COMPLETE WORKFLOW
class SystemArchitectureScreen extends StatelessWidget {
  const SystemArchitectureScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final List<Map<String, String>> entities = [
      {'title': 'User', 'fields': '(id, name, email, role)'},
      {'title': 'Patient', 'fields': '(id, user_id, profile)'},
      {'title': 'Doctor', 'fields': '(id, user_id, profile)'},
      {'title': 'Signs/Symptoms', 'fields': '(id, name, description)'},
      {'title': 'Complaint', 'fields': '(id, patient_id, details)'},
      {'title': 'Doctor Questions', 'fields': '(id, question_text)'},
      {'title': 'Patient Answers', 'fields': '(id, visit_id, answer)'},
      {'title': 'Visit Record', 'fields': '(id, patient_id, doctor_id)'},
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Database Structure')),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: entities.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.85,
        ),
        itemBuilder: (_, i) => Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: kCardTint, borderRadius: BorderRadius.circular(14)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(entities[i]['title']!, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF102A43))),
              const SizedBox(height: 4),
              Text(
                entities[i]['fields']!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: kBrightBlue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
// FORGOT PASSWORD SCREEN
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final TextEditingController _emailController = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendResetEmail() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid email address')),
      );
      return;
    }

    setState(() => _isSending = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Firebase password reset link sent! Check your email.'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Could not send reset email'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 20),
            const Icon(Icons.lock_reset, size: 80, color: kBrightBlue),
            const SizedBox(height: 16),
            const Text(
              'Forgot Your Password?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter your registered Firebase email to receive a password reset link.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 14),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Email Address',
                prefixIcon: const Icon(Icons.email_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBrightBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _isSending ? null : _sendResetEmail,
                child: Text(
                  _isSending ? 'Sending...' : 'Send Reset Link',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}