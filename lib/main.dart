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
      setState(() { _products = products; _rfqs = rfqs; _ads = ads; _profile = profile; _supplier = supplier; _hasSupplier = hasSupplier; _reviewSuppliers = reviewSuppliers; _myDeals = myDeals; });
    } catch (e) { _toast('تعذر تحميل البيانات: $e'); } finally { if (mounted) setState(() => _loading = false); }
  }

  void _toast(String msg) { if (!mounted) return; ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg))); }
  String _fmtPrice(dynamic amount, String? curr) { final c = curr ?? _currency; final sym = c == 'USD' ? '\$' : c == 'SAR' ? 'ر.س' : 'ر.ي'; return '${amount ?? 0} $sym'; }

  @override
  Widget build(BuildContext context) {
    final approvedProducts = _products.where((p) => p['moderation_status'] == 'approved').toList();
    final filteredProducts = approvedProducts.where((p) { final q = _searchQuery.toLowerCase(); final title = (p['title'] ?? '').toString().toLowerCase(); return q.isEmpty || title.contains(q); }).toList();
    final screens = [_buildHomeTab(filteredProducts), _buildCategoriesTab(), _buildRfqTab(), _buildEscrowTab(), _buildAccountTab()];
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [CircleAvatar(backgroundColor: Colors.white, child: Text('S', style: TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.bold))), SizedBox(width: 8), Text('شوبلي | Shoply', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))]),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAllData)],
      ),
      body: _loading ? const Center(child: CircularProgressIndicator()) : screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(currentIndex: _currentIndex, type: BottomNavigationBarType.fixed, selectedItemColor: const Color(0xFF0F766E), unselectedItemColor: Colors.grey, onTap: (i) => setState(() => _currentIndex = i), items: const [BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'), BottomNavigationBarItem(icon: Icon(Icons.grid_view), label: 'الأقسام'), BottomNavigationBarItem(icon: Icon(Icons.request_quote), label: 'RFQ'), BottomNavigationBarItem(icon: Icon(Icons.shield), label: 'الضمان'), BottomNavigationBarItem(icon: Icon(Icons.person), label: 'حسابي')]),
    );
  }

  // تعديل جديد: شريط الإعلانات فوق صفحة المنتجات
  Widget _buildAdsBanner() {
    if (_ads.isEmpty) return const SizedBox.shrink();
    final ad = _ads[_adsIndex];
    return GestureDetector(
      onTap: () {
        final prod = _products.firstWhere((p) => p['id'] == ad['product_id'], orElse: () => {});
        if (prod.isNotEmpty) _openSupplierProfile(prod['supplier_id'] ?? '', prod['company_name'] ?? '');
      },
      child: Container(
        height: 90, margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF0F766E), Color(0xFF14B8A6)]), borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 10, offset: const Offset(0, 4))]),
        child: Row(children: [
          ClipRRect(borderRadius: const BorderRadius.horizontal(right: Radius.circular(16)), child: ad['image_url'] != null ? Image.network(ad['image_url'], width: 110, height: 90, fit: BoxFit.cover) : Container(width: 110, color: Colors.white24, child: const Icon(Icons.campaign, color: Colors.white, size: 40))),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: Colors.amber, borderRadius: BorderRadius.circular(20)), child: const Text('إعلان مميز', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold))), const SizedBox(height: 4), Text(ad['title'] ?? 'عرض مميز', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15), Text('اضغط لعرض متجر المورد', style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 12))])),
          const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 16), const SizedBox(width: 10),
        ]),
      ),
    );
  }

  Widget _buildHomeTab(List<Map<String, dynamic>> homeItems) {
    return ListView(padding: const EdgeInsets.all(12), children: [
      TextField(decoration: InputDecoration(hintText: 'ابحث عن منتج...', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)), onChanged: (v) => setState(() => _searchQuery = v.trim())),
      const SizedBox(height: 14),
      _buildAdsBanner(),
      const Text('عروض الجملة المعتمدة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF0F766E))),
      const SizedBox(height: 12),
      if (homeItems.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('لا توجد منتجات معتمدة حالياً.')))
      else GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.72), itemCount: homeItems.length, itemBuilder: (context, index) => _buildProductCard(homeItems[index])),
    ]);
  }

  // تعديل جديد: بطاقة منتج أنيقة - الضغط يودي لصفحة المورد
  Widget _buildProductCard(Map<String, dynamic> p) {
    return GestureDetector(
      onTap: () => _openSupplierProfile(p['supplier_id'] ?? '', p['company_name'] ?? ''),
      child: Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 12, offset: const Offset(0, 4))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(18)), child: p['image_url'] != null && p['image_url'] != '' ? Image.network(p['image_url'], width: double.infinity, fit: BoxFit.cover) : Container(color: const Color(0xFFE0F2F1), child: const Center(child: Icon(Icons.image, size: 50, color: Color(0xFF0F766E)))))),
          Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Row(children: [const Icon(Icons.store, size: 13, color: Colors.grey), const SizedBox(width: 3), Expanded(child: Text(p['company_name'] ?? 'متجر', style: TextStyle(color: Colors.grey[600], fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis))]),
            const SizedBox(height: 6),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFE0F2F1), borderRadius: BorderRadius.circular(8)), child: Text(_fmtPrice(p['base_price'], p['currency']), style: const TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.bold, fontSize: 15))),
            const SizedBox(height: 4),
            Text('أقل طلب: ${p['moq']}  •  اضغط لعرض المتجر', style: TextStyle(color: Colors.grey[500], fontSize: 10)),
          ])),
        ]),
      ),
    );
  }

  // تعديل جديد: صفحة بروفايل المورد كاملة
  void _openSupplierProfile(String supplierId, String companyName) async {
    if (supplierId.isEmpty) return;
    final supDoc = await db.collection('suppliers').doc(supplierId).get();
    final supData = supDoc.exists ? supDoc.data()! : <String, dynamic>{};
    final prods = _products.where((p) => p['supplier_id'] == supplierId && p['moderation_status'] == 'approved').toList();
    if (!mounted) return;
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (_) => DraggableScrollableSheet(initialChildSize: 0.9, builder: (_, ctrl) => Container(decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))), child: ListView(controller: ctrl, padding: const EdgeInsets.all(16), children: [
      Center(child: Container(width: 50, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)))),
      const SizedBox(height: 16),
      Row(children: [CircleAvatar(radius: 32, backgroundColor: const Color(0xFF0F766E), child: Text((companyName.isNotEmpty ? companyName[0] : 'S'), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold))), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(companyName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)), const SizedBox(height: 2), Row(children: [const Icon(Icons.verified, color: Colors.green, size: 16), const SizedBox(width: 4), const Text('مورد موثق', style: TextStyle(color: Colors.green, fontSize: 12))])]))]),
      const SizedBox(height: 12),
      Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFF3F5F8), borderRadius: BorderRadius.circular(12)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('📍 المحل: ${supData['shop_name'] ?? companyName}'), const SizedBox(height: 4), Text('📍 العنوان: جوار ${supData['neighborhood'] ?? ''} - شارع ${supData['street'] ?? ''}'), const SizedBox(height: 4), Text('📞 رقم التواصل: ${supData['phone'] ?? 'غير متوفر')} ])),
      const SizedBox(height: 12),
      if ((supData['phone'] ?? '').toString().isNotEmpty) SizedBox(width: double.infinity, child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF25D366), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), onPressed: () async { final uri = Uri.parse('https://wa.me/${supData['phone'].toString().replaceAll(RegExp(r'[^0-9]'), '')}'); if (await canLaunchUrl(uri)) launchUrl(uri, mode: LaunchMode.externalApplication); }, icon: const Icon(Icons.chat), label: const Text('تواصل واتساب'))),
      const SizedBox(height: 16),
      Text('منتجات ${companyName} (${prods.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      const SizedBox(height: 10),
      if (prods.isEmpty) const Text('لا توجد منتجات بعد')
      else GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 0.75), itemCount: prods.length, itemBuilder: (_, i) { final p = prods[i]; return GestureDetector(onTap: () { Navigator.pop(context); _openProductDetails(p); }, child: _buildProductCard(p)); }),
    ]))))));
  }

  void _openProductDetails(Map<String, dynamic> p) {
    showModalBottomSheet(context: context, builder: (sheetCtx) => Padding(padding: const EdgeInsets.all(16), child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [if (p['image_url'] != null && p['image_url'] != '') ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(p['image_url'], height: 200, fit: BoxFit.contain)), const SizedBox(height: 12), Text(p['title'] ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0F766E))), const SizedBox(height: 8), Text('السعر: ${_fmtPrice(p['base_price'], p['currency'])}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), Text('أقل كمية: ${p['moq']}'), Text('المورد: ${p['company_name'] ?? ''}'), const SizedBox(height: 12), const Text('الوصف:', style: TextStyle(fontWeight: FontWeight.bold)), Text(p['description'] ?? 'لا يوجد وصف'), const SizedBox(height: 16), ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)), icon: const Icon(Icons.shopping_cart), label: const Text('فتح صفقة ضمان'), onPressed: () { Navigator.pop(sheetCtx); _openCreateEscrowDialog(p); }), const SizedBox(height: 8), OutlinedButton.icon(onPressed: () { Navigator.pop(sheetCtx); _openSupplierProfile(p['supplier_id'] ?? '', p['company_name'] ?? ''); }, icon: const Icon(Icons.store), label: const Text('عرض متجر المورد'))]))));
  }

  Widget _buildCategoriesTab() {
    return ListView(padding: const EdgeInsets.all(12), children: [for (final cat in _fixedCategories) Card(child: ListTile(title: Text(cat, style: const TextStyle(fontWeight: FontWeight.bold)), trailing: const Icon(Icons.arrow_forward_ios, size: 16), onTap: () { final filtered = _products.where((p) => p['category'] == cat && p['moderation_status'] == 'approved').toList(); showModalBottomSheet(context: context, builder: (_) => ListView(padding: const EdgeInsets.all(12), children: filtered.isEmpty ? [const Center(child: Text('لا توجد منتجات في هذا القسم'))] : filtered.map((p) => SizedBox(height: 280, child: _buildProductCard(p))).toList())); }))]);
  }

  Widget _buildRfqTab() {
    final canOffer = _hasSupplier && _supplierStatus == 'approved';
    return ListView(padding: const EdgeInsets.all(12), children: [Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('طلبات التسعير (RFQ)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white), onPressed: _openCreateRfqDialog, child: const Text('+ طلب جديد'))]), const SizedBox(height: 12), if (_rfqs.isEmpty) const Center(child: Text('لا توجد طلبات حالياً.')) else for (final r in _rfqs) Card(child: ListTile(title: Text(r['title'] ?? ''), subtitle: Text('الكمية: ${r['quantity']}'), trailing: canOffer ? TextButton(onPressed: () => _openRfqOfferDialog(r['id']), child: const Text('تقديم عرض')) : null))]);
  }

  void _openCreateRfqDialog() {
    final user = auth.currentUser; if (user == null) return _toast('سجل الدخول أولاً');
    final titleCtrl = TextEditingController(); final qtyCtrl = TextEditingController();
    showDialog(context: context, builder: (ctx) => AlertDialog(title: const Text('نشر طلب تسعير'), content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'المنتج المطلوب')), TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الكمية'))]), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')), ElevatedButton(onPressed: () async { if (titleCtrl.text.trim().isEmpty) { _toast('اكتب اسم المنتج المطلوب'); return; } try { await db.collection('rfq_requests').add({'buyer_id': user.uid, 'title': titleCtrl.text.trim(), 'quantity': int.tryParse(qtyCtrl.text) ?? 1, 'status': 'open'}); if (ctx.mounted) Navigator.pop(ctx); _loadAllData(); } catch (e) { _toast('تعذر نشر الطلب: $e'); } }, child: const Text('نشر'))]));
  }
  void _openRfqOfferDialog(String rfqId) {
    final priceCtrl = TextEditingController();
    showDialog(context: context, builder: (ctx) => AlertDialog(title: const Text('تقديم عرض سعر'), content: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر الوحدة')), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')), ElevatedButton(onPressed: () async { try { await db.collection('rfq_offers').add({'rfq_id': rfqId, 'supplier_id': _supplier['id'], 'unit_price': double.tryParse(priceCtrl.text) ?? 0}); if (ctx.mounted) Navigator.pop(ctx); _toast('تم تقديم العرض'); } catch (e) { _toast('تعذر تقديم العرض: $e'); } }, child: const Text('إرسال'))]));
  }

  // تعديل جديد: تبويب الضمان + توثيق المشتري برفع الإيصال
  Widget _buildEscrowTab() {
    final user = auth.currentUser;
    if (user == null) return const Center(child: Text('سجل الدخول لعرض صفقاتك'));
    if (_myDeals.isEmpty) return const Center(child: Text('لا توجد صفقات ضمان بعد.\nاضغط على منتج واختر فتح صفقة ضمان', textAlign: TextAlign.center));
    return ListView(padding: const EdgeInsets.all(12), children: [const Text('صفقاتي - الضمان', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), const SizedBox(height: 10), for (final d in _myDeals) Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(d['product_title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)), Text('المبلغ: ${d['total_amount']}'), Text('الحالة: ${d['status']}'), if (d['receipt_url'] != null) ...[const SizedBox(height: 6), ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(d['receipt_url'], height: 120)), const Text('✅ تم توثيق الإيصال', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold))], const SizedBox(height: 8), ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white), onPressed: () => _uploadReceipt(d['id']), icon: const Icon(Icons.receipt), label: Text(d['receipt_url'] == null ? 'توثيق الشراء - رفع الإيصال' : 'تحديث الإيصال'))])) )]);
  }

  Future<void> _uploadReceipt(String dealId) async {
    try { final url = await uploadImageToCloudinary(); if (url == null) return; await db.collection('escrow_deals').doc(dealId).update({'receipt_url': url, 'status': 'receipt_uploaded', 'receipt_at': FieldValue.serverTimestamp()}); _toast('تم توثيق الإيصال داخل التطبيق ✅'); _loadAllData(); } catch (e) { _toast('فشل رفع الإيصال: $e'); }
  }

  Future<void> _openCreateEscrowDialog(Map<String, dynamic> product) async {
    final user = auth.currentUser; if (user == null) return _toast('سجل الدخول أولاً');
    try { await db.collection('escrow_deals').add({'buyer_id': user.uid, 'supplier_id': product['supplier_id'], 'product_title': product['title'], 'total_amount': product['base_price'], 'status': 'pending'}); _toast('تم فتح صفقة ضمان'); _loadAllData(); } catch (e) { _toast('تعذر فتح الصفقة: $e'); }
  }
     // ======================= تبويب الحساب =======================
  Widget _buildAccountTab() {
    final user = auth.currentUser;
    if (user == null) {
      return _AuthView(onSuccess: _loadAllData, onToast: _toast);
    }
    final isAdmin = _profile['role'] == 'admin';
    // تعديل جديد: تنبيه اذا الإيميل مو موثق
    final emailVerified = user.emailVerified;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (!emailVerified)
          Card(
            color: Colors.orange[50],
            child: ListTile(
              leading: const Icon(Icons.mail_outline, color: Colors.orange),
              title: const Text('إيميلك مو موثق', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('روح لإيميلك واضغط رابط التأكيد عشان حسابك يشتغل كامل'),
              trailing: TextButton(
                onPressed: () async {
                  try { await user.sendEmailVerification(); _toast('تم إعادة إرسال رابط التأكيد'); } catch (e) { _toast('تعذر الإرسال: $e'); }
                },
                child: const Text('إعادة إرسال'),
              ),
            ),
          ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.person, color: Color(0xFF0F766E)),
            title: Text(_profile['full_name'] ?? user.email ?? 'مستخدم'),
            subtitle: Text('الدور: ${_profile['role'] ?? 'buyer'} - الإيميل: ${emailVerified ? 'موثق ✅' : 'غير موثق'}'),
            trailing: TextButton(onPressed: () async { await auth.signOut(); _loadAllData(); }, child: const Text('خروج')),
          ),
        ),
        const SizedBox(height: 16),
        if (_hasSupplier) ..._buildSupplierSection(),
        if (isAdmin) ..._buildAdminSection(),
      ],
    );
  }

  List<Widget> _buildSupplierSection() {
    final status = _supplierStatus;
    final reason = (_supplier['rejection_reason'] ?? '').toString();
    Widget statusCard;
    if (status == 'approved') {
      statusCard = Card(color: Colors.green[50], child: const ListTile(leading: Icon(Icons.verified, color: Colors.green), title: Text('تاجر موثّق ✅', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('يمكنك الآن نشر منتجاتك.')));
    } else if (status == 'under_review') {
      statusCard = Card(color: Colors.orange[50], child: const ListTile(leading: Icon(Icons.hourglass_top, color: Colors.orange), title: Text('وثائقك قيد المراجعة', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('سيتم إشعارك بالنتيجة بعد مراجعة الإدارة.')));
    } else if (status == 'suspended') {
      statusCard = Card(color: Colors.red[50], child: ListTile(leading: const Icon(Icons.block, color: Colors.red), title: const Text('تم إيقاف حسابك', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: Text(reason.isEmpty ? 'تواصل مع الإدارة.' : 'السبب: $reason')));
    } else {
      final rejected = status == 'rejected';
      statusCard = Card(
        color: rejected ? Colors.red[50] : Colors.blue[50],
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(rejected ? 'تم رفض طلب التوثيق' : 'أكمل استمارة المورد', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            if (rejected && reason.isNotEmpty) Text('السبب: $reason'),
            const SizedBox(height: 6),
            const Text('عبي استمارة المورد: رقم التواصل + اسم المحل + العنوان + الوثائق والصور.'),
            const SizedBox(height: 8),
            ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white), icon: const Icon(Icons.assignment), label: Text(rejected ? 'إعادة تعبئة الاستمارة' : 'تعبئة استمارة المورد'), onPressed: _openSupplierFormDialog),
          ]),
        ),
      );
    }
    return [
      const Text('لوحة التاجر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      const SizedBox(height: 8),
      statusCard,
      if (status == 'approved') ...[
        const SizedBox(height: 8),
        ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white), icon: const Icon(Icons.add), label: const Text('إضافة منتج جديد'), onPressed: _openAddProductDialog),
        const SizedBox(height: 8),
        ..._products.where((p) => p['supplier_id'] == _supplier['id']).map((p) => ListTile(title: Text((p['title'] ?? '').toString()), subtitle: Text('الحالة: ${p['moderation_status']}'))),
      ],
      const SizedBox(height: 16),
    ];
  }

  // تعديل جديد: استمارة المورد الكاملة الأنيقة
  void _openSupplierFormDialog() {
    final phoneCtrl = TextEditingController(text: _supplier['phone'] ?? '');
    final shopCtrl = TextEditingController(text: _supplier['shop_name'] ?? _supplier['company_name'] ?? '');
    final neighCtrl = TextEditingController(text: _supplier['neighborhood'] ?? '');
    final streetCtrl = TextEditingController(text: _supplier['street'] ?? '');
    final Map<String, String?> docs = {'commercial_register': _supplier['documents']?['commercial_register'], 'national_id': _supplier['documents']?['national_id'], 'fee_receipt': _supplier['documents']?['fee_receipt']};
    final Map<String, String> labels = {'commercial_register': 'صورة السجل التجاري', 'national_id': 'صورة الهوية', 'fee_receipt': 'صورة إيصال دفع الرسوم'};
    bool busy = false;
    showDialog(
      context: context, barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDlg) {
        return AlertDialog(
          title: const Text('استمارة المورد', style: TextStyle(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFE0F2F1), borderRadius: BorderRadius.circular(10)), child: Column(children: [Text(annualFeeText), Text(transferDetailsText)])),
            const SizedBox(height: 12),
            const Text('بيانات التواصل والمحل', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
            const SizedBox(height: 8),
            TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم التواصل - واتساب *', prefixIcon: Icon(Icons.phone), border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: shopCtrl, decoration: const InputDecoration(labelText: 'اسم المحل *', prefixIcon: Icon(Icons.store), border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: neighCtrl, decoration: const InputDecoration(labelText: 'المحل جوار كذا - الحي / المنطقة *', prefixIcon: Icon(Icons.location_on), border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: streetCtrl, decoration: const InputDecoration(labelText: 'الشارع *', prefixIcon: Icon(Icons.map), border: OutlineInputBorder())),
            const SizedBox(height: 16),
            const Text('الوثائق والصور', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
            const SizedBox(height: 8),
            for (final key in docs.keys) ...[
              SizedBox(width: double.infinity, child: OutlinedButton.icon(icon: Icon(docs[key] == null ? Icons.upload_file : Icons.check_circle, color: docs[key] == null ? null : Colors.green), label: Text(labels[key]!), onPressed: busy ? null : () async { setDlg(() => busy = true); try { final url = await uploadImageToCloudinary(); if (url != null) docs[key] = url; } catch (e) { _toast('فشل رفع الصورة: $e'); } setDlg(() => busy = false); })),
              if (docs[key] != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(docs[key]!, height: 80))),
            ],
            if (busy) const LinearProgressIndicator(),
          ])),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white), onPressed: busy ? null : () async {
              if (phoneCtrl.text.trim().isEmpty || shopCtrl.text.trim().isEmpty || neighCtrl.text.trim().isEmpty || streetCtrl.text.trim().isEmpty) { _toast('عبي كل خانات المحل والعنوان والرقم'); return; }
              if (docs.values.any((v) => v == null)) { _toast('ارفع الوثائق الثلاث'); return; }
              setDlg(() => busy = true);
              try {
                await db.collection('suppliers').doc(_supplier['id']).update({'phone': phoneCtrl.text.trim(), 'shop_name': shopCtrl.text.trim(), 'company_name': shopCtrl.text.trim(), 'neighborhood': neighCtrl.text.trim(), 'street': streetCtrl.text.trim(), 'documents': docs, 'status': 'under_review', 'submitted_at': FieldValue.serverTimestamp()});
                if (ctx.mounted) Navigator.pop(ctx); _toast('تم تقديم الاستمارة - بانتظار مراجعة الأدمن'); _loadAllData();
              } catch (e) { setDlg(() => busy = false); _toast('تعذر الإرسال: $e'); }
            }, child: const Text('تقديم الاستمارة')),
          ],
        );
      }),
    );
  }

  // تعديل جديد: لوحة الأدمن + إدارة الإعلانات
  List<Widget> _buildAdminSection() {
    final pendingProducts = _products.where((p) => p['moderation_status'] == 'pending').toList();
    return [
      const Text('لوحة الأدمن', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red)),
      const SizedBox(height: 8),
      Card(color: Colors.purple[50], child: ListTile(leading: const Icon(Icons.campaign, color: Colors.purple), title: const Text('إدارة الإعلانات', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('إعلانات نشطة الآن: ${_ads.length} - تظهر فوق في صفحة المنتجات'), trailing: TextButton(onPressed: _openAddAdDialog, child: const Text('إضافة إعلان')))),
      const SizedBox(height: 12),
      const Text('طلبات توثيق التجار', style: TextStyle(fontWeight: FontWeight.bold)),
      if (_reviewSuppliers.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد طلبات توثيق حالياً.')),
      ..._reviewSuppliers.map((s) => Card(color: Colors.orange[50], child: ListTile(title: Text((s['shop_name'] ?? s['company_name'] ?? '').toString()), subtitle: Text('📞 ${s['phone'] ?? ''} - جوار ${s['neighborhood'] ?? ''}'), onTap: () => _openSupplierReviewDialog(s)))),
      const SizedBox(height: 12),
      const Text('منتجات بانتظار الموافقة', style: TextStyle(fontWeight: FontWeight.bold)),
      if (pendingProducts.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد منتجات بانتظار الموافقة.')),
      ...pendingProducts.map((p) => Card(color: Colors.yellow[100], child: ListTile(title: Text((p['title'] ?? '').toString()), subtitle: Text('من: ${p['company_name'] ?? ''}'), onTap: () => _openAdminReviewDialog(p)))),
    ];
  }

  void _openAddAdDialog() {
    final approved = _products.where((p) => p['moderation_status'] == 'approved').toList();
    if (approved.isEmpty) { _toast('لا توجد منتجات معتمدة للإعلان'); return; }
    String selId = approved.first['id'];
    showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDlg) => AlertDialog(title: const Text('إضافة إعلان جديد'), content: DropdownButtonFormField<String>(initialValue: selId, items: approved.map((p) => DropdownMenuItem(value: p['id'].toString(), child: Text((p['title'] ?? '').toString()))).toList(), onChanged: (v) => setDlg(() => selId = v!), decoration: const InputDecoration(labelText: 'اختر المنتج المعلن')), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')), ElevatedButton(onPressed: () async { final p = approved.firstWhere((e) => e['id'] == selId); await db.collection('ads').add({'product_id': selId, 'title': p['title'], 'image_url': p['image_url'], 'is_active': true, 'created_at': FieldValue.serverTimestamp()}); if (ctx.mounted) Navigator.pop(ctx); _toast('تم نشر الإعلان ✅'); _loadAllData(); }, child: const Text('نشر الإعلان'))]))));
  }

  void _openSupplierReviewDialog(Map<String, dynamic> s) {
    final docs = s['documents'] is Map ? Map<String, dynamic>.from(s['documents']) : <String, dynamic>{};
    Widget docView(String title, dynamic url) { final u = (url ?? '').toString(); return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.bold)), if (u.isNotEmpty) Image.network(u, height: 150, fit: BoxFit.contain) else const Text('غير مرفوعة'), const SizedBox(height: 10)]); }
    showDialog(context: context, builder: (ctx) => AlertDialog(title: Text((s['shop_name'] ?? s['company_name'] ?? '').toString()), content: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('📞 رقم التواصل: ${s['phone'] ?? ''}'), Text('🏪 المحل: ${s['shop_name'] ?? ''}'), Text('📍 العنوان: جوار ${s['neighborhood'] ?? ''} - شارع ${s['street'] ?? ''}'), const SizedBox(height: 12), docView('السجل التجاري', docs['commercial_register']), docView('الهوية', docs['national_id']), docView('إيصال دفع الرسوم', docs['fee_receipt'])])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')), TextButton(onPressed: () { Navigator.pop(ctx); _askRejectReason(s); }, child: const Text('رفض', style: TextStyle(color: Colors.red))), ElevatedButton(onPressed: () { Navigator.pop(ctx); _setSupplierStatus(s['id'], 'approved'); }, child: const Text('قبول وتفعيل'))]));
  }

  void _askRejectReason(Map<String, dynamic> s) {
    final ctrl = TextEditingController();
    showDialog(context: context, builder: (ctx) => AlertDialog(title: const Text('سبب الرفض'), content: TextField(controller: ctrl, maxLines: 3, decoration: const InputDecoration(labelText: 'اكتب السبب الذي سيظهر للتاجر')), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')), ElevatedButton(onPressed: () { final reason = ctrl.text.trim(); if (reason.isEmpty) { _toast('اكتب سبب الرفض'); return; } Navigator.pop(ctx); _setSupplierStatus(s['id'], 'rejected', reason: reason); }, child: const Text('تأكيد الرفض'))]));
  }

  Future<void> _setSupplierStatus(String id, String status, {String reason = ''}) async {
    try { await db.collection('suppliers').doc(id).update({'status': status, 'rejection_reason': reason, 'reviewed_at': FieldValue.serverTimestamp()}); _toast(status == 'approved' ? 'تم قبول التاجر' : 'تم رفض الطلب'); _loadAllData(); } catch (e) { _toast('تعذر تنفيذ العملية: $e'); }
  }

  void _openAdminReviewDialog(Map<String, dynamic> p) {
    showDialog(context: context, builder: (ctx) => AlertDialog(title: Text((p['title'] ?? '').toString()), content: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [if (p['image_url'] != null && p['image_url'] != '') Image.network(p['image_url'], height: 150, fit: BoxFit.contain), const SizedBox(height: 8), Text('السعر: ${_fmtPrice(p['base_price'], p['currency'])}'), Text('الكمية: ${p['moq']}'), Text('الوصف: ${p['description'] ?? 'لا يوجد'}'), Text('القسم: ${p['category']}')])), actions: [TextButton(onPressed: () { Navigator.pop(ctx); _setProductStatus(p['id'], 'rejected'); }, child: const Text('رفض', style: TextStyle(color: Colors.red))), ElevatedButton(onPressed: () { Navigator.pop(ctx); _setProductStatus(p['id'], 'approved'); }, child: const Text('موافقة'))]));
  }

  Future<void> _setProductStatus(String id, String status) async {
    try { await db.collection('products').doc(id).update({'moderation_status': status}); _loadAllData(); } catch (e) { _toast('تعذر تنفيذ العملية: $e'); }
  }

  void _openAddProductDialog() {
    if (_supplierStatus != 'approved') { _toast('يجب توثيق حسابك أولاً'); return; }
    final titleCtrl = TextEditingController(); final priceCtrl = TextEditingController(); final moqCtrl = TextEditingController(); final descCtrl = TextEditingController();
    String selectedCat = _fixedCategories[0]; String? uploadedImageUrl; bool busy = false;
    showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDlg) => AlertDialog(title: const Text('إضافة منتج'), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'اسم المنتج')), TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر')), TextField(controller: moqCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أقل كمية MOQ')), TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'الوصف')), DropdownButtonFormField<String>(initialValue: selectedCat, items: _fixedCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(), onChanged: (v) => setDlg(() => selectedCat = v!), decoration: const InputDecoration(labelText: 'القسم')), const SizedBox(height: 16), ElevatedButton.icon(icon: const Icon(Icons.camera_alt), label: const Text('اختيار صورة من الجوال'), onPressed: busy ? null : () async { setDlg(() => busy = true); try { final url = await uploadImageToCloudinary(); if (url != null) { uploadedImageUrl = url; _toast('تم رفع الصورة بنجاح'); } } catch (e) { _toast('فشل رفع الصورة: $e'); } setDlg(() => busy = false); }), if (busy) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()), if (uploadedImageUrl != null) Padding(padding: const EdgeInsets.only(top: 8), child: Image.network(uploadedImageUrl!, height: 100))])), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')), ElevatedButton(onPressed: busy ? null : () async { if (titleCtrl.text.trim().isEmpty) { _toast('اكتب اسم المنتج'); return; } final price = double.tryParse(priceCtrl.text) ?? 0; if (price <= 0) { _toast('اكتب سعراً صحيحاً'); return; } if (uploadedImageUrl == null) { _toast('الرجاء اختيار صورة أولاً'); return; } try { await db.collection('products').add({'supplier_id': _supplier['id'], 'company_name': _supplier['company_name'], 'title': titleCtrl.text.trim(), 'base_price': price, 'moq': int.tryParse(moqCtrl.text) ?? 1, 'image_url': uploadedImageUrl, 'description': descCtrl.text.trim(), 'category': selectedCat, 'moderation_status': 'pending'}); if (ctx.mounted) Navigator.pop(ctx); _toast('تم إرسال المنتج للمراجعة'); _loadAllData(); } catch (e) { _toast('تعذر حفظ المنتج: $e'); } }, child: const Text('حفظ'))]))));
  }
}

