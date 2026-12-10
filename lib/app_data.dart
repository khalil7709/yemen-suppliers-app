import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'constants.dart';
import 'utils.dart';

// حالة التطبيق المشتركة: كل الشاشات تقرأ منها
class AppData extends ChangeNotifier {
  bool loading = true;

  List<Json> products = []; // المنتجات المعتمدة (للجميع)
  List<Json> rfqs = [];
  List<Json> myProducts = []; // منتجات التاجر الحالي
  List<Json> pendingProducts = []; // للأدمن
  List<Json> reviewSuppliers = []; // للأدمن: طلبات التوثيق
  List<Json> approvedSuppliers = []; // للأدمن: التجار الموثّقون

  List<Json> buyerDeals = []; // مشترياتي
  List<Json> sellerDeals = []; // الطلبات الواردة للتاجر
  List<Json> allDeals = []; // للأدمن: كل الصفقات

  Json settings = {};
  Json profile = {};
  Json supplier = {};
  bool hasSupplier = false;

  bool get isAdmin => profile['role'] == 'admin';
  String get supplierStatus => (supplier['status'] ?? 'pending').toString();
  String get supplierId => (supplier['id'] ?? '').toString();

  num get commissionPercent {
    final v = settings['commission_percent'];
    return v is num ? v : kDefaultCommissionPercent;
  }

  String get annualFeeText => (settings['annual_fee_text'] ?? '').toString().isEmpty
      ? 'قيمة الاشتراك السنوي: (ستحددها الإدارة)'
      : settings['annual_fee_text'].toString();

  String get transferDetails => (settings['transfer_details'] ?? '').toString().isEmpty
      ? 'بيانات التحويل: (ستحددها الإدارة)'
      : settings['transfer_details'].toString();

  // صفقات تحتاج إجراء من الأدمن
  int get adminActionCount =>
      allDeals.where((d) => const ['payment_submitted', 'delivered', 'disputed'].contains(d['status'])).length;

  void _sortNewest(List<Json> l) {
    int ms(dynamic t) => t is Timestamp ? t.millisecondsSinceEpoch : 0;
    l.sort((a, b) => ms(b['created_at']).compareTo(ms(a['created_at'])));
  }

  Future<void> load() async {
    if (!loading) {
      loading = true;
      notifyListeners();
    }
    try {
      await auth.currentUser?.reload();
      final user = auth.currentUser;

      final prodSnap = await db.collection('products').where('moderation_status', isEqualTo: 'approved').get();
      final rfqSnap = await db.collection('rfq_requests').where('status', isEqualTo: 'open').get();

      final newProducts = prodSnap.docs.map(docMap).toList();
      final newRfqs = rfqSnap.docs.map(docMap).toList();

      Json newSettings = {};
      try {
        final st = await db.collection('settings').doc('app').get();
        newSettings = st.data() ?? {};
      } catch (_) {}

      Json newProfile = {};
      Json newSupplier = {};
      bool newHasSupplier = false;
      List<Json> newMine = [];
      List<Json> newPending = [];
      List<Json> newReview = [];
      List<Json> newApproved = [];
      List<Json> newBuyerDeals = [];
      List<Json> newSellerDeals = [];
      List<Json> newAllDeals = [];

      if (user != null) {
        final profDoc = await db.collection('profiles').doc(user.uid).get();
        newProfile = profDoc.data() ?? {};

        final supSnap = await db.collection('suppliers').where('user_id', isEqualTo: user.uid).get();
        if (supSnap.docs.isNotEmpty) {
          newSupplier = docMap(supSnap.docs.first);
          newHasSupplier = true;
          final mineSnap = await db.collection('products').where('owner_uid', isEqualTo: user.uid).get();
          newMine = mineSnap.docs.map(docMap).toList();
          final sellSnap = await db.collection('escrow_deals').where('supplier_uid', isEqualTo: user.uid).get();
          newSellerDeals = sellSnap.docs.map(docMap).toList();
        }

        final buySnap = await db.collection('escrow_deals').where('buyer_id', isEqualTo: user.uid).get();
        newBuyerDeals = buySnap.docs.map(docMap).toList();

        if (newProfile['role'] == 'admin') {
          final pendSnap = await db.collection('products').where('moderation_status', isEqualTo: 'pending').get();
          final revSnap = await db.collection('suppliers').where('status', isEqualTo: 'under_review').get();
          final appSnap = await db.collection('suppliers').where('status', isEqualTo: 'approved').get();
          final dealsSnap = await db.collection('escrow_deals').get();
          newPending = pendSnap.docs.map(docMap).toList();
          newReview = revSnap.docs.map(docMap).toList();
          newApproved = appSnap.docs.map(docMap).toList();
          newAllDeals = dealsSnap.docs.map(docMap).toList();
        }
      }

      _sortNewest(newBuyerDeals);
      _sortNewest(newSellerDeals);
      _sortNewest(newAllDeals);

      products = newProducts;
      rfqs = newRfqs;
      settings = newSettings;
      profile = newProfile;
      supplier = newSupplier;
      hasSupplier = newHasSupplier;
      myProducts = newMine;
      pendingProducts = newPending;
      reviewSuppliers = newReview;
      approvedSuppliers = newApproved;
      buyerDeals = newBuyerDeals;
      sellerDeals = newSellerDeals;
      allDeals = newAllDeals;
    } catch (e) {
      toast('تعذر تحميل البيانات: $e');
    }
    loading = false;
    notifyListeners();
  }
}

final AppData appData = AppData();
