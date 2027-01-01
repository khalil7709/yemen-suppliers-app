import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'constants.dart';

typedef Json = Map<String, dynamic>;

final FirebaseAuth auth = FirebaseAuth.instance;
final FirebaseFirestore db = FirebaseFirestore.instance;

final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();

void toast(String msg) {
  messengerKey.currentState?.showSnackBar(SnackBar(content: Text(msg)));
}

Json docMap(QueryDocumentSnapshot<Map<String, dynamic>> d) => {'id': d.id, ...d.data()};

String fmtMoney(num n) => n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(2);

String fmtPrice(dynamic amount, [String? curr]) {
  final c = curr ?? 'YER';
  final sym = c == 'USD' ? '\$' : c == 'SAR' ? 'ر.س' : 'ر.ي';
  final a = amount is num ? fmtMoney(amount) : '${amount ?? 0}';
  return '$a $sym';
}

String roleLabel(String? r) {
  if (r == 'admin') return 'أدمن';
  if (r == 'supplier') return 'تاجر';
  return 'مشتري';
}

String productStatusLabel(String? s) {
  switch (s) {
    case 'approved':
      return 'معتمد';
    case 'rejected':
      return 'مرفوض';
    case 'suspended':
      return 'موقوف';
    default:
      return 'قيد المراجعة';
  }
}

// اختيار صورة من المعرض ورفعها إلى Cloudinary وإرجاع الرابط
// highQuality: للوثائق والإيصالات (جودة أعلى ليسهل قراءتها)
Future<String?> uploadImageToCloudinary({bool highQuality = false, bool preserveAnimation = false}) async {
  final ImagePicker picker = ImagePicker();
  final XFile? image = await picker.pickImage(
    source: ImageSource.gallery,
    imageQuality: preserveAnimation ? null : (highQuality ? 92 : 70),
    maxWidth: preserveAnimation ? null : (highQuality ? 2600 : 1600),
  );
  if (image == null) return null;
  final bytes = await image.readAsBytes();
  final base64Image = base64Encode(bytes);
  final url = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');
  final response = await http.post(url, body: {
    'file': 'data:${image.mimeType ?? 'image/jpeg'};base64,$base64Image',
    'upload_preset': uploadPreset,
  });
  final data = jsonDecode(response.body);
  final secureUrl = data['secure_url'];
  if (secureUrl == null) {
    throw Exception('فشل رفع الصورة');
  }
  return secureUrl.toString();
}

String fmtDate(dynamic ts) {
  if (ts is Timestamp) {
    final d = ts.toDate().toLocal();
    return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
  }
  return '';
}

Future<void> copyText(String t) async {
  await Clipboard.setData(ClipboardData(text: t));
  toast('تم النسخ');
}

// تحويل الأرقام العربية إلى إنجليزية
String normalizeDigits(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = ar.indexOf(ch);
    final j = fa.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (j >= 0) {
      b.write(j);
    } else {
      b.write(ch);
    }
  }
  return b.toString();
}

// هل في النص رقم هاتف؟ (9 أرقام فأكثر، حتى لو فصلت بينها مسافات)
bool containsPhoneNumber(String text) {
  final t = normalizeDigits(text);
  return RegExp(r'(?:\d[\s\-\.]*){9,}').hasMatch(t);
}

// أرقام الهاتف: 9 إلى 15 رقماً
String? cleanPhone(String input) {
  final digits = normalizeDigits(input).replaceAll(RegExp(r'[^0-9+]'), '');
  final onlyDigits = digits.replaceAll('+', '');
  if (onlyDigits.length < 9 || onlyDigits.length > 15) return null;
  return digits;
}

String dealStatusLabel(String? s) {
  switch (s) {
    case 'awaiting_payment':
      return 'بانتظار الدفع';
    case 'payment_submitted':
      return 'الإيصال قيد التحقق';
    case 'paid':
      return 'تم الدفع - بانتظار الشحن';
    case 'shipped':
      return 'تم الشحن';
    case 'delivered':
      return 'تم الاستلام';
    case 'completed':
      return 'مكتملة';
    case 'disputed':
      return 'نزاع';
    case 'refunded':
      return 'تم الاسترداد';
    case 'cancelled':
      return 'ملغاة';
    default:
      return 'قيد المعالجة';
  }
}

Color dealStatusColor(String? s) {
  switch (s) {
    case 'completed':
      return Colors.green;
    case 'disputed':
    case 'cancelled':
    case 'refunded':
      return Colors.red;
    case 'shipped':
    case 'delivered':
      return Colors.blue;
    default:
      return Colors.orange;
  }
}

// مفتاح الهاتف (آخر 9 أرقام): يمنع تكرار نقاط الترحيب لنفس الرقم
String phoneKey(String phone) {
  final d = normalizeDigits(phone).replaceAll(RegExp(r'[^0-9]'), '');
  return d.length > 9 ? d.substring(d.length - 9) : d;
}
