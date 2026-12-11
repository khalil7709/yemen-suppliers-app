import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_data.dart';
import 'constants.dart';
import 'utils.dart';

// ---------- رفع وثائق التوثيق ----------
void showVerificationDialog(BuildContext context) {
  final Map<String, String?> docs = {
    'commercial_register': null,
    'national_id': null,
    'fee_receipt': null,
  };
  final Map<String, String> labels = {
    'commercial_register': 'صورة السجل التجاري',
    'national_id': 'صورة الهوية',
    'fee_receipt': 'صورة إيصال دفع الرسوم',
  };
  bool busy = false;

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) {
        return AlertDialog(
          title: const Text('توثيق حساب التاجر'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(appData.annualFeeText),
                Text(appData.transferDetails),
                const SizedBox(height: 12),
                for (final key in docs.keys) ...[
                  OutlinedButton.icon(
                    icon: Icon(
                      docs[key] == null ? Icons.upload_file : Icons.check_circle,
                      color: docs[key] == null ? null : Colors.green,
                    ),
                    label: Text(labels[key]!),
                    onPressed: busy
                        ? null
                        : () async {
                            setDlg(() => busy = true);
                            try {
                              final url = await uploadImageToCloudinary(highQuality: true);
                              if (url != null) docs[key] = url;
                            } catch (e) {
                              toast('فشل رفع الصورة: $e');
                            }
                            setDlg(() => busy = false);
                          },
                  ),
                  if (docs[key] != null) Image.network(docs[key]!, height: 80),
                  const SizedBox(height: 6),
                ],
                if (busy) const LinearProgressIndicator(),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (docs.values.any((v) => v == null)) {
                        toast('الرجاء رفع الوثائق الثلاث');
                        return;
                      }
                      setDlg(() => busy = true);
                      try {
                        await db.collection('suppliers').doc(appData.supplierId).update({
                          'documents': docs,
                          'status': 'under_review',
                          'submitted_at': FieldValue.serverTimestamp(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        toast('تم إرسال الوثائق للمراجعة');
                        appData.load();
                      } catch (e) {
                        setDlg(() => busy = false);
                        toast('تعذر إرسال الوثائق: $e');
                      }
                    },
              child: const Text('إرسال للمراجعة'),
            ),
          ],
        );
      },
    ),
  );
}

