import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'constants.dart';
import 'utils.dart';
import 'account_tab.dart';
import 'app_data.dart';
import 'browse_tabs.dart';
import 'escrow_tab.dart';
import 'notifications_screen.dart';
import 'rfq_tab.dart';
import 'shell_widgets.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});
  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  @override
  void initState() {
    super.initState();
    appData.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appData,
      builder: (context, _) {
        return ValueListenableBuilder<int>(
          valueListenable: tabIndex,
          builder: (context, index, __) {
            // ملاحظة: الشاشات تُنشأ بدون const حتى تُعاد رسمها عند تغيّر البيانات
            final tabs = <Widget>[
              HomeTab(),
              CategoriesTab(),
              RfqTab(),
              EscrowTab(),
              AccountTab(),
            ];
            return Scaffold(
              backgroundColor: kCream,
              body: Column(
                children: [
                  ShoplyHeader(
                    bellCount: appData.notificationCount,
                    onRefresh: appData.load,
                    onBell: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
                  ),
                  if (kIsWeb) const _ApkDownloadStrip(),
                  Expanded(child: appData.loading ? const Center(child: CircularProgressIndicator()) : tabs[index]),
                ],
              ),
              bottomNavigationBar: ShoplyNavBar(
                index: index,
                onTap: (i) => tabIndex.value = i,
                escrowBadge: appData.escrowBadge,
                accountBadge: appData.unreadMessages,
              ),
            );
          },
        );
      },
    );
  }
}

// شريط تحميل تطبيق أندرويد — يظهر في نسخة الويب فقط ويختفي داخل التطبيق.
// الملف shoply.apk يُرفع مع حزمة نشر الويب نفسها فيظهر على نفس نطاق الموقع.
class _ApkDownloadStrip extends StatelessWidget {
  const _ApkDownloadStrip();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: kGold.withValues(alpha: 0.18),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: Row(
        children: [
          const Icon(Icons.android, color: kPrimary, size: 20),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'حمّل تطبيق شوبلي لأندرويد (نحو 21 ميغابايت). التثبيت خارج المتجر قد يطلب سماحًا من هاتفك.',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF2B3A33)),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kPrimary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () async {
              final ok = await launchUrl(Uri.parse('shoply.apk'), webOnlyWindowName: '_blank');
              if (!ok) toast('تعذر بدء التحميل، جرّب مرة أخرى');
            },
            child: const Text('تحميل APK', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}
