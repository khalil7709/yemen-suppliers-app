import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_data.dart';
import 'constants.dart';
import 'ui_widgets.dart';
import 'utils.dart';

String convIdFor(String buyerUid, String supplierId) => '${buyerUid}_$supplierId';

// فتح محادثة مع تاجر (تُنشأ تلقائياً إن لم تكن موجودة)
Future<void> openChatWithSupplier(
  BuildContext context, {
  required String supplierId,
  required String supplierUid,
  required String supplierName,
  String? productTitle,
}) async {
  final user = auth.currentUser;
  if (user == null) {
    toast('سجل الدخول أولاً');
    return;
  }
  if (supplierUid.isEmpty || supplierId.isEmpty) {
    toast('المراسلة غير متاحة لهذا المتجر حالياً');
    return;
  }
  if (supplierUid == user.uid) {
    toast('هذا متجرك');
    return;
  }
  final id = convIdFor(user.uid, supplierId);
  final ref = db.collection('conversations').doc(id);
  try {
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set({
        'buyer_id': user.uid,
        'buyer_name': (appData.profile['full_name'] ?? user.email ?? '').toString(),
        'supplier_id': supplierId,
        'supplier_uid': supplierUid,
        'supplier_name': supplierName,
        'participants': [user.uid, supplierUid],
        'last_message': '',
        'last_at': FieldValue.serverTimestamp(),
      });
    }
  } catch (e) {
    toast('تعذر فتح المحادثة: $e');
    return;
  }
  if (!context.mounted) return;
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ChatScreen(
        convId: id,
        title: supplierName,
        prefill: productTitle == null ? null : 'أرغب بالاستفسار عن: $productTitle',
      ),
    ),
  );
}

class ChatScreen extends StatefulWidget {
  final String convId;
  final String title;
  final String? prefill;
  const ChatScreen({super.key, required this.convId, required this.title, this.prefill});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final TextEditingController _ctrl;
  bool _sending = false;
  String _lastMarkedId = '';

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.prefill ?? '');
    appData.activeConvId = widget.convId;
    _markRead();
  }

  @override
  void dispose() {
    if (appData.activeConvId == widget.convId) appData.activeConvId = null;
    _ctrl.dispose();
    super.dispose();
  }

  // تسجيل أنني قرأت المحادثة (يُزيل علامة الرسالة الجديدة)
  Future<void> _markRead() async {
    final uid = auth.currentUser?.uid;
    if (uid == null) return;
    try {
      await db.collection('conversations').doc(widget.convId).update({'reads.$uid': FieldValue.serverTimestamp()});
    } catch (_) {}
  }

  Future<void> _post({String text = '', String imageUrl = ''}) async {
    final user = auth.currentUser;
    if (user == null) return;
    final conv = db.collection('conversations').doc(widget.convId);
    await conv.collection('messages').add({
      'sender_id': user.uid,
      'text': text,
      'image_url': imageUrl,
      'created_at': FieldValue.serverTimestamp(),
    });
    final preview = imageUrl.isNotEmpty && text.isEmpty ? '📷 صورة' : (text.length > 80 ? text.substring(0, 80) : text);
    await conv.update({
      'last_message': preview,
      'last_at': FieldValue.serverTimestamp(),
      'last_sender': user.uid,
      'reads.${user.uid}': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    if (containsPhoneNumber(text)) {
      toast('لا يمكن مشاركة أرقام الهواتف في المحادثة. تظهر بيانات التواصل بعد تأكيد الدفع عبر الضمان.');
      return;
    }
    setState(() => _sending = true);
    try {
      await _post(text: text);
      _ctrl.clear();
    } catch (e) {
      toast('تعذر إرسال الرسالة: $e');
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _sendImage() async {
    setState(() => _sending = true);
    try {
      final url = await uploadImageToCloudinary();
      if (url != null) await _post(imageUrl: url);
    } catch (e) {
      toast('تعذر إرسال الصورة: $e');
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final uid = auth.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.amber[50],
            padding: const EdgeInsets.all(8),
            child: const Text(
              'لحماية حقك، أتمم الشراء عبر الضمان، ولا تشارك رقم هاتفك قبل ذلك.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: db.collection('conversations').doc(widget.convId).collection('messages').orderBy('created_at').snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(child: Text('تعذر تحميل الرسائل: ${snap.error}'));
                }
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final docs = snap.data!.docs.reversed.toList();
                if (docs.isEmpty) return const Center(child: Text('ابدأ المحادثة بإرسال رسالة.'));

                // رسالة جديدة من الطرف الآخر وأنا داخل المحادثة: سجّل أنني قرأتها
                final newest = docs.first;
                if (newest.data()['sender_id'] != uid && _lastMarkedId != newest.id) {
                  _lastMarkedId = newest.id;
                  WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());
                }

                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(10),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final m = docs[i].data();
                    final mine = m['sender_id'] == uid;
                    final text = (m['text'] ?? '').toString();
                    final image = (m['image_url'] ?? '').toString();
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.all(8),
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                        decoration: BoxDecoration(
                          color: mine ? kPrimary : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (image.isNotEmpty)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: tapImage(context, image, height: 200, fit: BoxFit.cover),
                              ),
                            if (text.isNotEmpty)
                              Padding(
                                padding: EdgeInsets.only(top: image.isNotEmpty ? 6 : 0, left: 4, right: 4),
                                child: Text(text, style: TextStyle(color: mine ? Colors.white : Colors.black87)),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (_sending) const LinearProgressIndicator(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.image, color: kPrimary),
                    tooltip: 'إرسال صورة',
                    onPressed: _sending ? null : _sendImage,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 500,
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'اكتب رسالتك...',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.send, color: kPrimary),
                    onPressed: _sending ? null : _send,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// صندوق الرسائل (يتحدث لحظياً، وتظهر نقطة حمراء عند وجود رسالة جديدة)
class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = auth.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('الرسائل')),
      body: uid == null
          ? const Center(child: Text('سجل الدخول أولاً'))
          : ListenableBuilder(
              listenable: appData,
              builder: (context, _) {
                final items = [...appData.conversations];
                int ms(dynamic t) => t is Timestamp ? t.millisecondsSinceEpoch : 0;
                items.sort((a, b) => ms(b['last_at']).compareTo(ms(a['last_at'])));
                if (items.isEmpty) return const Center(child: Text('لا توجد محادثات بعد.'));
                return ListView(
                  padding: const EdgeInsets.all(10),
                  children: items.map((c) {
                    final iAmBuyer = c['buyer_id'] == uid;
                    final other = ((iAmBuyer ? c['supplier_name'] : c['buyer_name'])?.toString()) ?? '';
                    final last = (c['last_message'] ?? '').toString();
                    final unread = appData.isUnread(c, uid);
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(backgroundColor: kPrimary, child: Icon(Icons.person, color: Colors.white)),
                        title: Text(other.isEmpty ? 'محادثة' : other, style: TextStyle(fontWeight: unread ? FontWeight.bold : FontWeight.normal)),
                        subtitle: Text(
                          last.isEmpty ? 'لا توجد رسائل' : last,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: unread ? FontWeight.bold : FontWeight.normal),
                        ),
                        trailing: unread ? const CircleAvatar(radius: 6, backgroundColor: Colors.red) : null,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => ChatScreen(convId: c['id'].toString(), title: other.isEmpty ? 'محادثة' : other)),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
    );
  }
}
