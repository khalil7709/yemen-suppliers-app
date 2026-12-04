// Shoply - شوبلي | سوق الجملة في اليمن
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ShoplyApp());
}

class ShoplyApp extends StatelessWidget {
  const ShoplyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Shoply - شوبلي',
      theme: ThemeData(
        primaryColor: const Color(0xFF0F766E),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E)),
        useMaterial3: true,
        fontFamily: 'Cairo',
      ),
      home: const MainShellScreen(),
    );
  }
}

// ================== الشاشة الرئيسية - 5 تبويبات ==================
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});
  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _index = 0;
  final List<Widget> _pages = const [
    HomeScreen(),
    CategoriesScreen(),
    RfqScreen(),
    EscrowScreen(),
    AccountScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F766E),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
              child: const Text('S', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F766E), fontSize: 20)),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Shoply | شوبلي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white)),
                Text('جملة اليمن - بضمان وسيط', style: TextStyle(fontSize: 11, color: Colors.white70)),
              ],
            ),
          ],
        ),
      ),
      body: _pages[_index],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF0F766E),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
          BottomNavigationBarItem(icon: Icon(Icons.category), label: 'الأقسام'),
          BottomNavigationBarItem(icon: Icon(Icons.request_quote), label: 'RFQ'),
          BottomNavigationBarItem(icon: Icon(Icons.shield), label: 'الضمان'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'حسابي'),
        ],
      ),
    );
  }
}

