import 'dart:async';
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

  // هذه الثلاث تتحدث مباشرة (لحظياً) عبر المستمعات
  List<Json> buyerDeals = []; // مشترياتي
  List<Json> sellerDeals = []; // الطلبات الواردة للتاجر
  List<Json> allDeals = []; // للأدمن: كل الصفقات
  List<Json> conversations = []; // محادثاتي

  List<Json> ads = []; // إعلانات نشطة (عامة)
  List<Json> stores = []; // صفحات المتاجر
  List<Json> myAdRequests = []; // طلبات الترويج الخاصة بي (للتاجر)
  List<Json> adRequests = []; // للأدمن: كل طلبات الترويج
  List<Json> allAds = []; // للأدمن: كل الإعلانات
  final int sessionSeed = DateTime.now().millisecondsSinceEpoch; // يتغير مع كل فتح للتطبيق

  Json settings = {};
  Json profile = {};
  Json supplier = {};
  Json myStore = {}; // بيانات متجري العامة (للتاجر)
  int usersCount = 0; // عدد المستخدمين (للأدمن)
  bool hasSupplier = false;

  int walletBalance = 0; // رصيد نقاطي
  String? activeConvId; // المحادثة المفتوحة الآن (لا نُظهر تنبيهاً لها)
  DateTime? lastLocalAction; // وقت آخر إجراء قمت به (لتجنب تنبيه مكرر)

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _convSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _buyerSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sellerSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _adminSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _walletSub;
  String _listenKey = '';
  bool _convInit = false;
  bool _buyerInit = false;
  bool _sellerInit = false;
  bool _adminInit = false;
  final Map<String, String> _seenStatus = {};
  final Map<String, int> _seenConvAt = {};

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

  int get welcomePoints {
    final v = settings['points_welcome'];
    return v is num ? v.toInt() : 100;
  }

  num get earnPercent {
    final v = settings['points_earn_percent'];
    return v is num ? v : 2;
  }

  num get redeemCapPercent {
    final v = settings['points_redeem_cap_percent'];
    return v is num ? v : 2;
  }

  String get logoUrl => (settings['logo_url'] ?? '').toString();

  // إعلان الإدارة الثابت في الهيدر (حقلان اختياريان في مستند الإعدادات)
  String get headerAdUrl => (settings['header_ad_url'] ?? '').toString();
  bool get headerAdEnabled => settings['header_ad_enabled'] == true && headerAdUrl.isNotEmpty;
  int get headerAdSeconds {
    final v = settings['header_ad_seconds'];
    return v is num ? v.toInt().clamp(2, 30).toInt() : 6;
  }

  // متاجر بلا تكرار في العرض (نفس المستند أو نفس الاسم)
  List<Json> get uniqueStores {
    final seen = <String>{};
    final out = <Json>[];
    for (final s in stores) {
      final name = (s['company_name'] ?? '').toString().trim();
      if (name.isEmpty) continue;
      final key = '${s['id']}|${name.toLowerCase()}';
      final nameKey = 'name:${name.toLowerCase()}';
      if (seen.contains(key) || seen.contains(nameKey)) continue;
      seen.add(key);
      seen.add(nameKey);
      out.add(s);
    }
    return out;
  }

  String categoryImage(String cat) {
    final m = settings['category_images'];
    return m is Map ? (m[cat] ?? '').toString() : '';
  }

  String get supportText => (settings['support_text'] ?? '').toString().isEmpty
      ? 'للتواصل مع إدارة المنصة، راسلنا أو اتصل بنا وسنرد عليك بأقرب وقت.'
      : settings['support_text'].toString();

  String get supportPhone => (settings['support_phone'] ?? '').toString();

  // ----- إحصاءات الصفقات (من البيانات الحقيقية) -----
  bool _closed(Json d) => const ['completed', 'cancelled', 'refunded'].contains(d['status']);
  num _tot(Json d) => d['total_amount'] is num ? d['total_amount'] as num : 0;

  List<Json> get activeSellerDeals => sellerDeals.where((d) => !_closed(d)).toList();
  int get sellerPaidCount => sellerDeals.where((d) => d['status'] == 'paid').length;
  int get sellerCompletedCount => sellerDeals.where((d) => d['status'] == 'completed').length;
  num get sellerSalesTotal => sellerDeals.where((d) => d['status'] == 'completed').fold<num>(0, (s, d) => s + _tot(d));

  int get buyerActiveCount => buyerDeals.where((d) => !_closed(d)).length;
  int get buyerCompletedCount => buyerDeals.where((d) => d['status'] == 'completed').length;
  num get buyerProtectedAmount => buyerDeals
      .where((d) => const ['paid', 'shipped', 'delivered', 'disputed'].contains(d['status']))
      .fold<num>(0, (s, d) => s + (d['payable_amount'] is num ? d['payable_amount'] as num : _tot(d)));

  List<Json> get activePlatformDeals => allDeals.where((d) => !_closed(d)).toList();
  num get platformSalesTotal => allDeals.where((d) => d['status'] == 'completed').fold<num>(0, (s, d) => s + _tot(d));
  int get disputedCount => allDeals.where((d) => d['status'] == 'disputed').length;
  int get pendingAdRequestsCount => adRequests.where((r) => r['status'] == 'pending').length;

  // عدد التنبيهات (للجرس)
  int get notificationCount {
    var n = unreadMessages + escrowBadge;
    if (isAdmin) {
      n += reviewSuppliers.length + pendingProducts.length + adRequests.where((r) => r['status'] == 'pending').length;
    }
    return n;
  }

  num get adPricePerDay {
    final v = settings['ad_price_per_day'];
    return v is num ? v : 0;
  }

  int get adMaxActive {
    final v = settings['ad_max_active'];
    return v is num && v >= 1 ? v.toInt() : 5;
  }

  int get adRotateSeconds {
    final v = settings['ad_rotate_seconds'];
    return v is num ? v.toInt().clamp(2, 30).toInt() : 5;
  }

  // الإعلانات التي تظهر الآن في الرئيسية
  List<Json> get activeAds {
    final now = DateTime.now().millisecondsSinceEpoch;
    final out = <Json>[];
    for (final a in ads) {
      final s = a['start_at'];
      final e = a['end_at'];
      if (s is Timestamp && e is Timestamp && s.millisecondsSinceEpoch <= now && now < e.millisecondsSinceEpoch) {
        if (products.any((p) => p['id'] == a['product_id'])) out.add(a);
      }
    }
    out.sort((x, y) => (x['start_at'] as Timestamp).millisecondsSinceEpoch.compareTo((y['start_at'] as Timestamp).millisecondsSinceEpoch));
    return out.take(adMaxActive).toList();
  }

  // صفقات تحتاج إجراء من الأدمن
  int get adminActionCount =>
      allDeals.where((d) => const ['payment_submitted', 'delivered', 'disputed'].contains(d['status'])).length;

  // عدد الأشياء التي تنتظر إجراءً منك في تبويب الضمان
  int get escrowBadge {
    if (auth.currentUser == null) return 0;
    int n = 0;
    if (isAdmin) n += adminActionCount;
    for (final d in buyerDeals) {
      final s = d['status'];
      if (s == 'awaiting_payment' || s == 'shipped') n++;
    }
    for (final d in sellerDeals) {
      if (d['status'] == 'paid') n++;
    }
    return n;
  }

  bool isUnread(Json c, String uid) {
    final sender = c['last_sender'];
    if (sender == null || sender == uid) return false;
    final lastAt = c['last_at'];
    if (lastAt is! Timestamp) return false;
    final reads = c['reads'];
    final r = reads is Map ? reads[uid] : null;
    if (r is! Timestamp) return true;
    return r.millisecondsSinceEpoch < lastAt.millisecondsSinceEpoch;
  }

  int get unreadMessages {
    final uid = auth.currentUser?.uid;
    if (uid == null) return 0;
    return conversations.where((c) => isUnread(c, uid)).length;
  }

  int _ms(dynamic t) => t is Timestamp ? t.millisecondsSinceEpoch : DateTime.now().millisecondsSinceEpoch;

  void _sortNewest(List<Json> l) {
    l.sort((a, b) => _ms(b['created_at']).compareTo(_ms(a['created_at'])));
  }

  // ---------- المستمعات اللحظية (صفقات + رسائل) ----------
  void _stopListeners() {
    _convSub?.cancel();
    _buyerSub?.cancel();
    _sellerSub?.cancel();
    _adminSub?.cancel();
    _walletSub?.cancel();
    _walletSub = null;
    walletBalance = 0;
    _convSub = null;
    _buyerSub = null;
    _sellerSub = null;
    _adminSub = null;
    _convInit = false;
    _buyerInit = false;
    _sellerInit = false;
    _adminInit = false;
    _seenStatus.clear();
    _seenConvAt.clear();
    conversations = [];
    buyerDeals = [];
    sellerDeals = [];
    allDeals = [];
  }

  void _syncListeners(String? uid, bool isSupplier, bool isAdminUser) {
    final key = '${uid ?? ''}|$isSupplier|$isAdminUser';
    if (key == _listenKey) return;
    _stopListeners();
    _listenKey = key;
    if (uid == null) return;

    _convSub = db.collection('conversations').where('participants', arrayContains: uid).snapshots().listen((snap) {
      final list = snap.docs.map(docMap).toList();
      for (final c in list) {
        final id = c['id'].toString();
        final at = c['last_at'] is Timestamp ? (c['last_at'] as Timestamp).millisecondsSinceEpoch : 0;
        final prev = _seenConvAt[id];
        if (_convInit && prev != at && isUnread(c, uid) && activeConvId != id) {
          final other = c['buyer_id'] == uid ? c['supplier_name'] : c['buyer_name'];
          toast('رسالة جديدة من ${other ?? ''}');
        }
        _seenConvAt[id] = at;
      }
      _convInit = true;
      conversations = list;
      notifyListeners();
    }, onError: (_) {});

    _walletSub = db.collection('wallets').doc(uid).snapshots().listen((snap) {
      final b = snap.data()?['balance'];
      walletBalance = b is num ? b.toInt() : 0;
      notifyListeners();
    }, onError: (_) {});

    _buyerSub = db.collection('escrow_deals').where('buyer_id', isEqualTo: uid).snapshots().listen((snap) {
      final list = snap.docs.map(docMap).toList();
      _checkDeals(list, uid, _buyerInit);
      _buyerInit = true;
      _sortNewest(list);
      buyerDeals = list;
      notifyListeners();
    }, onError: (_) {});

    if (isSupplier) {
      _sellerSub = db.collection('escrow_deals').where('supplier_uid', isEqualTo: uid).snapshots().listen((snap) {
        final list = snap.docs.map(docMap).toList();
        _checkDeals(list, uid, _sellerInit);
        _sellerInit = true;
        _sortNewest(list);
        sellerDeals = list;
        notifyListeners();
      }, onError: (_) {});
    }

    if (isAdminUser) {
      _adminSub = db.collection('escrow_deals').snapshots().listen((snap) {
        final list = snap.docs.map(docMap).toList();
        _checkDeals(list, uid, _adminInit);
        _adminInit = true;
        _sortNewest(list);
        allDeals = list;
        notifyListeners();
      }, onError: (_) {});
    }
  }

  // تنبيه عند ظهور طلب جديد أو تغيّر حالة صفقة
  void _checkDeals(List<Json> list, String uid, bool initialized) {
    final quiet = lastLocalAction != null && DateTime.now().difference(lastLocalAction!).inSeconds < 4;
    for (final d in list) {
      final id = d['id'].toString();
      final cur = (d['status'] ?? '').toString();
      final old = _seenStatus[id];
      if (initialized && !quiet && old != cur) {
        final title = (d['product_title'] ?? '').toString();
        if (old == null) {
          if (d['buyer_id'] != uid) toast('طلب جديد: $title');
        } else {
          toast('تحديث على الصفقة "$title": ${dealStatusLabel(cur)}');
        }
      }
      _seenStatus[id] = cur;
    }
  }

  // ---------- التحميل العام ----------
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

      List<Json> newAds = [];
      List<Json> newStores = [];
      try {
        final adSnap = await db.collection('ads').where('status', isEqualTo: 'active').get();
        newAds = adSnap.docs.map(docMap).toList();
      } catch (_) {}
      try {
        final stSnap = await db.collection('stores').get();
        newStores = stSnap.docs.map(docMap).toList();
      } catch (_) {}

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
      List<Json> newMyAdReq = [];
      List<Json> newAdReq = [];
      List<Json> newAllAds = [];
      Json newMyStore = {};
      int newUsers = 0;

      if (user != null) {
        final profDoc = await db.collection('profiles').doc(user.uid).get();
        newProfile = profDoc.data() ?? {};

        final supSnap = await db.collection('suppliers').where('user_id', isEqualTo: user.uid).get();
        if (supSnap.docs.isNotEmpty) {
          newSupplier = docMap(supSnap.docs.first);
          newHasSupplier = true;
          try {
            final st = await db.collection('stores').doc(newSupplier['id'].toString()).get();
            newMyStore = st.data() ?? {};
          } catch (_) {}
          final mineSnap = await db.collection('products').where('owner_uid', isEqualTo: user.uid).get();
          newMine = mineSnap.docs.map(docMap).toList();
          final myReqSnap = await db.collection('ad_requests').where('owner_uid', isEqualTo: user.uid).get();
          newMyAdReq = myReqSnap.docs.map(docMap).toList();
        }

        if (newProfile['role'] == 'admin') {
          final pendSnap = await db.collection('products').where('moderation_status', isEqualTo: 'pending').get();
          final revSnap = await db.collection('suppliers').where('status', isEqualTo: 'under_review').get();
          final appSnap = await db.collection('suppliers').where('status', isEqualTo: 'approved').get();
          newPending = pendSnap.docs.map(docMap).toList();
          newReview = revSnap.docs.map(docMap).toList();
          newApproved = appSnap.docs.map(docMap).toList();
          final reqSnap = await db.collection('ad_requests').get();
          final allAdSnap = await db.collection('ads').get();
          newAdReq = reqSnap.docs.map(docMap).toList();
          newAllAds = allAdSnap.docs.map(docMap).toList();
          try {
            final cnt = await db.collection('profiles').count().get();
            newUsers = cnt.count ?? 0;
          } catch (_) {}
        }
      }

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
      ads = newAds;
      stores = newStores;
      myAdRequests = newMyAdReq;
      adRequests = newAdReq;
      allAds = newAllAds;
      myStore = newMyStore;
      usersCount = newUsers;

      _syncListeners(user?.uid, newHasSupplier, newProfile['role'] == 'admin');
    } catch (e) {
      toast('تعذر تحميل البيانات: $e');
    }
    loading = false;
    notifyListeners();
  }
}

final AppData appData = AppData();

// التبويب الحالي في الشريط السفلي (0 الرئيسية، 1 الأقسام، 2 RFQ، 3 الضمان، 4 حسابي)
final ValueNotifier<int> tabIndex = ValueNotifier<int>(0);
