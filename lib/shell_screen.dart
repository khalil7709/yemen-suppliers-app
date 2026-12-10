import 'package:flutter/material.dart';
import 'app_data.dart';
import 'constants.dart';
import 'account_tab.dart';
import 'browse_tabs.dart';
import 'escrow_tab.dart';
import 'rfq_tab.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});
  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _index = 0;

  // أيقونة مع علامة عدد (إشعار)
  Widget _badged(IconData icon, int n) => n > 0 ? Badge(label: Text('$n'), child: Icon(icon)) : Icon(icon);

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
        // ملاحظة: الشاشات تُنشأ بدون const حتى تُعاد رسمها عند تغيّر البيانات
        final tabs = <Widget>[
          HomeTab(),
          CategoriesTab(),
          RfqTab(),
          EscrowTab(),
          AccountTab(),
        ];
        return Scaffold(
          appBar: AppBar(
            title: const Row(
              children: [
                CircleAvatar(backgroundColor: Colors.white, child: Text('S', style: TextStyle(color: kPrimary, fontWeight: FontWeight.bold))),
                SizedBox(width: 8),
                Text('شوبلي | Shoply', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
            actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: appData.load)],
          ),
          body: appData.loading ? const Center(child: CircularProgressIndicator()) : tabs[_index],
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _index,
            type: BottomNavigationBarType.fixed,
            selectedItemColor: kPrimary,
            unselectedItemColor: Colors.grey,
            onTap: (i) => setState(() => _index = i),
            items: [
              const BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
              const BottomNavigationBarItem(icon: Icon(Icons.grid_view), label: 'الأقسام'),
              const BottomNavigationBarItem(icon: Icon(Icons.request_quote), label: 'RFQ'),
              BottomNavigationBarItem(icon: _badged(Icons.shield, appData.escrowBadge), label: 'الضمان'),
              BottomNavigationBarItem(icon: _badged(Icons.person, appData.unreadMessages), label: 'حسابي'),
            ],
          ),
        );
      },
    );
  }
}
