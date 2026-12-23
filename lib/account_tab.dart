import 'package:flutter/material.dart';
import 'admin_dashboard.dart';
import 'auth_screen.dart';
import 'app_data.dart';
import 'buyer_account.dart';
import 'merchant_dashboard.dart';
import 'utils.dart';

// تبويب "حسابي": يعرض الصفحة المناسبة حسب نوع الحساب
class AccountTab extends StatelessWidget {
  const AccountTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = auth.currentUser;
    if (user == null) return const AuthView();
    if (appData.isAdmin) return AdminDashboard(user: user);
    if (appData.hasSupplier) return MerchantDashboard(user: user);
    return BuyerAccount(user: user);
  }
}
