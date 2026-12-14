import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_data.dart';
import 'utils.dart';

// ---------- المشتري: فتح صفقة ضمان (مع إمكانية استخدام النقاط) ----------
void showBuyDialog(BuildContext context, Json product) {
  final user = auth.currentUser;
  if (user == null) {
    toast('سجل الدخول أولاً');
    return;
  }
  final supplierUid = (product['owner_uid'] ?? '').toString();
  if (supplierUid.isEmpty) {
    toast('هذا المنتج غير متاح للشراء بالضمان حالياً');
    return;
  }
  if (supplierUid == user.uid) {
    toast('لا يمكنك شراء منتجك');
    return;
  }
  final unit = product['base_price'] is num ? (product['base_price'] as num).toDouble() : 0.0;
  final moq = product['moq'] is num ? (product['moq'] as num).toInt() : 1;
  final qtyCtrl = TextEditingController(text: '$moq');
  final noteCtrl = TextEditingController();
  final pointsCtrl = TextEditingController(text: '0');
  bool busy = false;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) {
        final qty = int.tryParse(normalizeDigits(qtyCtrl.text)) ?? 0;
        final total = unit * qty;
        final cap = (total * appData.redeemCapPercent / 100).floor();
        final maxPts = appData.walletBalance < cap ? appData.walletBalance : cap;
        final pts = int.tryParse(normalizeDigits(pointsCtrl.text)) ?? 0;
        final payable = total - pts;
        return AlertDialog(
          title: const Text('شراء بالضمان'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((product['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('سعر الوحدة: ${fmtPrice(unit, product['currency']?.toString())}'),
                Text('أقل كمية: $moq'),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الكمية'),
                  onChanged: (_) => setDlg(() {}),
                ),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'عنوان التسليم وملاحظاتك'),
                ),
                if (appData.walletBalance > 0)
                  TextField(
                    controller: pointsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'استخدام النقاط (اختياري)',
                      helperText: 'رصيدك ${appData.walletBalance} نقطة، وأقصى استخدام لهذا الطلب $maxPts نقطة',
                    ),
                    onChanged: (_) => setDlg(() {}),
                  ),
                const SizedBox(height: 12),
                Text('الإجمالي: ${fmtPrice(total, product['currency']?.toString())}', style: const TextStyle(fontWeight: FontWeight.bold)),
                if (pts > 0) Text('خصم النقاط: -${fmtMoney(pts)}', style: const TextStyle(color: Colors.green)),
                Text(
                  'المطلوب تحويله: ${fmtPrice(payable, product['currency']?.toString())}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 6),
                const Text(
                  'بعد إنشاء الطلب تحوّل المبلغ إلى حساب المنصة وترفع الإيصال. لا يستلم التاجر المبلغ إلا بعد أن تؤكد استلام البضاعة.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (qty < moq) {
                        toast('أقل كمية للطلب هي $moq');
                        return;
                      }
                      if (noteCtrl.text.trim().isEmpty) {
                        toast('اكتب عنوان التسليم');
                        return;
                      }
                      if (pts < 0 || pts > maxPts) {
                        toast('عدد النقاط يجب أن يكون بين 0 و $maxPts');
                        return;
                      }
                      setDlg(() => busy = true);
                      appData.lastLocalAction = DateTime.now();
                      try {
                        await db.collection('escrow_deals').add({
                          'buyer_id': user.uid,
                          'buyer_name': (appData.profile['full_name'] ?? '').toString(),
                          'supplier_id': product['supplier_id'],
                          'supplier_uid': supplierUid,
                          'supplier_name': product['company_name'],
                          'product_id': product['id'],
                          'product_title': product['title'],
                          'product_image': (product['image_url'] ?? '').toString(),
                          'unit_price': unit,
                          'quantity': qty,
                          'total_amount': unit * qty,
                          'points_requested': pts,
                          'payable_amount': unit * qty - pts,
                          'commission_percent': appData.commissionPercent,
                          'delivery_note': noteCtrl.text.trim(),
                          'status': 'awaiting_payment',
                          'created_at': FieldValue.serverTimestamp(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        toast('تم إنشاء الطلب. افتح تبويب "الضمان" لإكمال الدفع');
                        await appData.load();
                      } catch (e) {
                        setDlg(() => busy = false);
                        toast('تعذر إنشاء الطلب: $e');
                      }
                    },
              child: const Text('إنشاء الطلب'),
            ),
          ],
        );
      },
    ),
  );
}

// ---------- تحديث الصفقة (دالة مشتركة) ----------
Future<void> _updateDeal(String id, Map<String, dynamic> data, String okMsg) async {
  appData.lastLocalAction = DateTime.now();
  try {
    await db.collection('escrow_deals').doc(id).update({...data, 'updated_at': FieldValue.serverTimestamp()});
    toast(okMsg);
    await appData.load();
  } catch (e) {
    toast('تعذر تنفيذ العملية: $e');
  }
}

// ---------- المشتري ----------
Future<void> buyerSubmitReceipt(String id, String url) =>
    _updateDeal(id, {'status': 'payment_submitted', 'payment_receipt_url': url}, 'تم إرسال الإيصال للمراجعة');

Future<void> buyerCancel(String id) => _updateDeal(id, {'status': 'cancelled'}, 'تم إلغاء الطلب');

Future<void> buyerConfirmDelivery(String id) =>
    _updateDeal(id, {'status': 'delivered', 'delivered_at': FieldValue.serverTimestamp()}, 'تم تأكيد الاستلام');

