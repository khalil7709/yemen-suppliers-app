import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'app_data.dart';
import 'constants.dart';
import 'utils.dart';
import 'legal_screen.dart';
import 'shell_widgets.dart';

class AuthView extends StatefulWidget {
  final bool initialSignup;
  final String initialRole;
  final int initialSupplierStep;
  const AuthView({
    super.key,
    this.initialSignup = false,
    this.initialRole = 'buyer',
    this.initialSupplierStep = 0,
  });
  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  late bool _isSignup = widget.initialSignup;
  bool _busy = false;
  bool _accepted = false;
  bool _obscurePassword = true;
  bool _uploading = false;
  late String _role = widget.initialRole;
  late int _supplierStep =
      widget.initialSupplierStep; // 0: بيانات، 1: إثبات النشاط
  String _activity = 'shop'; // shop | online
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _linkCtrl = TextEditingController();
  // نفس مفاتيح الحفظ الحالية للهوية، ومفاتيح إضافية داخل خريطة المستندات نفسها
  final Map<String, String?> _docs = {
    'national_id': null,
    'shop_proof': null,
    'storefront': null,
    'activity_proof': null,
  };

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    _companyCtrl.dispose();
    _phoneCtrl.dispose();
    _linkCtrl.dispose();
    super.dispose();
  }

  // بطاقة بيضاء بظل خفيف كما في بطاقات الرئيسية الحالية
  BoxDecoration get _cardDeco => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    boxShadow: const [
      BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4)),
    ],
  );

  InputDecoration _decoration({String? hint, String? helper, Widget? suffix}) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      hintText: hint,
      helperText: helper,
      helperMaxLines: 2,
      suffixIcon: suffix,
      filled: true,
      fillColor: kCream.withValues(alpha: 0.55),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: border(Colors.black12),
      enabledBorder: border(kPrimary.withValues(alpha: 0.22)),
      focusedBorder: border(kPrimary, 1.6),
    );
  }

  Widget _label(String text, IconData icon, {bool required = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: kGold.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: kPrimary, size: 17),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: kPrimaryDark,
              ),
            ),
          ),
          if (required)
            const Text(
              ' *',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
        ],
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    String? helper,
    TextInputType? keyboardType,
    bool required = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label(label, icon, required: required),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            decoration: _decoration(hint: hint, helper: helper),
          ),
        ],
      ),
    );
  }

  Widget _passwordField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label('كلمة المرور', Icons.lock_outline),
          TextField(
            controller: _passCtrl,
            obscureText: _obscurePassword,
            decoration: _decoration(
              hint: '••••••••',
              suffix: IconButton(
                tooltip: _obscurePassword
                    ? 'إظهار كلمة المرور'
                    : 'إخفاء كلمة المرور',
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: kPrimary,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // شريط الثقة بنفس أسلوب الرئيسية: أيقونة في دائرة ذهبية فاتحة
  Widget _trustStrip() {
    Widget item(IconData icon, String title, String sub) => Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: kGold.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: kPrimary, size: 23),
          ),
          const SizedBox(height: 5),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
          Text(
            sub,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, color: Colors.grey[600]),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
      decoration: BoxDecoration(
        color: kCream.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kGold.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          item(Icons.chat_bubble_outline, 'دردشة مع التجار', 'اتفق مباشرة'),
          item(Icons.shield_outlined, 'ضمان اختياري', 'حماية عند الاتفاق'),
          item(Icons.card_giftcard_outlined, 'نقاط ودعوة', 'اكسب مع كل دعوة'),
        ],
      ),
    );
  }

  Widget _benefit(IconData icon, String label) => Expanded(
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            shape: BoxShape.circle,
            border: Border.all(color: kGold.withValues(alpha: 0.65)),
          ),
          child: Icon(icon, color: kGoldLight, size: 21),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  // بنر داخلي بنفس تدرّج الهيدر الحالي ونقشه، دون تغيير هوية التطبيق
  Widget _banner(
    String title,
    String subtitle,
    IconData icon,
    List<Widget> benefits,
  ) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [kPrimaryDark, kPrimary],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26064436),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: PatternPainter(Colors.white.withValues(alpha: 0.07)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: kGold, width: 1.5),
                  ),
                  child: Icon(icon, color: kPrimary, size: 27),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 24,
                  ),
                ),
                Container(
                  width: 44,
                  height: 3,
                  margin: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: kGold,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: kGoldLight,
                    fontSize: 13,
                    height: 1.55,
                  ),
                ),
                if (benefits.isNotEmpty) ...[
                  const SizedBox(height: 15),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: benefits,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs() {
    Widget tab(String label, bool signup) {
      final selected = _isSignup == signup;
      return Expanded(
        child: GestureDetector(
          onTap: _busy
              ? null
              : () => setState(() {
                  _isSignup = signup;
                  _supplierStep = 0;
                }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: selected ? kPrimary : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: selected ? Colors.white : kPrimaryDark,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: kCream,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [tab('تسجيل الدخول', false), tab('إنشاء حساب', true)],
      ),
    );
  }

  Widget _choiceCard({
    required bool selected,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: selected ? kPrimary.withValues(alpha: 0.08) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? kPrimary : Colors.black12,
                width: selected ? 1.8 : 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0F000000),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: kGold.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: kPrimary, size: 24),
                    ),
                    const Spacer(),
                    Icon(
                      selected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: selected ? kPrimary : Colors.grey,
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.grey[700],
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _uploadTile(
    String key,
    int number,
    String title,
    String subtitle, {
    bool required = true,
  }) {
    final uploaded = _docs[key] != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: (_busy || _uploading)
              ? null
              : () async {
                  setState(() => _uploading = true);
                  try {
                    final url = await uploadImageToCloudinary(
                      highQuality: true,
                    );
                    if (url != null && mounted)
                      setState(() => _docs[key] = url);
                  } catch (e) {
                    toast('فشل رفع الصورة: $e');
                  } finally {
                    if (mounted) setState(() => _uploading = false);
                  }
                },
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: uploaded ? kPrimary.withValues(alpha: 0.07) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: uploaded ? kPrimary : kGold.withValues(alpha: 0.75),
                width: uploaded ? 1.5 : 1.1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0F000000),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: uploaded ? kPrimary : kGold,
                  child: uploaded
                      ? const Icon(Icons.check, color: Colors.white, size: 17)
                      : Text(
                          '$number',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                                color: kPrimaryDark,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: (required ? Colors.red : Colors.grey)
                                  .withValues(alpha: 0.11),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              required ? 'مطلوب' : 'اختياري',
                              style: TextStyle(
                                color: required ? Colors.red : Colors.grey[700],
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        uploaded ? 'تم الرفع، اضغط للاستبدال' : subtitle,
                        style: TextStyle(color: Colors.grey[700], fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: kPrimary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    uploaded ? Icons.refresh : Icons.add,
                    color: kPrimary,
                    size: 19,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _supplierProgress() {
    Widget step(int index, String label) {
      final active = _supplierStep == index;
      final done = _supplierStep > index;
      return Expanded(
        child: Column(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: active || done ? kPrimary : Colors.grey.shade300,
              child: done
                  ? const Icon(Icons.check, size: 18, color: Colors.white)
                  : Text(
                      '${index + 1}',
                      style: TextStyle(
                        color: active ? Colors.white : Colors.grey[700],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: active ? FontWeight.bold : FontWeight.normal,
                color: active ? kPrimaryDark : Colors.grey[700],
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          step(0, 'بيانات الحساب والمتجر'),
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Container(
              width: 42,
              height: 3,
              decoration: BoxDecoration(
                color: _supplierStep > 0 ? kPrimary : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          step(1, 'إثبات النشاط والمراجعة'),
        ],
      ),
    );
  }

  Widget _notice(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: kCream.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: kGold.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: kGold.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: kPrimary, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12.5, height: 1.55),
            ),
          ),
        ],
      ),
    );
  }

  Widget _primaryButton(String label, VoidCallback? onTap, {IconData? icon}) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [kPrimary, kPrimaryDark]),
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330B6A52),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        onPressed: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 8),
              Icon(icon, size: 19, color: kGoldLight),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final supplierProofStep =
        _isSignup && _role == 'supplier' && _supplierStep == 1;
    final title = supplierProofStep
        ? 'أثبت نشاطك واكسب ثقة الزبائن'
        : _isSignup
        ? (_role == 'supplier'
              ? 'افتح متجرك وابدأ البيع بثقة'
              : 'ابدأ تسوقك بثقة')
        : 'تسوّق بثقة وأمان';
    final subtitle = supplierProofStep
        ? 'ارفع إثبات نشاطك، وستراجعه الإدارة قبل فتح متجرك للنشر. لا نحتاج سجلًا تجاريًا.'
        : _isSignup
        ? (_role == 'supplier'
              ? 'متجرك مجاني، بدون اشتراك سنوي وبدون عمولة على بيع الدردشة.'
              : 'انضم إلى شوبلي وتسوّق بالجملة بأمان وسهولة: قارن الأسعار، دردش مع تجار موثقين، واختر الضمان إن رغبت.')
        : 'أهلًا بك في شوبلي، سوق الجملة الموثوق. أسعار واضحة، تجار موثقون، وشراء سهل من مكانك إلى كل المحافظات.';
    final bannerIcon = supplierProofStep
        ? Icons.verified_outlined
        : _isSignup
        ? (_role == 'supplier'
              ? Icons.storefront_outlined
              : Icons.shopping_bag_outlined)
        : Icons.shield_outlined;
    final benefits = supplierProofStep
        ? <Widget>[]
        : _isSignup && _role == 'supplier'
        ? [
            _benefit(Icons.inventory_2_outlined, 'منتجات بلا حد'),
            _benefit(Icons.request_quote_outlined, 'طلبات تسعير RFQ'),
            _benefit(Icons.verified_outlined, 'شارة تاجر موثق'),
          ]
        : _isSignup
        ? [
            _benefit(Icons.sell_outlined, 'أسعار جملة'),
            _benefit(Icons.request_quote_outlined, 'طلبات RFQ'),
            _benefit(Icons.shield_outlined, 'ضمان اختياري'),
            _benefit(Icons.card_giftcard_outlined, 'نقاط ودعوة'),
          ]
        : <Widget>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      children: [
        _banner(title, subtitle, bannerIcon, benefits),
        const SizedBox(height: 14),
        Container(
          decoration: _cardDeco,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!supplierProofStep) ...[_tabs(), const SizedBox(height: 17)],
              if (_isSignup && !supplierProofStep) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _choiceCard(
                      selected: _role == 'buyer',
                      icon: Icons.shopping_cart_outlined,
                      title: 'أنا مشتري',
                      subtitle: 'أبحث عن منتجات وأطلب عروض أسعار',
                      onTap: _busy
                          ? null
                          : () => setState(() {
                              _role = 'buyer';
                              _supplierStep = 0;
                            }),
                    ),
                    const SizedBox(width: 10),
                    _choiceCard(
                      selected: _role == 'supplier',
                      icon: Icons.storefront_outlined,
                      title: 'أنا تاجر / مورد',
                      subtitle: 'أعرض منتجاتي وأستقبل طلبات التسعير',
                      onTap: _busy
                          ? null
                          : () => setState(() {
                              _role = 'supplier';
                              _supplierStep = 0;
                            }),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (_isSignup && _role == 'supplier') _supplierProgress(),
              if (!supplierProofStep) ...[
                if (_isSignup) ...[
                  _field(
                    controller: _nameCtrl,
                    label: 'الاسم الكامل',
                    icon: Icons.person_outline,
                    hint: 'اكتب اسمك الكامل',
                  ),
                  if (_role == 'supplier')
                    _field(
                      controller: _companyCtrl,
                      label: 'اسم المتجر',
                      icon: Icons.storefront_outlined,
                      hint: 'اسم متجرك كما سيظهر للزبائن',
                    ),
                  _field(
                    controller: _phoneCtrl,
                    label: 'رقم الهاتف واتساب للتواصل',
                    icon: Icons.chat_outlined,
                    hint: '+967 7XX XXX XXX',
                    helper: _role == 'supplier'
                        ? 'قد تتصل بك الإدارة على هذا الرقم للتحقق من تجارتك'
                        : 'للتواصل فقط، لا نرسل رمز تحقق',
                    keyboardType: TextInputType.phone,
                  ),
                ],
                _field(
                  controller: _emailCtrl,
                  label: 'البريد الإلكتروني',
                  icon: Icons.mail_outline,
                  hint: 'example@mail.com',
                  keyboardType: TextInputType.emailAddress,
                ),
                _passwordField(),
                if (!_isSignup)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _busy ? null : _resetPassword,
                      child: const Text('نسيت كلمة المرور؟'),
                    ),
                  ),
                if (_isSignup) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        activeColor: kPrimary,
                        value: _accepted,
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _accepted = v ?? false),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                onTap: _busy
                                    ? null
                                    : () => setState(
                                        () => _accepted = !_accepted,
                                      ),
                                child: const Text(
                                  'أوافق على الشروط والأحكام وسياسة الخصوصية',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const LegalScreen(),
                                  ),
                                ),
                                child: const Text(
                                  'قراءة الشروط',
                                  style: TextStyle(
                                    color: kPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                ],
                if (_isSignup && _role == 'supplier')
                  _notice(
                    Icons.verified_user_outlined,
                    'بعد إنشاء الحساب ترفع إثبات نشاطك للمراجعة، ولا يظهر متجرك للزبائن إلا بعد موافقة الإدارة.',
                  ),
              ] else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _choiceCard(
                      selected: _activity == 'shop',
                      icon: Icons.storefront_outlined,
                      title: 'لدي محل',
                      subtitle: 'لدي محل فعلي وأريد توثيقه',
                      onTap: (_busy || _uploading)
                          ? null
                          : () => setState(() => _activity = 'shop'),
                    ),
                    const SizedBox(width: 10),
                    _choiceCard(
                      selected: _activity == 'online',
                      icon: Icons.chat_outlined,
                      title: 'أبيع أونلاين',
                      subtitle: 'عبر قنوات واتساب أو صفحات ومواقع',
                      onTap: (_busy || _uploading)
                          ? null
                          : () => setState(() => _activity = 'online'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [kGoldLight, kGold],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'لا نحتاج سجلًا تجاريًا',
                      style: TextStyle(
                        color: Color(0xFF3A2A05),
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _uploadTile(
                  'national_id',
                  1,
                  'صورة البطاقة الشخصية',
                  'صورة واضحة للبطاقة',
                ),
                if (_activity == 'shop') ...[
                  _uploadTile(
                    'shop_proof',
                    2,
                    'فاتورة ماء أو كهرباء أو عقد إيجار المحل',
                    'على أن تكون باسمك أو باسم المحل',
                  ),
                  _uploadTile(
                    'storefront',
                    3,
                    'صورة واجهة المحل',
                    'تساعد على تسريع المراجعة والتحقق',
                    required: false,
                  ),
                ] else ...[
                  _field(
                    controller: _linkCtrl,
                    label: 'رابط قناة الواتساب أو الصفحة أو الموقع',
                    icon: Icons.link_outlined,
                    hint: 'الصق رابط قناتك أو صفحتك',
                    keyboardType: TextInputType.url,
                  ),
                  _uploadTile(
                    'activity_proof',
                    2,
                    'إثبات نشاط البيع',
                    'لقطة من الكتالوج أو فاتورة بيع أو شحن سابقة',
                  ),
                ],
                if (_uploading) ...[
                  const LinearProgressIndicator(color: kPrimary),
                  const SizedBox(height: 10),
                ],
                _notice(
                  Icons.lock_outline,
                  'مستنداتك تظهر للإدارة فقط ولا تظهر للزبائن. بعد الإرسال يكون حسابك قيد المراجعة، ويبدأ النشر والبيع بعد الموافقة ومنحك شارة تاجر موثق.',
                ),
              ],
              const SizedBox(height: 17),
              if (supplierProofStep)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        onPressed: (_busy || _uploading)
                            ? null
                            : () => setState(() => _supplierStep = 0),
                        child: const Text('السابق'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: _primaryButton(
                        _busy ? 'جارٍ الإرسال...' : 'إرسال للمراجعة',
                        (_busy || _uploading) ? null : _submit,
                        icon: Icons.verified_outlined,
                      ),
                    ),
                  ],
                )
              else
                _primaryButton(
                  _busy
                      ? 'جارٍ التنفيذ...'
                      : _isSignup
                      ? (_role == 'supplier'
                            ? 'التالي: إثبات النشاط'
                            : 'إنشاء حسابي مجانًا')
                      : 'تسجيل الدخول',
                  _busy
                      ? null
                      : (_isSignup && _role == 'supplier'
                            ? _nextSupplierStep
                            : _submit),
                  icon: _isSignup ? Icons.arrow_back : Icons.login,
                ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _isSignup = !_isSignup;
                        _supplierStep = 0;
                      }),
                child: Text(
                  _isSignup
                      ? 'لديك حساب؟ سجل دخول'
                      : 'جديد في شوبلي؟ أنشئ حساب',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 6),
              _trustStrip(),
            ],
          ),
        ),
      ],
    );
  }

  bool _validateAccountFields() {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      toast('اكتب البريد الإلكتروني وكلمة المرور');
      return false;
    }
    if (!_isSignup) return true;
    if (_nameCtrl.text.trim().isEmpty) {
      toast('اكتب الاسم الكامل');
      return false;
    }
    if (pass.length < 8) {
      toast('كلمة المرور يجب ألا تقل عن 8 أحرف');
      return false;
    }
    if (_role == 'supplier' && _companyCtrl.text.trim().isEmpty) {
      toast('اكتب اسم المتجر');
      return false;
    }
    if (cleanPhone(_phoneCtrl.text) == null) {
      toast('اكتب رقم هاتف صحيحاً');
      return false;
    }
    if (!_accepted) {
      toast('يجب الموافقة على الشروط والأحكام');
      return false;
    }
    return true;
  }

  void _nextSupplierStep() {
    if (_validateAccountFields()) setState(() => _supplierStep = 1);
  }

  bool _validateProof() {
    if (_role != 'supplier') return true;
    if (_docs['national_id'] == null) {
      toast('ارفع صورة البطاقة الشخصية');
      return false;
    }
    if (_activity == 'shop' && _docs['shop_proof'] == null) {
      toast('ارفع فاتورة ماء أو كهرباء أو عقد إيجار المحل');
      return false;
    }
    if (_activity == 'online' && _linkCtrl.text.trim().isEmpty) {
      toast('اكتب رابط قناة الواتساب أو الصفحة أو الموقع');
      return false;
    }
    if (_activity == 'online' && _docs['activity_proof'] == null) {
      toast('ارفع إثبات نشاط البيع');
      return false;
    }
    return true;
  }

  // نقاط الترحيب: مرة واحدة لكل رقم هاتف (تفشل بصمت إن كان الرقم مستخدماً)
  Future<void> _grantWelcomePoints(String uid, String phone) async {
    final welcome = appData.welcomePoints;
    if (welcome <= 0) return;
    try {
      final key = phoneKey(phone);
      final batch = db.batch();
      batch.set(db.collection('phone_locks').doc(key), {
        'uid': uid,
        'created_at': FieldValue.serverTimestamp(),
      });
      batch.set(db.collection('wallets').doc(uid), {
        'balance': welcome,
        'phone': key,
        'updated_at': FieldValue.serverTimestamp(),
      });
      batch.set(db.collection('points_ledger').doc('welcome_$uid'), {
        'uid': uid,
        'amount': welcome,
        'type': 'welcome',
        'note': 'نقاط ترحيبية',
        'created_at': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } catch (_) {}
  }

  Future<void> _resetPassword() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      toast('اكتب بريدك الإلكتروني أولاً');
      return;
    }
    try {
      await auth.sendPasswordResetEmail(email: email);
      toast('تم إرسال رابط استرجاع كلمة المرور إلى بريدك');
    } catch (e) {
      toast('تعذر الإرسال: $e');
    }
  }

  String _arabicError(Object e) {
    final t = e.toString();
    if (t.contains('permission-denied')) {
      return 'رفضت قاعدة البيانات حفظ البيانات. حسابك لم يكتمل، جرّب تسجيل الدخول بنفس الإيميل وكلمة المرور لإكمال التسجيل، وإن تكرر الخطأ أخبر الإدارة';
    }
    if (t.contains('email-already-in-use')) {
      return 'هذا الإيميل مسجل من قبل. سجّل الدخول به، أو استخدم «نسيت كلمة المرور» إن نسيتها';
    }
    if (t.contains('wrong-password') || t.contains('invalid-credential')) {
      return 'الإيميل أو كلمة المرور غير صحيحة';
    }
    if (t.contains('user-not-found'))
      return 'لا يوجد حساب بهذا الإيميل، أنشئ حسابًا أولًا';
    if (t.contains('weak-password'))
      return 'كلمة المرور ضعيفة، اجعلها 8 أحرف فأكثر';
    if (t.contains('invalid-email')) return 'اكتب بريدًا إلكترونيًا صحيحًا';
    if (t.contains('network'))
      return 'تعذر الاتصال، تحقق من الإنترنت وحاول مرة أخرى';
    return 'حدث خطأ، حاول مرة أخرى';
  }

  // إكمال كتابات التسجيل لحساب موجود في Auth (جديد أو محجوز من محاولة فاشلة).
  // شكل كتابة التاجر مطابق للأصل قبل التحسينات: إنشاء pending بلا مستندات،
  // ثم تحديث بالمستندات وحالة under_review كما كانت نافذة التوثيق الأصلية.
  Future<void> _completeSignup(User user, String email) async {
    final profileRef = db.collection('profiles').doc(user.uid);
    final existingProfile = await profileRef.get();
    if (!existingProfile.exists) {
      await profileRef.set({
        'email': email,
        'full_name': _nameCtrl.text.trim(),
        'role': _role,
        'phone': cleanPhone(_phoneCtrl.text),
        'accepted_terms': true,
        'accepted_terms_at': FieldValue.serverTimestamp(),
      });
    }
    if (_role == 'supplier') {
      final documents = <String, String>{
        for (final entry in _docs.entries)
          if (entry.value != null) entry.key: entry.value!,
        'activity_type': _activity,
        if (_activity == 'online') 'channel_link': _linkCtrl.text.trim(),
      };
      final mine = await db
          .collection('suppliers')
          .where('user_id', isEqualTo: user.uid)
          .get();
      final DocumentReference<Map<String, dynamic>> ref;
      if (mine.docs.isEmpty) {
        ref = await db.collection('suppliers').add({
          'user_id': user.uid,
          'company_name': _companyCtrl.text.trim(),
          'phone': cleanPhone(_phoneCtrl.text),
          'status': 'pending',
        });
      } else {
        ref = mine.docs.first.reference;
      }
      try {
        await ref.update({
          'documents': documents,
          'status': 'under_review',
          'submitted_at': FieldValue.serverTimestamp(),
        });
        toast('تم إرسال طلبك للمراجعة، وسيبدأ النشر بعد موافقة الإدارة');
      } catch (e) {
        // الحساب والمتجر أُنشئا، والمستندات فقط لم تُحفظ: لا نحذف الحساب
        // ولا نترك المستخدم أمام رسالة مضللة، بل يعيد الإرسال من لوحته.
        toast(
          'أُنشئ حسابك ومتجرك، لكن تعذر إرسال مستندات التوثيق. أنت مسجل الدخول الآن، أعد إرسالها من لوحة التاجر، وإن تكرر الخطأ أخبر الإدارة',
        );
      }
    }
    if (_role == 'buyer') {
      await _grantWelcomePoints(user.uid, _phoneCtrl.text);
    }
    try {
      await user.sendEmailVerification();
    } catch (_) {}
  }

  Future<void> _submit() async {
    if (!_validateAccountFields() || !_validateProof()) return;
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    setState(() => _busy = true);
    User? createdUser;
    bool isNewAccount = false;
    try {
      if (!_isSignup) {
        await auth.signInWithEmailAndPassword(email: email, password: pass);
      } else {
        try {
          final cred = await auth.createUserWithEmailAndPassword(
            email: email,
            password: pass,
          );
          createdUser = cred.user;
          isNewAccount = true;
        } on FirebaseAuthException catch (e) {
          if (e.code != 'email-already-in-use') rethrow;
          // إيميل محجوز من محاولة سابقة فشلت بعد إنشاء Auth:
          // إن صحّت كلمة المرور نكمل التسجيل بدل رفضه.
          try {
            final cred = await auth.signInWithEmailAndPassword(
              email: email,
              password: pass,
            );
            createdUser = cred.user;
            toast('وجدنا حسابك من محاولة سابقة، نكمل تسجيلك الآن');
          } catch (_) {
            toast(
              'هذا الإيميل مسجل من قبل وكلمة المرور لا تطابقه. سجّل الدخول به أو استخدم «نسيت كلمة المرور»',
            );
            return;
          }
        }
        if (createdUser != null) {
          await _completeSignup(createdUser, email);
        }
      }
      await appData.load();
    } catch (e) {
      // فشلت كتابة أساسية بعد إنشاء حساب Auth جديد: احذفه حتى لا يُحجز
      // الإيميل ويستطيع العميل إعادة التسجيل من الصفر.
      if (isNewAccount &&
          createdUser != null &&
          auth.currentUser?.uid == createdUser.uid) {
        try {
          await createdUser.delete();
        } catch (_) {}
      }
      toast(_arabicError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
