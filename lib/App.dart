import 'package:flutter/foundation.dart';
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

  Json profile = {};
  Json supplier = {};
  bool hasSupplier = false;

  bool get isAdmin => profile['role'] == 'admin';
  String get supplierStatus => (supplier['status'] ?? 'pending').toString();
  String get supplierId => (supplier['id'] ?? '').toString();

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

      Json newProfile = {};
      Json newSupplier = {};
      bool newHasSupplier = false;
      List<Json> newMine = [];
      List<Json> newPending = [];
      List<Json> newReview = [];
      List<Json> newApproved = [];

      if (user != null) {
        final profDoc = await db.collection('profiles').doc(user.uid).get();
        newProfile = profDoc.data() ?? {};

        final supSnap = await db.collection('suppliers').where('user_id', isEqualTo: user.uid).get();
        if (supSnap.docs.isNotEmpty) {
          newSupplier = docMap(supSnap.docs.first);
          newHasSupplier = true;
          final mineSnap = await db.collection('products').where('owner_uid', isEqualTo: user.uid).get();
          newMine = mineSnap.docs.map(docMap).toList();
        }

        if (newProfile['role'] == 'admin') {
          final pendSnap = await db.collection('products').where('moderation_status', isEqualTo: 'pending').get();
          final revSnap = await db.collection('suppliers').where('status', isEqualTo: 'under_review').get();
          final appSnap = await db.collection('suppliers').where('status', isEqualTo: 'approved').get();
          newPending = pendSnap.docs.map(docMap).toList();
          newReview = revSnap.docs.map(docMap).toList();
          newApproved = appSnap.docs.map(docMap).toList();
        }
      }

      products = newProducts;
      rfqs = newRfqs;
      profile = newProfile;
      supplier = newSupplier;
      hasSupplier = newHasSupplier;
      myProducts = newMine;
      pendingProducts = newPending;
      reviewSuppliers = newReview;
      approvedSuppliers = newApproved;
    } catch (e) {
      toast('تعذر تحميل البيانات: $e');
    }
    loading = false;
    notifyListeners();
  }
}

final AppData appData = AppData();
