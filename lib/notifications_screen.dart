import 'package:flutter/material.dart';
import 'app_data.dart';
import 'chat_screens.dart';
import 'constants.dart';
import 'deal_screen.dart';
import 'utils.dart';

class _Note {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  _Note(this.icon, this.color, this.title, this.subtitle, this.onTap);
}

// شاشة التنبيهات: كل ما ينتظر إجراءً منك
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appData,
      builder: (context, _) {
        final uid = auth.currentUser?.uid;
        final notes = <_Note>[];

        void openDeal(Json d) =>
            Navigator.push(context, MaterialPageRoute(builder: (_) => DealDetailScreen(dealId: d['id'].toString())));
        void goTab(int i) {
          tabIndex.value = i;
          Navigator.pop(context);
        }

        if (uid != null) {
          for (final c in appData.conversations) {
            if (appData.isUnread(c, uid)) {
              final other = ((c['buyer_id'] == uid ? c['supplier_name'] : c['buyer_name'])?.toString()) ?? '';
              notes.add(_Note(
                Icons.chat_bubble,
                Colors.indigo,
                'رسالة جديدة من $other',
                (c['last_message'] ?? '').toString(),
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ChatScreen(convId: c['id'].toString(), title: other.isEmpty ? 'محادثة' : other)),
                ),
              ));
            }
          }
          for (final d in appData.buyerDeals) {
            final s = d['status'];
            final t = (d['product_title'] ?? '').toString();
            if (s == 'awaiting_payment') {
              notes.add(_Note(Icons.payments, Colors.orange, 'طلب بانتظار دفعك', t, () => openDeal(d)));
            } else if (s == 'shipped') {
              notes.add(_Note(Icons.local_shipping, Colors.blue, 'شحن التاجر طلبك', '$t — أكّد الاستلام عند وصوله', () => openDeal(d)));
            }
          }
          for (final d in appData.sellerDeals) {
            if (d['status'] == 'paid') {
              notes.add(_Note(Icons.inventory_2, kPrimary, 'طلب جاهز للشحن', (d['product_title'] ?? '').toString(), () => openDeal(d)));
            }
          }
          if (appData.isAdmin) {
            for (final d in appData.allDeals) {
              final s = d['status'];
              final t = (d['product_title'] ?? '').toString();
              if (s == 'payment_submitted') {
                notes.add(_Note(Icons.receipt_long, Colors.orange, 'إيصال دفع بانتظار تأكيدك', t, () => openDeal(d)));
              } else if (s == 'delivered') {
                notes.add(_Note(Icons.account_balance, Colors.green, 'صفقة بانتظار تحرير المبلغ', t, () => openDeal(d)));
              } else if (s == 'disputed') {
                notes.add(_Note(Icons.report_problem, Colors.red, 'نزاع مفتوح', t, () => openDeal(d)));
              }
            }
            if (appData.reviewSuppliers.isNotEmpty) {
              notes.add(_Note(Icons.how_to_reg, Colors.orange, 'طلبات توثيق تجار', '${appData.reviewSuppliers.length} طلب بانتظار المراجعة', () => goTab(4)));
            }
            if (appData.pendingProducts.isNotEmpty) {
              notes.add(_Note(Icons.inventory, Colors.amber[800]!, 'منتجات للمراجعة', '${appData.pendingProducts.length} منتج بانتظار الموافقة', () => goTab(4)));
            }
            final pendingAds = appData.adRequests.where((r) => r['status'] == 'pending').length;
            if (pendingAds > 0) {
              notes.add(_Note(Icons.campaign, Colors.purple, 'طلبات ترويج', '$pendingAds طلب بانتظار المراجعة', () => goTab(4)));
            }
          }
        }

        return Scaffold(
          appBar: AppBar(title: const Text('التنبيهات')),
          body: uid == null
              ? const Center(child: Text('سجّل الدخول لعرض تنبيهاتك'))
              : notes.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.notifications_off_outlined, size: 56, color: Colors.grey),
                          SizedBox(height: 8),
                          Text('لا توجد تنبيهات الآن'),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: notes
                          .map((n) => Card(
                                child: ListTile(
                                  leading: CircleAvatar(backgroundColor: n.color.withValues(alpha: 0.12), child: Icon(n.icon, color: n.color)),
                                  title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: n.subtitle.isEmpty ? null : Text(n.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  trailing: const Icon(Icons.chevron_left),
                                  onTap: n.onTap,
                                ),
                              ))
                          .toList(),
                    ),
        );
      },
    );
  }
}
