import 'package:flutter/material.dart';
import 'ui.dart';
import 'store_page.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_fonts/google_fonts.dart';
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

// ═════════════ Firebase shortcuts ═════════════
final FirebaseFirestore db = FirebaseFirestore.instance;
final FirebaseAuth auth = FirebaseAuth.instance;

// ═════════════ إعدادات عامة ═════════════
const String cloudName = 'xdjz61tm';
const String uploadPreset = 'shoply';
const String annualFeeText = 'قيمة الاشتراك السنوي: (سيتم تحديدها)';
const String transferDetailsText = 'بيانات التحويل: (سيتم إضافتها)';

const List<String> kCategories = [
  'مواد غذائية', 'ملابس', 'إلكترونيات', 'مواد بناء',
  'أدوات منزلية', 'عطور وتجميل', 'قطع غيار', 'أدوات مكتبية',
];

// ═════════════ الألوان ═════════════
class C {
  static const ink = Color(0xFF0B2E2C);
  static const teal = Color(0xFF0F766E);
  static const tealSoft = Color(0xFFDFF0ED);
  static const gold = Color(0xFFC8963E);
  static const goldSoft = Color(0xFFFAF0DA);
  static const bg = Color(0xFFF3F5F4);
  static const card = Colors.white;
  static const line = Color(0xFFE1E7E5);
  static const muted = Color(0xFF66777A);
  static const danger = Color(0xFFB42318);
  static const success = Color(0xFF15803D);
  static const warn = Color(0xFFB45309);
  static const whatsapp = Color(0xFF1FA855);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: C.teal, primary: C.teal, secondary: C.gold),
    scaffoldBackgroundColor: C.bg,
  );
  RoundedRectangleBorder shape(double r) => RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c, width: w));
  return base.copyWith(
    textTheme: GoogleFonts.cairoTextTheme(base.textTheme).apply(bodyColor: C.ink, displayColor: C.ink),
    appBarTheme: AppBarTheme(backgroundColor: C.ink, foregroundColor: Colors.white, elevation: 0, centerTitle: false, titleTextStyle: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
    cardTheme: CardThemeData(color: C.card, elevation: 0, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: C.line))),
    elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(backgroundColor: C.teal, foregroundColor: Colors.white, minimumSize: const Size(0, 48), elevation: 0, shape: shape(12), textStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 14))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(0, 48), shape: shape(12), textStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(foregroundColor: C.teal, minimumSize: const Size(0, 48), side: const BorderSide(color: C.teal), shape: shape(12), textStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: C.teal, textStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700))),
    inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14), border: border(C.line), enabledBorder: border(C.line), focusedBorder: border(C.teal, 1.8)),
    tabBarTheme: TabBarThemeData(labelColor: Colors.white, unselectedLabelColor: Colors.white60, indicatorColor: C.gold, indicatorSize: TabBarIndicatorSize.tab, dividerColor: Colors.transparent, labelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700)),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(backgroundColor: Colors.white, selectedItemColor: C.teal, unselectedItemColor: C.muted, selectedLabelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 12), unselectedLabelStyle: GoogleFonts.cairo(fontSize: 12)),
    chipTheme: base.chipTheme.copyWith(selectedColor: C.tealSoft, side: const BorderSide(color: C.line), shape: shape(10), labelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w600)),
    dialogTheme: DialogThemeData(backgroundColor: Colors.white, shape: shape(20)),
  );
}

// ═════════════ دوال مساعدة ═════════════
void snack(BuildContext c, String m) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating, backgroundColor: C.ink));
}

String fmtPrice(dynamic amount, [String? curr]) {
  final n = amount is num ? amount : (num.tryParse('$amount') ?? 0);
  final s = n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(2);
  final parts = s.split('.');
  final i = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  final sym = curr == 'USD' ? '\$' : curr == 'SAR' ? 'ر.س' : 'ر.ي';
  return '$i${parts.length > 1 ? '.${parts[1]}' : ''} $sym';
}

