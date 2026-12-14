import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_data.dart';
import 'constants.dart';
import 'ui_widgets.dart';
import 'utils.dart';

// محفظة النقاط: رصيد + سجل العمليات. للأدمن: عرض محفظة أي مشتري وتعديلها يدوياً.
class WalletScreen extends StatelessWidget {
  final String? uid; // null = محفظتي
  final String? name;
  final bool adminView;
  const WalletScreen({super.key, this.uid, this.name, this.adminView = false});

  String _typeLabel(String? t) {
    switch (t) {
      case 'welcome':
        return 'نقاط ترحيبية';
      case 'purchase':
        return 'نقاط شراء';
      case 'redeem':
        return 'استخدام نقاط';
      case 'refund':
        return 'إرجاع نقاط';
      case 'adjust':
        return 'تعديل من الإدارة';
      default:
        return 'عملية';
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = uid ?? auth.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: Text(adminView ? 'محفظة ${name ?? ''}' : 'محفظة النقاط')),
      body: target == null
          ? const Center(child: Text('سجل الدخول أولاً'))
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: db.collection('wallets').doc(target).snapshots(),
                  builder: (context, snap) {
                    final b = snap.data?.data()?['balance'];
                    final balance = b is num ? b.toInt() : 0;
                    return Card(
                      color: kPrimary,
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            const Icon(Icons.stars, color: Colors.amber, size: 36),
                            const SizedBox(height: 6),
                            Text('$balance نقطة', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                            const Text('رصيد النقاط الحالي', style: TextStyle(color: Colors.white70)),
                            if (adminView && appData.isAdmin) ...[
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70)),
                                icon: const Icon(Icons.edit),
                                label: const Text('تعديل يدوي'),
                                onPressed: () => _showAdjustDialog(context, target, balance),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
                if (!adminView)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('كيف أكسب النقاط؟', style: TextStyle(fontWeight: FontWeight.bold)),
                          Text('• ${appData.welcomePoints} نقطة ترحيبية عند إنشاء الحساب.\n• ${fmtMoney(appData.earnPercent)}% من قيمة كل طلب يكتمل.'),
                          const SizedBox(height: 8),
                          const Text('كيف أستخدمها؟', style: TextStyle(fontWeight: FontWeight.bold)),
                          Text('عند الشراء بالضمان تظهر خانة "استخدام النقاط"، بحد أقصى ${fmtMoney(appData.redeemCapPercent)}% من قيمة الطلب.\nالنقاط خصم على الطلب وليست نقداً، ولا يمكن سحبها.'),
                        ],
                      ),
                    ),
                  ),
                const Padding(
                  padding: EdgeInsets.only(top: 8, bottom: 6),
                  child: Text('سجل العمليات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: db.collection('points_ledger').where('uid', isEqualTo: target).snapshots(),
                  builder: (context, snap) {
                    if (snap.hasError) return Text('تعذر تحميل السجل: ${snap.error}');
                    if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                    final items = snap.data!.docs.map(docMap).toList();
                    int ms(dynamic t) => t is Timestamp ? t.millisecondsSinceEpoch : 0;
                    items.sort((a, b) => ms(b['created_at']).compareTo(ms(a['created_at'])));
                    if (items.isEmpty) return const Padding(padding: EdgeInsets.all(16), child: Text('لا توجد عمليات بعد.'));
                    return Column(
                      children: items.map((e) {
                        final amount = e['amount'] is num ? (e['amount'] as num).toInt() : 0;
                        final plus = amount >= 0;
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: (plus ? Colors.green : Colors.red).withValues(alpha: 0.12),
                              child: Icon(plus ? Icons.add : Icons.remove, color: plus ? Colors.green : Colors.red),
                            ),
                            title: Text(_typeLabel(e['type']?.toString())),
                            subtitle: Text('${(e['note'] ?? '').toString()}\n${fmtDate(e['created_at'])}'),
                            isThreeLine: true,
                            trailing: Text(
                              '${plus ? '+' : ''}$amount',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: plus ? Colors.green : Colors.red),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
    );
  }

  void _showAdjustDialog(BuildContext context, String target, int balance) {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل رصيد النقاط'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              decoration: const InputDecoration(labelText: 'عدد النقاط (موجب للإضافة، سالب للخصم)'),
            ),
            TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'سبب التعديل (إلزامي)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              final amount = int.tryParse(normalizeDigits(amountCtrl.text.trim()));
              final note = noteCtrl.text.trim();
              if (amount == null || amount == 0) {
                toast('اكتب عدد النقاط');
                return;
              }
              if (note.isEmpty) {
                toast('اكتب سبب التعديل');
                return;
              }
              if (balance + amount < 0) {
                toast('لا يمكن أن يصبح الرصيد سالباً');
                return;
              }
              try {
                final batch = db.batch();
                batch.set(db.collection('wallets').doc(target), {'balance': FieldValue.increment(amount), 'updated_at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
                batch.set(db.collection('points_ledger').doc(), {
                  'uid': target,
                  'amount': amount,
                  'type': 'adjust',
                  'note': note,
                  'created_at': FieldValue.serverTimestamp(),
                });
                await batch.commit();
                if (ctx.mounted) Navigator.pop(ctx);
                toast('تم تعديل الرصيد');
              } catch (e) {
                toast('تعذر التعديل: $e');
              }
            },
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
  }
}

// للأدمن: قائمة محافظ كل المشترين وإجمالي النقاط القائمة
class AdminWalletsScreen extends StatefulWidget {
  const AdminWalletsScreen({super.key});
  @override
  State<AdminWalletsScreen> createState() => _AdminWalletsScreenState();
}

class _AdminWalletsScreenState extends State<AdminWalletsScreen> {
  bool _loading = true;
  List<Json> _wallets = [];
  final Map<String, String> _names = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final w = await db.collection('wallets').get();
      final p = await db.collection('profiles').get();
      for (final d in p.docs) {
        final data = d.data();
        _names[d.id] = (data['full_name'] ?? data['email'] ?? '').toString();
      }
      _wallets = w.docs.map(docMap).toList();
      _wallets.sort((a, b) => ((b['balance'] ?? 0) as num).compareTo((a['balance'] ?? 0) as num));
    } catch (e) {
      toast('تعذر تحميل المحافظ: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final total = _wallets.fold<int>(0, (s, w) => s + (w['balance'] is num ? (w['balance'] as num).toInt() : 0));
    return Scaffold(
      appBar: AppBar(title: const Text('محافظ النقاط')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  color: Colors.amber[50],
                  child: ListTile(
                    leading: const Icon(Icons.stars, color: Colors.amber),
                    title: Text('إجمالي النقاط القائمة: $total'),
                    subtitle: const Text('هذا ما قد تتحمله المنصة كخصومات مستقبلية (نقطة = ريال)'),
                  ),
                ),
                if (_wallets.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('لا توجد محافظ بعد.')),
                ..._wallets.map((w) {
                  final name = _names[w['id']] ?? w['id'].toString();
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.account_balance_wallet, color: kPrimary),
                      title: Text(name.isEmpty ? w['id'].toString() : name),
                      trailing: Text('${w['balance'] ?? 0} نقطة', style: const TextStyle(fontWeight: FontWeight.bold)),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => WalletScreen(uid: w['id'].toString(), name: name, adminView: true)),
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}
