import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'admin_dialogs.dart';
import 'app_data.dart';
import 'auth_screen.dart';
import 'chat_screens.dart';
import 'constants.dart';
import 'legal_screen.dart';
import 'store_screen.dart';
import 'supplier_dialogs.dart';
import 'ui_widgets.dart';
import 'utils.dart';
import 'wallet_screen.dart';

class AccountTab extends StatelessWidget {
  const AccountTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = auth.currentUser;
    if (user == null) return const AuthView();
    final profile = appData.profile;
    final approved = appData.hasSupplier && appData.supplierStatus == 'approved';

    final tiles = <Widget>[
      ActionTile(
        icon: Icons.chat_bubble_outline,
        label: 'الرسائل',
        color: Colors.indigo,
        badge: appData.unreadMessages,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InboxScreen())),
      ),
      if (approved) ...[
        ActionTile(icon: Icons.add_box, label: 'إضافة منتج', onTap: () => showProductFormDialog(context)),
        ActionTile(icon: Icons.storefront, label: 'بيانات المتجر', color: Colors.teal, onTap: () => showStoreEditDialog(context)),
        ActionTile(
          icon: Icons.visibility,
          label: 'عرض متجري',
          color: Colors.deepPurple,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => StoreScreen(
                supplierId: appData.supplierId,
                fallbackName: (appData.supplier['company_name'] ?? '').toString(),
              ),
            ),
          ),
        ),
      ],
      if (appData.isAdmin) ActionTile(icon: Icons.settings, label: 'إعدادات المنصة', color: Colors.red, onTap: () => showSettingsDialog(context)),
      if (appData.isAdmin) ActionTile(icon: Icons.image, label: 'شعار التطبيق', color: Colors.deepPurple, onTap: uploadAppLogo),
      if (appData.isAdmin)
        ActionTile(
          icon: Icons.account_balance_wallet,
          label: 'محافظ النقاط',
          color: Colors.orange,
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminWalletsScreen())),
        ),
      ActionTile(
        icon: Icons.description_outlined,
        label: 'الشروط والخصوصية',
        color: Colors.blueGrey,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen())),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.person, color: kPrimary),
            title: Text((profile['full_name'] ?? user.email ?? 'مستخدم').toString()),
            subtitle: Text('الدور: ${roleLabel(profile['role']?.toString())}'),
            trailing: TextButton(
              onPressed: () async {
                await auth.signOut();
                await appData.load();
              },
              child: const Text('خروج'),
            ),
          ),
        ),
        if (!user.emailVerified) _verifyCard(user),
        Card(
          color: Colors.amber[50],
          child: ListTile(
            leading: const Icon(Icons.stars, color: Colors.amber),
            title: Text('رصيد النقاط: ${appData.walletBalance}', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text('اضغط لعرض السجل وطريقة الاستخدام'),
            trailing: const Icon(Icons.arrow_back_ios_new, size: 14),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen())),
          ),
        ),
        if (appData.hasSupplier) _supplierStatusCard(context),
        const SizedBox(height: 8),
        tilesGrid(tiles),
        const SizedBox(height: 16),
        if (approved) ..._supplierProducts(context),
        if (appData.isAdmin) ..._adminSection(context),
      ],
    );
  }

  Widget _verifyCard(User user) {
    return Card(
      color: Colors.amber[50],
      child: ListTile(
        leading: const Icon(Icons.mark_email_unread, color: Colors.amber),
        title: const Text('لم يتم تفعيل بريدك الإلكتروني'),
        subtitle: const Text('افتح رسالة التفعيل المرسلة إلى بريدك ثم اضغط تحديث ↻'),
        trailing: TextButton(
          onPressed: () async {
            try {
              await user.sendEmailVerification();
              toast('تم إرسال رسالة التفعيل');
            } catch (e) {
              toast('تعذر الإرسال: $e');
            }
          },
          child: const Text('إعادة إرسال'),
        ),
      ),
    );
  }

  // ======================= لوحة التاجر =======================
  Widget _supplierStatusCard(BuildContext context) {
    final status = appData.supplierStatus;
    final reason = (appData.supplier['rejection_reason'] ?? '').toString();

    if (status == 'approved') {
      return Card(
        color: Colors.green[50],
        child: const ListTile(
          leading: Icon(Icons.verified, color: Colors.green),
          title: Text('تاجر موثّق ✅', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('يمكنك الآن نشر منتجاتك.'),
        ),
      );
    }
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
              style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
              icon: const Icon(Icons.upload_file),
              label: Text(rejected ? 'إعادة إرسال الوثائق' : 'رفع وثائق التوثيق'),
              onPressed: () => showVerificationDialog(context),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _supplierProducts(BuildContext context) {
    final pendingDeals = appData.sellerDeals.where((d) => d['status'] == 'paid').length;
    return [
      Row(
        children: [
          const Text('منتجاتي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(width: 8),
          StatusChip(label: '${appData.myProducts.length} منتج', color: kPrimary),
          if (pendingDeals > 0) ...[
            const SizedBox(width: 6),
            StatusChip(label: '$pendingDeals طلب بانتظار الشحن', color: Colors.orange),
          ],
        ],
      ),
      const SizedBox(height: 8),
      if (appData.myProducts.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('لم تضف منتجات بعد.')),
      if (appData.myProducts.isNotEmpty)
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.68,
          ),
          itemCount: appData.myProducts.length,
          itemBuilder: (context, i) => _myProductCard(context, appData.myProducts[i]),
        ),
      if (appData.myAdRequests.isNotEmpty) ...[
        const SizedBox(height: 16),
        const Text('طلبات الترويج', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 6),
        ...appData.myAdRequests.map((r) {
          final st = r['status']?.toString();
          final end = r['end_at'];
          final expired = end is Timestamp && end.millisecondsSinceEpoch < DateTime.now().millisecondsSinceEpoch;
          final label = st == 'approved'
              ? (expired ? 'انتهى' : 'يعمل الآن')
              : st == 'rejected'
                  ? 'مرفوض'
                  : 'بانتظار مراجعة الدفع';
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
      const SizedBox(height: 16),
    ];
  }

  // بطاقة منتج التاجر: صورة + الاسم + السعر + الحالة + قائمة تعديل/حذف
  Widget _myProductCard(BuildContext context, Json p) {
    final img = (p['image_url'] ?? '').toString();
    final status = p['moderation_status']?.toString();
    final Color color = status == 'approved'
        ? Colors.green
        : (status == 'rejected' || status == 'suspended')
            ? Colors.red
            : Colors.orange;
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                img.isNotEmpty
                    ? Image.network(
                        img,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
                      )
                    : Container(
                        color: Colors.grey[200],
                        child: const Center(child: Icon(Icons.image, size: 40, color: Colors.grey)),
                      ),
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
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (p['title'] ?? '').toString(),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  fmtPrice(p['base_price'], p['currency']?.toString()),
                  style: const TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 4),
                StatusChip(label: productStatusLabel(status), color: color),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ======================= لوحة الأدمن =======================
  List<Widget> _adminSection(BuildContext context) {
    return [
      const Text('لوحة الأدمن', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          StatusChip(label: 'طلبات توثيق: ${appData.reviewSuppliers.length}', color: Colors.orange),
          StatusChip(label: 'منتجات للمراجعة: ${appData.pendingProducts.length}', color: Colors.amber[800]!),
          StatusChip(label: 'صفقات تحتاج إجراء: ${appData.adminActionCount}', color: Colors.red),
          StatusChip(label: 'تجار موثّقون: ${appData.approvedSuppliers.length}', color: Colors.green),
          StatusChip(label: 'طلبات ترويج: ${appData.adRequests.where((r) => r['status'] == 'pending').length}', color: Colors.purple),
        ],
      ),
      const SizedBox(height: 12),
      const Text('طلبات توثيق التجار', style: TextStyle(fontWeight: FontWeight.bold)),
      if (appData.reviewSuppliers.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد طلبات توثيق حالياً.')),
      ...appData.reviewSuppliers.map((s) => Card(
            color: Colors.orange[50],
            child: ListTile(
              title: Text((s['company_name'] ?? '').toString()),
              subtitle: Text('هاتف: ${(s['phone'] ?? 'غير مسجل')}  •  اضغط للمراجعة'),
              onTap: () => showSupplierReviewDialog(context, s),
            ),
          )),
      const SizedBox(height: 12),
      const Text('منتجات بانتظار الموافقة', style: TextStyle(fontWeight: FontWeight.bold)),
      if (appData.pendingProducts.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد منتجات بانتظار الموافقة.')),
      ...appData.pendingProducts.map((p) => Card(
            color: Colors.yellow[100],
            child: ListTile(
              title: Text((p['title'] ?? '').toString()),
              subtitle: Text('من: ${p['company_name'] ?? ''}'),
              onTap: () => showProductReviewDialog(context, p),
            ),
          )),
      const SizedBox(height: 12),
      const Text('التجار الموثّقون', style: TextStyle(fontWeight: FontWeight.bold)),
      if (appData.approvedSuppliers.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('لا يوجد تجار موثّقون بعد.')),
      ...appData.approvedSuppliers.map((s) => Card(
            child: ListTile(
              leading: const Icon(Icons.verified, color: Colors.green),
              title: Text((s['company_name'] ?? '').toString()),
              subtitle: Text('هاتف: ${(s['phone'] ?? 'غير مسجل')}'),
              trailing: TextButton(
                onPressed: () => showSuspendDialog(context, s),
                child: const Text('إيقاف', style: TextStyle(color: Colors.red)),
              ),
            ),
          )),
      const SizedBox(height: 12),
      const Text('طلبات الترويج (الإعلانات)', style: TextStyle(fontWeight: FontWeight.bold)),
      if (appData.adRequests.where((r) => r['status'] == 'pending').isEmpty)
        const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد طلبات ترويج جديدة.')),
      ...appData.adRequests.where((r) => r['status'] == 'pending').map((r) => Card(
            color: Colors.purple[50],
            child: ListTile(
              leading: const Icon(Icons.campaign, color: Colors.purple),
              title: Text((r['product_title'] ?? '').toString()),
              subtitle: Text('${r['company_name'] ?? ''}  •  ${r['days']} يوم  •  ${fmtPrice(r['amount'])}'),
              onTap: () => showAdRequestDialog(context, r),
            ),
          )),
      const SizedBox(height: 12),
      const Text('الإعلانات الجارية والمجدولة', style: TextStyle(fontWeight: FontWeight.bold)),
      ...(() {
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final live = appData.allAds.where((a) {
          final e = a['end_at'];
          return a['status'] == 'active' && e is Timestamp && e.millisecondsSinceEpoch > nowMs;
        }).toList();
        if (live.isEmpty) {
          return <Widget>[const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد إعلانات حالياً.'))];
        }
        return live.map((a) {
          final s = a['start_at'];
          final scheduled = s is Timestamp && s.millisecondsSinceEpoch > nowMs;
          return Card(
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
          );
        }).toList();
      })(),
      const SizedBox(height: 16),
    ];
  }
}
