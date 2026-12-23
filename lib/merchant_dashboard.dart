import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'app_data.dart';
import 'chat_screens.dart';
import 'constants.dart';
import 'dash_widgets.dart';
import 'legal_screen.dart';
import 'shell_widgets.dart';
import 'store_screen.dart';
import 'support_screen.dart';
import 'supplier_dialogs.dart';
import 'ui_widgets.dart';
import 'utils.dart';
import 'wallet_screen.dart';

// لوحة التاجر
class MerchantDashboard extends StatelessWidget {
  final User user;
  const MerchantDashboard({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final approved = appData.supplierStatus == 'approved';
    final unread = appData.unreadMessages;
    final paid = appData.sellerPaidCount;
    final pendingAds = appData.myAdRequests.where((r) => r['status'] == 'pending').length;

    final children = <Widget>[
      if (!user.emailVerified) verifyBanner(user),
      _storeHeader(context, approved),
    ];

    if (!approved) {
      children.add(const SizedBox(height: 10));
      children.add(_statusCard(context));
    } else {
      children.addAll([
        const SizedBox(height: 12),
        DarkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('صفقاتي ومحادثاتي', style: TextStyle(color: kGoldLight, fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 12),
              Row(
                children: [
                  _dark('محادثات', '${appData.conversations.length}'),
                  _dark('صفقات قيد التنفيذ', '${appData.activeSellerDeals.length}'),
                  _dark('رسائل غير مقروءة', '$unread'),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: kGold, foregroundColor: const Color(0xFF3A2A05), padding: const EdgeInsets.symmetric(vertical: 12)),
                  icon: const Icon(Icons.chat),
                  label: const Text('افتح المحادثات'),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InboxScreen())),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        statsRow([
          StatTile(icon: Icons.trending_up, color: Colors.green, label: 'إجمالي المبيعات', value: fmtPrice(appData.sellerSalesTotal)),
          StatTile(icon: Icons.shopping_cart_outlined, color: Colors.orange, label: 'طلبات جديدة', value: '$paid'),
          StatTile(icon: Icons.inventory_2_outlined, color: Colors.deepPurple, label: 'منتجاتي', value: '${appData.myProducts.length}'),
          StatTile(icon: Icons.check_circle_outline, color: kPrimary, label: 'صفقات مكتملة', value: '${appData.sellerCompletedCount}'),
        ]),
        const SizedBox(height: 14),
        NeedsCard(title: 'يحتاج إجراءك', rows: [
          NeedRow(Icons.local_shipping, kPrimary, 'طلبات بانتظار الشحن', 'جهّزها واشحنها بسرعة', paid, () => tabIndex.value = 3),
          NeedRow(Icons.chat_bubble, Colors.deepPurple, 'رسائل غير مقروءة', 'رد على عملائك الآن', unread, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InboxScreen()))),
          NeedRow(Icons.campaign, Colors.orange, 'طلبات ترويج قيد المراجعة', 'بانتظار تأكيد الدفع من الإدارة', pendingAds, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyAdsScreen()))),
        ]),
        const SectionHeader(title: 'إجراءات سريعة'),
        quickGrid([
          QuickTile(icon: Icons.add, color: kPrimary, label: 'إضافة منتج', onTap: () => showProductFormDialog(context)),
          QuickTile(icon: Icons.inventory_2_outlined, color: Colors.teal, label: 'منتجاتي', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyProductsScreen()))),
          QuickTile(icon: Icons.assignment_outlined, color: Colors.blue, label: 'الطلبات', badge: paid, onTap: () => tabIndex.value = 3),
          QuickTile(icon: Icons.request_quote_outlined, color: Colors.orange, label: 'RFQ', onTap: () => tabIndex.value = 2),
          QuickTile(icon: Icons.chat_bubble_outline, color: Colors.deepPurple, label: 'الرسائل', badge: unread, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InboxScreen()))),
          QuickTile(icon: Icons.stars, color: Colors.amber[800]!, label: 'محفظتي ونقاطي', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()))),
          QuickTile(icon: Icons.storefront, color: Colors.green, label: 'بيانات المتجر', onTap: () => showStoreEditDialog(context)),
          QuickTile(icon: Icons.campaign, color: Colors.red, label: 'إعلاناتي وترويجي', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyAdsScreen()))),
        ]),
        SectionHeader(
          title: 'منتجاتي',
          onMore: appData.myProducts.length > 4 ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyProductsScreen())) : null,
        ),
        if (appData.myProducts.isEmpty)
          const Padding(padding: EdgeInsets.all(12), child: Text('لم تضف منتجات بعد. اضغط "إضافة منتج" للبدء.'))
        else
          _productsGrid(appData.myProducts.take(4).toList()),
      ]);
    }

    children.addAll([
      const SizedBox(height: 14),
      Container(
        decoration: whiteCardDeco(),
        child: Column(
          children: [
            settingsRow(Icons.description_outlined, Colors.blueGrey, 'الشروط والخصوصية', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen()))),
            const Divider(height: 1),
            settingsRow(Icons.headset_mic_outlined, Colors.teal, 'الدعم', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportScreen()))),
          ],
        ),
      ),
      const SizedBox(height: 18),
      logoutButton(),
    ]);

    return ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 24), children: children);
  }

  Widget _dark(String label, String value) => Expanded(
        child: Column(
          children: [
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        ),
      );

  // ترويسة المتجر
  Widget _storeHeader(BuildContext context, bool approved) {
    final name = (appData.supplier['company_name'] ?? '').toString();
    final logo = (appData.myStore['logo_url'] ?? '').toString();
    final city = (appData.myStore['city'] ?? '').toString();
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: whiteCardDeco(),
      child: Column(
        children: [
          SizedBox(
            height: 86,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [kPrimaryDark, kPrimary]))),
                CustomPaint(painter: PatternPainter(Colors.white.withValues(alpha: 0.08))),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Transform.translate(
                  offset: const Offset(0, -30),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: kGold, width: 2.5)),
                    child: CircleAvatar(
                      radius: 34,
                      backgroundColor: kPrimary,
                      backgroundImage: logo.isNotEmpty ? NetworkImage(logo) : null,
                      child: logo.isEmpty ? const Icon(Icons.storefront, color: Colors.white, size: 32) : null,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name.isEmpty ? 'متجري' : 'متجر $name', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          children: [
                            if (approved) const StatusChip(label: 'تاجر موثّق ✅', color: Colors.green),
                            if (city.isNotEmpty) StatusChip(label: city, color: Colors.blueGrey),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (approved)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.visibility, size: 18),
                      label: const Text('عرض متجري'),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => StoreScreen(supplierId: appData.supplierId, fallbackName: name)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('بيانات المتجر'),
                      onPressed: () => showStoreEditDialog(context),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // حالة حساب التاجر قبل التوثيق
  Widget _statusCard(BuildContext context) {
    final status = appData.supplierStatus;
    final reason = (appData.supplier['rejection_reason'] ?? '').toString();
    if (status == 'under_review') {
      return Card(
        color: Colors.orange[50],
        child: const ListTile(
          leading: Icon(Icons.hourglass_top, color: Colors.orange),
          title: Text('وثائقك قيد المراجعة', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('ستتصل بك الإدارة للتحقق، وسيصلك القرار بعد المراجعة.'),
        ),
      );
    }
    if (status == 'suspended') {
      return Card(
        color: Colors.red[50],
        child: ListTile(
          leading: const Icon(Icons.block, color: Colors.red),
          title: const Text('تم إيقاف حسابك', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(reason.isEmpty ? 'تواصل مع الإدارة.' : 'السبب: $reason'),
        ),
      );
    }
    final rejected = status == 'rejected';
    return Card(
      color: rejected ? Colors.red[50] : Colors.blue[50],
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rejected ? 'تم رفض طلب التوثيق' : 'أكمل توثيق حسابك', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            if (rejected && reason.isNotEmpty) Text('السبب: $reason'),
            const SizedBox(height: 6),
            const Text('لا يمكنك نشر منتجات قبل توثيق حسابك. المطلوب: صورة السجل التجاري، صورة الهوية، وإيصال دفع رسوم الاشتراك.'),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              icon: const Icon(Icons.upload_file),
              label: Text(rejected ? 'إعادة إرسال الوثائق' : 'رفع وثائق التوثيق'),
              onPressed: () => showVerificationDialog(context),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _productsGrid(List<Json> items) {
  return GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 220, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.66),
    itemCount: items.length,
    itemBuilder: (context, i) => merchantProductCard(context, items[i]),
  );
}

// بطاقة منتج التاجر: صورة + حالة + زر ترويج + قائمة تعديل/حذف
Widget merchantProductCard(BuildContext context, Json p) {
  final img = (p['image_url'] ?? '').toString();
  final status = p['moderation_status']?.toString();
  final Color color = status == 'approved'
      ? Colors.green
      : (status == 'rejected' || status == 'suspended')
          ? Colors.red
          : Colors.orange;
  return Container(
    clipBehavior: Clip.antiAlias,
    decoration: whiteCardDeco(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              img.isNotEmpty
                  ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image, color: Colors.grey)))
                  : Container(color: Colors.grey[200], child: const Center(child: Icon(Icons.image, size: 40, color: Colors.grey))),
              Positioned(top: 6, right: 6, child: StatusChip(label: productStatusLabel(status), color: color)),
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    iconSize: 20,
                    onSelected: (v) {
                      if (v == 'edit') {
                        showProductFormDialog(context, product: p);
                      } else if (v == 'promote') {
                        showPromoteDialog(context, p);
                      } else {
                        confirmDeleteProduct(context, p);
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'edit', child: Text('تعديل')),
                      if (status == 'approved') const PopupMenuItem(value: 'promote', child: Text('ترويج')),
                      const PopupMenuItem(value: 'delete', child: Text('حذف')),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text((p['title'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              Text(fmtPrice(p['base_price'], p['currency']?.toString()), style: const TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 6),
              if (status == 'approved')
                SizedBox(
                  width: double.infinity,
                  child: GoldPill(label: 'روّج المنتج', onTap: () => showPromoteDialog(context, p)),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

// كل منتجاتي
class MyProductsScreen extends StatelessWidget {
  const MyProductsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('منتجاتي')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('إضافة منتج'),
        onPressed: () => showProductFormDialog(context),
      ),
      body: ListenableBuilder(
        listenable: appData,
        builder: (context, _) => appData.myProducts.isEmpty
            ? const Center(child: Text('لم تضف منتجات بعد.'))
            : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 80), children: [_productsGrid(appData.myProducts)]),
      ),
    );
  }
}

// إعلاناتي وطلبات الترويج
class MyAdsScreen extends StatelessWidget {
  const MyAdsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إعلاناتي وترويجي')),
      body: ListenableBuilder(
        listenable: appData,
        builder: (context, _) {
          final reqs = appData.myAdRequests;
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: whiteCardDeco(),
                child: const Text('لترويج منتج: افتح "منتجاتي" واضغط "روّج المنتج" على أي منتج معتمد، ثم اختر المدة وارفع إيصال الدفع.', style: TextStyle(height: 1.6)),
              ),
              const SizedBox(height: 10),
              if (reqs.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Center(child: Text('لا توجد طلبات ترويج بعد.'))),
              ...reqs.map((r) {
                final st = r['status']?.toString();
                final end = r['end_at'];
                final expired = end is Timestamp && end.millisecondsSinceEpoch < DateTime.now().millisecondsSinceEpoch;
                final label = st == 'approved' ? (expired ? 'انتهى' : 'يعمل الآن') : st == 'rejected' ? 'مرفوض' : 'بانتظار مراجعة الدفع';
                final color = st == 'approved' ? (expired ? Colors.grey : Colors.green) : st == 'rejected' ? Colors.red : Colors.orange;
                return Card(
                  child: ListTile(
                    title: Text((r['product_title'] ?? '').toString()),
                    subtitle: Text(
                      '${r['days']} يوم  •  ${fmtPrice(r['amount'])}'
                      '${st == 'approved' && end is Timestamp ? '  •  ينتهي ${fmtDate(end)}' : ''}'
                      '${st == 'rejected' && (r['reason'] ?? '').toString().isNotEmpty ? '\nالسبب: ${r['reason']}' : ''}',
                    ),
                    trailing: StatusChip(label: label, color: color),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