String fmtDate(dynamic ts) {
  if (ts is Timestamp) {
    final d = ts.toDate();
    return '${d.year}/${d.month}/${d.day}';
  }
  return '';
}

Future<void> openWhatsApp(BuildContext context, String? phone, String text) async {
  var p = (phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  if (p.isEmpty) {
    snack(context, 'لا يوجد رقم واتساب لهذا المتجر');
    return;
  }
  if (p.startsWith('00')) p = p.substring(2);
  if (p.startsWith('0')) p = p.substring(1);
  if (!p.startsWith('967')) p = '967$p';
  final ok = await launchUrl(Uri.parse('https://wa.me/$p?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) snack(context, 'تعذر فتح واتساب');
}

Future<String?> uploadImageToCloudinary() async {
  final picker = ImagePicker();
  final XFile? image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 70, maxWidth: 1600);
  if (image == null) return null;
  final bytes = await image.readAsBytes();
  if (bytes.length > 6 * 1024 * 1024) throw Exception('الصورة كبيرة (الحد 6 ميجا)');
  final url = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');
  final response = await http.post(url, body: {'file': 'data:image/jpeg;base64,${base64Encode(bytes)}', 'upload_preset': uploadPreset});
  final data = jsonDecode(response.body);
  final secureUrl = data['secure_url'];
  if (secureUrl == null) throw Exception('فشل رفع الصورة');
  return secureUrl.toString();
}

Future<bool> confirmDialog(BuildContext context, String title, String body, {String ok = 'تأكيد', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('تراجع')),
        ElevatedButton(style: danger ? ElevatedButton.styleFrom(backgroundColor: C.danger) : null, onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}

Future<String?> askReason(BuildContext context, String title) async {
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: ctrl, maxLines: 3, decoration: const InputDecoration(hintText: 'اكتب السبب الذي سيظهر للتاجر')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: C.danger), onPressed: () { if (ctrl.text.trim().isEmpty) return; Navigator.pop(ctx, ctrl.text.trim()); }, child: const Text('تأكيد')),
      ],
    ),
  );
}

(String, Color) supplierStatusInfo(String s) => switch (s) {
      'approved' => ('موثّق', C.success), 'under_review' => ('قيد المراجعة', C.warn), 'rejected' => ('مرفوض', C.danger), 'suspended' => ('موقوف', C.danger), _ => ('غير موثّق', C.muted),
    };

(String, Color) productStatusInfo(String s) => switch (s) {
      'approved' => ('معتمد', C.success), 'pending' => ('بانتظار المراجعة', C.warn), 'rejected' => ('مرفوض', C.danger), 'suspended' => ('موقوف', C.danger), _ => (s, C.muted),
    };

(String, Color) dealStatusInfo(String s) => switch (s) {
      'pending' => ('بانتظار الدفع', C.warn), 'receipt_submitted' => ('إيصال بانتظار التأكيد', C.warn), 'paid' => ('المبلغ محجوز لدى المنصة', C.teal), 'shipped' => ('تم الشحن', C.teal), 'completed' => ('مكتملة', C.success), 'cancelled' => ('ملغاة', C.muted), 'disputed' => ('نزاع', C.danger), _ => (s, C.muted),
    };

// ═════════════ عناصر واجهة مشتركة ═════════════
class StatusChip extends StatelessWidget {
  final String text;
  final Color color;
  const StatusChip(this.text, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}

class InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;
  const InfoChip(this.icon, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: C.line)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 14, color: C.muted), const SizedBox(width: 4), Text(text, style: const TextStyle(fontSize: 12, color: C.muted))]),
      );
}

class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(8), border: Border.all(color: C.gold.withValues(alpha: 0.5))),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.verified, size: 14, color: C.gold), SizedBox(width: 3), Text('موثّق', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF8A5F17)))]),
      );
}

class StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  const StatCard(this.icon, this.label, this.value, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 22)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.muted)),
            ])),
          ]),
        ),
      );
}

class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionHeader(this.title, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
        child: Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))), if (trailing != null) trailing!]),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? hint;
  final Widget? action;
  const EmptyState(this.icon, this.title, {super.key, this.hint, this.action});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 52, color: C.line),
            const SizedBox(height: 10),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            if (hint != null) ...[const SizedBox(height: 4), Text(hint!, textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 13))],
            if (action != null) ...[const SizedBox(height: 14), action!],
          ]),
        ),
      );
}

class StoreAvatar extends StatelessWidget {
  final Map<String, dynamic> s;
  final double size;
  const StoreAvatar(this.s, {super.key, this.size = 56});
  @override
  Widget build(BuildContext context) {
    final logo = (s['logo_url'] ?? '').toString();
    final name = (s['company_name'] ?? '؟').toString();
    final letter = Center(child: Text(name.isEmpty ? '؟' : name.substring(0, 1), style: TextStyle(fontSize: size * 0.42, fontWeight: FontWeight.w800, color: const Color(0xFF8A5F17))));
    return Container(
      width: size, height: size, clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(size * 0.28), border: Border.all(color: Colors.white, width: 3)),
      child: logo.isEmpty ? letter : Image.network(logo, fit: BoxFit.cover, errorBuilder: (_, __, ___) => letter),
    );
  }
}

class ProductCard extends StatelessWidget {
  final Map<String, dynamic> p;
  final VoidCallback onTap;
  const ProductCard({super.key, required this.p, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final img = (p['image_url'] ?? '').toString();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: img.isEmpty
                ? Container(color: C.bg, child: const Icon(Icons.image, size: 44, color: C.line))
                : Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: C.bg, child: const Icon(Icons.broken_image, color: C.line))),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((p['title'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 2),
              Text(fmtPrice(p['base_price'], p['currency']), style: const TextStyle(color: C.teal, fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 4),
              Row(children: [
                const Icon(Icons.storefront, size: 13, color: C.muted),
                const SizedBox(width: 4),
                Expanded(child: Text((p['company_name'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: C.muted))),
              ]),
              Text('أقل طلب: ${p['moq'] ?? 1}', style: const TextStyle(fontSize: 11, color: C.muted)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ═════════════ فتح صفقة ضمان ═════════════
Future<void> startEscrowDeal(BuildContext context, Map<String, dynamic> p) async {
  final user = auth.currentUser;
  if (user == null) {
    snack(context, 'سجّل الدخول من تبويب حسابي أولاً');
    return;
  }
  final moq = p['moq'] is num ? (p['moq'] as num).toInt() : 1;
  final ctrl = TextEditingController(text: '$moq');
  final qty = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('كمية الصفقة'),
      content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'الكمية (الحد الأدنى $moq)')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () { final q = int.tryParse(ctrl.text) ?? 0; if (q < moq) return; Navigator.pop(ctx, q); }, child: const Text('متابعة')),
      ],
    ),
  );
  if (qty == null || !context.mounted) return;
  final price = p['base_price'] is num ? p['base_price'] as num : 0;
  try {
    await db.collection('escrow_deals').add({
      'buyer_id': user.uid, 'supplier_id': p['supplier_id'], 'product_id': p['id'], 'product_title': p['title'], 'quantity': qty, 'unit_price': price, 'currency': p['currency'] ?? 'YER', 'total_amount': price * qty, 'status': 'pending', 'created_at': FieldValue.serverTimestamp(),
    });
    if (context.mounted) snack(context, 'تم فتح الصفقة، تابعها من تبويب الضمان');
  } catch (e) {
    if (context.mounted) snack(context, 'تعذر فتح الصفقة: $e');
  }
}

// ═════════════ تفاصيل المنتج ═════════════
void showProductSheet(BuildContext context, Map<String, dynamic> p) {
  final img = (p['image_url'] ?? '').toString();
  showModalBottomSheet(
    context: context, isScrollControlled: true, showDragHandle: true, backgroundColor: Colors.white,
    builder: (sheetCtx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (img.isNotEmpty) ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.network(img, height: 240, fit: BoxFit.cover)),
          const SizedBox(height: 14),
          Text((p['title'] ?? '').toString(), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(fmtPrice(p['base_price'], p['currency']), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.teal)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [InfoChip(Icons.inventory_2_outlined, 'أقل كمية: ${p['moq'] ?? 1}'), if (p['category'] != null) InfoChip(Icons.category_outlined, '${p['category']}')]),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.storefront, color: C.gold),
              title: Text((p['company_name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('زيارة المتجر ومشاهدة كل منتجاته'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () {
                Navigator.pop(sheetCtx);
                if (p['supplier_id'] != null) Navigator.push(context, MaterialPageRoute(builder: (_) => StorePage(supplierId: p['supplier_id'].toString())));
              },
            ),
          ),
          const SizedBox(height: 14),
          const Text('الوصف', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text((p['description'] ?? '').toString().isEmpty ? 'لا يوجد وصف' : p['description'].toString()),
          const SizedBox(height: 18),
          ElevatedButton.icon(icon: const Icon(Icons.shield_outlined), label: const Text('فتح صفقة ضمان'), onPressed: () { Navigator.pop(sheetCtx); startEscrowDeal(context, p); }),
        ]),
      ),
    ),
  );
}

