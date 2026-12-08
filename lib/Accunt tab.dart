import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../core/app_data.dart';
import '../core/constants.dart';
import '../core/utils.dart';
import '../dialogs/admin_dialogs.dart';
import '../dialogs/supplier_dialogs.dart';
import 'auth_screen.dart';
import 'legal_screen.dart';
import 'store_screen.dart';

class AccountTab extends StatelessWidget {
  const AccountTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = auth.currentUser;
    if (user == null) return const AuthView();
    final profile = appData.profile;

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
        const SizedBox(height: 8),
        if (appData.hasSupplier) ..._supplierSection(context),
        if (appData.isAdmin) ..._adminSection(context),
        Card(
          child: ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('الشروط والأحكام وسياسة الخصوصية'),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen())),
          ),
        ),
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
  List<Widget> _supplierSection(BuildContext context) {
    final status = appData.supplierStatus;
    final reason = (appData.supplier['rejection_reason'] ?? '').toString();

    Widget statusCard;
    if (status == 'approved') {
      statusCard = Card(
        color: Colors.green[50],
        child: const ListTile(
          leading: Icon(Icons.verified, color: Colors.green),
          title: Text('تاجر موثّق ✅', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('يمكنك الآن نشر منتجاتك.'),
        ),
      );
    } else if (status == 'under_review') {
      statusCard = Card(
        color: Colors.orange[50],
        child: const ListTile(
          leading: Icon(Icons.hourglass_top, color: Colors.orange),
          title: Text('وثائقك قيد المراجعة', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('سيتم إشعارك بالنتيجة بعد مراجعة الإدارة.'),
        ),
      );
    } else if (status == 'suspended') {
      statusCard = Card(
        color: Colors.red[50],
        child: ListTile(
          leading: const Icon(Icons.block, color: Colors.red),
          title: const Text('تم إيقاف حسابك', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(reason.isEmpty ? 'تواصل مع الإدارة.' : 'السبب: $reason'),
        ),
      );
    } else {
      final rejected = status == 'rejected';
      statusCard = Card(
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

    return [
      const Text('لوحة التاجر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      const SizedBox(height: 8),
      statusCard,
      if (status == 'approved') ...[
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
                icon: const Icon(Icons.add),
                label: const Text('إضافة منتج'),
                onPressed: () => showProductFormDialog(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.storefront),
                label: const Text('بيانات المتجر'),
                onPressed: () => showStoreEditDialog(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.visibility),
          label: const Text('عرض متجري كما يراه المشتري'),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => StoreScreen(
                supplierId: appData.supplierId,
                fallbackName: (appData.supplier['company_name'] ?? '').toString(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('منتجاتي', style: TextStyle(fontWeight: FontWeight.bold)),
        if (appData.myProducts.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('لم تضف منتجات بعد.')),
        ...appData.myProducts.map((p) => Card(
              child: ListTile(
                title: Text((p['title'] ?? '').toString()),
                subtitle: Text('الحالة: ${productStatusLabel(p['moderation_status']?.toString())}'),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'edit') {
                      showProductFormDialog(context, product: p);
                    } else {
                      confirmDeleteProduct(context, p);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('تعديل')),
                    PopupMenuItem(value: 'delete', child: Text('حذف')),
                  ],
                ),
              ),
            )),
      ],
      const SizedBox(height: 16),
    ];
  }

  // ======================= لوحة الأدمن =======================
  List<Widget> _adminSection(BuildContext context) {
    return [
      const Text('لوحة الأدمن', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red)),
      const SizedBox(height: 8),
      const Text('طلبات توثيق التجار', style: TextStyle(fontWeight: FontWeight.bold)),
      if (appData.reviewSuppliers.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد طلبات توثيق حالياً.')),
      ...appData.reviewSuppliers.map((s) => Card(
            color: Colors.orange[50],
            child: ListTile(
              title: Text((s['company_name'] ?? '').toString()),
              subtitle: const Text('اضغط للمراجعة'),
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
              trailing: TextButton(
                onPressed: () => showSuspendDialog(context, s),
                child: const Text('إيقاف', style: TextStyle(color: Colors.red)),
              ),
            ),
          )),
      const SizedBox(height: 16),
    ];
  }
}
