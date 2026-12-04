import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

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

class ShoplyApp extends StatelessWidget {
  const ShoplyApp({super.key});
  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF0F766E); // اللون الأخضر الغامق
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
  String _selectedGov = '';
  String _currency = 'YER';
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _rfqs = [];
  List<Map<String, dynamic>> _escrowDeals = [];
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
      final catsSnap = await db.collection('categories').get();
      final prodsSnap = await db.collection('products').get();
      final rfqsSnap = await db.collection('rfq_requests').where('status', isEqualTo: 'open').get();

      setState(() {
        _categories = catsSnap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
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
    // فلترة المنتجات المعتمدة فقط للعرض في الرئيسية
    final approvedProducts = _products.where((p) => p['moderation_status'] == 'approved').toList();
    
    final filteredProducts = approvedProducts.where((p) {
      final govOk = _selectedGov.isEmpty || (p['governorate'] ?? '') == _selectedGov;
      final q = _searchQuery.toLowerCase();
      final title = (p['title'] ?? '').toString().toLowerCase();
      final desc = (p['description'] ?? '').toString().toLowerCase();
      final qOk = q.isEmpty || title.contains(q) || desc.contains(q);
      return govOk && qOk;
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
            CircleAvatar(
              backgroundColor: Colors.white,
              child: Text('S', style: TextStyle(color: Color(0xFF0F766E), fontWeight: FontWeight.bold)),
            ),
            SizedBox(width: 8),
            Text('شوبلي | Shoply', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAllData),
        ],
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
        const SizedBox(height: 12),
        const Text('عروض الجملة المعتمدة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        if (homeItems.isEmpty)
          const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('لا توجد منتجات معتمدة حالياً.')))
        else
          for (final p in homeItems) _buildProductCard(p),
      ],
    );
  }

  Widget _buildProductCard(Map<String, dynamic> p) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: p['image_url'] != null && p['image_url'] != '' 
            ? Image.network(p['image_url'], width: 50, height: 50, fit: BoxFit.cover) 
            : const Icon(Icons.inventory_2, size: 40, color: Color(0xFF0F766E)),
        title: Text(p['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${_fmtPrice(p['base_price'], p['currency'])} - أقل طلب: ${p['moq']}\nالمورد: ${p['company_name'] ?? ''}'),
        isThreeLine: true,
        onTap: () => _openProductSheet(p),
      ),
    );
  }

  void _openProductSheet(Map<String, dynamic> p) {
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(p['title'] ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F766E))),
            const SizedBox(height: 8),
            Text('السعر: ${_fmtPrice(p['base_price'], p['currency'])} | أقل كمية: ${p['moq']}'),
            Text('المورد: ${p['company_name'] ?? ''} (${p['governorate'] ?? ''})'),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white),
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
                // فلترة المنتجات حسب القسم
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
                subtitle: Text('الكمية: ${r['quantity']} | المحافظة: ${r['delivery_governorate']}'),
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
                'delivery_governorate': _profile['governorate'] ?? 'صنعاء',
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
    
    final isAdmin = _profile['role'] == 'admin' || user.email == 'admin@shoply.com'; // تحديد الأدمن

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.person, color: Color(0xFF0F766E)),
            title: Text(_profile['full_name'] ?? user.email ?? 'مستخدم'),
            subtitle: Text('الدور: ${_profile['role'] ?? 'مشتري'}'),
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
        
        // لوحة التاجر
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
          // عرض منتجات التاجر
          ..._products.where((p) => p['supplier_id'] == _supplier['id']).map((p) => ListTile(
            title: Text(p['title']),
            subtitle: Text('الحالة: ${p['moderation_status']}'),
          )),
          const SizedBox(height: 16),
        ],

        // لوحة الأدمن
        if (isAdmin) ...[
          const Text('لوحة الأدمن', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red)),
          const SizedBox(height: 8),
          // عرض المنتجات المعلقة
          ..._products.where((p) => p['moderation_status'] == 'pending').map((p) => Card(
            color: Colors.yellow[100],
            child: ListTile(
              title: Text(p['title']),
              subtitle: Text('من: ${p['company_name']}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.check, color: Colors.green),
                    onPressed: () async {
                      await db.collection('products').doc(p['id']).update({'moderation_status': 'approved'});
                      _loadAllData();
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.red),
                    onPressed: () async {
                      await db.collection('products').doc(p['id']).update({'moderation_status': 'rejected'});
                      _loadAllData();
                    },
                  ),
                ],
              ),
            ),
          )),
        ],
      ],
    );
  }

  void _openAddProductDialog() {
    final titleCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final moqCtrl = TextEditingController();
    final imgCtrl = TextEditingController();
    String selectedCat = _fixedCategories[0];

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إضافة منتج'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'اسم المنتج')),
              TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر')),
              TextField(controller: moqCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أقل كمية MOQ')),
              TextField(controller: imgCtrl, decoration: const InputDecoration(labelText: 'رابط الصورة (URL)')),
              DropdownButtonFormField<String>(
                value: selectedCat,
                items: _fixedCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => selectedCat = v!,
                decoration: const InputDecoration(labelText: 'القسم'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              await db.collection('products').add({
                'supplier_id': _supplier['id'],
                'company_name': _supplier['company_name'],
                'governorate': _supplier['governorate'],
                'title': titleCtrl.text.trim(),
                'base_price': double.tryParse(priceCtrl.text) ?? 0,
                'moq': int.tryParse(moqCtrl.text) ?? 1,
                'image_url': imgCtrl.text.trim(),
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
              'governorate': 'صنعاء',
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