// ---------- إضافة منتج أو تعديله ----------
void showProductFormDialog(BuildContext context, {Json? product}) {
  if (appData.supplierStatus != 'approved') {
    toast('يجب توثيق حسابك أولاً');
    return;
  }
  final user = auth.currentUser;
  if (user == null) {
    toast('سجل الدخول أولاً');
    return;
  }
  final editing = product != null;
  final Json p = product ?? <String, dynamic>{};

  final titleCtrl = TextEditingController(text: (p['title'] ?? '').toString());
  final priceCtrl = TextEditingController(text: editing ? '${p['base_price'] ?? ''}' : '');
  final moqCtrl = TextEditingController(text: editing ? '${p['moq'] ?? ''}' : '');
  final descCtrl = TextEditingController(text: (p['description'] ?? '').toString());
  String selectedCat = kCategories.contains(p['category']) ? p['category'].toString() : kCategories[0];
  String? imageUrl = (p['image_url'] ?? '').toString().isEmpty ? null : p['image_url'].toString();
  bool busy = false;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) {
        return AlertDialog(
          title: Text(editing ? 'تعديل المنتج' : 'إضافة منتج'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (editing) const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('بعد التعديل يعود المنتج لمراجعة الإدارة.', style: TextStyle(fontSize: 12))),
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'اسم المنتج')),
                TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'السعر')),
                TextField(controller: moqCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'أقل كمية MOQ')),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'الوصف')),
                DropdownButtonFormField<String>(
                  initialValue: selectedCat,
                  items: kCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) => setDlg(() => selectedCat = v ?? kCategories[0]),
                  decoration: const InputDecoration(labelText: 'القسم'),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  icon: const Icon(Icons.camera_alt),
                  label: Text(imageUrl == null ? 'اختيار صورة من الجوال' : 'تغيير الصورة'),
                  onPressed: busy
                      ? null
                      : () async {
                          setDlg(() => busy = true);
                          try {
                            final url = await uploadImageToCloudinary();
                            if (url != null) {
                              imageUrl = url;
                              toast('تم رفع الصورة بنجاح');
                            }
                          } catch (e) {
                            toast('فشل رفع الصورة: $e');
                          }
                          setDlg(() => busy = false);
                        },
                ),
                if (busy) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
                if (imageUrl != null) Padding(padding: const EdgeInsets.only(top: 8.0), child: Image.network(imageUrl!, height: 100)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (titleCtrl.text.trim().isEmpty) {
                        toast('اكتب اسم المنتج');
                        return;
                      }
                      final price = double.tryParse(priceCtrl.text) ?? 0;
                      if (price <= 0) {
                        toast('اكتب سعراً صحيحاً');
                        return;
                      }
                      if (imageUrl == null) {
                        toast('الرجاء اختيار صورة أولاً');
                        return;
                      }
                      final data = <String, dynamic>{
                        'title': titleCtrl.text.trim(),
                        'base_price': price,
                        'moq': int.tryParse(moqCtrl.text) ?? 1,
                        'image_url': imageUrl,
                        'description': descCtrl.text.trim(),
                        'category': selectedCat,
                        'moderation_status': 'pending',
                      };
                      try {
                        if (editing) {
                          await db.collection('products').doc(p['id'].toString()).update(data);
                        } else {
                          await db.collection('products').add({
                            ...data,
                            'supplier_id': appData.supplierId,
                            'company_name': appData.supplier['company_name'],
                            'owner_uid': user.uid,
                            'created_at': FieldValue.serverTimestamp(),
                          });
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        toast('تم إرسال المنتج للمراجعة');
                        appData.load();
                      } catch (e) {
                        toast('تعذر حفظ المنتج: $e');
                      }
                    },
              child: const Text('حفظ'),
            ),
          ],
        );
      },
    ),
  );
}

// ---------- حذف منتج ----------
void confirmDeleteProduct(BuildContext context, Json p) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('حذف المنتج'),
      content: Text('هل تريد حذف "${p['title'] ?? ''}" نهائياً؟'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
          onPressed: () async {
            Navigator.pop(ctx);
            try {
              await db.collection('products').doc(p['id'].toString()).delete();
              toast('تم حذف المنتج');
              appData.load();
            } catch (e) {
              toast('تعذر الحذف: $e');
            }
          },
          child: const Text('حذف'),
        ),
      ],
    ),
  );
}

// ---------- تعديل بيانات المتجر ----------
Future<void> showStoreEditDialog(BuildContext context) async {
  if (appData.supplierStatus != 'approved') {
    toast('يجب توثيق حسابك أولاً');
    return;
  }
  final user = auth.currentUser;
  if (user == null) return;
  Json current = {};
  try {
    final d = await db.collection('stores').doc(appData.supplierId).get();
    current = d.data() ?? {};
  } catch (_) {}
  if (!context.mounted) return;

  final descCtrl = TextEditingController(text: (current['description'] ?? '').toString());
  final cityCtrl = TextEditingController(text: (current['city'] ?? '').toString());
  String? logo = (current['logo_url'] ?? '').toString().isEmpty ? null : current['logo_url'].toString();
  bool busy = false;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) {
        return AlertDialog(
          title: const Text('بيانات المتجر'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: cityCtrl, decoration: const InputDecoration(labelText: 'المدينة')),
                TextField(controller: descCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'وصف المتجر')),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.image),
                  label: Text(logo == null ? 'اختيار شعار المتجر' : 'تغيير الشعار'),
                  onPressed: busy
                      ? null
                      : () async {
                          setDlg(() => busy = true);
                          try {
                            final url = await uploadImageToCloudinary();
                            if (url != null) logo = url;
                          } catch (e) {
                            toast('فشل رفع الصورة: $e');
                          }
                          setDlg(() => busy = false);
                        },
                ),
                if (busy) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
                if (logo != null) Padding(padding: const EdgeInsets.only(top: 8), child: Image.network(logo!, height: 80)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      try {
                        await db.collection('stores').doc(appData.supplierId).set({
                          'company_name': appData.supplier['company_name'],
                          'owner_uid': user.uid,
                          'description': descCtrl.text.trim(),
                          'city': cityCtrl.text.trim(),
                          'logo_url': logo ?? '',
                          'updated_at': FieldValue.serverTimestamp(),
                        }, SetOptions(merge: true));
                        if (ctx.mounted) Navigator.pop(ctx);
                        toast('تم حفظ بيانات المتجر');
                      } catch (e) {
                        toast('تعذر الحفظ: $e');
                      }
                    },
              child: const Text('حفظ'),
            ),
          ],
        );
      },
    ),
  );
}