// ═════════════ صفحة المتجر العامة ═════════════
class StorePage extends StatefulWidget {
  final String supplierId;
  const StorePage({super.key, required this.supplierId});
  @override
  State<StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<StorePage> {
  String _q = '';
  String _cat = 'الكل';

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: db.collection('suppliers').doc(widget.supplierId).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return _unavailable('تعذر تحميل المتجر');
        if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final data = snap.data!.data();
        if (data == null || data['status'] != 'approved') return _unavailable('هذا المتجر غير متاح حالياً');
        final s = {'id': snap.data!.id, ...data};
        return Scaffold(body: _products(s));
      },
    );
  }

  Widget _unavailable(String msg) => Scaffold(appBar: AppBar(), body: EmptyState(Icons.store_mall_directory_outlined, msg));

  Widget _products(Map<String, dynamic> s) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db.collection('products').where('supplier_id', isEqualTo: s['id']).where('moderation_status', isEqualTo: 'approved').snapshots(),
      builder: (context, ps) {
        final all = ps.data?.docs.map((d) => {'id': d.id, ...d.data()}).toList() ?? [];
        final cats = <String>{for (final p in all) if (p['category'] != null) p['category'].toString()}.toList();
        final q = _q.toLowerCase();
        final shown = all.where((p) {
          final okCat = _cat == 'الكل' || p['category'] == _cat;
          final okQ = q.isEmpty || (p['title'] ?? '').toString().toLowerCase().contains(q);
          return okCat && okQ;
        }).toList();

        return CustomScrollView(slivers: [
          SliverToBoxAdapter(child: _header(s, all.length, cats.length)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(onChanged: (v) => setState(() => _q = v.trim()), decoration: const InputDecoration(hintText: 'ابحث داخل المتجر', prefixIcon: Icon(Icons.search))),
            ),
          ),
          if (cats.length > 1)
            SliverToBoxAdapter(
              child: SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final c in ['الكل', ...cats])
                      Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ChoiceChip(label: Text(c), selected: _cat == c, onSelected: (_) => setState(() => _cat = c))),
                  ],
                ),
              ),
            ),
          if (shown.isEmpty)
            SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.only(top: 40), child: EmptyState(Icons.inventory_2_outlined, all.isEmpty ? 'لم يضف هذا المتجر منتجات بعد' : 'لا توجد نتائج مطابقة')))
          else
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.72),
                delegate: SliverChildBuilderDelegate((_, i) => ProductCard(p: shown[i], onTap: () => showProductSheet(context, shown[i])), childCount: shown.length),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ]);
      },
    );
  }

  Widget _header(Map<String, dynamic> s, int productCount, int catCount) {
    final cover = (s['cover_url'] ?? '').toString();
    final desc = (s['description'] ?? '').toString();
    final city = (s['city'] ?? '').toString();
    final top = MediaQuery.of(context).padding.top;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Stack(clipBehavior: Clip.none, children: [
        Container(
          height: 170 + top * 0.3, width: double.infinity,
          decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [C.ink, C.teal]), image: cover.isEmpty ? null : DecorationImage(image: NetworkImage(cover), fit: BoxFit.cover)),
        ),
        PositionedDirectional(top: top + 6, start: 6, child: Container(decoration: const BoxDecoration(color: Colors.black38, shape: BoxShape.circle), child: const BackButton(color: Colors.white))),
        PositionedDirectional(bottom: -36, start: 16, child: StoreAvatar(s, size: 84)),
      ]),
      const SizedBox(height: 44),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Flexible(child: Text((s['company_name'] ?? '').toString(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))), const SizedBox(width: 8), const VerifiedBadge()]),
          if (city.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(children: [const Icon(Icons.place_outlined, size: 16, color: C.muted), const SizedBox(width: 4), Text(city, style: const TextStyle(color: C.muted))]),
          ],
          if (desc.isNotEmpty) ...[const SizedBox(height: 10), Text(desc, style: const TextStyle(height: 1.6))],
          const SizedBox(height: 14),
          Row(children: [Expanded(child: StatCard(Icons.inventory_2_outlined, 'منتج', '$productCount', C.teal)), const SizedBox(width: 10), Expanded(child: StatCard(Icons.category_outlined, 'قسم', '$catCount', C.gold))]),
          if ((s['whatsapp'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: C.whatsapp), icon: const Icon(Icons.chat), label: const Text('تواصل عبر واتساب'), onPressed: () => openWhatsApp(context, s['whatsapp'].toString(), 'مرحباً، أتواصل معكم من تطبيق شوبلي بخصوص منتجاتكم'))),
          ],
        ]),
      ),
    ]);
  }
}

