import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

// ───────────── Firebase shortcuts ─────────────
final FirebaseFirestore fdb = FirebaseFirestore.instance;
final FirebaseAuth fauth = FirebaseAuth.instance;

// ───────────── إعدادات عامة (انقلها من main.dart) ─────────────
const String cloudName = 'xdjz61tm';
const String uploadPreset = 'shoply';
const String annualFeeText = 'قيمة الاشتراك السنوي: (سيتم تحديدها)';
const String transferDetailsText = 'بيانات التحويل: (سيتم إضافتها)';

const List<String> kCategories = [
  'مواد غذائية', 'ملابس', 'إلكترونيات', 'مواد بناء',
  'أدوات منزلية', 'عطور وتجميل', 'قطع غيار', 'أدوات مكتبية',
];

// ───────────── الألوان: أخضر زيتي عميق + ذهبي البن ─────────────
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
    colorScheme: ColorScheme.fromSeed(
      seedColor: C.teal,
      primary: C.teal,
      secondary: C.gold,
    ),
    scaffoldBackgroundColor: C.bg,
  );
  RoundedRectangleBorder shape(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c, width: w),
      );
  return base.copyWith(
    textTheme: GoogleFonts.cairoTextTheme(base.textTheme)
        .apply(bodyColor: C.ink, displayColor: C.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: C.ink,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.cairo(
          fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: C.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: C.line),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: C.teal,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        elevation: 0,
        shape: shape(12),
        textStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: shape(12),
        textStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.teal,
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: C.teal),
        shape: shape(12),
        textStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: C.teal,
        textStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(C.line),
      enabledBorder: border(C.line),
      focusedBorder: border(C.teal, 1.8),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: Colors.white,
      unselectedLabelColor: Colors.white60,
      indicatorColor: C.gold,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      labelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: C.teal,
      unselectedItemColor: C.muted,
      selectedLabelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 12),
      unselectedLabelStyle: GoogleFonts.cairo(fontSize: 12),
    ),
    chipTheme: base.chipTheme.copyWith(
      selectedColor: C.tealSoft,
      side: const BorderSide(color: C.line),
      shape: shape(10),
      labelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w600),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: shape(20),
    ),
  );
}

// ───────────── دوال مساعدة ─────────────
void snack(BuildContext c, String m) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(m),
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.ink,
    ));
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
  final ok = await launchUrl(
    Uri.parse('https://wa.me/$p?text=${Uri.encodeComponent(text)}'),
    mode: LaunchMode.externalApplication,
  );
  if (!ok && context.mounted) snack(context, 'تعذر فتح واتساب');
}

Future<String?> uploadImageToCloudinary() async {
  final picker = ImagePicker();
  final XFile? image = await picker.pickImage(
    source: ImageSource.gallery,
    imageQuality: 70,
    maxWidth: 1600,
  );
  if (image == null) return null;
  final bytes = await image.readAsBytes();
  if (bytes.length > 6 * 1024 * 1024) throw Exception('الصورة كبيرة (الحد 6 ميجا)');
  final url = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');
  final response = await http.post(url, body: {
    'file': 'data:image/jpeg;base64,${base64Encode(bytes)}',
    'upload_preset': uploadPreset,
  });
  final data = jsonDecode(response.body);
  final secureUrl = data['secure_url'];
  if (secureUrl == null) throw Exception('فشل رفع الصورة');
  return secureUrl.toString();
}

Future<bool> confirmDialog(BuildContext context, String title, String body,
    {String ok = 'تأكيد', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('تراجع')),
        ElevatedButton(
          style: danger ? ElevatedButton.styleFrom(backgroundColor: C.danger) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok),
        ),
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
      content: TextField(
        controller: ctrl,
        maxLines: 3,
        decoration: const InputDecoration(hintText: 'اكتب السبب الذي سيظهر للتاجر'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: C.danger),
          onPressed: () {
            if (ctrl.text.trim().isEmpty) return;
            Navigator.pop(ctx, ctrl.text.trim());
          },
          child: const Text('تأكيد'),
        ),
      ],
    ),
  );
}

