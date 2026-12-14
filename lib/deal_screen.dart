import 'package:flutter/material.dart';
import 'app_data.dart';
import 'constants.dart';
import 'deals_service.dart';
import 'ui_widgets.dart';
import 'utils.dart';

class DealDetailScreen extends StatefulWidget {
  final String dealId;
  const DealDetailScreen({super.key, required this.dealId});

  @override
  State<DealDetailScreen> createState() => _DealDetailScreenState();
}

class _DealDetailScreenState extends State<DealDetailScreen> {
  bool _busy = false;

  Json? _findDeal() {
    for (final list in [appData.allDeals, appData.buyerDeals, appData.sellerDeals]) {
      for (final d in list) {
        if (d['id'] == widget.dealId) return d;
      }
    }
    return null;
  }

  Future<void> _uploadReceipt(String id) async {
    setState(() => _busy = true);
    try {
      final url = await uploadImageToCloudinary(highQuality: true);
      if (url != null) await buyerSubmitReceipt(id, url);
    } catch (e) {
      toast('فشل رفع الإيصال: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appData,
      builder: (context, _) {
        final d = _findDeal();
        if (d == null) {
          return Scaffold(appBar: AppBar(title: const Text('الصفقة')), body: const Center(child: Text('الصفقة غير موجودة')));
        }
        final uid = auth.currentUser?.uid;
        final isBuyer = d['buyer_id'] == uid;
        final isSeller = d['supplier_uid'] == uid;
        final isAdmin = appData.isAdmin;
        final status = d['status']?.toString();
        final id = d['id'].toString();

        final total = d['total_amount'] is num ? d['total_amount'] as num : 0;
        final pct = d['commission_percent'] is num ? d['commission_percent'] as num : 0;
        final commission = total * pct / 100;
        final net = total - commission;
        final img = (d['product_image'] ?? '').toString();
        final receipt = (d['payment_receipt_url'] ?? '').toString();

        final showContacts = const ['paid', 'shipped', 'delivered', 'completed', 'disputed'].contains(status);

        return Scaffold(
          appBar: AppBar(title: const Text('تفاصيل الصفقة')),
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (img.isNotEmpty)
                            ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(img, width: 64, height: 64, fit: BoxFit.cover)),
                          if (img.isNotEmpty) const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text((d['product_title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                const SizedBox(height: 6),
                                StatusChip(label: dealStatusLabel(status), color: dealStatusColor(status)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      infoRow('التاجر', (d['supplier_name'] ?? '').toString()),
                      if (isSeller || isAdmin) infoRow('المشتري', (d['buyer_name'] ?? '').toString()),
                      infoRow('سعر الوحدة', fmtPrice(d['unit_price'])),
                      infoRow('الكمية', '${d['quantity'] ?? ''}'),
                      infoRow('الإجمالي', fmtPrice(total)),
                      if ((d['points_requested'] is num ? (d['points_requested'] as num) : 0) > 0 && (isBuyer || isAdmin))
                        infoRow('خصم النقاط', '${fmtMoney(d['points_requested'] as num)} نقطة'),
                      if ((isBuyer || isAdmin) && d['payable_amount'] is num) infoRow('المطلوب تحويله', fmtPrice(d['payable_amount'])),
                      if (d['points_earned'] is num && (isBuyer || isAdmin)) infoRow('نقاط مكتسبة', '${fmtMoney(d['points_earned'] as num)} نقطة'),
                      if (isSeller || isAdmin) infoRow('العمولة (${fmtMoney(pct)}%)', fmtPrice(commission)),
                      if (isSeller || isAdmin) infoRow('صافي التاجر', fmtPrice(net)),
                      infoRow('التسليم', (d['delivery_note'] ?? '').toString()),
                      infoRow('التاريخ', fmtDate(d['created_at'])),
                      if ((d['tracking_note'] ?? '').toString().isNotEmpty) infoRow('ملاحظة الشحن', d['tracking_note'].toString()),
                      if ((d['admin_note'] ?? '').toString().isNotEmpty) infoRow('ملاحظة الإدارة', d['admin_note'].toString()),
                      if (status == 'disputed') infoRow('سبب النزاع', (d['dispute_reason'] ?? '').toString()),
                    ],
                  ),
                ),
              ),
              if (showContacts) _ContactsCard(key: ValueKey('c_${id}_$status'), dealId: id, isBuyer: isBuyer, isSeller: isSeller, isAdmin: isAdmin),
              if (receipt.isNotEmpty && (isAdmin || isBuyer))
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('إيصال الدفع (اضغط للتكبير)', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        tapImage(context, receipt, height: 240),
                      ],
                    ),
                  ),
                ),
              if (_busy) const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()),
              ..._actions(context, d, status, id, isBuyer, isSeller, isAdmin),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _actions(BuildContext context, Json d, String? status, String id, bool isBuyer, bool isSeller, bool isAdmin) {
    final out = <Widget>[];
    final payable = d['payable_amount'] is num ? d['payable_amount'] : d['total_amount'];

    Widget note(String t, {Color color = Colors.blueGrey}) => Card(
          color: color.withValues(alpha: 0.08),
          child: Padding(padding: const EdgeInsets.all(12), child: Text(t)),
        );

    Widget btn(String label, IconData icon, VoidCallback? onTap, {Color? color}) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: color ?? kPrimary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            icon: Icon(icon),
            label: Text(label),
            onPressed: _busy ? null : onTap,
          ),
        );

    // ----- المشتري -----
    if (isBuyer) {
      if (status == 'awaiting_payment' || status == 'pending') {
        out.add(note('حوّل مبلغ ${fmtPrice(payable)} إلى حساب المنصة:\n${appData.transferDetails}\n\nثم ارفع صورة الإيصال.', color: Colors.orange));
        out.add(btn('رفع إيصال الدفع', Icons.upload_file, () => _uploadReceipt(id)));
        out.add(btn('إلغاء الطلب', Icons.close, () {
          confirmAction(context, title: 'إلغاء الطلب', message: 'هل تريد إلغاء هذا الطلب؟', confirmLabel: 'إلغاء الطلب', destructive: true, onConfirm: () => buyerCancel(id));
        }, color: Colors.red));
      } else if (status == 'payment_submitted') {
        out.add(note('تم استلام إيصالك، وتتحقق الإدارة من وصول المبلغ.'));
      } else if (status == 'paid') {
        out.add(note('تم تأكيد دفعك، وبانتظار شحن التاجر. مبلغك محفوظ عند المنصة.', color: Colors.green));
      } else if (status == 'shipped') {
        out.add(note('شحن التاجر طلبك. إذا وصلتك البضاعة سليمة، أكّد الاستلام ليُحرَّر المبلغ للتاجر.', color: Colors.blue));
        out.add(btn('تم استلام البضاعة', Icons.check_circle, () {
          confirmAction(context, title: 'تأكيد الاستلام', message: 'بعد التأكيد يُحوَّل المبلغ للتاجر ولا يمكن التراجع. هل استلمت البضاعة سليمة؟', confirmLabel: 'نعم، استلمت', onConfirm: () => buyerConfirmDelivery(id));
        }));
      } else if (status == 'delivered') {
        out.add(note('أكدت الاستلام. سيتم تحويل المبلغ للتاجر من الإدارة.'));
      }
      if (const ['paid', 'shipped', 'delivered'].contains(status)) {
        out.add(btn('فتح نزاع', Icons.report_problem, () {
          askText(context, title: 'فتح نزاع', label: 'اشرح المشكلة بالتفصيل', confirmLabel: 'إرسال النزاع', destructive: true, onConfirm: (t) => openDispute(id, t, 'buyer'));
        }, color: Colors.red));
      }
    }

    // ----- التاجر -----
    if (isSeller) {
      if (status == 'paid') {
        out.add(note('تم تأكيد دفع المشتري ومبلغه محفوظ عند المنصة. جهّز الطلب واشحنه، ثم سجّل الشحن.', color: Colors.green));
        out.add(btn('تم الشحن', Icons.local_shipping, () {
          askText(context, title: 'تسجيل الشحن', label: 'ملاحظة الشحن (شركة النقل، رقم الشحنة...)', confirmLabel: 'تأكيد الشحن', requiredText: false, onConfirm: (t) => sellerMarkShipped(id, t));
        }));
      } else if (status == 'awaiting_payment' || status == 'payment_submitted') {
        out.add(note('بانتظار دفع المشتري. لا تشحن قبل أن تتأكد الإدارة من الدفع.', color: Colors.orange));
      } else if (status == 'shipped') {
        out.add(note('بانتظار تأكيد المشتري للاستلام.'));
      } else if (status == 'delivered') {
        out.add(note('أكد المشتري الاستلام. ستحوّل لك الإدارة مبلغك بعد خصم العمولة.', color: Colors.green));
      }
      if (const ['paid', 'shipped'].contains(status)) {
        out.add(btn('فتح نزاع', Icons.report_problem, () {
          askText(context, title: 'فتح نزاع', label: 'اشرح المشكلة بالتفصيل', confirmLabel: 'إرسال النزاع', destructive: true, onConfirm: (t) => openDispute(id, t, 'supplier'));
        }, color: Colors.red));
      }
    }

    // ----- الأدمن -----
    if (isAdmin) {
      if (status == 'payment_submitted') {
        out.add(note('تحقق من وصول مبلغ ${fmtPrice(payable)} إلى حساب المنصة قبل التأكيد.', color: Colors.orange));
        out.add(btn('تأكيد وصول الدفع', Icons.verified, () {
          confirmAction(context, title: 'تأكيد الدفع', message: 'هل وصل المبلغ فعلاً إلى حساب المنصة؟ ستظهر أرقام التواصل للطرفين.', confirmLabel: 'تأكيد', onConfirm: () => adminConfirmPayment(d));
        }));
        out.add(btn('رفض الإيصال', Icons.close, () {
          askText(context, title: 'رفض الإيصال', label: 'السبب الذي سيظهر للمشتري', confirmLabel: 'رفض', destructive: true, onConfirm: (t) => adminRejectReceipt(id, t));
        }, color: Colors.red));
      }
      if (status == 'delivered') {
        out.add(note('أكد المشتري الاستلام. حوّل للتاجر صافي مبلغه ثم اضغط التحرير.', color: Colors.green));
        out.add(btn('تم تحويل المبلغ للتاجر', Icons.payments, () {
          confirmAction(context, title: 'تحرير المبلغ', message: 'هل حوّلت صافي المبلغ للتاجر فعلاً؟', confirmLabel: 'تم التحويل', onConfirm: () => adminRelease(d));
        }));
      }
      if (status == 'disputed') {
        out.add(note('نزاع مفتوح. راجع الأدلة وأصدر حكمك.', color: Colors.red));
        out.add(btn('الحكم لصالح التاجر', Icons.store, () {
          askText(context, title: 'الحكم لصالح التاجر', label: 'ملاحظة القرار', confirmLabel: 'تأكيد', requiredText: false, onConfirm: (t) => adminResolve(d, true, t));
        }));
        out.add(btn('الحكم لصالح المشتري (استرداد)', Icons.undo, () {
          askText(context, title: 'الحكم لصالح المشتري', label: 'ملاحظة القرار', confirmLabel: 'تأكيد', requiredText: false, onConfirm: (t) => adminResolve(d, false, t));
        }, color: Colors.deepOrange));
      }
    }

    out.add(const SizedBox(height: 24));
    return out;
  }
}

