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
  final adPriceCtrl = TextEditingController(text: appData.adPricePerDay > 0 ? fmtMoney(appData.adPricePerDay) : '');
  final adMaxCtrl = TextEditingController(text: '${appData.adMaxActive}');
  final adSecCtrl = TextEditingController(text: '${appData.adRotateSeconds}');
  final welcomeCtrl = TextEditingController(text: '${appData.welcomePoints}');
  final earnCtrl = TextEditingController(text: fmtMoney(appData.earnPercent));
  final capCtrl = TextEditingController(text: fmtMoney(appData.redeemCapPercent));
  final supTextCtrl = TextEditingController(text: (appData.settings['support_text'] ?? '').toString());
  final supPhoneCtrl = TextEditingController(text: appData.supportPhone);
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
            const Divider(height: 28),
            const Align(alignment: Alignment.centerRight, child: Text('الإعلانات', style: TextStyle(fontWeight: FontWeight.bold))),
            TextField(
              controller: adPriceCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'سعر الترويج لليوم الواحد', helperText: 'اتركه فارغاً لإيقاف طلبات الترويج'),
            ),
            TextField(
              controller: adMaxCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'أقصى عدد إعلانات تظهر معاً'),
            ),
            TextField(
              controller: adSecCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'مدة بقاء كل إعلان بالثواني'),
            ),
            const Divider(height: 28),
            const Align(alignment: Alignment.centerRight, child: Text('نظام النقاط', style: TextStyle(fontWeight: FontWeight.bold))),
            TextField(
              controller: welcomeCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'نقاط الترحيب للمشتري الجديد'),
            ),
            TextField(
              controller: earnCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'نسبة نقاط الشراء % (من قيمة الطلب)'),
            ),
            TextField(
              controller: capCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'أقصى استخدام للنقاط % (من قيمة الطلب)'),
            ),
            const Divider(height: 28),
            const Align(alignment: Alignment.centerRight, child: Text('الدعم', style: TextStyle(fontWeight: FontWeight.bold))),
            TextField(controller: supTextCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'نص صفحة الدعم')),
            TextField(controller: supPhoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الدعم')),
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
            final adPrice = adPriceCtrl.text.trim().isEmpty ? 0.0 : double.tryParse(normalizeDigits(adPriceCtrl.text.trim()));
            final adMax = int.tryParse(normalizeDigits(adMaxCtrl.text.trim()));
            final adSec = int.tryParse(normalizeDigits(adSecCtrl.text.trim()));
            if (adPrice == null || adPrice < 0 || adMax == null || adMax < 1 || adSec == null || adSec < 2) {
              toast('تحقق من قيم الإعلانات (العدد 1 فأكثر، والمدة 2 ثانية فأكثر)');
              return;
            }
            final welcome = int.tryParse(normalizeDigits(welcomeCtrl.text.trim()));
            final earn = double.tryParse(normalizeDigits(earnCtrl.text.trim()));
            final cap = double.tryParse(normalizeDigits(capCtrl.text.trim()));
            if (welcome == null || welcome < 0 || earn == null || earn < 0 || earn > 20 || cap == null || cap < 0 || cap > 20) {
              toast('تحقق من قيم النقاط (النسب بين 0 و 20)');
              return;
            }
            try {
              await db.collection('settings').doc('app').set({
                'points_welcome': welcome,
                'points_earn_percent': earn,
                'points_redeem_cap_percent': cap,
                'support_text': supTextCtrl.text.trim(),
                'support_phone': supPhoneCtrl.text.trim(),
                'commission_percent': pct,
                'annual_fee_text': feeCtrl.text.trim(),
                'transfer_details': transCtrl.text.trim(),
                'ad_price_per_day': adPrice,
                'ad_max_active': adMax,
                'ad_rotate_seconds': adSec,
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

// ---------- طلبات الترويج ----------
void showAdRequestDialog(BuildContext context, Json r) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime startDay = today;
  final img = (r['product_image'] ?? '').toString();
  final receipt = (r['receipt_url'] ?? '').toString();

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) {
        return AlertDialog(
          title: const Text('طلب ترويج'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text((r['product_title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text('التاجر: ${r['company_name'] ?? ''}'),
                Text('المدة: ${r['days']} يوم'),
                Text('المبلغ: ${fmtPrice(r['amount'])}'),
                Text('الإعلانات الجارية الآن: ${appData.activeAds.length} من ${appData.adMaxActive}', style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                if (img.isNotEmpty) tapImage(context, img, height: 120),
                const SizedBox(height: 8),
                const Text('إيصال الدفع (اضغط للتكبير)', style: TextStyle(fontWeight: FontWeight.bold)),
                if (receipt.isNotEmpty) tapImage(context, receipt, height: 180) else const Text('لا يوجد إيصال'),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.event),
                  label: Text('تاريخ البدء: ${startDay.year}/${startDay.month}/${startDay.day}'),
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: startDay,
                      firstDate: today,
                      lastDate: today.add(const Duration(days: 90)),
                    );
                    if (d != null) setDlg(() => startDay = d);
                  },
                ),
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
                  title: 'سبب رفض الترويج',
                  confirmLabel: 'تأكيد الرفض',
                  onConfirm: (reason) => rejectAdRequest(r, reason),
                );
              },
              child: const Text('رفض', style: TextStyle(color: Colors.red)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                final isToday = startDay == today;
                approveAdRequest(r, isToday ? DateTime.now() : startDay);
              },
              child: const Text('قبول ونشر'),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> approveAdRequest(Json r, DateTime startAt) async {
  try {
    final days = (r['days'] as num).toInt();
    final endAt = startAt.add(Duration(days: days));
    final batch = db.batch();
    batch.update(db.collection('ad_requests').doc(r['id'].toString()), {
      'status': 'approved',
      'start_at': Timestamp.fromDate(startAt),
      'end_at': Timestamp.fromDate(endAt),
      'reviewed_at': FieldValue.serverTimestamp(),
    });
    batch.set(db.collection('ads').doc(), {
      'product_id': r['product_id'],
      'product_title': r['product_title'],
      'product_image': r['product_image'],
      'supplier_id': r['supplier_id'],
      'owner_uid': r['owner_uid'],
      'company_name': r['company_name'],
      'days': days,
      'amount': r['amount'],
      'start_at': Timestamp.fromDate(startAt),
      'end_at': Timestamp.fromDate(endAt),
      'status': 'active',
      'request_id': r['id'],
      'created_at': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    toast('تم قبول الترويج ونشر الإعلان');
    await appData.load();
  } catch (e) {
    toast('تعذر تنفيذ العملية: $e');
  }
}

Future<void> rejectAdRequest(Json r, String reason) async {
  try {
    await db.collection('ad_requests').doc(r['id'].toString()).update({
      'status': 'rejected',
      'reason': reason,
      'reviewed_at': FieldValue.serverTimestamp(),
    });
    toast('تم رفض طلب الترويج');
    await appData.load();
  } catch (e) {
    toast('تعذر تنفيذ العملية: $e');
  }
}

Future<void> stopAd(Json ad) async {
  try {
    await db.collection('ads').doc(ad['id'].toString()).update({'status': 'stopped'});
    toast('تم إيقاف الإعلان');
    await appData.load();
  } catch (e) {
    toast('تعذر تنفيذ العملية: $e');
  }
}

// ---------- شعار التطبيق وصور الأقسام (تُرفع من الأدمن) ----------
Future<void> uploadAppLogo() async {
  try {
    final url = await uploadImageToCloudinary(highQuality: true);
    if (url == null) return;
    await db.collection('settings').doc('app').set({'logo_url': url}, SetOptions(merge: true));
    toast('تم تحديث شعار التطبيق');
    await appData.load();
  } catch (e) {
    toast('تعذر رفع الشعار: $e');
  }
}

Future<void> uploadCategoryImage(String category) async {
  try {
    final url = await uploadImageToCloudinary();
    if (url == null) return;
    await db.collection('settings').doc('app').set({
      'category_images': {category: url},
    }, SetOptions(merge: true));
    toast('تم تحديث صورة قسم $category');
    await appData.load();
  } catch (e) {
    toast('تعذر رفع الصورة: $e');
  }
}
