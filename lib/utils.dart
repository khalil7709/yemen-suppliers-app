import 'dart:convert';
import 'package:flutter/material.dart';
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

String fmtPrice(dynamic amount, [String? curr]) {
  final c = curr ?? 'YER';
  final sym = c == 'USD' ? '\$' : c == 'SAR' ? 'ر.س' : 'ر.ي';
  return '${amount ?? 0} $sym';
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
Future<String?> uploadImageToCloudinary() async {
  final ImagePicker picker = ImagePicker();
  final XFile? image = await picker.pickImage(
    source: ImageSource.gallery,
    imageQuality: 70,
    maxWidth: 1600,
  );
  if (image == null) return null;
  final bytes = await image.readAsBytes();
  final base64Image = base64Encode(bytes);
  final url = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');
  final response = await http.post(url, body: {
    'file': 'data:image/jpeg;base64,$base64Image',
    'upload_preset': uploadPreset,
  });
  final data = jsonDecode(response.body);
  final secureUrl = data['secure_url'];
  if (secureUrl == null) {
    throw Exception('فشل رفع الصورة');
  }
  return secureUrl.toString();
}