// ======================= شاشة الدخول والتسجيل - برابط الإيميل =======================
class _AuthView extends StatefulWidget {
  final VoidCallback onSuccess;
  final void Function(String) onToast;
  const _AuthView({required this.onSuccess, required this.onToast});
  @override
  State<_AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<_AuthView> {
  bool _isSignup = false; bool _busy = false; String _role = 'buyer';
  final _emailCtrl = TextEditingController(); final _passCtrl = TextEditingController(); final _nameCtrl = TextEditingController(); final _companyCtrl = TextEditingController();
  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(14), children: [
      Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF0F766E), Color(0xFF14B8A6)]), borderRadius: BorderRadius.circular(18)), child: Column(children: [const Text('أهلاً بك في شوبلي', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 22)), const SizedBox(height: 4), const Text('سوق الجملة في اليمن - بضمان وسيط', style: TextStyle(color: Colors.white70))])),
      const SizedBox(height: 14),
      Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [Text(_isSignup ? 'إنشاء حساب' : 'تسجيل الدخول', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)), const SizedBox(height: 16), if (_isSignup) ...[TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'الاسم الكامل')), DropdownButtonFormField<String>(initialValue: _role, items: const [DropdownMenuItem(value: 'buyer', child: Text('مشتري')), DropdownMenuItem(value: 'supplier', child: Text('مورد'))], onChanged: (v) => setState(() => _role = v!), decoration: const InputDecoration(labelText: 'نوع الحساب')), if (_role == 'supplier') TextField(controller: _companyCtrl, decoration: const InputDecoration(labelText: 'اسم الشركة / المحل'))], TextField(controller: _emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'البريد الإلكتروني')), TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور')), const SizedBox(height: 16), SizedBox(width: double.infinity, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)), onPressed: _busy ? null : _submit, child: Text(_isSignup ? 'إنشاء حساب' : 'دخول'))), TextButton(onPressed: () => setState(() => _isSignup = !_isSignup), child: Text(_isSignup ? 'لديك حساب؟ سجل دخول' : 'ليس لديك حساب؟ أنشئ حساب'))]))),
    ]);
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim(); final pass = _passCtrl.text;
    if (email.isEmpty || pass.isEmpty) { widget.onToast('اكتب البريد الإلكتروني وكلمة المرور'); return; }
    if (_isSignup) {
      if (_nameCtrl.text.trim().isEmpty) { widget.onToast('اكتب الاسم الكامل'); return; }
      if (pass.length < 8) { widget.onToast('كلمة المرور يجب ألا تقل عن 8 أحرف'); return; }
      if (_role == 'supplier' && _companyCtrl.text.trim().isEmpty) { widget.onToast('اكتب اسم الشركة'); return; }
    }
    setState(() => _busy = true);
    try {
      if (!_isSignup) {
        final cred = await auth.signInWithEmailAndPassword(email: email, password: pass);
        await cred.user?.reload();
        final freshUser = auth.currentUser;
        // تعديل جديد: منع الدخول اذا الإيميل مو موثق
        if (freshUser != null && !freshUser.emailVerified) {
          widget.onToast('إيميلك مو موثق - روح لإيميلك واضغط رابط التأكيد');
          await freshUser.sendEmailVerification();
          return;
        }
      } else {
        final cred = await auth.createUserWithEmailAndPassword(email: email, password: pass);
        // تعديل جديد: إرسال رابط التأكيد
        await cred.user?.sendEmailVerification();
        final uid = cred.user?.uid;
        if (uid != null) {
          await db.collection('profiles').doc(uid).set({'email': email, 'full_name': _nameCtrl.text.trim(), 'role': _role});
          if (_role == 'supplier') { await db.collection('suppliers').add({'user_id': uid, 'company_name': _companyCtrl.text.trim(), 'shop_name': _companyCtrl.text.trim(), 'status': 'pending'}); }
        }
        widget.onToast('تم إنشاء الحساب ✅ روح لإيميلك واضغط رابط التأكيد');
        await auth.signOut();
      }
      widget.onSuccess();
    } catch (e) { widget.onToast('خطأ: $e'); } finally { if (mounted) setState(() => _busy = false); }
  }
}   
