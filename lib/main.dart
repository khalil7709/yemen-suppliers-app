import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: "AIzaSyAWwwSmlgsYE0QiEaBtNf0S53tO4jE2eTA",
      authDomain: "yamen-papa.firebaseapp.com",
      projectId: "yamen-papa",
      storageBucket: "yamen-papa.firebasestorage.app",
      messagingSenderId: "924466904394",
      appId: "1:924466904394:web:043ddc2ace3230048ad5b3",
    ),
  );
  runApp(const ShoplyApp());
}

final FirebaseAuth auth = FirebaseAuth.instance;
final FirebaseFirestore db = FirebaseFirestore.instance;
const String cloudName = 'xdjz61tm';
const String uploadPreset = 'shoply';
const String annualFeeText = 'قيمة الاشتراك السنوي: (سيتم تحديدها)';
const String transferDetailsText = 'بيانات التحويل: (سيتم إضافتها)';

Future<String?> uploadImageToCloudinary() async {
  final ImagePicker picker = ImagePicker();
  final XFile? image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 70, maxWidth: 1600);
  if (image == null) return null;
  final bytes = await image.readAsBytes();
  final base64Image = base64Encode(bytes);
  final url = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');
  final response = await http.post(url, body: {'file': 'data:image/jpeg;base64,$base64Image', 'upload_preset': uploadPreset});
  final data = jsonDecode(response.body);
  if (data['secure_url'] == null) throw Exception('فشل رفع الصورة');
  return data['secure_url'].toString();
}

class ShoplyApp extends StatelessWidget {
  const ShoplyApp({super.key});
  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF0F766E);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: MaterialApp(
        title: 'Shoply | شوبلي',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          primaryColor: primaryColor,
          scaffoldBackgroundColor: const Color(0xFFF3F5F8),
          colorScheme: ColorScheme.fromSeed(seedColor: primaryColor, primary: primaryColor),
          appBarTheme: const AppBarTheme(backgroundColor: primaryColor, foregroundColor: Colors.white, elevation: 0),
        ),
        home: const MainShellScreen(),
      ),
    );
  }
}

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});
  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _currentIndex = 0;
  String _searchQuery = '';
  final String _currency = 'YER';
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _rfqs = [];
  List<Map<String, dynamic>> _reviewSuppliers = [];
  List<Map<String, dynamic>> _myDeals = [];
  // تعديل جديد: الإعلانات
  List<Map<String, dynamic>> _ads = [];
  int _adsIndex = 0;
  Timer? _adsTimer;
  Map<String, dynamic> _profile = {};
  Map<String, dynamic> _supplier = {};
  bool _hasSupplier = false;
  bool _loading = true;
  final List<String> _fixedCategories = ['مواد غذائية', 'ملابس', 'إلكترونيات', 'مواد بناء', 'أدوات منزلية', 'عطور وتجميل', 'قطع غيار', 'أدوات مكتبية'];
  String get _supplierStatus => (_supplier['status'] ?? 'pending').toString();

  @override
  void initState() { super.initState(); _loadAllData(); _startAdsTimer(); }
  @override
  void dispose() { _adsTimer?.cancel(); super.dispose(); }

  // تعديل جديد: مؤقت الإعلانات كل 7 ثواني
  void _startAdsTimer() {
    _adsTimer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (_ads.isNotEmpty && mounted) setState(() => _adsIndex = (_adsIndex + 1) % _ads.length);
    });
  }

  Future<void> _loadAllData() async {
    setState(() => _loading = true);
    try {
      final prodsSnap = await db.collection('products').get();
      final rfqsSnap = await db.collection('rfq_requests').where('status', isEqualTo: 'open').get();
      // تعديل جديد: جلب الإعلانات النشطة فقط
      final adsSnap = await db.collection('ads').where('is_active', isEqualTo: true).get();
      final products = prodsSnap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
      final rfqs = rfqsSnap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
      final ads = adsSnap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
      Map<String, dynamic> profile = {}; Map<String, dynamic> supplier = {}; bool hasSupplier = false;
      List<Map<String, dynamic>> reviewSuppliers = []; List<Map<String, dynamic>> myDeals = [];
      final user = auth.currentUser;
      if (user != null) {
        final profDoc = await db.collection('profiles').doc(user.uid).get();
        final supQuery = await db.collection('suppliers').where('user_id', isEqualTo: user.uid).get();
        profile = profDoc.exists ? profDoc.data()! : {};
        if (supQuery.docs.isNotEmpty) { supplier = {'id': supQuery.docs.first.id, ...supQuery.docs.first.data()}; hasSupplier = true; }
        if (profile['role'] == 'admin') {
          final reviewSnap = await db.collection('suppliers').where('status', isEqualTo: 'under_review').get();
          reviewSuppliers = reviewSnap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
        }
        final dealsSnap = await db.collection('escrow_deals').where('buyer_id', isEqualTo: user.uid).get();
        myDeals = dealsSnap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
      }
      if (!mounted) return;
     
