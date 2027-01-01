import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'admin_dialogs.dart';
import 'admin_screens.dart';
import 'app_data.dart';
import 'constants.dart';
import 'dash_widgets.dart';
import 'legal_screen.dart';
import 'shell_widgets.dart';
import 'ui_widgets.dart';
import 'utils.dart';
import 'wallet_screen.dart';

// لوحة الأدمن
class AdminDashboard extends StatelessWidget {
  final User user;
  const AdminDashboard({super.key, required this.user});

  void _open(BuildContext context, String kind) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => AdminListScreen(kind: kind)));

  @override
  Widget build(BuildContext context) {
    final name = (appData.profile['full_name'] ?? user.email ?? 'الأدمن').toString();
    final pendingSup = appData.reviewSuppliers;
    final pendingProd = appData.pendingProducts;
    final pendingAds = appData.pendingAdRequestsCount;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        if (!user.emailVerified) verifyBanner(user),
        DarkCard(
          child: Row(
            children: [
              Stack(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kGold, width: 2)),
                    child: const CircleAvatar(radius: 28, backgroundColor: Colors.white24, child: Icon(Icons.person, color: Colors.white, size: 30)),
                  ),
                  const Positioned(bottom: 0, right: 0, child: CircleAvatar(radius: 10, backgroundColor: kGold, child: Icon(Icons.shield, size: 12, color: Colors.white))),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('لوحة الأدمن', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                    const Text('غرفة قيادة المنصة', style: TextStyle(color: kGoldLight, fontSize: 12)),
                    const SizedBox(height: 4),
                    Text('$name  •  الدور: أدمن', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        statsRow([
          StatTile(icon: Icons.payments, color: Colors.amber[800]!, label: 'إجمالي المبيعات', value: fmtPrice(appData.platformSalesTotal)),
          StatTile(icon: Icons.assignment_outlined, color: kPrimary, label: 'طلبات نشطة', value: '${appData.activePlatformDeals.length}'),
          StatTile(icon: Icons.storefront, color: Colors.blue, label: 'تجار موثّقون', value: '${appData.approvedSuppliers.length}'),
          StatTile(icon: Icons.group_add, color: Colors.deepPurple, label: 'المستخدمون', value: '${appData.usersCount}'),
        ]),
        const SizedBox(height: 14),
        NeedsCard(title: 'يحتاج إجراءك الآن', rows: [
          NeedRow(Icons.shield, Colors.red, 'صفقات ضمان تحتاج إجراء', 'إيصالات وتحرير مبالغ', appData.adminActionCount, () => tabIndex.value = 3),
          NeedRow(Icons.how_to_reg, Colors.orange, 'طلبات توثيق تجار', 'راجع الوثائق واتصل بالتاجر', pendingSup.length, () => _open(context, 'suppliers')),
          NeedRow(Icons.inventory, Colors.blue, 'منتجات للمراجعة', 'وافق أو ارفض قبل النشر', pendingProd.length, () => _open(context, 'products')),
          NeedRow(Icons.campaign, Colors.purple, 'طلبات ترويج وإعلانات', 'تأكيد الدفع والنشر', pendingAds, () => _open(context, 'ads')),
          NeedRow(Icons.balance, Colors.pink, 'نزاعات مفتوحة', 'تحتاج حكمك', appData.disputedCount, () => tabIndex.value = 3),
        ]),
        const SizedBox(height: 14),
        _salesChart(),
        const SectionHeader(title: 'إدارة المنصة'),
        quickGrid([
          QuickTile(icon: Icons.storefront, color: Colors.green, label: 'التجار', onTap: () => _open(context, 'merchants')),
          QuickTile(icon: Icons.inventory_2_outlined, color: Colors.blue, label: 'المنتجات', badge: pendingProd.length, onTap: () => _open(context, 'products')),
          QuickTile(icon: Icons.verified_user_outlined, color: kPrimary, label: 'الطلبات والضمان', badge: appData.adminActionCount, onTap: () => tabIndex.value = 3),
          QuickTile(icon: Icons.account_balance_wallet_outlined, color: Colors.orange, label: 'المحافظ والنقاط', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminWalletsScreen()))),
          QuickTile(icon: Icons.campaign_outlined, color: Colors.purple, label: 'إعلانات التجار', badge: pendingAds, onTap: () => _open(context, 'ads')),
          QuickTile(icon: Icons.settings_outlined, color: Colors.blueGrey, label: 'إعدادات المنصة', onTap: () => showSettingsDialog(context)),
          QuickTile(icon: Icons.description_outlined, color: Colors.teal, label: 'الشروط والخصوصية', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen()))),
          QuickTile(icon: Icons.image_outlined, color: Colors.deepPurple, label: 'شعار التطبيق', onTap: uploadAppLogo),
          QuickTile(icon: Icons.campaign_outlined, color: Colors.deepOrange, label: 'إعلان الهيدر', onTap: () => showHeaderAdDialog(context)),
        ]),
        SectionHeader(
          title: 'طلبات توثيق بانتظارك',
          subtitle: pendingSup.isEmpty ? null : '${pendingSup.length} جديد',
          onMore: pendingSup.length > 3 ? () => _open(context, 'suppliers') : null,
        ),
        if (pendingSup.isEmpty) const Padding(padding: EdgeInsets.all(10), child: Text('لا توجد طلبات توثيق حالياً.')),
        ...pendingSup.take(3).map((s) => supplierReviewCard(context, s)),
        SectionHeader(title: 'التجار الموثقون', onMore: appData.approvedSuppliers.length > 3 ? () => _open(context, 'merchants') : null),
        if (appData.approvedSuppliers.isEmpty) const Padding(padding: EdgeInsets.all(10), child: Text('لا يوجد تجار موثّقون بعد.')),
        ...appData.approvedSuppliers.take(3).map((s) => merchantCard(context, s)),
        const SizedBox(height: 18),
        logoutButton(),
      ],
    );
  }

  // مبيعات آخر 7 أيام (من الصفقات المكتملة)
  Widget _salesChart() {
    const names = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = List.generate(7, (i) => today.subtract(Duration(days: 6 - i)));
    final sums = List<num>.filled(7, 0);
    for (final d in appData.allDeals) {
      if (d['status'] != 'completed') continue;
      final ts = d['released_at'] ?? d['resolved_at'] ?? d['updated_at'] ?? d['created_at'];
      if (ts is! Timestamp) continue;
      final t = ts.toDate().toLocal();
      final day = DateTime(t.year, t.month, t.day);
      for (var i = 0; i < 7; i++) {
        if (days[i] == day) {
          sums[i] += d['total_amount'] is num ? d['total_amount'] as num : 0;
        }
      }
    }
    final maxV = sums.fold<num>(0, (m, v) => v > m ? v : m);
    final weekTotal = sums.fold<num>(0, (s, v) => s + v);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: whiteCardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('مبيعات آخر 7 أيام', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const Spacer(),
              Text(fmtPrice(weekTotal), style: const TextStyle(color: kPrimary, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          if (maxV == 0)
            const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: Text('لا توجد مبيعات مكتملة في هذه الفترة.')))
          else
            SizedBox(
              height: 130,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(7, (i) {
                  final h = 8 + 80 * (sums[i] / maxV).toDouble();
                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (sums[i] > 0) Text(fmtMoney(sums[i]), style: const TextStyle(fontSize: 9, color: kPrimary)),
                        const SizedBox(height: 2),
                        Container(
                          height: h,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [kPrimary, kGold]),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(names[days[i].weekday - 1], style: TextStyle(fontSize: 9.5, color: Colors.grey[700])),
                      ],
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }
}
