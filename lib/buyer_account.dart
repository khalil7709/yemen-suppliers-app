import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'app_data.dart';
import 'chat_screens.dart';
import 'constants.dart';
import 'dash_widgets.dart';
import 'legal_screen.dart';
import 'notifications_screen.dart';
import 'shell_widgets.dart';
import 'support_screen.dart';
import 'ui_widgets.dart';
import 'utils.dart';
import 'wallet_screen.dart';

// حساب المشتري
class BuyerAccount extends StatelessWidget {
  final User user;
  const BuyerAccount({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final profile = appData.profile;
    final name = (profile['full_name'] ?? user.email ?? 'مستخدم').toString();
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        if (!user.emailVerified) verifyBanner(user),
        _profileCard(context, name),
        const SizedBox(height: 12),
        _pointsCard(context),
        const SizedBox(height: 12),
        quickGrid([
          QuickTile(icon: Icons.shopping_bag_outlined, color: kPrimary, label: 'طلباتي', badge: appData.escrowBadge, onTap: () => tabIndex.value = 3),
          QuickTile(icon: Icons.request_quote_outlined, color: Colors.indigo, label: 'طلبات التسعير', onTap: () => tabIndex.value = 2),
          QuickTile(
            icon: Icons.chat_bubble_outline,
            color: Colors.orange,
            label: 'الرسائل',
            badge: appData.unreadMessages,
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InboxScreen())),
          ),
          QuickTile(
            icon: Icons.notifications_none,
            color: Colors.red,
            label: 'التنبيهات',
            badge: appData.notificationCount,
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
          ),
        ]),
        const SectionHeader(title: 'نشاطي'),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: whiteCardDeco(),
          child: Row(
            children: [
              _stat('قيد التنفيذ', '${appData.buyerActiveCount}', Colors.orange),
              _stat('مكتملة', '${appData.buyerCompletedCount}', Colors.green),
              _stat('محمي بالضمان', fmtPrice(appData.buyerProtectedAmount), kPrimary),
            ],
          ),
        ),
        const SectionHeader(title: 'الإعدادات'),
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
      ],
    );
  }

  Widget _stat(String label, String value, Color color) => Expanded(
        child: Column(
          children: [
            FittedBox(child: Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: color))),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[700])),
          ],
        ),
      );

  Widget _profileCard(BuildContext context, String name) {
    final initial = name.isNotEmpty ? String.fromCharCode(name.runes.first) : '؟';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: whiteCardDeco(),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kGold, width: 2)),
            child: CircleAvatar(radius: 30, backgroundColor: kPrimary.withValues(alpha: 0.12), child: Text(initial, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: kPrimary))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                const StatusChip(label: 'الدور: مشتري', color: kPrimary),
              ],
            ),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10)),
            icon: const Icon(Icons.edit, size: 16),
            label: const Text('تعديل', style: TextStyle(fontSize: 12)),
            onPressed: () => showEditProfileDialog(context),
          ),
        ],
      ),
    );
  }

  Widget _pointsCard(BuildContext context) {
    final b = appData.walletBalance;
    return DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('محفظتي ونقاطي', style: TextStyle(color: kGoldLight, fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('$b', style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.bold)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(color: kGold, shape: BoxShape.circle),
                child: const Icon(Icons.star, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('نقطة  •  تعادل $b ر.ي', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: kGold, foregroundColor: const Color(0xFF3A2A05), padding: const EdgeInsets.symmetric(vertical: 12)),
                  icon: const Icon(Icons.history),
                  label: const Text('سجل النقاط'),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen())),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: kGold), padding: const EdgeInsets.symmetric(vertical: 12)),
                  icon: const Icon(Icons.help_outline),
                  label: const Text('كيف أكسب؟'),
                  onPressed: () => showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('نقاط شوبلي'),
                      content: Text(
                        '• ${appData.welcomePoints} نقطة ترحيبية عند إنشاء الحساب.\n'
                        '• ${fmtMoney(appData.earnPercent)}% من قيمة كل طلب يكتمل تضاف لرصيدك.\n'
                        '• تستخدمها عند الشراء بالضمان بحد أقصى ${fmtMoney(appData.redeemCapPercent)}% من قيمة الطلب.\n\n'
                        'النقاط خصم على الطلب وليست نقدًا، ولا يمكن سحبها.',
                        style: const TextStyle(height: 1.7),
                      ),
                      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('حسنًا'))],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// تعديل الاسم ورقم الهاتف
void showEditProfileDialog(BuildContext context) {
  final user = auth.currentUser;
  if (user == null) return;
  final nameCtrl = TextEditingController(text: (appData.profile['full_name'] ?? '').toString());
  final phoneCtrl = TextEditingController(text: (appData.profile['phone'] ?? '').toString());
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('تعديل الملف الشخصي'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'الاسم الكامل')),
          TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الهاتف')),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        ElevatedButton(
          onPressed: () async {
            final name = nameCtrl.text.trim();
            final phone = cleanPhone(phoneCtrl.text);
            if (name.isEmpty) {
              toast('اكتب الاسم');
              return;
            }
            if (phone == null) {
              toast('اكتب رقم هاتف صحيحاً');
              return;
            }
            try {
              await db.collection('profiles').doc(user.uid).update({'full_name': name, 'phone': phone});
              if (ctx.mounted) Navigator.pop(ctx);
              toast('تم حفظ التعديلات');
              await appData.load();
            } catch (e) {
              toast('تعذر الحفظ: $e');
            }
          },
          child: const Text('حفظ'),
        ),
      ],
    ),
  );
}
