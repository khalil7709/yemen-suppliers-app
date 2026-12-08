import 'package:flutter/material.dart';
import '../core/app_data.dart';
import '../core/constants.dart';
import '../core/utils.dart';

class RfqTab extends StatelessWidget {
  const RfqTab({super.key});

  @override
  Widget build(BuildContext context) {
    final canOffer = appData.hasSupplier && appData.supplierStatus == 'approved';
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('طلبات التسعير (RFQ)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
              onPressed: () => _openCreateRfqDialog(context),
              child: const Text('+ طلب جديد'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (appData.rfqs.isEmpty)
          const Center(child: Text('لا توجد طلبات حالياً.'))
        else
          for (final r in appData.rfqs)
            Card(
              child: ListTile(
                title: Text((r['title'] ?? '').toString()),
                subtitle: Text('الكمية: ${r['quantity']}'),
                trailing: canOffer
                    ? TextButton(
                        onPressed: () => _openOfferDialog(context, r['id'].toString()),
                        child: const Text('تقديم عرض'),
                      )
                    : null,
              ),
            ),
      ],
    );
  }

  void _openCreateRfqDialog(BuildContext context) {
    final user = auth.currentUser;
    if (user == null) {
      toast('سجل الدخول أولاً');
      return;
    }
    final titleCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نشر طلب تسعير'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'المنتج المطلوب')),
            TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الكمية')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) {
                toast('اكتب اسم المنتج المطلوب');
                return;
              }
              try {
                await db.collection('rfq_requests').add({
                  'buyer_id': user.uid,
                  'title': titleCtrl.text.trim(),
                  'quantity': int.tryParse(qtyCtrl.text) ?? 1,
                  'status': 'open',
                });
                if (ctx.mounted) Navigator.pop(ctx);
                appData.load();
              } catch (e) {
                toast('تعذر نشر الطلب: $e');
              }
            },
            child: const Text('نشر'),
          ),
        ],
      ),
    );
  }

  void _openOfferDialog(BuildContext context, String rfqId) {
    final priceCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تقديم عرض سعر'),
        content: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر الوحدة')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              try {
                await db.collection('rfq_offers').add({
                  'rfq_id': rfqId,
                  'supplier_id': appData.supplierId,
                  'unit_price': double.tryParse(priceCtrl.text) ?? 0,
                });
                if (ctx.mounted) Navigator.pop(ctx);
                toast('تم تقديم العرض');
              } catch (e) {
                toast('تعذر تقديم العرض: $e');
              }
            },
            child: const Text('إرسال'),
          ),
        ],
      ),
    );
  }
}