// ================== الرئيسية ==================
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: const Color(0xFF0F766E), borderRadius: BorderRadius.circular(16)),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('أهلاً بك في Shoply', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              SizedBox(height: 6),
              Text('أفضل موردي الجملة في اليمن، بضمان وسيط يحمي فلوسك', style: TextStyle(color: Colors.white70)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text('منتجات منشورة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('products').where('moderation_status', isEqualTo: 'approved').snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            if (snap.data!.docs.isEmpty) return const Text('لا توجد منتجات منشورة بعد، اطلب من التاجر اضافة منتج وانتظر موافقة الأدمن');
            return Column(
              children: snap.data!.docs.map((d) {
                final data = d.data() as Map<String, dynamic>;
                return Card(
                  child: ListTile(
                    leading: data['image_url'] != null && data['image_url'].toString().isNotEmpty
                        ? CachedNetworkImage(imageUrl: data['image_url'], width: 60, height: 60, fit: BoxFit.cover, errorWidget: (c, u, e) => const Icon(Icons.image))
                        : const Icon(Icons.image, size: 50),
                    title: Text(data['name'] ?? ''),
                    subtitle: Text('${data['price'] ?? ''} ر.ي - MOQ: ${data['moq'] ?? ''}'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

// ================== الأقسام - 8 أقسام ثابتة ==================
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});
  final List<Map<String, dynamic>> cats = const [
    {'name': 'مواد غذائية', 'icon': Icons.fastfood},
    {'name': 'ملابس', 'icon': Icons.checkroom},
    {'name': 'إلكترونيات', 'icon': Icons.phone_android},
    {'name': 'مواد بناء', 'icon': Icons.home_work},
    {'name': 'أدوات منزلية', 'icon': Icons.kitchen},
    {'name': 'عطور وتجميل', 'icon': Icons.spa},
    {'name': 'قطع غيار', 'icon': Icons.build},
    {'name': 'أدوات مكتبية', 'icon': Icons.edit},
  ];
  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12),
      itemCount: cats.length,
      itemBuilder: (context, i) {
        return Card(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(cats[i]['icon'], size: 40, color: const Color(0xFF0F766E)),
              const SizedBox(height: 10),
              Text(cats[i]['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        );
      },
    );
  }
}

// ================== اضافة منتج مع صورة ==================
class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key});
  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _moq = TextEditingController();
  final _desc = TextEditingController();
  XFile? _image;
  bool _loading = false;

  Future<void> _pickImage() async {
    final img = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (img != null) setState(() => _image = img);
  }

  Future<void> _save() async {
    if (_name.text.isEmpty || _price.text.isEmpty) return;
    setState(() => _loading = true);
    String imageUrl = '';
    if (_image != null) {
      final ref = FirebaseStorage.instance.ref().child('products/${DateTime.now().millisecondsSinceEpoch}.jpg');
      await ref.putFile(File(_image!.path));
      imageUrl = await ref.getDownloadURL();
    }
    final user = FirebaseAuth.instance.currentUser;
    await FirebaseFirestore.instance.collection('products').add({
      'name': _name.text,
      'price': _price.text,
      'moq': _moq.text,
      'description': _desc.text,
      'image_url': imageUrl,
      'supplier_id': user?.uid,
      'moderation_status': 'pending', // قيد المراجعة - ينتظر موافقة الأدمن
      'created_at': FieldValue.serverTimestamp(),
    });
    setState(() => _loading = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم ارسال المنتج للمراجعة - بانتظار موافقة الأدمن')));
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('اضافة منتج - Shoply')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GestureDetector(
            onTap: _pickImage,
            child: Container(
              height: 180,
              decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(12)),
              child: _image == null
                  ? const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_a_photo, size: 40), Text('اضغط لاختيار صورة المنتج')])
                  : Image.file(File(_image!.path), fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 12),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'اسم المنتج', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر بالريال اليمني', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _moq, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أقل كمية MOQ', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _desc, maxLines: 3, decoration: const InputDecoration(labelText: 'وصف المنتج', border: OutlineInputBorder())),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _loading ? null : _save,
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), padding: const EdgeInsets.all(16)),
            child: _loading ? const CircularProgressIndicator(color: Colors.white) : const Text('ارسال للمراجعة', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

// شاشات مؤقتة - بتكمل في الجزء 2
// ================== الجزء 2 - Shoply | حسابي + لوحة التاجر + لوحة الأدمن ==================

// --- حسابي ---
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('أهلاً بك في Shoply', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () async {
                // تسجيل دخول سريع للتجربة - غيره لاحقاً بشاشة تسجيل كاملة
                await FirebaseAuth.instance.signInAnonymously();
                // ignore: use_build_context_synchronously
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الدخول - الآن اختر نوع حسابك')));
              },
              child: const Text('دخول'),
            ),
          ],
        ),
      );
    }
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('profiles').doc(user.uid).snapshots(),
      builder: (context, snap) {
        String role = 'buyer';
        String name = user.email ?? 'مستخدم Shoply';
        bool isAdmin = false;
        if (snap.hasData && snap.data!.exists) {
          final d = snap.data!.data() as Map<String, dynamic>;
          role = d['role'] ?? 'buyer';
          name = d['name'] ?? name;
          // انت الأدمن - غير هذا الايميل لايميلك
          if (user.email == 'admin@shoply.ye') isAdmin = true;
        }
        // لو انت الأدمن، تظهر لك لوحة الأدمن فوق الكل
        if (isAdmin) return const AdminDashboard();

        if (role == 'supplier') return MerchantDashboard(userId: user.uid, name: name);
        return BuyerDashboard(userId: user.uid, name: name);
      },
    );
  }
}

// ================== لوحة التاجر ==================
class MerchantDashboard extends StatelessWidget {
  final String userId;
  final String name;
  const MerchantDashboard({super.key, required this.userId, required this.name});

  String statusText(String? s) {
    if (s == 'approved') return 'منشور ✅';
    if (s == 'rejected') return 'مرفوض ❌';
    return 'قيد المراجعة ⏳';
  }

