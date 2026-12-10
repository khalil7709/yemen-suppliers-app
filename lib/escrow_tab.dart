import 'package:flutter/material.dart';
import 'app_data.dart';
import 'constants.dart';
import 'deal_screen.dart';
import 'ui_widgets.dart';
import 'utils.dart';

// تبويب الضمان: سجل الطلبات والصفقات
class EscrowTab extends StatelessWidget {
  const EscrowTab({super.key});

  @override
  Widget build(BuildContext context) {
    if (auth.currentUser == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('سجّل الدخول من تبويب "حسابي" لعرض صفقاتك.', textAlign: TextAlign.center),
        ),
      );
    }

    final children = <Widget>[
      Card(
        color: Colors.teal[50],
        child: const Padding(
          padding: EdgeInsets.all(12),
          child: Text(
            'كل عمليات الشراء تتم بالضمان: يدفع المشتري للمنصة، ويشحن التاجر، ولا يستلم التاجر المبلغ إلا بعد أن يؤكد المشتري استلام بضاعته.',
            style: TextStyle(height: 1.5),
          ),
        ),
      ),
    ];

    if (appData.isAdmin) {
      children.add(_title('كل الصفقات (${appData.allDeals.length})'));
      if (appData.allDeals.isEmpty) children.add(_empty());
      children.addAll(appData.allDeals.map((d) => _DealCard(deal: d, highlight: const ['payment_submitted', 'delivered', 'disputed'].contains(d['status']))));
    } else {
      children.add(_title('مشترياتي (${appData.buyerDeals.length})'));
      if (appData.buyerDeals.isEmpty) children.add(_empty());
      children.addAll(appData.buyerDeals.map((d) => _DealCard(deal: d)));
      if (appData.hasSupplier) {
        children.add(const SizedBox(height: 12));
        children.add(_title('طلبات واردة إليّ (${appData.sellerDeals.length})'));
        if (appData.sellerDeals.isEmpty) children.add(_empty());
        children.addAll(appData.sellerDeals.map((d) => _DealCard(deal: d, highlight: d['status'] == 'paid')));
      }
    }

    return ListView(padding: const EdgeInsets.all(12), children: children);
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 6),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: kPrimary)),
      );

  Widget _empty() => const Padding(padding: EdgeInsets.all(12), child: Text('لا توجد صفقات بعد.'));
}

class _DealCard extends StatelessWidget {
  final Json deal;
  final bool highlight;
  const _DealCard({required this.deal, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final img = (deal['product_image'] ?? '').toString();
    final status = deal['status']?.toString();
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: highlight ? const BorderSide(color: Colors.orange, width: 2) : BorderSide.none,
      ),
      child: ListTile(
        leading: img.isNotEmpty
            ? ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(img, width: 52, height: 52, fit: BoxFit.cover))
            : const Icon(Icons.receipt_long, size: 40, color: Colors.grey),
        title: Text((deal['product_title'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('الإجمالي: ${fmtPrice(deal['total_amount'])}  •  ${fmtDate(deal['created_at'])}', style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 4),
              StatusChip(label: dealStatusLabel(status), color: dealStatusColor(status)),
            ],
          ),
        ),
        trailing: const Icon(Icons.arrow_back_ios_new, size: 14),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DealDetailScreen(dealId: deal['id'].toString()))),
      ),
    );
  }
}