// ───────────── الحالات (نص + لون) ─────────────
(String, Color) supplierStatusInfo(String s) => switch (s) {
      'approved' => ('موثّق', C.success),
      'under_review' => ('قيد المراجعة', C.warn),
      'rejected' => ('مرفوض', C.danger),
      'suspended' => ('موقوف', C.danger),
      _ => ('غير موثّق', C.muted),
    };

(String, Color) productStatusInfo(String s) => switch (s) {
      'approved' => ('معتمد', C.success),
      'pending' => ('بانتظار المراجعة', C.warn),
      'rejected' => ('مرفوض', C.danger),
      'suspended' => ('موقوف', C.danger),
      _ => (s, C.muted),
    };

(String, Color) dealStatusInfo(String s) => switch (s) {
      'pending' => ('بانتظار الدفع', C.warn),
      'receipt_submitted' => ('إيصال بانتظار التأكيد', C.warn),
      'paid' => ('المبلغ محجوز لدى المنصة', C.teal),
      'shipped' => ('تم الشحن', C.teal),
      'completed' => ('مكتملة', C.success),
      'cancelled' => ('ملغاة', C.muted),
      'disputed' => ('نزاع', C.danger),
      _ => (s, C.muted),
    };

// ───────────── عناصر واجهة مشتركة ─────────────
class StatusChip extends StatelessWidget {
  final String text;
  final Color color;
  const StatusChip(this.text, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text,
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}

class InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;
  const InfoChip(this.icon, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: C.bg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: C.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: C.muted),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 12, color: C.muted)),
        ]),
      );
}

class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: C.goldSoft,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: C.gold.withValues(alpha: 0.5)),
        ),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.verified, size: 14, color: C.gold),
          SizedBox(width: 3),
          Text('موثّق',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF8A5F17))),
        ]),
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
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: C.muted)),
                ],
              ),
            ),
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
        child: Row(children: [
          Expanded(
            child: Text(title,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          if (trailing != null) trailing!,
        ]),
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
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            if (hint != null) ...[
              const SizedBox(height: 4),
              Text(hint!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: C.muted, fontSize: 13)),
            ],
            if (action != null) ...[const SizedBox(height: 14), action!],
          ]),
        ),
      );
}

/// شعار المتجر: مربع بزوايا ناعمة مثل لوحة محل في المول
class StoreAvatar extends StatelessWidget {
  final Map<String, dynamic> s;
  final double size;
  const StoreAvatar(this.s, {super.key, this.size = 56});
  @override
  Widget build(BuildContext context) {
    final logo = (s['logo_url'] ?? '').toString();
    final name = (s['company_name'] ?? '؟').toString();
    final letter = Center(
      child: Text(
        name.isEmpty ? '؟' : name.substring(0, 1),
        style: TextStyle(
            fontSize: size * 0.42, fontWeight: FontWeight.w800, color: const Color(0xFF8A5F17)),
      ),
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: C.goldSoft,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: Colors.white, width: 3),
      ),
      child: logo.isEmpty
          ? letter
          : Image.network(logo, fit: BoxFit.cover, errorBuilder: (_, __, ___) => letter),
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
                : Image.network(
                    img,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                        color: C.bg, child: const Icon(Icons.broken_image, color: C.line)),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((p['title'] ?? '').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 2),
              Text(fmtPrice(p['base_price'], p['currency']),
                  style: const TextStyle(
                      color: C.teal, fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 4),
              Row(children: [
                const Icon(Icons.storefront, size: 13, color: C.muted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text((p['company_name'] ?? '').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: C.muted)),
                ),
              ]),
              Text('أقل طلب: ${p['moq'] ?? 1}',
                  style: const TextStyle(fontSize: 11, color: C.muted)),
            ]),
          ),
        ]),
      ),
    );
  }
}
