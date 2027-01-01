import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_data.dart';
import 'constants.dart';
import 'header_ads.dart';
import 'notifications_screen.dart';
import 'shell_widgets.dart';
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
        decoration: const InputDecoration(
          labelText: 'اكتب السبب الذي سيظهر للتاجر',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
          ),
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
  final docs = s['documents'] is Map
      ? Map<String, dynamic>.from(s['documents'] as Map)
      : <String, dynamic>{};

  Widget docView(String title, dynamic url) {
    final u = (url ?? '').toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        if (u.isNotEmpty)
          tapImage(context, u, height: 220)
        else
          const Text('غير مرفوعة'),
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
                Expanded(
                  child: Text(
                    'هاتف التاجر: ${(s['phone'] ?? '').toString().isEmpty ? 'غير مسجل' : s['phone']}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if ((s['phone'] ?? '').toString().isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.copy, size: 18),
                    onPressed: () => copyText(s['phone'].toString()),
                  ),
              ],
            ),
            const Text(
              'اتصل بالتاجر واسأله عن تجارته قبل القبول. اضغط على أي صورة لفتحها بالحجم الكامل.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            if ((docs['activity_type'] ?? '').toString().isNotEmpty)
              Text(
                'نوع النشاط: ${docs['activity_type'] == 'online' ? 'بيع أونلاين / قنوات واتساب' : 'محل'}',
              ),
            if ((docs['channel_link'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'رابط القناة أو الصفحة: ${docs['channel_link']}',
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy, size: 18),
                    onPressed: () => copyText(docs['channel_link'].toString()),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            docView('البطاقة الشخصية', docs['national_id']),
            docView(
              'فاتورة ماء أو كهرباء أو عقد إيجار المحل',
              docs['shop_proof'],
            ),
            docView('واجهة المحل', docs['storefront']),
            docView('إثبات نشاط البيع', docs['activity_proof']),
            // مستندات قديمة إن وُجدت في طلبات سابقة، للعرض فقط
            if ((docs['commercial_register'] ?? '').toString().isNotEmpty)
              docView('مستند قديم: السجل التجاري', docs['commercial_register']),
            if ((docs['fee_receipt'] ?? '').toString().isNotEmpty)
              docView('مستند قديم: إيصال دفع الرسوم', docs['fee_receipt']),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إغلاق'),
        ),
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
    batch.set(db.collection('stores').doc(id), {
      'company_name': s['company_name'],
      'owner_uid': s['user_id'],
    }, SetOptions(merge: true));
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
    final prods = await db
        .collection('products')
        .where('supplier_id', isEqualTo: id)
        .get();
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
            Text(
              'السعر: ${fmtPrice(p['base_price'], p['currency']?.toString())}',
            ),
            Text('الكمية: ${p['moq']}'),
            Text(
              'الوصف: ${(p['description'] ?? '').toString().isEmpty ? 'لا يوجد' : p['description']}',
            ),
            Text('القسم: ${p['category']}'),
            Text('التاجر: ${p['company_name'] ?? ''}'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إغلاق'),
        ),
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
    await db.collection('products').doc(id).update({
      'moderation_status': status,
    });
    await appData.load();
  } catch (e) {
    toast('تعذر تنفيذ العملية: $e');
  }
}

// ---------- إعدادات المنصة ----------
// صفحة كاملة داخل هوية التطبيق نفسها: الهيدر الحالي بالشعار فوق،
// والتنقل السفلي الحالي تحت، والمحتوى بطاقات بيضاء كالموجودة.
void showSettingsDialog(BuildContext context) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const _PlatformSettingsPage()),
  );
}

class _PlatformSettingsPage extends StatefulWidget {
  const _PlatformSettingsPage();
  @override
  State<_PlatformSettingsPage> createState() => _PlatformSettingsPageState();
}