  Color statusColor(String? s) {
    if (s == 'approved') return Colors.green;
    if (s == 'rejected') return Colors.red;
    return Colors.orange;
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('متجر $name', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const Text('لوحة التاجر - Shoply', style: TextStyle(color: Colors.grey)),
        const SizedBox(height: 16),
        // 3 كروت أرقام
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('products').where('supplier_id', isEqualTo: userId).snapshots(),
          builder: (context, snap) {
            int total = snap.hasData ? snap.data!.docs.length : 0;
            int approved = 0;
            int pending = 0;
            if (snap.hasData) {
              for (var d in snap.data!.docs) {
                final m = d.data() as Map<String, dynamic>;
                if (m['moderation_status'] == 'approved') approved++;
                if (m['moderation_status'] == 'pending') pending++;
              }
            }
            return Row(
              children: [
                Expanded(child: _statCard('منتجاتي', '$total', Icons.inventory)),
                const SizedBox(width: 8),
                Expanded(child: _statCard('منشورة', '$approved', Icons.check_circle)),
                const SizedBox(width: 8),
                Expanded(child: _statCard('قيد المراجعة', '$pending', Icons.hourglass_top)),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddProductScreen())),
          icon: const Icon(Icons.add),
          label: const Text('اضافة منتج جديد + صورة'),
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E), foregroundColor: Colors.white, padding: const EdgeInsets.all(14)),
        ),
        const SizedBox(height: 20),
        const Text('منتجاتي وحالتها', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('products').where('supplier_id', isEqualTo: userId).orderBy('created_at', descending: true).snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            if (snap.data!.docs.isEmpty) return const Text('ما عندك منتجات بعد، اضغط اضافة منتج فوق');
            return Column(
              children: snap.data!.docs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final st = data['moderation_status'] as String?;
                return Card(
                  child: ListTile(
                    leading: data['image_url'] != null && data['image_url'].toString().isNotEmpty
                        ? CachedNetworkImage(imageUrl: data['image_url'], width: 55, height: 55, fit: BoxFit.cover, errorWidget: (c, u, e) => const Icon(Icons.image))
                        : const Icon(Icons.image, size: 45),
                    title: Text(data['name'] ?? ''),
                    subtitle: Text('${data['price'] ?? ''} ر.ي'),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: statusColor(st).withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                      child: Text(statusText(st), style: TextStyle(color: statusColor(st), fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                    onTap: () {
                      // تعديل بسيط: حذف المنتج
                      showDialog(context: context, builder: (_) => AlertDialog(
                        title: Text(data['name'] ?? ''),
                        content: const Text('هل تريد حذف هذا المنتج؟'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context), child: const Text('الغاء')),
                          TextButton(onPressed: () async {
                            await FirebaseFirestore.instance.collection('products').doc(doc.id).delete();
                            // ignore: use_build_context_synchronously
                            Navigator.pop(context);
                          }, child: const Text('حذف', style: TextStyle(color: Colors.red))),
                        ],
                      ));
                    },
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _statCard(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5)]),
      child: Column(children: [Icon(icon, color: const Color(0xFF0F766E)), const SizedBox(height: 6), Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey))]),
    );
  }
}

// ================== لوحة المتسوق ==================
class BuyerDashboard extends StatelessWidget {
  final String userId;
  final String name;
  const BuyerDashboard({super.key, required this.userId, required this.name});
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('أهلاً $name', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const Text('حساب متسوق - Shoply'),
        const SizedBox(height: 16),
        ListTile(leading: const Icon(Icons.shopping_bag), title: const Text('طلباتي'), onTap: () {}),
        ListTile(leading: const Icon(Icons.request_quote), title: const Text('طلبات RFQ حقي'), onTap: () {}),
        ListTile(leading: const Icon(Icons.favorite), title: const Text('المفضلة'), onTap: () {}),
        ListTile(
          leading: const Icon(Icons.store),
          title: const Text('تحول لحساب تاجر؟'),
          subtitle: const Text('سجل كتاجر وابدأ البيع في Shoply'),
          onTap: () async {
            await FirebaseFirestore.instance.collection('profiles').doc(userId).update({'role': 'supplier'});
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحويلك لتاجر - أعد فتح حسابي')));
          },
        ),
      ],
    );
  }
}

