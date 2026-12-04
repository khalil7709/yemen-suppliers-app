import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:io';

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

class ShoplyApp extends StatelessWidget {
  const ShoplyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Shoply',
      theme: ThemeData(
        primaryColor: const Color(0xFF0F766E),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E)),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  final List<Widget> _pages = const [ShopHome(), RfqScreen(), EscrowScreen(), AccountScreen()];
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shoply | شوبلي'),
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
      ),
      body: _pages[_index],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        selectedItemColor: const Color(0xFF0F766E),
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        onTap: (i) => setState(() => _index = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
          BottomNavigationBarItem(icon: Icon(Icons.request_quote), label: 'اطلب سعر'),
          BottomNavigationBarItem(icon: Icon(Icons.shield), label: 'الضمان'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'حسابي'),
        ],
      ),
    );
  }
}

class ShopHome extends StatelessWidget {
  const ShopHome({super.key});
  final List<String> cats = const ['مواد غذائية', 'إلكترونيات', 'ملابس', 'مواد بناء', 'أدوات منزلية', 'قطع غيار', 'مستلزمات طبية', 'أخرى'];
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('أهلاً بك في Shoply', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const Text('سوق الجملة في اليمن بضمان وسيط'),
        const SizedBox(height: 16),
        SizedBox(
          height: 45,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: cats.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => Chip(label: Text(cats[i])),
          ),
        ),
        const SizedBox(height: 16),
        const Text('منتجات منشورة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('products').where('moderation_status', isEqualTo: 'approved').snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            if (snap.data!.docs.isEmpty) return const Text('لا توجد منتجات منشورة بعد');
            return Column(
              children: snap.data!.docs.map((doc) {
                final d = doc.data() as Map<String, dynamic>;
                return Card(
                  child: ListTile(
                    leading: d['image_url'] != null && d['image_url'].toString().isNotEmpty
                        ? CachedNetworkImage(imageUrl: d['image_url'], width: 55, height: 55, fit: BoxFit.cover, errorWidget: (c, u, e) => const Icon(Icons.image))
                        : const Icon(Icons.image, size: 45),
                    title: Text(d['name'] ?? ''),
                    subtitle: Text('${d['price'] ?? ''} ر.ي'),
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

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key});
  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _name = TextEditingController();
  final _price = TextEditingController();
  XFile? _image;
  bool _loading = false;

  Future<void> _pick() async {
    final img = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (img != null) setState(() => _image = img);
  }

  Future<void> _save() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _name.text.isEmpty || _price.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('املأ الاسم والسعر')));
      return;
    }
    setState(() => _loading = true);
    String imageUrl = '';
    if (_image != null) {
      final ref = FirebaseStorage.instance.ref().child('products/${DateTime.now().millisecondsSinceEpoch}.jpg');
      await ref.putFile(File(_image!.path));
      imageUrl = await ref.getDownloadURL();
    }
    await FirebaseFirestore.instance.collection('products').add({
      'name': _name.text,
      'price': _price.text,
      'image_url': imageUrl,
      'supplier_id': user.uid,
      'moderation_status': 'pending',
      'created_at': FieldValue.serverTimestamp(),
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم ارسال المنتج للمراجعة')));
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('اضافة منتج')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GestureDetector(
            onTap: _pick,
            child: Container(
              height: 160,
              decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(12)),
              child: _image == null ? const Center(child: Text('اضغط لاختيار صورة المنتج')) : Image.file(File(_image!.path), fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 16),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'اسم المنتج', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر ر.ي', border: OutlineInputBorder())),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: _loading ? null : _save, child: Text(_loading ? 'جاري الرفع...' : 'ارسال للمراجعة')),
        ],
      ),
    );
  }
}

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
                await FirebaseAuth.instance.signInAnonymously();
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
        }
        if (user.email == 'a715698920@gmail.com') isAdmin = true;
        if (isAdmin) return const AdminDashboard();
        if (role == 'supplier') return MerchantDashboard(userId: user.uid, name: name);
        return BuyerDashboard(userId: user.uid, name: name);
      },
    );
  }
}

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
        const Text('لوحة التاجر - Shoply'),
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
          stream: FirebaseFirestore.instance.collection('products').where('supplier_id', isEqualTo: userId).snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            if (snap.data!.docs.isEmpty) return const Text('ما عندك منتجات بعد');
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
                    trailing: Text(statusText(st), style: TextStyle(color: statusColor(st), fontWeight: FontWeight.bold)),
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
        ListTile(
          leading: const Icon(Icons.store),
          title: const Text('تحول لحساب تاجر؟'),
          subtitle: const Text('سجل كتاجر وابدأ البيع في Shoply'),
          onTap: () async {
            await FirebaseFirestore.instance.collection('profiles').doc(userId).set({'role': 'supplier', 'name': name}, SetOptions(merge: true));
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحويلك لتاجر')));
          },
        ),
      ],
    );
  }
}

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
        Container(color: const Color(0xFF0F766E), padding: const EdgeInsets.all(16), width: double.infinity, child: const Text('لوحة الأدمن - Shoply 👑', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
        TabBar(controller: _tab, labelColor: const Color(0xFF0F766E), tabs: const [Tab(text: 'منتجات قيد المراجعة'), Tab(text: 'تجار جدد')]),
        Expanded(
          child: TabBarView(
            controller: _tab,
            children: [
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
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('profiles').where('role', isEqualTo: 'supplier').snapshots(),
                builder: (context, snap) {
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  if (snap.data!.docs.isEmpty) return const Center(child: Text('لا يوجد تجار بعد'));
                  return ListView(
                    children: snap.data!.docs.map((doc) {
                      final d = doc.data() as Map<String, dynamic>;
                      return ListTile(title: Text(d['name'] ?? 'تاجر'), leading: const Icon(Icons.store));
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
        Text('ضمان Shoply', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        SizedBox(height: 12),
        Text('1. تدفع لـ Shoply، مو للتاجر مباشرة'),
        Text('2. التاجر يرسل البضاعة'),
        Text('3. تتأكد من البضاعة وتستلمها'),
        Text('4. نرسل الفلوس للتاجر'),
      ]),
    );
  }
}
