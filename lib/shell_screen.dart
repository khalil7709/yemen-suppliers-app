import 'package:flutter/material.dart';
import 'account_tab.dart';
import 'app_data.dart';
import 'browse_tabs.dart';
import 'constants.dart';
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