// ═════════════ بطاقة متجر (للمول) ═════════════
class StoreCard extends StatelessWidget {
  final Map<String, dynamic> s;
  const StoreCard(this.s, {super.key});
  @override
  Widget build(BuildContext context) {
    final cover = (s['cover_url'] ?? '').toString();
    final city = (s['city'] ?? '').toString();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StorePage(supplierId: s['id']))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(height: 70, decoration: BoxDecoration(gradient: const LinearGradient(colors: [C.ink, C.teal]), image: cover.isEmpty ? null : DecorationImage(image: NetworkImage(cover), fit: BoxFit.cover))),
            PositionedDirectional(bottom: -22, start: 10, child: StoreAvatar(s, size: 52)),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 28, 10, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((s['company_name'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Row(children: [const Icon(Icons.verified, size: 13, color: C.gold), const SizedBox(width: 3), Expanded(child: Text(city.isEmpty ? 'متجر موثّق' : city, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.muted)))]),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ═════════════ شريط "متاجر المول" في الرئيسية ═════════════
class StoresStrip extends StatelessWidget {
  const StoresStrip({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db.collection('suppliers').where('status', isEqualTo: 'approved').limit(12).snapshots(),
      builder: (context, snap) {
        final stores = snap.data?.docs.map((d) => {'id': d.id, ...d.data()}).toList() ?? [];
        if (stores.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionHeader('متاجر المول', trailing: TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoresDirectoryPage())), child: const Text('عرض الكل'))),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: stores.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) {
                final s = stores[i];
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StorePage(supplierId: s['id']))