// ---------- ترويج منتج (إعلان في الصفحة الرئيسية) ----------
void showPromoteDialog(BuildContext context, Json product) {
  final price = appData.adPricePerDay;
  if (price <= 0) {
    toast('الترويج غير متاح حالياً. ستعلن الإدارة عن الأسعار قريباً');
    return;
  }
  final user = auth.currentUser;
  if (user == null) return;
  int days = 1;
  String? receipt;
  bool busy = false;

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) {
        final amount = price * days;
        return AlertDialog(
          title: Text('ترويج: ${product['title'] ?? ''}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('اختر مدة الترويج:'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final d in const [1, 3, 7])
                      ChoiceChip(
                        label: Text(d == 1 ? 'يوم' : '$d أيام'),
                        selected: days == d,
                        onSelected: (_) => setDlg(() => days = d),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('المبلغ المطلوب: ${fmtPrice(amount)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 6),
                Text(appData.transferDetails),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  icon: Icon(receipt == null ? Icons.upload_file : Icons.check_circle, color: receipt == null ? null : Colors.green),
                  label: const Text('رفع إيصال الدفع'),
                  onPressed: busy
                      ? null
                      : () async {
                          setDlg(() => busy = true);
                          try {
                            final url = await uploadImageToCloudinary(highQuality: true);
                            if (url != null) receipt = url;
                          } catch (e) {
                            toast('فشل رفع الصورة: $e');
                          }
                          setDlg(() => busy = false);
                        },
                ),
                if (receipt != null) Padding(padding: const EdgeInsets.only(top: 6), child: Image.network(receipt!, height: 80)),
                if (busy) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
                const SizedBox(height: 8),
                const Text(
                  'بعد أن تؤكد الإدارة وصول الدفع يظهر منتجك في مستطيل العروض بأعلى الصفحة الرئيسية.',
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
                      if (receipt == null) {
                        toast('ارفع إيصال الدفع أولاً');
                        return;
                      }
                      setDlg(() => busy = true);
                      try {
                        await db.collection('ad_requests').add({
                          'product_id': product['id'],
                          'product_title': product['title'],
                          'product_image': (product['image_url'] ?? '').toString(),
                          'supplier_id': appData.supplierId,
                          'owner_uid': user.uid,
                          'company_name': appData.supplier['company_name'],
                          'days': days,
                          'amount': amount,
                          'receipt_url': receipt,
                          'status': 'pending',
                          'created_at': FieldValue.serverTimestamp(),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                        toast('تم إرسال طلب الترويج للإدارة');
                        appData.load();
                      } catch (e) {
                        setDlg(() => busy = false);
                        toast('تعذر إرسال الطلب: $e');
                      }
                    },
              child: const Text('إرسال الطلب'),
            ),
          ],
        );
      },
    ),
  );
}
