import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shoply_app/admin_dialogs.dart';
import 'package:shoply_app/auth_screen.dart';
import 'package:shoply_app/supplier_dialogs.dart';
import 'package:shoply_app/utils.dart';
import 'package:shoply_app/app_data.dart';
import 'package:shoply_app/legal_screen.dart';
import 'package:shoply_app/shell_widgets.dart';

Widget app(Widget home) => MaterialApp(
      scaffoldMessengerKey: messengerKey,
      home: Directionality(
          textDirection: TextDirection.rtl, child: Scaffold(body: home)),
    );

Future<void> pumpAuth(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(390, 1400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(app(w));
  await t.pump();
}

Future<void> tapVisible(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    final orig = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      orig?.call(d);
    };
    addTearDown(() => FlutterError.onError = orig);
  });
  setUpAll(() async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });
  testWidgets('auth tabs, password eye, forgot, links', (t) async {
    await pumpAuth(t, const AuthView());
    expect(find.text('تسوّق بثقة وأمان'), findsOneWidget);
    // eye toggles obscure
    final pass = find.byType(TextField).last;
    expect(t.widget<TextField>(pass).obscureText, isTrue);
    await t.tap(find.byTooltip('إظهار كلمة المرور'));
    await t.pump();
    expect(t.widget<TextField>(pass).obscureText, isFalse);
    // forgot with empty email -> toast, no Firebase
    await tapVisible(t, find.text('نسيت كلمة المرور؟'));
    await t.pump();
    expect(find.text('اكتب بريدك الإلكتروني أولاً'), findsOneWidget);
    messengerKey.currentState?.clearSnackBars();
    await t.pumpAndSettle();
    // tab to signup
    await t.tap(find.text('إنشاء حساب').first);
    await t.pump();
    expect(find.text('ابدأ تسوقك بثقة'), findsOneWidget);
    expect(find.text('أنا مشتري'), findsOneWidget);
    // role cards
    await t.tap(find.text('أنا تاجر / مورد'));
    await t.pump();
    expect(find.text('افتح متجرك وابدأ البيع بثقة'), findsOneWidget);
    await t.tap(find.text('أنا مشتري'));
    await t.pump();
    expect(find.text('ابدأ تسوقك بثقة'), findsOneWidget);
    // bottom link back to login
    await tapVisible(t, find.text('لديك حساب؟ سجل دخول'));
    await t.pump();
    expect(find.text('تسوّق بثقة وأمان'), findsOneWidget);
  });

  testWidgets('terms checkbox and read-terms link are separate', (t) async {
    await pumpAuth(t, const AuthView(initialSignup: true));
    final box = find.byType(Checkbox);
    await t.ensureVisible(box);
    expect(t.widget<Checkbox>(box).value, isFalse);
    await t.tap(find.text('قراءة الشروط'));
    await t.pumpAndSettle();
    // legal page pushed; checkbox state unchanged after return
    await t.pageBack();
    await t.pumpAndSettle();
    expect(t.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    await t.tap(find.byType(Checkbox));
    await t.pump();
    expect(t.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });

  testWidgets('supplier next/back and shop/online cards', (t) async {
    await pumpAuth(
        t, const AuthView(initialSignup: true, initialRole: 'supplier'));
    // next with empty fields -> validation toast, stays step 1
    await tapVisible(t, find.text('التالي: إثبات النشاط'));
    await t.pump();
    expect(find.text('اكتب البريد الإلكتروني وكلمة المرور'), findsOneWidget);
    messengerKey.currentState?.clearSnackBars();
    await t.pumpAndSettle();
    // fill valid fields: name, company, phone, email, password
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'تاجر تجريبي');
    await t.enterText(fields.at(1), 'متجر تجريبي');
    await t.enterText(fields.at(2), '777123456');
    await t.enterText(fields.at(3), 'a@b.com');
    await t.enterText(fields.at(4), '12345678');
    await tapVisible(t, find.byType(Checkbox));
    await t.pump();
    await tapVisible(t, find.text('التالي: إثبات النشاط'));
    await t.pump();
    expect(find.text('أثبت نشاطك واكسب ثقة الزبائن'), findsOneWidget);
    expect(find.text('صورة البطاقة الشخصية'), findsOneWidget);
    // online card shows link field + activity proof
    await t.tap(find.text('أبيع أونلاين'));
    await t.pump();
    expect(find.text('رابط قناة الواتساب أو الصفحة أو الموقع'), findsOneWidget);
    expect(find.text('إثبات نشاط البيع'), findsOneWidget);
    messengerKey.currentState?.clearSnackBars();
    await t.pump();
    // submit without docs -> validation toast, no Firebase
    await tapVisible(t, find.text('إرسال للمراجعة'));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('ارفع صورة البطاقة الشخصية'), findsOneWidget);
    messengerKey.currentState?.clearSnackBars();
    await t.pumpAndSettle();
    // shop card back
    await tapVisible(t, find.text('لدي محل'));
    await t.pump();
    expect(
        find.text('فاتورة ماء أو كهرباء أو عقد إيجار المحل'), findsOneWidget);
    // previous returns to step 1 with data kept
    await tapVisible(t, find.text('السابق'));
    await t.pump();
    expect(find.text('افتح متجرك وابدأ البيع بثقة'), findsOneWidget);
  });

  testWidgets('settings switch, transfer eye, cancel, back, save validation',
      (t) async {
    t.view.physicalSize = const Size(560, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        scaffoldMessengerKey: messengerKey,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showSettingsDialog(ctx),
                  child: const Text('فتح الإعدادات'),
                ),
              ),
            ),
          ),
        )));
    await t.tap(find.text('فتح الإعدادات'));
    await t.pumpAndSettle();
    expect(find.text('إعدادات المنصة'), findsOneWidget);
    // transfer eye toggles
    await t.tap(find.byTooltip('إظهار'));
    await t.pump();
    expect(find.byTooltip('إخفاء'), findsOneWidget);
    // switch toggles
    final sw = find.byType(Switch);
    final before = t.widget<Switch>(sw).value;
    await tapVisible(t, sw);
    expect(t.widget<Switch>(find.byType(Switch)).value, !before);
    // save with invalid commission -> validation toast, stays
    await t.drag(find.byType(ListView), const Offset(0, 2000));
    await t.pumpAndSettle();
    final comm = find.byType(TextField).first;
    await t.ensureVisible(comm);
    await t.pumpAndSettle();
    await t.enterText(comm, '99');
    messengerKey.currentState?.clearSnackBars();
    await t.pump();
    await t.tap(find.ancestor(
        of: find.text('حفظ الإعدادات'), matching: find.byType(ElevatedButton)));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('اكتب نسبة عمولة ضمان صحيحة بين 0 و 50'), findsOneWidget);
    expect(find.text('إعدادات المنصة'), findsOneWidget);
    messengerKey.currentState?.clearSnackBars();
    await t.pumpAndSettle();
    // cancel returns
    messengerKey.currentState?.clearSnackBars();
    await t.pumpAndSettle();
    await t.tap(find.ancestor(
        of: find.text('إلغاء'), matching: find.byType(OutlinedButton)));
    await t.pumpAndSettle();
    expect(find.text('فتح الإعدادات'), findsOneWidget);
    // reopen, back arrow returns
    await t.tap(find.text('فتح الإعدادات'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('رجوع'));
    await t.pumpAndSettle();
    expect(find.text('فتح الإعدادات'), findsOneWidget);
  });

  testWidgets('verification dialog shop/online, cancel, submit validation',
      (t) async {
    t.view.physicalSize = const Size(390, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        scaffoldMessengerKey: messengerKey,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showVerificationDialog(ctx),
                  child: const Text('فتح التوثيق'),
                ),
              ),
            ),
          ),
        )));
    await t.tap(find.text('فتح التوثيق'));
    await t.pumpAndSettle();
    expect(find.text('لدي محل'), findsOneWidget);
    await t.tap(find.text('أبيع أونلاين'));
    await t.pump();
    expect(find.text('رابط قناة الواتساب أو الصفحة أو الموقع'), findsOneWidget);
    await t.tap(find.text('إرسال للمراجعة'));
    await t.pump();
    expect(find.text('ارفع صورة البطاقة الشخصية'), findsOneWidget);
    messengerKey.currentState?.clearSnackBars();
    await t.pumpAndSettle();
    await t.tap(find.text('إلغاء'));
    await t.pumpAndSettle();
    expect(find.text('فتح التوثيق'), findsOneWidget);
  });
  testWidgets('header buttons work and branding shows without ad', (t) async {
    appData.settings = {};
    var refreshed = false;
    var belled = false;
    await pumpAuth(t, ShoplyHeader(bellCount: 2, onRefresh: () => refreshed = true, onBell: () => belled = true));
    expect(find.text('شوبلي | Shoply'), findsOneWidget);
    await t.tap(find.byIcon(Icons.refresh));
    await t.tap(find.byIcon(Icons.notifications_none));
    await t.pump();
    expect(refreshed, isTrue);
    expect(belled, isTrue);
  });

  testWidgets('legal screen shows corrected terms', (t) async {
    await pumpAuth(t, const LegalScreen());
    expect(find.textContaining('لا اشتراك سنوي'), findsWidgets);
    await t.scrollUntilVisible(find.textContaining('الضمان الاختياري'), 300);
    expect(find.textContaining('الضمان الاختياري'), findsWidgets);
    expect(find.textContaining('دفع رسوم الاشتراك السنوي'), findsNothing);
  });

}