// ================== لوحة الأدمن ==================
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> with SingleTickerProviderStateMixin {
  late TabController _tab;
  @override
  void initState() { super.initState(); _tab = TabController(length: 2, vsync: this); }
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(color: const Color(0xFF0F766E), padding: const EdgeInsets.all(16), width: double.infinity, child: const Text('لوحة الأدمن - Shoply 👑\nانت فقط تشوف هذه اللوحة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
        TabBar(controller: _tab, labelColor: const Color(0xFF0F766E), tabs: const [Tab(text: 'منتجات قيد المراجعة'), Tab(text: 'تجار جدد')]),
        Expanded(
          child: TabBarView(
            controller: _tab,
            children: [
              // 1 - المنتجات المعلقة
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('products').where('moderation_status', isEqualTo: 'pending').snapshots(),
                builder: (context, snap) {
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  if (snap.data!.docs.isEmpty) return const Center(child: Text('لا توجد منتجات للمراجعة 🎉'));
                  return ListView(
                    children: snap.data!.docs.map((doc) {
                      final d = doc.data() as Map<String, dynamic>;
                      return Card(
                        margin: const EdgeInsets.all(8),
                        child: ListTile(
                          leading: d['image_url'] != null && d['image_url'].toString().isNotEmpty
                              ? CachedNetworkImage(imageUrl: d['image_url'], width: 55, height: 55, fit: BoxFit.cover, errorWidget: (c, u, e) => const Icon(Icons.image))
                              : const Icon(Icons.image, size: 45),
                          title: Text(d['name'] ?? ''),
                          subtitle: Text('${d['price'] ?? ''} ر.ي'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(icon: const Icon(Icons.check, color: Colors.green), onPressed: () => FirebaseFirestore.instance.collection('products').doc(doc.id).update({'moderation_status': 'approved'})),
                              IconButton(icon: const Icon(Icons.close, color: Colors.red), onPressed: () => FirebaseFirestore.instance.collection('products').doc(doc.id).update({'moderation_status': 'rejected'})),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              // 2 - التجار الجدد
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('profiles').where('role', isEqualTo: 'supplier').snapshots(),
                builder: (context, snap) {
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  if (snap.data!.docs.isEmpty) return const Center(child: Text('لا يوجد تجار بعد'));
                  return ListView(
                    children: snap.data!.docs.map((doc) {
                      final d = doc.data() as Map<String, dynamic>;
                      return ListTile(title: Text(d['name'] ?? 'تاجر'), subtitle: Text(d['phone'] ?? ''), leading: const Icon(Icons.store));
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ================== RFQ + الضمان - نسخ كاملة ==================
class RfqScreen extends StatelessWidget {
  const RfqScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: const [
      Text('اطلب عرض سعر RFQ', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      SizedBox(height: 8),
      Text('اكتب ايش تحتاج، والتجار في Shoply بيرسلوا لك عروضهم'),
      SizedBox(height: 16),
      TextField(decoration: InputDecoration(labelText: 'ايش المنتج اللي تحتاجه؟', border: OutlineInputBorder())),
      SizedBox(height: 12),
      TextField(decoration: InputDecoration(labelText: 'الكمية', border: OutlineInputBorder())),
      SizedBox(height: 12),
      TextField(decoration: InputDecoration(labelText: 'مدينتك - صنعاء، عدن، المكلا...', border: OutlineInputBorder())),
    ]);
  }
}

class EscrowScreen extends StatelessWidget {
  const EscrowScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('ضمان Shoply 🛡️', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        SizedBox(height: 12),
        Text('1. تدفع لـ Shoply، مو للتاجر مباشرة'),
        Text('2. التاجر يرسل البضاعة'),
        Text('3. تتأكد من البضاعة وتستلمها'),
        Text('4. نرسل الفلوس للتاجر - اذا فيه مشكلة نرجع لك فلوسك'),
      ]),
    );
  }
}