// ---------- التاجر ----------
Future<void> sellerMarkShipped(String id, String note) => _updateDeal(
      id,
      {'status': 'shipped', 'shipped_at': FieldValue.serverTimestamp(), 'tracking_note': note},
      'تم تسجيل الشحن',
    );

// ---------- نزاع (المشتري أو التاجر) ----------
Future<void> openDispute(String id, String reason, String by) =>
    _updateDeal(id, {'status': 'disputed', 'dispute_reason': reason, 'dispute_by': by}, 'تم فتح النزاع، ستراجعه الإدارة');

// ---------- النقاط (يكتبها الأدمن فقط) ----------
int _intOf(dynamic v) => v is num ? v.toInt() : 0;

void _walletAdd(WriteBatch batch, String uid, int amount, String type, String note, String dealId) {
  batch.set(db.collection('wallets').doc(uid), {'balance': FieldValue.increment(amount), 'updated_at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
  batch.set(db.collection('points_ledger').doc(), {
    'uid': uid,
    'amount': amount,
    'type': type,
    'deal_id': dealId,
    'note': note,
    'created_at': FieldValue.serverTimestamp(),
  });
}

// نقاط الشراء عند اكتمال الصفقة (مرة واحدة). تُرجع الحقول التي تُضاف للصفقة.
Map<String, dynamic> _applyAward(WriteBatch batch, Json deal) {
  if (deal['points_earned'] != null) return {};
  final total = deal['total_amount'] is num ? deal['total_amount'] as num : 0;
  final n = (total * appData.earnPercent / 100).floor();
  if (n <= 0) return {};
  _walletAdd(batch, deal['buyer_id'].toString(), n, 'purchase', 'نقاط شراء: ${deal['product_title'] ?? ''}', deal['id'].toString());
  return {'points_earned': n};
}

// ---------- الأدمن ----------
Future<void> adminConfirmPayment(Json deal) async {
  appData.lastLocalAction = DateTime.now();
  try {
    final id = deal['id'].toString();
    final buyerId = deal['buyer_id'].toString();
    final pts = _intOf(deal['points_requested']);
    if (pts > 0) {
      final w = await db.collection('wallets').doc(buyerId).get();
      final bal = _intOf(w.data()?['balance']);
      if (bal < pts) {
        toast('رصيد نقاط المشتري ($bal) أقل من المطلوب ($pts). ارفض الإيصال ليعيد المشتري الطلب.');
        return;
      }
    }
    final buyerProf = await db.collection('profiles').doc(buyerId).get();
    final supDoc = await db.collection('suppliers').doc(deal['supplier_id'].toString()).get();
    final batch = db.batch();
    batch.update(db.collection('escrow_deals').doc(id), {
      'status': 'paid',
      'paid_confirmed_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
      'points_used': pts,
    });
    batch.set(db.collection('escrow_deals').doc(id).collection('contacts').doc('info'), {
      'buyer_name': deal['buyer_name'] ?? '',
      'buyer_phone': (buyerProf.data()?['phone'] ?? '').toString(),
      'supplier_name': deal['supplier_name'] ?? '',
      'supplier_phone': (supDoc.data()?['phone'] ?? '').toString(),
    });
    if (pts > 0) {
      _walletAdd(batch, buyerId, -pts, 'redeem', 'استخدام نقاط: ${deal['product_title'] ?? ''}', id);
    }
    await batch.commit();
    toast('تم تأكيد الدفع، وظهرت بيانات التواصل للطرفين');
    await appData.load();
  } catch (e) {
    toast('تعذر تنفيذ العملية: $e');
  }
}

Future<void> adminRejectReceipt(String id, String note) =>
    _updateDeal(id, {'status': 'awaiting_payment', 'admin_note': note}, 'تم رفض الإيصال وإعادة الطلب للمشتري');

Future<void> adminRelease(Json deal) async {
  appData.lastLocalAction = DateTime.now();
  try {
    final id = deal['id'].toString();
    final batch = db.batch();
    final data = <String, dynamic>{
      'status': 'completed',
      'released_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    };
    data.addAll(_applyAward(batch, deal));
    batch.update(db.collection('escrow_deals').doc(id), data);
    await batch.commit();
    toast('تم تحرير المبلغ للتاجر وإضافة نقاط الشراء للمشتري');
    await appData.load();
  } catch (e) {
    toast('تعذر تنفيذ العملية: $e');
  }
}

Future<void> adminResolve(Json deal, bool forSeller, String note) async {
  appData.lastLocalAction = DateTime.now();
  try {
    final id = deal['id'].toString();
    final batch = db.batch();
    final data = <String, dynamic>{
      'status': forSeller ? 'completed' : 'refunded',
      'resolved_at': FieldValue.serverTimestamp(),
      'admin_note': note,
      'updated_at': FieldValue.serverTimestamp(),
    };
    if (forSeller) {
      data.addAll(_applyAward(batch, deal));
    } else {
      // استرداد: نعيد النقاط التي استُخدمت
      final used = _intOf(deal['points_used']);
      if (used > 0 && deal['points_refunded'] == null) {
        _walletAdd(batch, deal['buyer_id'].toString(), used, 'refund', 'إرجاع نقاط: ${deal['product_title'] ?? ''}', id);
        data['points_refunded'] = used;
      }
    }
    batch.update(db.collection('escrow_deals').doc(id), data);
    await batch.commit();
    toast(forSeller ? 'تم الحكم لصالح التاجر' : 'تم الحكم لصالح المشتري (استرداد)');
    await appData.load();
  } catch (e) {
    toast('تعذر تنفيذ العملية: $e');
  }
}