class _PlatformSettingsPageState extends State<_PlatformSettingsPage> {
  late final _commCtrl = TextEditingController(
    text: fmtMoney(appData.commissionPercent),
  );
  late final _transCtrl = TextEditingController(
    text: (appData.settings['transfer_details'] ?? '').toString(),
  );
  late final _adPriceCtrl = TextEditingController(
    text: appData.adPricePerDay > 0 ? fmtMoney(appData.adPricePerDay) : '',
  );
  late final _adMaxCtrl = TextEditingController(text: '${appData.adMaxActive}');
  late final _adSecCtrl = TextEditingController(
    text: '${appData.adRotateSeconds}',
  );
  late final _welcomeCtrl = TextEditingController(
    text: '${appData.welcomePoints}',
  );
  late final _earnCtrl = TextEditingController(
    text: fmtMoney(appData.earnPercent),
  );
  late final _capCtrl = TextEditingController(
    text: fmtMoney(appData.redeemCapPercent),
  );
  late final _supTextCtrl = TextEditingController(
    text: (appData.settings['support_text'] ?? '').toString(),
  );
  late final _supPhoneCtrl = TextEditingController(text: appData.supportPhone);
  late bool _adsEnabled = appData.adPricePerDay > 0;
  bool _transferObscured = true;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [
      _commCtrl,
      _transCtrl,
      _adPriceCtrl,
      _adMaxCtrl,
      _adSecCtrl,
      _welcomeCtrl,
      _earnCtrl,
      _capCtrl,
      _supTextCtrl,
      _supPhoneCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  BoxDecoration get _cardDeco => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    boxShadow: const [
      BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4)),
    ],
  );

  Widget _section(
    IconData icon,
    String title,
    String subtitle,
    List<Widget> children, {
    String? badge,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(17),
      decoration: _cardDeco,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: kGold.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: kPrimary, size: 24),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                        color: kPrimaryDark,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11.5, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [kGoldLight, kGold]),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      color: Color(0xFF3A2A05),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          Container(
            width: 38,
            height: 3,
            margin: const EdgeInsets.symmetric(vertical: 13),
            decoration: BoxDecoration(
              color: kGold,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? unit,
    String? helper,
    TextInputType? keyboardType,
    int maxLines = 1,
    bool obscure = false,
    Widget? suffix,
  }) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
              color: kPrimaryDark,
            ),
          ),
          const SizedBox(height: 7),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            maxLines: obscure ? 1 : maxLines,
            obscureText: obscure,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              helperText: helper,
              helperMaxLines: 2,
              filled: true,
              fillColor: kCream.withValues(alpha: 0.55),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              border: border(Colors.black12),
              enabledBorder: border(kPrimary.withValues(alpha: 0.22)),
              focusedBorder: border(kPrimary, 1.6),
              suffixIcon:
                  suffix ??
                  (unit == null
                      ? null
                      : Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: kPrimary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              unit,
                              style: const TextStyle(
                                color: kPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        )),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final pct = double.tryParse(normalizeDigits(_commCtrl.text.trim()));
    if (pct == null || pct < 0 || pct > 50) {
      toast('اكتب نسبة عمولة ضمان صحيحة بين 0 و 50');
      return;
    }
    final adPrice = !_adsEnabled || _adPriceCtrl.text.trim().isEmpty
        ? 0.0
        : double.tryParse(normalizeDigits(_adPriceCtrl.text.trim()));
    final adMax = int.tryParse(normalizeDigits(_adMaxCtrl.text.trim()));
    final adSec = int.tryParse(normalizeDigits(_adSecCtrl.text.trim()));
    if (_adsEnabled && (adPrice == null || adPrice <= 0)) {
      toast('اكتب سعر ترويج أكبر من صفر أو أوقف قبول طلبات الترويج');
      return;
    }
    if (adPrice == null ||
        adPrice < 0 ||
        adMax == null ||
        adMax < 1 ||
        adSec == null ||
        adSec < 2) {
      toast('تحقق من قيم الإعلانات (العدد 1 فأكثر، والمدة 2 ثانية فأكثر)');
      return;
    }
    final welcome = int.tryParse(normalizeDigits(_welcomeCtrl.text.trim()));
    final earn = double.tryParse(normalizeDigits(_earnCtrl.text.trim()));
    final cap = double.tryParse(normalizeDigits(_capCtrl.text.trim()));
    if (welcome == null ||
        welcome < 0 ||
        earn == null ||
        earn < 0 ||
        earn > 20 ||
        cap == null ||
        cap < 0 ||
        cap > 20) {
      toast('تحقق من قيم النقاط (النسب بين 0 و 20)');
      return;
    }
    setState(() => _saving = true);
    try {
      await db.collection('settings').doc('app').set({
        'points_welcome': welcome,
        'points_earn_percent': earn,
        'points_redeem_cap_percent': cap,
        'support_text': _supTextCtrl.text.trim(),
        'support_phone': _supPhoneCtrl.text.trim(),
        'commission_percent': pct,
        'transfer_details': _transCtrl.text.trim(),
        'ad_price_per_day': adPrice,
        'ad_max_active': adMax,
        'ad_rotate_seconds': adSec,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (mounted) Navigator.pop(context);
      toast('تم حفظ الإعدادات');
      await appData.load();
    } catch (e) {
      toast('تعذر الحفظ: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const decimal = TextInputType.numberWithOptions(decimal: true);
    return Scaffold(
      backgroundColor: kCream,
      body: Column(
        children: [
          ShoplyHeader(
            bellCount: appData.notificationCount,
            onRefresh: appData.load,
            onBell: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
            child: Row(
              children: [
                Container(
                  decoration: _cardDeco,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_forward, color: kPrimary),
                    tooltip: 'رجوع',
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(width: 11),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'إعدادات المنصة',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 22,
                          color: kPrimaryDark,
                        ),
                      ),
                      Text(
                        'تحكم كامل في عمولة الضمان والإعلانات والنقاط',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
                const GoldPill(label: 'لوحة الإدارة'),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
              children: [
                _section(
                  Icons.shield_outlined,
                  'الضمان والعمولة',
                  'إعدادات عمولة صفقات الضمان الاختياري',
                  [
                    _field(
                      _commCtrl,
                      'نسبة عمولة الضمان',
                      unit: '%',
                      helper: 'تؤخذ فقط من صفقات الضمان الاختياري',
                      keyboardType: decimal,
                    ),
                  ],
                  badge: 'مفعّل',
                ),
                _section(
                  Icons.account_balance_outlined,
                  'التحويل',
                  'بيانات التحويل الخاصة بالمنصة',
                  [
                    _field(
                      _transCtrl,
                      'بيانات التحويل (حساب المنصة)',
                      helper: 'لأغراض الأمان، لا يتم عرض رقم الحساب كاملًا إلا عند الحاجة',
                      maxLines: 3,
                      obscure: _transferObscured,
                      suffix: IconButton(
                        tooltip: _transferObscured ? 'إظهار' : 'إخفاء',
                        icon: Icon(
                          _transferObscured
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: kPrimary,
                        ),
                        onPressed: () => setState(
                          () => _transferObscured = !_transferObscured,
                        ),
                      ),
                    ),
                  ],
                ),
                _section(
                  Icons.campaign_outlined,
                  'الإعلانات والترويج',
                  'التحكم في أسعار ومدة ظهور الإعلانات',
                  [
                    _field(
                      _adPriceCtrl,
                      'سعر الترويج لليوم الواحد',
                      unit: 'ر.ي',
                      helper: 'اتركه فارغاً لإيقاف طلبات الترويج',
                      keyboardType: decimal,
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _field(
                            _adMaxCtrl,
                            'أقصى عدد إعلانات تظهر معاً',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _field(
                            _adSecCtrl,
                            'مدة بقاء كل إعلان بالثواني',
                            unit: 'ثانية',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: kCream.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: kGold.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: kGold.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.campaign_outlined,
                              color: kPrimary,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'قبول طلبات الترويج',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  'السماح للتجار بإرسال طلبات ترويج جديدة',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.black54,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _adsEnabled,
                            activeThumbColor: kPrimary,
                            onChanged: (v) => setState(() => _adsEnabled = v),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                _section(
                  Icons.stars_outlined,
                  'نظام النقاط',
                  'مكافآت لتشجيع المستخدمين الجدد ودعوة الأصدقاء',
                  [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _field(
                            _welcomeCtrl,
                            'نقاط الترحيب للمشتري الجديد',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _field(
                            _earnCtrl,
                            'نسبة نقاط الشراء من قيمة الطلب',
                            unit: '%',
                            keyboardType: decimal,
                          ),
                        ),
                      ],
                    ),
                    _field(
                      _capCtrl,
                      'أقصى استخدام للنقاط من قيمة الطلب',
                      unit: '%',
                      keyboardType: decimal,
                    ),
                  ],
                ),
                _section(
                  Icons.support_agent_outlined,
                  'الدعم',
                  'نص ورقم التواصل مع إدارة المنصة',
                  [
                    _field(_supTextCtrl, 'نص صفحة الدعم', maxLines: 3),
                    _field(
                      _supPhoneCtrl,
                      'رقم الدعم',
                      keyboardType: TextInputType.phone,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 12,
                  offset: Offset(0, -3),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('إلغاء'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [kPrimary, kPrimaryDark],
                      ),
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x330B6A52),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      onPressed: _saving ? null : _save,
                      child: Text(
                        _saving ? 'جارٍ الحفظ...' : 'حفظ الإعدادات',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: ShoplyNavBar(
        index: 4,
        escrowBadge: appData.escrowBadge,
        accountBadge: appData.unreadMessages,
        onTap: (i) {
          tabIndex.value = i;
          Navigator.pop(context);
        },
      ),
    );
  }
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
                Text(
                  (r['product_title'] ?? '').toString(),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text('التاجر: ${r['company_name'] ?? ''}'),
                Text('المدة: ${r['days']} يوم'),
                Text('المبلغ: ${fmtPrice(r['amount'])}'),
                Text(
                  'الإعلانات الجارية الآن: ${appData.activeAds.length} من ${appData.adMaxActive}',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),
                if (img.isNotEmpty) tapImage(context, img, height: 120),
                const SizedBox(height: 8),
                const Text(
                  'إيصال الدفع (اضغط للتكبير)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                if (receipt.isNotEmpty)
                  tapImage(context, receipt, height: 180)
                else
                  const Text('لا يوجد إيصال'),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.event),
                  label: Text(
                    'تاريخ البدء: ${startDay.year}/${startDay.month}/${startDay.day}',
                  ),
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
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق'),
            ),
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
    await db.collection('ads').doc(ad['id'].toString()).update({
      'status': 'stopped',
    });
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
    await db.collection('settings').doc('app').set({
      'logo_url': url,
    }, SetOptions(merge: true));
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

// ---------- إعلانات الإدارة الثابتة في الهيدر ----------
// قائمة محفوظة في مستند settings/app تحت header_ads، بنفس شكل كتابة
// إعدادات المنصة الحالية (set مع merge). عند أول حفظ تُفرَّغ حقول الإعلان
// الواحد القديم حتى لا يتكرر. التحكم كامل من لوحة الأدمن فقط.
Future<void> _saveHeaderAds(List<HeaderAd> ads) async {
  await db.collection('settings').doc('app').set({
    'header_ads': ads.map((a) => a.toMap()).toList(),
    'header_ad_url': '',
    'header_ad_enabled': false,
    'updated_at': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));
  await appData.load();
}

void showHeaderAdDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) {
        final ads = appData.headerAds;
        final now = DateTime.now();

        Future<void> save(List<HeaderAd> next, String okMsg) async {
          try {
            await _saveHeaderAds(next);
            setDlg(() {});
            toast(okMsg);
          } catch (e) {
            toast('تعذر الحفظ: $e');
          }
        }

        Future<void> editAd(HeaderAd? existing) async {
          final secCtrl = TextEditingController(text: '${existing?.seconds ?? 6}');
          final dayCtrl = TextEditingController(text: '${existing?.days == 0 ? 1 : existing?.days ?? 1}');
          var url = existing?.url ?? '';
          await showDialog(
            context: ctx,
            builder: (ectx) => StatefulBuilder(
              builder: (ectx, setEdit) => AlertDialog(
                title: Text(existing == null ? 'إضافة إعلان هيدر' : 'تعديل إعلان الهيدر'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (url.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(url, height: 80, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox(height: 80, child: Center(child: Icon(Icons.broken_image, color: Colors.grey)))),
                        )
                      else
                        const Text('ارفع صورة ثابتة أو متحركة (GIF)، ويفضّل مقاسًا عريضًا مثل 1200×300.'),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.upload),
                        label: Text(url.isEmpty ? 'رفع صورة الإعلان' : 'تبديل الصورة'),
                        onPressed: () async {
                          try {
                            final newUrl = await uploadImageToCloudinary(preserveAnimation: true);
                            if (newUrl != null) setEdit(() => url = newUrl);
                          } catch (e) {
                            toast('تعذر رفع الصورة: $e');
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(children: [
                        const Expanded(child: Text('مدة الظهور (ثوانٍ)')),
                        SizedBox(width: 70, child: TextField(controller: secCtrl, keyboardType: TextInputType.number, textAlign: TextAlign.center, decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true))),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [
                        const Expanded(child: Text('مدة الحملة (أيام)')),
                        SizedBox(width: 70, child: TextField(controller: dayCtrl, keyboardType: TextInputType.number, textAlign: TextAlign.center, decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true))),
                      ]),
                      const SizedBox(height: 6),
                      const Text('بعد انتهاء الأيام يقف الإعلان وحده. التعديل يبدأ مدة الحملة من الآن.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ectx), child: const Text('إلغاء')),
                  ElevatedButton(
                    onPressed: () async {
                      final secs = int.tryParse(normalizeDigits(secCtrl.text.trim()));
                      final days = int.tryParse(normalizeDigits(dayCtrl.text.trim()));
                      if (url.isEmpty) {
                        toast('ارفع صورة الإعلان أولًا');
                        return;
                      }
                      if (secs == null || secs < 2 || secs > 30) {
                        toast('مدة الظهور بين 2 و 30 ثانية');
                        return;
                      }
                      if (days == null || days < 1 || days > 365) {
                        toast('مدة الحملة بين 1 و 365 يومًا');
                        return;
                      }
                      final nowMs = DateTime.now().millisecondsSinceEpoch;
                      final ad = HeaderAd(
                        id: existing?.id ?? 'ad_$nowMs',
                        url: url,
                        seconds: secs,
                        days: days,
                        enabled: existing?.enabled ?? true,
                        createdAtMs: existing?.createdAtMs ?? nowMs,
                        endsAtMs: nowMs + days * 24 * 60 * 60 * 1000,
                      );
                      final next = existing == null
                          ? [...ads, ad]
                          : ads.map((a) => a.id == ad.id ? ad : a).toList();
                      Navigator.pop(ectx);
                      await save(next, existing == null ? 'تمت إضافة الإعلان' : 'تم تعديل الإعلان');
                    },
                    child: const Text('حفظ الإعلان'),
                  ),
                ],
              ),
            ),
          );
        }

        return AlertDialog(
          title: const Text('إعلانات الهيدر'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'مساحة ثابتة في الشريط العلوي تظهر في كل الصفحات. الإعلانات الشغالة تتناوب مع شعار شوبلي الرسمي، وكل إعلان محفوظ بمدة ظهوره وأيام حملته.',
                    style: TextStyle(fontSize: 12.5, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  if (ads.isEmpty)
                    const Text('لا توجد إعلانات محفوظة بعد، ويظهر شعار شوبلي ثابتًا.'),
                  for (final ad in ads)
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.network(ad.url, height: 70, fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const SizedBox(height: 70, child: Center(child: Icon(Icons.broken_image, color: Colors.grey)))),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'الظهور ${ad.seconds} ثوانٍ • الحملة ${ad.days == 0 ? 'بلا انتهاء' : '${ad.days} يوم'} • ${ad.remainingLabel(now)}${ad.enabled ? '' : ' • موقوف'}',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                            ),
                            Row(children: [
                              const Expanded(child: Text('تفعيل')),
                              Switch(
                                value: ad.enabled && !ad.isExpiredAt(now),
                                activeThumbColor: kPrimary,
                                onChanged: (v) => save(
                                  ads.map((a) => a.id == ad.id ? a.copyWith(enabled: v) : a).toList(),
                                  v ? 'تم تفعيل الإعلان' : 'تم إيقاف الإعلان',
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                tooltip: 'تعديل الإعلان',
                                onPressed: () => editAd(ad),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                tooltip: 'حذف الإعلان',
                                onPressed: () => save(
                                  ads.where((a) => a.id != ad.id).toList(),
                                  'تم حذف الإعلان',
                                ),
                              ),
                            ]),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
            ElevatedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('إضافة إعلان'),
              onPressed: () => editAd(null),
            ),
          ],
        );
      },
    ),
  );
}
