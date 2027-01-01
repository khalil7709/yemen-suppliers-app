import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'app_data.dart';
import 'constants.dart';
import 'header_ads.dart';
import 'shoply_logo_image.dart';

// نقش هندسي إسلامي خفيف يُرسم بالكود (بدون ملفات صور)
class PatternPainter extends CustomPainter {
  final Color color;
  PatternPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const step = 54.0;
    for (double y = 0; y < size.height + step; y += step) {
      for (double x = 0; x < size.width + step; x += step) {
        _star(canvas, Offset(x, y), 18, paint);
      }
    }
  }

  // نجمة ثمانية = مربعان متراكبان
  void _star(Canvas canvas, Offset c, double r, Paint paint) {
    for (final rot in [0.0, pi / 4]) {
      final path = Path();
      for (int i = 0; i < 4; i++) {
        final a = rot + i * pi / 2 + pi / 4;
        final p = Offset(c.dx + r * cos(a), c.dy + r * sin(a));
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      canvas.drawPath(path, paint);
    }
    canvas.drawCircle(c, r * 0.35, paint);
  }

  @override
  bool shouldRepaint(covariant PatternPainter oldDelegate) => oldDelegate.color != color;
}

// الشعار: صورة يرفعها الأدمن، أو رمز شوبلي المعتمد (كيس «ش» الذهبي)
class ShoplyLogo extends StatelessWidget {
  final double size;
  const ShoplyLogo({super.key, this.size = 44});

  Widget _fallback() => const ShoplyLogoImage();

  @override
  Widget build(BuildContext context) {
    final url = appData.logoUrl;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: kPrimaryDark,
        shape: BoxShape.circle,
        border: Border.all(color: kGold, width: 1.5),
      ),
      child: url.isNotEmpty ? Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _fallback()) : _fallback(),
    );
  }
}

// الترويسة الخضراء الموحّدة + مساحة إعلان الإدارة الثابتة
// إن وُجد إعلان مفعّل يتناوب مع شعار شوبلي الرسمي، وإلا يبقى الشعار ثابتًا.
// زرا التحديث والجرس يبقيان ظاهرين وشغالين فوق الإعلان دائمًا.
class ShoplyHeader extends StatefulWidget {
  final int bellCount;
  final VoidCallback onBell;
  final VoidCallback onRefresh;
  const ShoplyHeader({super.key, required this.bellCount, required this.onBell, required this.onRefresh});

  @override
  State<ShoplyHeader> createState() => _ShoplyHeaderState();
}

class _ShoplyHeaderState extends State<ShoplyHeader> {
  bool _showAd = false;
  String? _currentAdId;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  // التناوب: إعلان شغال بمدته، ثم شعار شوبلي 6 ثوانٍ، ثم الإعلان التالي.
  void _schedule() {
    _timer?.cancel();
    final active = appData.activeHeaderAdsNow;
    HeaderAd? current;
    for (final a in active) {
      if (a.id == _currentAdId) current = a;
    }
    final secs = (_showAd && current != null) ? current.seconds : 6;
    _timer = Timer(Duration(seconds: secs), () {
      if (!mounted) return;
      final act = appData.activeHeaderAdsNow;
      setState(() {
        if (_showAd || act.isEmpty) {
          _showAd = false;
        } else {
          final next = nextHeaderAd(act, _currentAdId);
          _currentAdId = next?.id;
          _showAd = next != null;
        }
      });
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _circleButton(IconData icon, VoidCallback onTap, {int badge = 0}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        margin: const EdgeInsets.only(left: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
        ),
        child: Badge(
          isLabelVisible: badge > 0,
          label: Text('$badge'),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appData,
      builder: (context, _) {
        final active = appData.activeHeaderAdsNow;
        HeaderAd? currentAd;
        for (final a in active) {
          if (a.id == _currentAdId) currentAd = a;
        }
        final showingAd = _showAd && currentAd != null;
        return Container(
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [kPrimaryDark, kPrimary]),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
          ),
          child: Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: PatternPainter(Colors.white.withValues(alpha: 0.07)))),
              if (currentAd != null)
                Positioned.fill(
                  child: AnimatedOpacity(
                    opacity: showingAd ? 1 : 0,
                    duration: const Duration(milliseconds: 600),
                    child: Image.network(
                      currentAd.url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: AnimatedOpacity(
                          opacity: showingAd ? 0 : 1,
                          duration: const Duration(milliseconds: 600),
                          child: Row(
                            children: [
                              const ShoplyLogo(size: 50),
                              const SizedBox(width: 10),
                              Flexible(child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('شوبلي | Shoply', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold)),
                                  Container(
                                    margin: const EdgeInsets.only(top: 2),
                                    padding: const EdgeInsets.only(bottom: 2),
                                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kGold, width: 1.5))),
                                    child: const Text('سوق الجملة الموثّق', style: TextStyle(color: kGoldLight, fontSize: 11)),
                                  ),
                                ],
                              )),
                            ],
                          ),
                        ),
                      ),
                      _circleButton(Icons.refresh, widget.onRefresh),
                      _circleButton(Icons.notifications_none, widget.onBell, badge: widget.bellCount),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavItem(this.icon, this.activeIcon, this.label);
}