// بيانات التواصل: لا تظهر إلا بعد تأكيد الدفع
class _ContactsCard extends StatefulWidget {
  final String dealId;
  final bool isBuyer;
  final bool isSeller;
  final bool isAdmin;
  const _ContactsCard({super.key, required this.dealId, required this.isBuyer, required this.isSeller, required this.isAdmin});

  @override
  State<_ContactsCard> createState() => _ContactsCardState();
}

class _ContactsCardState extends State<_ContactsCard> {
  Json? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await db.collection('escrow_deals').doc(widget.dealId).collection('contacts').doc('info').get();
      _data = s.data();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Widget _phoneRow(String label, String name, String phone) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text('$label: $name\n${phone.isEmpty ? 'لا يوجد رقم' : phone}')),
          if (phone.isNotEmpty) IconButton(icon: const Icon(Icons.copy, size: 18), onPressed: () => copyText(phone)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SizedBox.shrink();
    final d = _data;
    if (d == null) return const SizedBox.shrink();
    return Card(
      color: Colors.green[50],
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('بيانات التواصل (بعد تأكيد الدفع)', style: TextStyle(fontWeight: FontWeight.bold)),
            if (widget.isBuyer || widget.isAdmin) _phoneRow('التاجر', (d['supplier_name'] ?? '').toString(), (d['supplier_phone'] ?? '').toString()),
            if (widget.isSeller || widget.isAdmin) _phoneRow('المشتري', (d['buyer_name'] ?? '').toString(), (d['buyer_phone'] ?? '').toString()),
          ],
        ),
      ),
    );
  }
}
