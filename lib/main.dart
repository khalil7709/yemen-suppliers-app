import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cached_network_image/cached_network_image.dart';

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
  final secureUrl = data['secure_url'];
  if (secureUrl == null) throw Exception('فشل رفع الصورة');
  return secureUrl.toString();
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
  List<Map<String, dynamic>> _suppliers = [];
  List<Map<String, dynamic>> _reviewSuppliers = [];
  Map<String, dynamic> _profile = {};
  Map<String, dynamic> _supplier = {};
  bool _hasSupplier = false;
  bool _loading = true;

  final List<String> _fixedCategories = [
    'مواد غذائية', 'ملابس', 'إلكترونيات', 'مواد بناء',
    'أدوات منزلية', 'عطور وتجميل', 'قطع غيار', 'أدوات مكتبية'
  ];

  String get _supplierStatus => (_supplier['status'] ?? 'pending').toString();

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() => _loading = true);
    try {
      final prodsSnap = await db.collection('products').get();
      final rfqsSnap = await db.collection('rfq_requests').where('status', isEqualTo: 'open').get();
      final supsSnap = await db.collection('suppliers').get();

      final products = prodsSnap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
      final rfqs = rfqsSnap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
      final suppliers = supsSnap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();

      Map<String, dynamic> profile = {};
      Map<String, dynamic> supplier = {};
      bool hasSupplier = false;
      List<Map<String, dynamic>> reviewSuppliers = [];

      final user = auth.currentUser;
      if (user != null) {
        final profDoc = await db.collection('profiles').doc(user.uid).get();
        final supQuery = await db.collection('suppliers').where('user_id', isEqualTo: user.uid).get();
        profile = profDoc.exists ? profDoc.data()! : {};
        if (supQuery.docs.isNotEmpty) {
          supplier = {'id': supQuery.docs.first.id, ...supQuery.docs.first.data()};
          hasSupplier = true;
        }
        if (profile['role'] == 'admin') {
          final reviewSnap = await db.collection('suppliers').where('status', isEqualTo: 'under_review').get();
          reviewSuppliers = reviewSnap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
        }
      }

      if (!mounted) return;
      setState(() {
        _products = products;
        _rfqs = rfqs;
        _suppliers = suppliers;
        _profile = profile;
        _supplier = supplier;
        _hasSupplier = hasSupplier;
        _reviewSuppliers = reviewSuppliers;
      });
    } catch (e) {
      _toast('تعذر تحميل البيانات: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _fmtPrice(dynamic amount, String? curr) {
    final c = curr ?? _currency;
    final sym = c == 'USD' ? '\$' : c == 'SAR' ? 'ر.س' : 'ر.ي';
    return '${amount ?? 0} $sym';
  }

  @override
  Widget build(BuildContext context) {
    final approvedProducts = _products.where((p) => p['moderation_status'] == 'approved').toList();
    approvedProducts.sort((a, b) {
      if (a['is_promoted'] == true && b['is_promoted'] != true) return -1;
      if (a['is_promoted'] != true && b['is_promoted'] == true) return 1;
      return 0;
    });

    final filteredProducts = approvedProducts.where((p) {
      final q = _searchQuery.toLowerCase();
      final title = (p['title'] ?? '').toString().toLowerCase();
      return q.isEmpty || title.contains(q);
    }).toList();

    final screens = [
      _buildHomeTab(filteredProducts),
      _buildCategoriesTab(),
      _buildRfqTab(),
      _buildEscrowTab(),
      _buildAccountTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            CircleAvatar(backgroundColor: Colors.white, child: Text('S', style: TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.bold))),
            SizedBox(width: 8),
            Text('شوبلي | Shoply', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAllData)],
      ),
      body: _loading ? const Center(child: CircularProgressIndicator()) : screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF0F766E),
        unselectedItemColor: Colors.grey,
        onTap: (i) => setState(() => _currentIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
          BottomNavigationBarItem(icon: Icon(Icons.grid_view), label: 'الأقسام'),
          BottomNavigationBarItem(icon: Icon(Icons.request_quote), label: 'RFQ'),
          BottomNavigationBarItem(icon: Icon(Icons.shield), label: 'الضمان'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'حسابي'),
        ],
      ),
    );
  }

  Widget _buildHomeTab(List<Map<String, dynamic>> homeItems) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        TextField(
          decoration: InputDecoration(
            hintText: 'ابحث عن منتج...',
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          ),
          onChanged: (v) => setState(() => _searchQuery = v.trim()),
        ),
        const SizedBox(height: 16),
        const Text('عروض الجملة المعتمدة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF0F766E))),
        const SizedBox(height: 12),
        if (homeItems.isEmpty)
          const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('لا توجد منتجات معتمدة حالياً.')))
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.75,
            ),
            itemCount: homeItems.length,
            itemBuilder: (context, index) {
              final p = homeItems[index];
              return _buildProductCard(p);
            },
          ),
      ],
    );
  }

  Widget _buildProductCard(Map<String, dynamic> p) {
    return GestureDetector(
      onTap: () => _openProductDetails(p),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                    child: p['image_url'] != null && p['image_url'] != ''
                        ? CachedNetworkImage(imageUrl: p['image_url'], width: double.infinity, fit: BoxFit.cover)
                        : Container(color: Colors.grey[200], child: const Center(child: Icon(Icons.image, size: 50, color: Colors.grey))),
                  ),
                  if (p['is_promoted'] == true)
                    const Positioned(
                      top: 8, right: 8,
                      child: CircleAvatar(backgroundColor: Colors.amber, radius: 12, child: Icon(Icons.star, size: 16, color: Colors.white)),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(_fmtPrice(p['base_price'], p['currency']), style: const TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text('أقل طلب: ${p['moq']}', style: TextStyle(color: Colors.grey[600], fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openProductDetails(Map<String, dynamic> p) {
    showModalBottomSheet(
      context: context,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (p['image_url'] != null && p['image_url'] != '')
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CachedNetworkImage(imageUrl: p['image_url'], height: 200, fit: BoxFit.contain),
              ),
            const SizedBox(height: 12),
            Text(p['title'] ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
            const SizedBox(height: 8),
            Text('السعر: ${_fmtPrice(p['base_price'], p['currency'])}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text('أقل كمية: ${p['moq']}'),
            const SizedBox(height: 8),
            InkWell(
              onTap: () {
                Navigator.pop(sheetCtx);
                _openSupplierProfile(p['supplier_id']);
              },
              child: Text('المورد: ${p['company_name'] ?? ''} (عرض المتجر)', style: const TextStyle(color: Colors.blue, decoration: TextDecoration.underline)),
            ),
            const SizedBox(height: 12),
            const Text('الوصف:', style: TextStyle(fontWeight: FontWeight.bold)),
            Text(p['description'] ?? 'لا يوجد وصف'),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
              icon: const Icon(Icons.shopping_cart),
              label: const Text('فتح صفقة ضمان'),
              onPressed: () {
                Navigator.pop(sheetCtx);
                _openCreateEscrowDialog(p);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openSupplierProfile(String supplierId) {
    final supplierProducts = _products.where((p) => p['supplier_id'] == supplierId && p['moderation_status'] == 'approved').toList();
    final supplierInfo = _suppliers.firstWhere((s) => s['id'] == supplierId, orElse: () => {});

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, controller) => Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
          child: Column(
            children: [
              Text(supplierInfo['company_name'] ?? 'متجر', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
              Text('رقم التواصل: ${supplierInfo['phone'] ?? 'غير متوفر'}'),
              const Divider(),
              Expanded(
                child: GridView.builder(
                  controller: controller,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 0.75,
                  ),
                  itemCount: supplierProducts.length,
                  itemBuilder: (context, index) {
                    return _buildProductCard(supplierProducts[index]);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoriesTab() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final cat in _fixedCategories)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(cat, style: const TextStyle(fontWeight: FontWeight.bold)),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                final filtered = _products.where((p) => p['category'] == cat && p['moderation_status'] == 'approved').toList();
                showModalBottomSheet(
                  context: context,
                  builder: (_) => ListView(
                    padding: const EdgeInsets.all(12),
                    children: filtered.isEmpty
                        ? [const Center(child: Text('لا توجد منتجات في هذا القسم'))]
                        : filtered.map((p) => SizedBox(height: 260, child: _buildProductCard(p))).toList(),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildRfqTab() {
    final canOffer = _hasSupplier && _supplierStatus == 'approved';
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('طلبات التسعير (RFQ)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white),
              onPressed: _openCreateRfqDialog,
              child: const Text('+ طلب جديد'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_rfqs.isEmpty)
          const Center(child: Text('لا توجد طلبات حالياً.'))
        else
          for (final r in _rfqs)
            Card(
              child: ListTile(
                title: Text(r['title'] ?? ''),
                subtitle: Text('الكمية: ${r['quantity']}'),
                trailing: canOffer
                    ? TextButton(
                        onPressed: () => _openRfqOfferDialog(r['id']),
                        child: const Text('تقديم عرض'),
                      )
                    : null,
              ),
            ),
      ],
    );
  }

  void _openCreateRfqDialog() {
    final user = auth.currentUser;
    if (user == null) return _toast('سجل الدخول أولاً');
    final titleCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نشر طلب تسعير'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'المنتج المطلوب')),
            TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الكمية')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) {
                _toast('اكتب اسم المنتج المطلوب');
                return;
              }
              try {
                await db.collection('rfq_requests').add({
                  'buyer_id': user.uid,
                  'title': titleCtrl.text.trim(),
                  'quantity': int.tryParse(qtyCtrl.text) ?? 1,
                  'status': 'open',
                });
                if (ctx.mounted) Navigator.pop(ctx);
                _loadAllData();
              } catch (e) {
                _toast('تعذر نشر الطلب: $e');
              }
            },
            child: const Text('نشر'),
          ),
        ],
      ),
    );
  }

  void _openRfqOfferDialog(String rfqId) {
    final priceCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تقديم عرض سعر'),
        content: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر الوحدة')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              try {
                await db.collection('rfq_offers').add({
                  'rfq_id': rfqId,
                  'supplier_id': _supplier['id'],
                  'unit_price': double.tryParse(priceCtrl.text) ?? 0,
                });
                if (ctx.mounted) Navigator.pop(ctx);
                _toast('تم تقديم العرض');
              } catch (e) {
                _toast('تعذر تقديم العرض: $e');
              }
            },
            child: const Text('إرسال'),
          ),
        ],
      ),
    );
  }

  Widget _buildEscrowTab() {
    return const Center(child: Text('صفقات الضمان (Escrow) ستظهر هنا'));
  }

  Future<void> _openCreateEscrowDialog(Map<String, dynamic> product) async {
    final user = auth.currentUser;
    if (user == null) return _toast('سجل الدخول أولاً');
    try {
      await db.collection('escrow_deals').add({
        'buyer_id': user.uid,
        'supplier_id': product['supplier_id'],
        'product_title': product['title'],
        'total_amount': product['base_price'],
        'status': 'pending',
      });
      _toast('تم فتح صفقة ضمان');
      _loadAllData();
    } catch (e) {
      _toast('تعذر فتح الصفقة: $e');
    }
  }

  Widget _buildAccountTab() {
    final user = auth.currentUser;
    if (user == null) {
      return _AuthView(onSuccess: _loadAllData, onToast: _toast);
    }

    final isAdmin = _profile['role'] == 'admin';

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.person, color: Color(0xFF0F766E)),
            title: Text(_profile['full_name'] ?? user.email ?? 'مستخدم'),
            subtitle: Text('الدور: ${_profile['role'] ?? 'buyer'}'),
            trailing: TextButton(
              onPressed: () async {
                await auth.signOut();
                _loadAllData();
              },
              child: const Text('خروج'),
            ),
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
      statusCard = Card(
        color: Colors.green[50],
        child: const ListTile(
          leading: Icon(Icons.verified, color: Colors.green),
          title: Text('تاجر موثّق ✅', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('يمكنك الآن نشر منتجاتك.'),
        ),
      );
    } else if (status == 'under_review') {
      statusCard = Card(
        color: Colors.orange[50],
        child: const ListTile(
          leading: Icon(Icons.hourglass_top, color: Colors.orange),
          title: Text('وثائقك قيد المراجعة', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('سيتم إشعارك بالنتيجة بعد مراجعة الإدارة.'),
        ),
      );
    } else if (status == 'suspended') {
      statusCard = Card(
        color: Colors.red[50],
        child: ListTile(
          leading: const Icon(Icons.block, color: Colors.red),
          title: const Text('تم إيقاف حسابك', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(reason.isEmpty ? 'تواصل مع الإدارة.' : 'السبب: $reason'),
        ),
      );
    } else {
      final rejected = status == 'rejected';
      statusCard = Card(
        color: rejected ? Colors.red[50] : Colors.blue[50],
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rejected ? 'تم رفض طلب التوثيق' : 'أكمل توثيق حسابك',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              if (rejected && reason.isNotEmpty) Text('السبب: $reason'),
              const SizedBox(height: 6),
              const Text('لا يمكنك نشر منتجات قبل توثيق حسابك. المطلوب: صورة السجل التجاري، صورة الهوية، وإيصال دفع رسوم الاشتراك.'),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white),
                icon: const Icon(Icons.upload_file),
                label: Text(rejected ? 'إعادة إرسال الوثائق' : 'رفع وثائق التوثيق'),
                onPressed: _openVerificationDialog,
              ),
            ],
          ),
        ),
      );
    }

    return [
      const Text('لوحة التاجر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      const SizedBox(height: 8),
      statusCard,
      if (status == 'approved') ...[
        const SizedBox(height: 8),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white),
          icon: const Icon(Icons.add),
          label: const Text('إضافة منتج جديد'),
          onPressed: _openAddProductDialog,
        ),
        const SizedBox(height: 8),
        ..._products.where((p) => p['supplier_id'] == _supplier['id']).map((p) => ListTile(
              title: Text((p['title'] ?? '').toString()),
              subtitle: Text('الحالة: ${p['moderation_status']}'),
              trailing: p['is_promoted'] == true
                ? const Icon(Icons.star, color: Colors.amber)
                : TextButton(
                    onPressed: () => _requestPromotion(p['id']),
                    child: const Text('ترويج'),
                  ),
            )),
      ],
      const SizedBox(height: 16),
    ];
  }

  void _requestPromotion(String productId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('طلب ترويج منتج'),
        content: const Text('لترويج منتجك وإظهاره في المقدمة، يرجى تحويل رسوم الإعلان إلى الحساب التالي:\n\n(بيانات الحساب ستوضع هنا)\n\nثم أرسل صورة الإيصال للإدارة.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final url = await uploadImageToCloudinary();
              if (url != null) {
                await db.collection('promotion_requests').add({
                  'product_id': productId,
                  'supplier_id': _supplier['id'],
                  'receipt_url': url,
                  'status': 'pending',
                });
                _toast('تم إرسال طلب الترويج للإدارة');
              }
            },
            child: const Text('رفع إيصال الإعلان'),
          ),
        ],
      ),
    );
  }

  void _openVerificationDialog() {
    final Map<String, String?> docs = {
      'commercial_register': null,
      'national_id': null,
      'fee_receipt': null,
    };
    final Map<String, String> labels = {
      'commercial_register': 'صورة السجل التجاري',
      'national_id': 'صورة الهوية',
      'fee_receipt': 'صورة إيصال دفع الرسوم',
    };
    bool busy = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          return AlertDialog(
            title: const Text('توثيق حساب التاجر'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(annualFeeText),
                  const Text(transferDetailsText),
                  const SizedBox(height: 12),
                  for (final key in docs.keys) ...[
                    OutlinedButton.icon(
                      icon: Icon(
                        docs[key] == null ? Icons.upload_file : Icons.check_circle,
                        color: docs[key] == null ? null : Colors.green,
                      ),
                      label: Text(labels[key]!),
                      onPressed: busy
                          ? null
                          : () async {
                              setDlg(() => busy = true);
                              try {
                                final url = await uploadImageToCloudinary();
                                if (url != null) docs[key] = url;
                              } catch (e) {
                                _toast('فشل رفع الصورة: $e');
                              }
                              setDlg(() => busy = false);
                            },
                    ),
                    if (docs[key] != null) Image.network(docs[key]!, height: 80),
                    const SizedBox(height: 6),
                  ],
                  if (busy) const LinearProgressIndicator(),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (docs.values.any((v) => v == null)) {
                          _toast('الرجاء رفع الوثائق الثلاث');
                          return;
                        }
                        setDlg(() => busy = true);
                        try {
                          await db.collection('suppliers').doc(_supplier['id']).update({
                            'documents': docs,
                            'status': 'under_review',
                            'submitted_at': FieldValue.serverTimestamp(),
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          _toast('تم إرسال الوثائق للمراجعة');
                          _loadAllData();
                        } catch (e) {
                          setDlg(() => busy = false);
                          _toast('تعذر إرسال الوثائق: $e');
                        }
                      },
                child: const Text('إرسال للمراجعة'),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildAdminSection() {
    final pendingProducts = _products.where((p) => p['moderation_status'] == 'pending').toList();
    final promotionRequests = _products.where((p) => p['is_promoted'] == true).toList();

    return [
      const Text('لوحة الأدمن', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red)),
      const SizedBox(height: 8),
      const Text('طلبات توثيق التجار', style: TextStyle(fontWeight: FontWeight.bold)),
      if (_reviewSuppliers.isEmpty)
        const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد طلبات توثيق حالياً.')),
      ..._reviewSuppliers.map((s) => Card(
            color: Colors.orange[50],
            child: ListTile(
              title: Text((s['company_name'] ?? '').toString()),
              subtitle: const Text('اضغط للمراجعة'),
              onTap: () => _openSupplierReviewDialog(s),
            ),
          )),
      const SizedBox(height: 12),
      const Text('منتجات بانتظار الموافقة', style: TextStyle(fontWeight: FontWeight.bold)),
      if (pendingProducts.isEmpty)
        const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد منتجات بانتظار الموافقة.')),
      ...pendingProducts.map((p) => Card(
            color: Colors.yellow[100],
            child: ListTile(
              title: Text((p['title'] ?? '').toString()),
              subtitle: Text('من: ${p['company_name'] ?? ''}'),
              onTap: () => _openAdminReviewDialog(p),
            ),
          )),
      const SizedBox(height: 12),
      const Text('منتجات مروجة حالياً', style: TextStyle(fontWeight: FontWeight.bold)),
      ...promotionRequests.map((p) => ListTile(
        title: Text(p['title']),
        trailing: IconButton(
          icon: const Icon(Icons.cancel, color: Colors.red),
          onPressed: () async {
            await db.collection('products').doc(p['id']).update({'is_promoted': false});
            _loadAllData();
          },
        ),
      )),
    ];
  }

  void _openSupplierReviewDialog(Map<String, dynamic> s) {
    final docs = s['documents'] is Map ? Map<String, dynamic>.from(s['documents']) : <String, dynamic>{};

    Widget docView(String title, dynamic url) {
      final u = (url ?? '').toString();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          if (u.isNotEmpty) Image.network(u, height: 150, fit: BoxFit.contain) else const Text('غير مرفوعة'),
          const SizedBox(height: 10),
        ],
      );
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((s['company_name'] ?? '').toString()),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              docView('السجل التجاري', docs['commercial_register']),
              docView('الهوية', docs['national_id']),
              docView('إيصال دفع الرسوم', docs['fee_receipt']),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _askRejectReason(s);
            },
            child: const Text('رفض', style: TextStyle(color: Colors.red)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _setSupplierStatus(s['id'], 'approved');
            },
            child: const Text('قبول'),
          ),
        ],
      ),
    );
  }

  void _askRejectReason(Map<String, dynamic> s) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('سبب الرفض'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'اكتب السبب الذي سيظهر للتاجر'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              final reason = ctrl.text.trim();
              if (reason.isEmpty) {
                _toast('اكتب سبب الرفض');
                return;
              }
              Navigator.pop(ctx);
              _setSupplierStatus(s['id'], 'rejected', reason: reason);
            },
            child: const Text('تأكيد الرفض'),
          ),
        ],
      ),
    );
  }

  Future<void> _setSupplierStatus(String id, String status, {String reason = ''}) async {
    try {
      await db.collection('suppliers').doc(id).update({
        'status': status,
        'rejection_reason': reason,
        'reviewed_at': FieldValue.serverTimestamp(),
      });
      _toast(status == 'approved' ? 'تم قبول التاجر' : 'تم رفض الطلب');
      _loadAllData();
    } catch (e) {
      _toast('تعذر تنفيذ العملية: $e');
    }
  }

  void _openAdminReviewDialog(Map<String, dynamic> p) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((p['title'] ?? '').toString()),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (p['image_url'] != null && p['image_url'] != '')
                Image.network(p['image_url'], height: 150, fit: BoxFit.contain),
              const SizedBox(height: 8),
              Text('السعر: ${_fmtPrice(p['base_price'], p['currency'])}'),
              Text('الكمية: ${p['moq']}'),
              Text('الوصف: ${p['description'] ?? 'لا يوجد'}'),
              Text('القسم: ${p['category']}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _setProductStatus(p['id'], 'rejected');
            },
            child: const Text('رفض', style: TextStyle(color: Colors.red)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _setProductStatus(p['id'], 'approved');
            },
            child: const Text('موافقة'),
          ),
        ],
      ),
    );
  }

  Future<void> _setProductStatus(String id, String status) async {
    try {
      await db.collection('products').doc(id).update({'moderation_status': status});
      _loadAllData();
    } catch (e) {
      _toast('تعذر تنفيذ العملية: $e');
    }
  }

  void _openAddProductDialog() {
    if (_supplierStatus != 'approved') {
      _toast('يجب توثيق حسابك أولاً');
      return;
    }
    final titleCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final moqCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String selectedCat = _fixedCategories[0];
    String? uploadedImageUrl;
    bool busy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          return AlertDialog(
            title: const Text('إضافة منتج'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'اسم المنتج')),
                  TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر')),
                  TextField(controller: moqCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أقل كمية MOQ')),
                  TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'الوصف')),
                  DropdownButtonFormField<String>(
                    initialValue: selectedCat,
                    items: _fixedCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (v) => setDlg(() => selectedCat = v!),
                    decoration: const InputDecoration(labelText: 'القسم'),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('اختيار صورة من الجوال'),
                    onPressed: busy
                        ? null
                        : () async {
                            setDlg(() => busy = true);
                            try {
                              final url = await uploadImageToCloudinary();
                              if (url != null) {
                                uploadedImageUrl = url;
                                _toast('تم رفع الصورة بنجاح');
                              }
                            } catch (e) {
                              _toast('فشل رفع الصورة: $e');
                            }
                            setDlg(() => busy = false);
                          },
                  ),
                  if (busy) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
                  if (uploadedImageUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Image.network(uploadedImageUrl!, height: 100),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (titleCtrl.text.trim().isEmpty) {
                          _toast('اكتب اسم المنتج');
                          return;
                        }
                        final price = double.tryParse(priceCtrl.text) ?? 0;
                        if (price <= 0) {
                          _toast('اكتب سعراً صحيحاً');
                          return;
                        }
                        if (uploadedImageUrl == null) {
                          _toast('الرجاء اختيار صورة أولاً');
                          return;
                        }
                        try {
                          await db.collection('products').add({
                            'supplier_id': _supplier['id'],
                            'company_name': _supplier['company_name'],
                            'title': titleCtrl.text.trim(),
                            'base_price': price,
                            'moq': int.tryParse(moqCtrl.text) ?? 1,
                            'image_url': uploadedImageUrl,
                            'description': descCtrl.text.trim(),
                            'category': selectedCat,
                            'moderation_status': 'pending',
                            'is_promoted': false,
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          _toast('تم إرسال المنتج للمراجعة');
                          _loadAllData();
                        } catch (e) {
                          _toast('تعذر حفظ المنتج: $e');
                        }
                      },
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AuthView extends StatefulWidget {
  final VoidCallback onSuccess;
  final void Function(String) onToast;
  const _AuthView({required this.onSuccess, required this.onToast});
  @override
  State<_AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<_AuthView> {
  bool _isSignup = false;
  bool _busy = false;
  String _role = 'buyer';
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Text(_isSignup ? 'إنشاء حساب' : 'تسجيل الدخول', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                const SizedBox(height: 16),
                if (_isSignup) ...[
                  TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'الاسم الكامل')),
                  DropdownButtonFormField<String>(
                    initialValue: _role,
                    items: const [
                      DropdownMenuItem(value: 'buyer', child: Text('مشتري')),
                      DropdownMenuItem(value: 'supplier', child: Text('مورد')),
                    ],
                    onChanged: (v) => setState(() => _role = v!),
                    decoration: const InputDecoration(labelText: 'نوع الحساب'),
                  ),
                  if (_role == 'supplier') TextField(controller: _companyCtrl, decoration: const InputDecoration(labelText: 'اسم الشركة')),
                ],
                TextField(controller: _emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
                TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور')),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white),
                  onPressed: _busy ? null : _submit,
                  child: Text(_isSignup ? 'إنشاء' : 'دخول'),
                ),
                TextButton(
                  onPressed: () => setState(() => _isSignup = !_isSignup),
                  child: Text(_isSignup ? 'لديك حساب؟ سجل دخول' : 'ليس لديك حساب؟ أنشئ حساب'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      widget.onToast('اكتب البريد الإلكتروني وكلمة المرور');
      return;
    }
    if (_isSignup) {
      if (_nameCtrl.text.trim().isEmpty) {
        widget.onToast('اكتب الاسم الكامل');
        return;
      }
      if (pass.length < 8) {
        widget.onToast('كلمة المرور يجب ألا تقل عن 8 أحرف');
        return;
      }
      if (_role == 'supplier' && _companyCtrl.text.trim().isEmpty) {
        widget.onToast('اكتب اسم الشركة');
        return;
      }
    }
    setState(() => _busy = true);
    try {
      if (!_isSignup) {
        await auth.signInWithEmailAndPassword(email: email, password: pass);
      } else {
        final cred = await auth.createUserWithEmailAndPassword(email: email, password: pass);
        final uid = cred.user?.uid;
        if (uid != null) {
          await db.collection('profiles').doc(uid).set({
            'email': email,
            'full_name': _nameCtrl.text.trim(),
            'role': _role,
          });
          if (_role == 'supplier') {
            await db.collection('suppliers').add({
              'user_id': uid,
              'company_name': _companyCtrl.text.trim(),
              'status': 'pending',
            });
          }
        }
      }
      widget.onSuccess();
    } catch (e) {
      widget.onToast('خطأ: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