// الشريط السفلي
class ShoplyNavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final int escrowBadge;
  final int accountBadge;
  const ShoplyNavBar({super.key, required this.index, required this.onTap, this.escrowBadge = 0, this.accountBadge = 0});

  static const _items = [
    _NavItem(Icons.home_outlined, Icons.home, 'الرئيسية'),
    _NavItem(Icons.grid_view_outlined, Icons.grid_view_rounded, 'الأقسام'),
    _NavItem(Icons.request_quote_outlined, Icons.request_quote, 'RFQ'),
    _NavItem(Icons.shield_outlined, Icons.shield, 'الضمان'),
    _NavItem(Icons.person_outline, Icons.person, 'حسابي'),
  ];

  @override
  Widget build(BuildContext context) {
    final badges = [0, 0, 0, escrowBadge, accountBadge];
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, -2))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(_items.length, (i) {
              final selected = i == index;
              final it = _items[i];
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected ? kPrimary : Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Badge(
                        isLabelVisible: badges[i] > 0,
                        label: Text('${badges[i]}'),
                        child: Icon(selected ? it.activeIcon : it.icon, color: selected ? Colors.white : Colors.grey[600], size: 24),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        it.label,
                        style: TextStyle(fontSize: 11, fontWeight: selected ? FontWeight.bold : FontWeight.normal, color: selected ? Colors.white : Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// عنوان قسم مع خط ذهبي و"عرض الكل"
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onMore;
  const SectionHeader({super.key, required this.title, this.subtitle, this.onMore});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF1F2A24))),
              const SizedBox(height: 3),
              Container(width: 34, height: 3, decoration: BoxDecoration(color: kGold, borderRadius: BorderRadius.circular(2))),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(width: 8),
            Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(subtitle!, style: TextStyle(fontSize: 11, color: Colors.grey[600]))),
          ],
          const Spacer(),
          if (onMore != null)
            GestureDetector(
              onTap: onMore,
              child: const Row(
                children: [
                  Text('عرض الكل', style: TextStyle(color: kPrimary, fontWeight: FontWeight.w600, fontSize: 13)),
                  Icon(Icons.chevron_left, color: kPrimary, size: 20),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// زر ذهبي صغير
class GoldPill extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const GoldPill({super.key, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [kGoldLight, kGold]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label, style: const TextStyle(color: Color(0xFF3A2A05), fontWeight: FontWeight.bold, fontSize: 12.5)),
      ),
    );
  }
}

// شريحة قسم (أيقونة + اسم)
class CategoryChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const CategoryChip({super.key, required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? kPrimary : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? kPrimary : Colors.black12),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: selected ? Colors.white : kPrimary),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: selected ? Colors.white : const Color(0xFF2B3A33))),
            ],
          ),
        ),
      ),
    );
  }
}
