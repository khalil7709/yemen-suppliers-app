import 'package:flutter/material.dart';
import 'constants.dart';
import 'utils.dart';

// زر كبير بأيقونة (يُستخدم في لوحة التاجر والأدمن)
class ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final int badge;
  const ActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = kPrimary,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              if (badge > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
                  child: Text('$badge', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// شبكة أزرار بعمودين
Widget tilesGrid(List<Widget> tiles) {
  return GridView.count(
    crossAxisCount: 2,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    crossAxisSpacing: 10,
    mainAxisSpacing: 10,
    childAspectRatio: 2.3,
    children: tiles,
  );
}

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const StatusChip({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }
}

Widget infoRow(String k, String v) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 110, child: Text(k, style: TextStyle(color: Colors.grey[700]))),
        Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600))),
      ],
    ),
  );
}

// نافذة لكتابة نص (سبب، ملاحظة...)
void askText(
  BuildContext context, {
  required String title,
  required String label,
  required String confirmLabel,
  required Future<void> Function(String text) onConfirm,
  bool destructive = false,
  bool requiredText = true,
}) {
  final ctrl = TextEditingController();
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: ctrl, maxLines: 3, decoration: InputDecoration(labelText: label)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        ElevatedButton(
          style: destructive ? ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white) : null,
          onPressed: () {
            final t = ctrl.text.trim();
            if (requiredText && t.isEmpty) {
              toast('هذا الحقل مطلوب');
              return;
            }
            Navigator.pop(ctx);
            onConfirm(t);
          },
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

// نافذة تأكيد
void confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required Future<void> Function() onConfirm,
  bool destructive = false,
}) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        ElevatedButton(
          style: destructive ? ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white) : null,
          onPressed: () {
            Navigator.pop(ctx);
            onConfirm();
          },
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

// عرض صورة بملء الشاشة مع تكبير بإصبعين
void showImageViewer(BuildContext context, String url) {
  Navigator.push(
    context,
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: const Text('اضغط بإصبعين للتكبير', style: TextStyle(fontSize: 14)),
          actions: [
            IconButton(
              icon: const Icon(Icons.link),
              tooltip: 'نسخ رابط الصورة الأصلية',
              onPressed: () => copyText(url),
            ),
          ],
        ),
        body: Center(
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 6,
            child: Image.network(
              url,
              fit: BoxFit.contain,
              loadingBuilder: (c, child, p) => p == null ? child : const Center(child: CircularProgressIndicator()),
              errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white, size: 60),
            ),
          ),
        ),
      ),
    ),
  );
}

// صورة مصغّرة تُفتح بالضغط عليها بحجم كامل
Widget tapImage(BuildContext context, String url, {double height = 180, BoxFit fit = BoxFit.contain}) {
  return GestureDetector(
    onTap: () => showImageViewer(context, url),
    child: Stack(
      children: [
        Image.network(
          url,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) => SizedBox(height: height, child: const Center(child: Icon(Icons.broken_image, color: Colors.grey))),
        ),
        Positioned(
          bottom: 4,
          left: 4,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
            child: const Icon(Icons.zoom_in, color: Colors.white, size: 18),
          ),
        ),
      ],
    ),
  );
}
