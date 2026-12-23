import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'app_data.dart';
import 'constants.dart';
import 'shell_widgets.dart';
import 'utils.dart';

// بطاقة خضراء داكنة بنقش (للمحفظة وملخص الصفقات)
class DarkCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const DarkCard({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [kPrimaryDark, kPrimary]),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: PatternPainter(Colors.white.withValues(alpha: 0.07)))),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

BoxDecoration whiteCardDeco() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))],
    );

// مربع إحصاء صغير
class StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  const StatTile({super.key, required this.icon, required this.color, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: whiteCardDeco(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(radius: 18, backgroundColor: color.withValues(alpha: 0.13), child: Icon(icon, color: color, size: 20)),
          const SizedBox(height: 6),
          Text(label, textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 11, color: Colors.grey[700])),
          const SizedBox(height: 3),
          FittedBox(child: Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }
}

Widget statsRow(List<Widget> tiles) {
  return IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          Expanded(child: tiles[i]),
          if (i != tiles.length - 1) const SizedBox(width: 8),
        ],
      ],
    ),
  );
}

class NeedRow {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final int count;
  final VoidCallback onTap;
  const NeedRow(this.icon, this.color, this.title, this.subtitle, this.count, this.onTap);
}

// قائمة "يحتاج إجراءك" بأرقام ملونة
class NeedsCard extends StatelessWidget {
  final String title;
  final List<NeedRow> rows;
  const NeedsCard({super.key, required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    final total = rows.fold<int>(0, (s, r) => s + r.count);
    return Container(
      decoration: whiteCardDeco(),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(width: 8),
                if (total > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
                    child: Text('$total', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          for (final r in rows)
            InkWell(
              onTap: r.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    CircleAvatar(radius: 20, backgroundColor: r.color.withValues(alpha: 0.13), child: Icon(r.icon, color: r.color, size: 21)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                          Text(r.subtitle, style: TextStyle(fontSize: 11, color: Colors.grey[600])),
                        ],
                      ),
                    ),
                    Container(
                      constraints: const BoxConstraints(minWidth: 34),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: r.count > 0 ? r.color : Colors.grey[300], borderRadius: BorderRadius.circular(10)),
                      child: Text('${r.count}', textAlign: TextAlign.center, style: TextStyle(color: r.count > 0 ? Colors.white : Colors.grey[700], fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_left, color: Colors.grey[500]),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// أيقونة إجراء سريع (دائرة + اسم)
class QuickTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  final int badge;
  const QuickTile({super.key, required this.icon, required this.color, required this.label, required this.onTap, this.badge = 0});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Badge(
            isLabelVisible: badge > 0,
            label: Text('$badge'),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: color, size: 24),
            ),
          ),
          const SizedBox(height: 6),
          Text(label, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

Widget quickGrid(List<Widget> tiles) {
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: whiteCardDeco(),
    child: GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 14,
      crossAxisSpacing: 6,
      childAspectRatio: 0.82,
      children: tiles,
    ),
  );
}

Widget verifyBanner(User user) {
  return Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(color: Colors.amber[50], borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.amber)),
    child: Row(
      children: [
        const Icon(Icons.mark_email_unread, color: Colors.amber),
        const SizedBox(width: 8),
        const Expanded(child: Text('لم يتم تفعيل بريدك الإلكتروني. افتح رسالة التفعيل ثم اضغط تحديث ↻', style: TextStyle(fontSize: 12))),
        TextButton(
          onPressed: () async {
            try {
              await user.sendEmailVerification();
              toast('تم إرسال رسالة التفعيل');
            } catch (e) {
              toast('تعذر الإرسال: $e');
            }
          },
          child: const Text('إعادة إرسال'),
        ),
      ],
    ),
  );
}

Widget logoutButton() {
  return Center(
    child: OutlinedButton.icon(
      style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: const BorderSide(color: Colors.red), shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12)),
      icon: const Icon(Icons.logout),
      label: const Text('تسجيل الخروج'),
      onPressed: () async {
        await auth.signOut();
        tabIndex.value = 0;
        await appData.load();
      },
    ),
  );
}

// صف إعداد (أيقونة + عنوان + سهم)
Widget settingsRow(IconData icon, Color color, String title, VoidCallback onTap, {String? trailingText}) {
  return InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          CircleAvatar(radius: 18, backgroundColor: color.withValues(alpha: 0.13), child: Icon(icon, color: color, size: 20)),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600))),
          if (trailingText != null) Text(trailingText, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
          Icon(Icons.chevron_left, color: Colors.grey[500]),
        ],
      ),
    ),
  );
}
