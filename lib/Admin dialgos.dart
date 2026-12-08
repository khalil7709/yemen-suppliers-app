import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/app_data.dart';
import '../core/utils.dart';

// ---------- نافذة عامة لكتابة السبب ----------
void askReason(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  required Future<void> Function(String reason) onConfirm,
}) {
  final ctrl = TextEditingController();
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        maxLines: 3,
        decoration: const InputDecoration(labelText: 'اكتب السبب الذي سيظهر للتاجر'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
          onPressed: () {
            final reason = ctrl.text.trim();
            if (reason.isEmpty) {
              toast('اكتب السبب');
              return;
            }
            Navigator.pop(ctx);
            onConfirm(reason);
          },
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

// ---------- مراجعة طلب توثيق تاجر ----------
void showSupplierReviewDialog(BuildContext context, Json s) {
  final docs = s['documents'] is Map ? Map<String, dynamic>.from(s['documents'] as Map) : <String, dynamic>{};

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
            askReason(
              context,
              title: 'سبب الرفض',
              confirmLabel: 'تأكيد الرفض',
              onConfirm: (r) => rejectSupplier(s, r),
            );
          },
          child: const Text('رفض', style: TextStyle(color: Colors.red)),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(ctx);
            approveSupplier(s);
          },
          child: const Text('قبول'),
        ),
      ],
    ),
  );
}

Future<void> approveSupplier(Json s) async {
  try {
    final id = s['id'].toString();
    final batch = db.batch();
    batch.update(db.collection('suppliers').doc(id), {
      'status': 'approved',
      'rejection_reason': '',
      'reviewed_at': FieldValue.serverTimestamp(),
    });
    // صفحة المتجر العامة (بدون أي وثائق)
    batch.set(
      db.collection('stores').doc(id),
      {'company_name': s['company_name'], 'owner_uid': s['user_id']},
      SetOptions(merge: true),
    );
    await batch.commit();
    toast('تم قبول التاجر');
    await appData.load();
  } catch (e) {
    toast('تعذر تنفيذ العملية: $e');
  }
}

Future<void> rejectSupplier(Json s, String reason) async {
  try {
    await db.collection('suppliers').doc(s['id'].toString()).update({
      'status': 'rejected',
      'rejection_reason': reason,
      'reviewed_at': FieldValue.serverTimestamp(),
    });
    toast('تم رفض الطلب');
    await appData.load();
  } catch (e) {
    toast('تعذر تنفيذ العملية: $e');
  }
}

// ---------- إيقاف تاجر ----------
void showSuspendDialog(BuildContext context, Json s) {
  askReason(
    context,
    title: 'إيقاف التاجر: ${s['company_name'] ?? ''}',
    confirmLabel: 'تأكيد الإيقاف',
    onConfirm: (r) => suspendSupplier(s, r),
  );
}

Future<void> suspendSupplier(Json s, String reason) async {
  try {
    final id = s['id'].toString();
    final prods = await db.collection('products').where('supplier_id', isEqualTo: id).get();
    final batch = db.batch();
    batch.update(db.collection('suppliers').doc(id), {
      'status': 'suspended',
      'rejection_reason': reason,
      'reviewed_at': FieldValue.serverTimestamp(),
    });
    batch.delete(db.collection('stores').doc(id));
    for (final d in prods.docs) {
      batch.update(d.reference, {'moderation_status': 'suspended'});
    }
    await batch.commit();
    toast('تم إيقاف التاجر وإخفاء منتجاته');
    await appData.load();
  } catch (e) {
    toast('تعذر تنفيذ العملية: $e');
  }
}

// ---------- مراجعة منتج ----------
void showProductReviewDialog(BuildContext context, Json p) {
  final img = (p['image_url'] ?? '').toString();
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text((p['title'] ?? '').toString()),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (img.isNotEmpty) Image.network(img, height: 150, fit: BoxFit.contain),
            const SizedBox(height: 8),
            Text('السعر: ${fmtPrice(p['base_price'], p['currency']?.toString())}'),
            Text('الكمية: ${p['moq']}'),
            Text('الوصف: ${(p['description'] ?? '').toString().isEmpty ? 'لا يوجد' : p['description']}'),
            Text('القسم: ${p['category']}'),
            Text('التاجر: ${p['company_name'] ?? ''}'),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
        TextButton(
          onPressed: () {
            Navigator.pop(ctx);
            setProductStatus(p['id'].toString(), 'rejected');
          },
          child: const Text('رفض', style: TextStyle(color: Colors.red)),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(ctx);
            setProductStatus(p['id'].toString(), 'approved');
          },
          child: const Text('موافقة'),
        ),
      ],
    ),
  );
}

Future<void> setProductStatus(String id, String status) async {
  try {
    await db.collection('products').doc(id).update({'moderation_status': status});
    await appData.load();
  } catch (e) {
    toast('تعذر تنفيذ العملية: $e');
  }
}
