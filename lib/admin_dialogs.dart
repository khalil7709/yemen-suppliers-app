import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_data.dart';
import 'ui_widgets.dart';
import 'utils.dart';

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
        if (u.isNotEmpty) tapImage(context, u, height: 220) else const Text('غير مرفوعة'),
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
            Row(
              children: [
                Expanded(child: Text('هاتف التاجر: ${(s['phone'] ?? '').toString().isEmpty ? 'غير مسجل' : s['phone']}', style: const TextStyle(fontWeight: FontWeight.bold))),
                if ((s['phone'] ?? '').toString().isNotEmpty)
                  IconButton(icon: const Icon(Icons.copy, size: 18), onPressed: () => copyText(s['phone'].toString())),
              ],
            ),
            const Text('اتصل بالتاجر واسأله عن تجارته قبل القبول. اضغط على أي صورة لفتحها بالحجم الكامل.', style: TextStyle(fontSize: 12)),
            const SizedBox(height: 10),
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
            if (img.isNotEmpty) tapImage(context, img, height: 200),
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

// ---------- إعدادات المنصة ----------
void showSettingsDialog(BuildContext context) {
  final commCtrl = TextEditingController(text: fmtMoney(appData.commissionPercent));
  final feeCtrl = TextEditingController(text: (appData.settings['annual_fee_text'] ?? '').toString());
  final transCtrl = TextEditingController(text: (appData.settings['transfer_details'] ?? '').toString());
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('إعدادات المنصة'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: commCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'نسبة العمولة % (من كل صفقة)'),
            ),
            TextField(controller: feeCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'نص رسوم الاشتراك السنوي')),
            TextField(controller: transCtrl, maxLines: 4, decoration: const InputDecoration(labelText: 'بيانات التحويل (حساب المنصة)')),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        ElevatedButton(
          onPressed: () async {
            final pct = double.tryParse(normalizeDigits(commCtrl.text.trim()));
            if (pct == null || pct < 0 || pct > 50) {
              toast('اكتب نسبة عمولة صحيحة بين 0 و 50');
              return;
            }
            try {
              await db.collection('settings').doc('app').set({
                'commission_percent': pct,
                'annual_fee_text': feeCtrl.text.trim(),
                'transfer_details': transCtrl.text.trim(),
                'updated_at': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
              if (ctx.mounted) Navigator.pop(ctx);
              toast('تم حفظ الإعدادات');
              await appData.load();
            } catch (e) {
              toast('تعذر الحفظ: $e');
            }
          },
          child: const Text('حفظ'),
        ),
      ],
    ),
  );
}
