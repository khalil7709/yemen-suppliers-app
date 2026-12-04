import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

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

// إعدادات Cloudinary
const String cloudName = 'xdjz61tm';
const String uploadPreset = 'shoply';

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
  String _currency = 'YER';
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _rfqs = [];
  Map<String, dynamic> _profile = {};
  Map<String, dynamic> _supplier = {};
  bool _hasSupplier = false;
  bool _loading = true;

  final List<String> _fixedCategories = [
    'مواد غذائية', 'ملابس', 'إلكترونيات', 'مواد بناء', 
    'أدوات منزلية', 'عطور وتجميل', 'قطع غيار', 'أدوات مكتبية'
  ];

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

      setState(() {
        _products = prodsSnap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
        _rfqs = rfqsSnap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
      });

      final user = auth.currentUser;
      if (user != null) {
        final profDoc = await db.collection('profiles').doc(user.uid).get();
        final supQuery = await db.collection('suppliers').where('user_id', isEqualTo: user.uid).get();
        
        setState(() {
          _profile = profDoc.exists ? profDoc.data()! : {};
          _supplier = supQuery.docs.isNotEmpty ? {'id': supQuery.docs.first.id, ...supQuery.docs.first.data()} : {};
          _hasSupplier = supQuery.docs.isNotEmpty;
        });
      }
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
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                child: p['image_url'] != null && p['image_url'] != ''
                    ? Image.network(p['image_url'], width: double.infinity, fit: BoxFit.cover)
                    : Container(
                        color: Colors.grey[200],
                        child: const Center(child: Icon(Icons.image, size: 50, color: Colors.grey)),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p['title'] ?? '',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _fmtPrice(p['base_price'], p['currency']),
                    style: const TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'أقل طلب: ${p['moq']}',
                    style: TextStyle(color: Colors.grey[600], fontSize: 11),
                  ),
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
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (p['image_url'] != null && p['image_url'] != '')
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(p['image_url'], height: 200, fit: BoxFit.contain),
              ),
            const SizedBox(height: 12),
            Text(p['title'] ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
            const SizedBox(height: 8),
            Text('السعر: ${_fmtPrice(p['base_price'], p['currency'])}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text('أقل كمية: ${p['moq']}'),
            Text('المورد: ${p['company_name'] ?? ''}'),
            const SizedBox(height: 12),
            const Text('الوصف:', style: TextStyle(fontWeight: FontWeight.bold)),
            Text(p['description'] ?? 'لا يوجد وصف'),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
              icon: const Icon(Icons.shopping_cart),
              label: const Text('فتح صفقة ضمان'),
              onPressed: () {
                Navigator.pop(context);
                _openCreateEscrowDialog(p);
              },
            ),
          ],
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
                      : filtered.map((p) => _buildProductCard(p)).toList(),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildRfqTab() {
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
                trailing: _hasSupplier ? TextButton(
                  onPressed: () => _openRfqOfferDialog(r['id']),
                  child: const Text('تقديم عرض'),
                ) : null,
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
      builder: (_) => AlertDialog(
        title: const Text('نشر طلب تسعير'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'المنتج المطلوب')),
            TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الكمية')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              await db.collection('rfq_requests').add({
                'buyer_id': user.uid,
                'title': titleCtrl.text.trim(),
                'quantity': int.tryParse(qtyCtrl.text) ?? 1,
                'status': 'open',
              });
              Navigator.pop(context);
              _loadAllData();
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
      builder: (_) => AlertDialog(
        title: const Text('تقديم عرض سعر'),
        content: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر الوحدة')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              await db.collection('rfq_offers').add({
                'rfq_id': rfqId,
                'supplier_id': _supplier['id'],
                'unit_price': double.tryParse(priceCtrl.text) ?? 0,
              });
              Navigator.pop(context);
              _toast('تم تقديم العرض');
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

  void _openCreateEscrowDialog(Map<String, dynamic> product) {
    final user = auth.currentUser;
    if (user == null) return _toast('سجل الدخول أولاً');
    db.collection('escrow_deals').add({
      'buyer_id': user.uid,
      'supplier_id': product['supplier_id'],
      'product_title': product['title'],
      'total_amount': product['base_price'],
      'status': 'pending',
    }).then((_) {
      _toast('تم فتح صفقة ضمان');
      _loadAllData();
    });
  }

  Widget _buildAccountTab() {
    final user = auth.currentUser;
    if (user == null) {
      return _AuthView(onSuccess: _loadAllData, onToast: _toast);
    }
    
    final isAdmin = _profile['role'] == 'admin' || user.email == 'admin@shoply.com';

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
        
        if (_hasSupplier) ...[
          const Text('لوحة التاجر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white),
            icon: const Icon(Icons.add),
            label: const Text('إضافة منتج جديد'),
            onPressed: _openAddProductDialog,
          ),
          const SizedBox(height: 8),
          ..._products.where((p) => p['supplier_id'] == _supplier['id']).map((p) => ListTile(
            title: Text(p['title']),
            subtitle: Text('الحالة: ${p['moderation_status']}'),
          )),
          const SizedBox(height: 16),
        ],

        if (isAdmin) ...[
          const Text('لوحة الأدمن', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red)),
          const SizedBox(height: 8),
          ..._products.where((p) => p['moderation_status'] == 'pending').map((p) => Card(
            color: Colors.yellow[100],
            child: ListTile(
              title: Text(p['title']),
              subtitle: Text('من: ${p['company_name']}'),
              onTap: () => _openAdminReviewDialog(p),
            ),
          )),
        ],
      ],
    );
  }

  void _openAdminReviewDialog(Map<String, dynamic> p) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(p['title']),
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
              Navigator.pop(context);
              db.collection('products').doc(p['id']).update({'moderation_status': 'rejected'});
              _loadAllData();
            },
            child: const Text('رفض', style: TextStyle(color: Colors.red)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              db.collection('products').doc(p['id']).update({'moderation_status': 'approved'});
              _loadAllData();
            },
            child: const Text('موافقة'),
          ),
        ],
      ),
    );
  }

  void _openAddProductDialog() {
    final titleCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final moqCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String selectedCat = _fixedCategories[0];
    String? uploadedImageUrl; // متغير لحفظ رابط الصورة

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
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
                    value: selectedCat,
                    items: _fixedCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (v) => setState(() => selectedCat = v!),
                    decoration: const InputDecoration(labelText: 'القسم'),
                  ),
                  const SizedBox(height: 16),
                  // زر اختيار الصورة
                  ElevatedButton.icon(
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('اختيار صورة من الجوال'),
                    onPressed: () async {
                      final ImagePicker picker = ImagePicker();
                      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                      if (image != null) {
                        // رفع الصورة إلى Cloudinary
                        final bytes = await image.readAsBytes();
                        final base64Image = base64Encode(bytes);
                        final url = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');
                        final response = await http.post(url, body: {
                          'file': 'data:image/jpeg;base64,$base64Image',
                          'upload_preset': uploadPreset,
                        });
                        final data = jsonDecode(response.body);
                        if (data['secure_url'] != null) {
                          setState(() {
                            uploadedImageUrl = data['secure_url'];
                          });
                          _toast('تم رفع الصورة بنجاح');
                        } else {
                          _toast('فشل رفع الصورة');
                        }
                      }
                    },
                  ),
                  if (uploadedImageUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Image.network(uploadedImageUrl!, height: 100),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: () async {
                  if (uploadedImageUrl == null) return _toast('الرجاء اختيار صورة أولاً');
                  await db.collection('products').add({
                    'supplier_id': _supplier['id'],
                    'company_name': _supplier['company_name'],
                    'title': titleCtrl.text.trim(),
                    'base_price': double.tryParse(priceCtrl.text) ?? 0,
                    'moq': int.tryParse(moqCtrl.text) ?? 1,
                    'image_url': uploadedImageUrl,
                    'description': descCtrl.text.trim(),
                    'category': selectedCat,
                    'moderation_status': 'pending',
                  });
                  Navigator.pop(context);
                  _toast('تم إرسال المنتج للمراجعة');
                  _loadAllData();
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
                    value: _role,
                    items: const [
                      DropdownMenuItem(value: 'buyer', child: Text('مشتري')),
                      DropdownMenuItem(value: 'supplier', child: Text('مورد')),
                    ],
                    onChanged: (v) => setState(() => _role = v!),
                    decoration: const InputDecoration(labelText: 'نوع الحساب'),
                  ),
                  if (_role == 'supplier') TextField(controller: _companyCtrl, decoration: const InputDecoration(labelText: 'اسم الشركة')),
                ],
                TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
                TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور')),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white),
                  onPressed: _submit,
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
    try {
      if (!_isSignup) {
        await auth.signInWithEmailAndPassword(email: _emailCtrl.text.trim(), password: _passCtrl.text);
      } else {
        final cred = await auth.createUserWithEmailAndPassword(email: _emailCtrl.text.trim(), password: _passCtrl.text);
        final uid = cred.user?.uid;
        if (uid != null) {
          await db.collection('profiles').doc(uid).set({
            'email': _emailCtrl.text.trim(),
            'full_name': _nameCtrl.text.trim(),
            'role': _role,
          });
          if (_role == 'supplier') {
            await db.collection('suppliers').add({
              'user_id': uid,
              'company_name': _companyCtrl.text.trim(),
            });
          }
        }
      }
      widget.onSuccess();
    } catch (e) {
      widget.onToast('خطأ: $e');
    }
  }
}
