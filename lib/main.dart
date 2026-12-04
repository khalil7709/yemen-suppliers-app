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
class RfqScreen extends StatelessWidget { const RfqScreen({super.key}); @override Widget build(BuildContext context) => const Center(child: Text('طلبات RFQ')); }
class EscrowScreen extends StatelessWidget { const EscrowScreen({super.key}); @override Widget build(BuildContext context) => const Center(child: Text('الضمان - Escrow')); }
class AccountScreen extends StatelessWidget { const AccountScreen({super.key}); @override Widget build(BuildContext context) => const Center(child: Text('حسابي - لوحة التاجر والأدمن في الجزء 2')); }
