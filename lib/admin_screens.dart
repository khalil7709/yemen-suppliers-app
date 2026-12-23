import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'admin_dialogs.dart';
import 'app_data.dart';
import 'constants.dart';
import 'dash_widgets.dart';
import 'ui_widgets.dart';
import 'utils.dart';

// بطاقة طلب توثيق تاجر
Widget supplierReviewCard(BuildContext context, Json s) {
  final docs = s['documents'] is Map ? Map<String, dynamic>.from(s['documents'] as Map) : <String, dynamic>{};
  final hasDocs = docs.values.where((v) => (v ?? '').toString().isNotEmpty).length;
  return Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: whiteCardDeco(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const CircleAvatar(backgroundColor: Color(0x1FFF9800), child: Icon(Icons.storefront, color: Colors.orange)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text((s['company_name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  Text('هاتف: ${(s['phone'] ?? 'غير مسجل')}', style: TextStyle(fontSize: 12, color: Colors.grey[700])),
                ],
              ),
            ),
            StatusChip(label: '$hasDocs/3 وثائق', color: hasDocs == 3 ? Colors.green : Colors.orange),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            icon: const Icon(Icons.fact_check, size: 18),
            label: const Text('مراجعة الوثائق والتوثيق'),
            onPressed: () => showSupplierReviewDialog(context, s),
          ),
        ),
      ],
    ),
  );
}

// بطاقة تاجر موثّق مع زر إيقاف
Widget merchantCard(BuildContext context, Json s) {
  return Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(10),
    decoration: whiteCardDeco(),
    child: Row(
      children: [
        const CircleAvatar(backgroundColor: Color(0x1F4CAF50), child: Icon(Icons.verified, color: Colors.green)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text((s['company_name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('هاتف: ${(s['phone'] ?? 'غير مسجل')}', style: TextStyle(fontSize: 12, color: Colors.grey[700])),
            ],
          ),
        ),
        OutlinedButton(
          style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: const BorderSide(color: Colors.red)),
          onPressed: () => showSuspendDialog(context, s),
          child: const Text('إيقاف'),
        ),
      ],
    ),
  );
}

// قوائم الأدمن الكاملة: توثيق التجار، المنتجات، الإعلانات، التجار
class AdminListScreen extends StatelessWidget {
  final String kind; // suppliers | products | ads | merchants
  const AdminListScreen({super.key, required this.kind});

  String get _title {
    switch (kind) {
      case 'suppliers':
        return 'طلبات توثيق التجار';
      case 'products':
        return 'منتجات للمراجعة';
      case 'ads':
        return 'الترويج والإعلانات';
      default:
        return 'التجار الموثقون';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: ListenableBuilder(
        listenable: appData,
        builder: (context, _) {
          final children = <Widget>[];
          if (kind == 'suppliers') {
            if (appData.reviewSuppliers.isEmpty) children.add(_empty('لا توجد طلبات توثيق حالياً.'));
            children.addAll(appData.reviewSuppliers.map((s) => supplierReviewCard(context, s)));
          } else if (kind == 'merchants') {
            if (appData.approvedSuppliers.isEmpty) children.add(_empty('لا يوجد تجار موثّقون بعد.'));
            children.addAll(appData.approvedSuppliers.map((s) => merchantCard(context, s)));
          } else if (kind == 'products') {
            if (appData.pendingProducts.isEmpty) children.add(_empty('لا توجد منتجات بانتظار الموافقة.'));
            for (final p in appData.pendingProducts) {
              final img = (p['image_url'] ?? '').toString();
              children.add(Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: whiteCardDeco(),
                child: ListTile(
                  leading: img.isNotEmpty ? ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(img, width: 52, height: 52, fit: BoxFit.cover)) : const Icon(Icons.inventory),
                  title: Text((p['title'] ?? '').toString()),
                  subtitle: Text('${p['company_name'] ?? ''}  •  ${fmtPrice(p['base_price'], p['currency']?.toString())}'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => showProductReviewDialog(context, p),
                ),
              ));
            }
          } else {
            final pending = appData.adRequests.where((r) => r['status'] == 'pending').toList();
            children.add(const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('طلبات الترويج الجديدة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))));
            if (pending.isEmpty) children.add(_empty('لا توجد طلبات ترويج جديدة.'));
            for (final r in pending) {
              children.add(Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: whiteCardDeco(),
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: Color(0x1F9C27B0), child: Icon(Icons.campaign, color: Colors.purple)),
                  title: Text((r['product_title'] ?? '').toString()),
                  subtitle: Text('${r['company_name'] ?? ''}  •  ${r['days']} يوم  •  ${fmtPrice(r['amount'])}'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => showAdRequestDialog(context, r),
                ),
              ));
            }
            children.add(const Padding(padding: EdgeInsets.only(top: 14, bottom: 8), child: Text('الإعلانات الجارية والمجدولة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))));
            final nowMs = DateTime.now().millisecondsSinceEpoch;
            final live = appData.allAds.where((a) {
              final e = a['end_at'];
              return a['status'] == 'active' && e is Timestamp && e.millisecondsSinceEpoch > nowMs;
            }).toList();
            if (live.isEmpty) children.add(_empty('لا توجد إعلانات حالياً.'));
            for (final a in live) {
              final s = a['start_at'];
              final scheduled = s is Timestamp && s.millisecondsSinceEpoch > nowMs;
              children.add(Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: whiteCardDeco(),
                child: ListTile(
                  leading: Icon(scheduled ? Icons.schedule : Icons.play_circle, color: scheduled ? Colors.orange : Colors.green),
                  title: Text((a['product_title'] ?? '').toString()),
                  subtitle: Text('${scheduled ? 'يبدأ ${fmtDate(s)}' : 'يعمل الآن'}  •  ينتهي ${fmtDate(a['end_at'])}'),
                  trailing: TextButton(
                    onPressed: () => confirmAction(
                      context,
                      title: 'إيقاف الإعلان',
                      message: 'هل تريد إيقاف هذا الإعلان الآن؟',
                      confirmLabel: 'إيقاف',
                      destructive: true,
                      onConfirm: () => stopAd(a),
                    ),
                    child: const Text('إيقاف', style: TextStyle(color: Colors.red)),
                  ),
                ),
              ));
            }
          }
          return ListView(padding: const EdgeInsets.all(14), children: children);
        },
      ),
    );
  }

  Widget _empty(String t) => Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(t)));
}
