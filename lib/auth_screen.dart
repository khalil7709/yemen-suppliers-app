import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_data.dart';
import 'constants.dart';
import 'utils.dart';
import 'legal_screen.dart';

class AuthView extends StatefulWidget {
  const AuthView({super.key});
  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  bool _isSignup = false;
  bool _busy = false;
  bool _accepted = false;
  String _role = 'buyer';
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    _companyCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Text(_isSignup ? 'إنشاء حساب' : 'تسجيل الدخول', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                const SizedBox(height: 16),
                if (_isSignup) ...[
                  TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'الاسم الكامل')),
                  DropdownButtonFormField<String>(
                    initialValue: _role,
                    items: const [
                      DropdownMenuItem(value: 'buyer', child: Text('مشتري')),
                      DropdownMenuItem(value: 'supplier', child: Text('مورد')),
                    ],
                    onChanged: (v) => setState(() => _role = v ?? 'buyer'),
                    decoration: const InputDecoration(labelText: 'نوع الحساب'),
                  ),
                  if (_role == 'supplier') TextField(controller: _companyCtrl, decoration: const InputDecoration(labelText: 'اسم الشركة')),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'رقم الهاتف',
                      helperText: _role == 'supplier' ? 'ستتصل بك الإدارة على هذا الرقم للتحقق من تجارتك' : null,
                    ),
                  ),
                ],
                TextField(controller: _emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
                TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور')),
                if (_isSignup)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _accepted,
                    onChanged: (v) => setState(() => _accepted = v ?? false),
                    title: const Text('أوافق على الشروط والأحكام وسياسة الخصوصية', style: TextStyle(fontSize: 13)),
                    subtitle: GestureDetector(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen())),
                      child: const Text('قراءة الشروط', style: TextStyle(color: kPrimary, fontSize: 12)),
                    ),
                  ),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white),
                  onPressed: _busy ? null : _submit,
                  child: Text(_isSignup ? 'إنشاء' : 'دخول'),
                ),
                if (!_isSignup) TextButton(onPressed: _busy ? null : _resetPassword, child: const Text('نسيت كلمة المرور؟')),
                TextButton(
                  onPressed: () => setState(() => _isSignup = !_isSignup),
                  child: Text(_isSignup ? 'لديك حساب؟ سجل دخول' : 'ليس لديك حساب؟ أنشئ حساب'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // نقاط الترحيب: مرة واحدة لكل رقم هاتف (تفشل بصمت إن كان الرقم مستخدماً)
  Future<void> _grantWelcomePoints(String uid, String phone) async {
    final welcome = appData.welcomePoints;
    if (welcome <= 0) return;
    try {
      final key = phoneKey(phone);
      final batch = db.batch();
      batch.set(db.collection('phone_locks').doc(key), {'uid': uid, 'created_at': FieldValue.serverTimestamp()});
      batch.set(db.collection('wallets').doc(uid), {'balance': welcome, 'phone': key, 'updated_at': FieldValue.serverTimestamp()});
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

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      toast('اكتب البريد الإلكتروني وكلمة المرور');
      return;
    }
    if (_isSignup) {
      if (_nameCtrl.text.trim().isEmpty) {
        toast('اكتب الاسم الكامل');
        return;
      }
      if (pass.length < 8) {
        toast('كلمة المرور يجب ألا تقل عن 8 أحرف');
        return;
      }
      if (_role == 'supplier' && _companyCtrl.text.trim().isEmpty) {
        toast('اكتب اسم الشركة');
        return;
      }
      if (cleanPhone(_phoneCtrl.text) == null) {
        toast('اكتب رقم هاتف صحيحاً');
        return;
      }
      if (!_accepted) {
        toast('يجب الموافقة على الشروط والأحكام');
        return;
      }
    }
    setState(() => _busy = true);
    try {
      if (!_isSignup) {
        await auth.signInWithEmailAndPassword(email: email, password: pass);
      } else {
        final cred = await auth.createUserWithEmailAndPassword(email: email, password: pass);
        final user = cred.user;
        if (user != null) {
          await db.collection('profiles').doc(user.uid).set({
            'email': email,
            'full_name': _nameCtrl.text.trim(),
            'role': _role,
            'phone': cleanPhone(_phoneCtrl.text),
            'accepted_terms': true,
            'accepted_terms_at': FieldValue.serverTimestamp(),
          });
          if (_role == 'supplier') {
            await db.collection('suppliers').add({
              'user_id': user.uid,
              'company_name': _companyCtrl.text.trim(),
              'phone': cleanPhone(_phoneCtrl.text),
              'status': 'pending',
            });
          }
          if (_role == 'buyer') await _grantWelcomePoints(user.uid, _phoneCtrl.text);
          try {
            await user.sendEmailVerification();
          } catch (_) {}
        }
      }
      await appData.load();
    } catch (e) {
      toast('خطأ: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
