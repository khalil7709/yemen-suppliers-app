import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'admin_dialogs.dart';
import 'ads_widgets.dart';
import 'app_data.dart';
import 'constants.dart';
import 'lists_screens.dart';
import 'product_widgets.dart';
import 'shell_widgets.dart';
import 'utils.dart';

// ترتيب "اكتشف": خلط عادل. يتغير مع كل فتح للتطبيق، ويثبت أثناء التصفح.
// ويوزّع المنتجات بالتناوب بين التجار حتى لا يسيطر تاجر واحد على الصفحة.
List<Json> fairShuffle(List<Json> items, int seed) {
  final rnd = Random(seed);
  final groups = <String, List<Json>>{};
  for (final p in items) {
    groups.putIfAbsent((p['supplier_id'] ?? '').toString(), () => []).add(p);
  }
  final lists = groups.values.toList();
  for (final g in lists) {
    g.shuffle(rnd);
  }
  lists.shuffle(rnd);
  final out = <Json>[];
  var i = 0;
  var added = true;
  while (added) {
    added = false;
    for (final g in lists) {
      if (i < g.length) {
        out.add(g[i]);
        added = true;
      }
    }
    i++;
  }
  return out;
}

BoxDecoration _cardDeco() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))],
    );

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  String _q = '';
  String _cat = 'الكل';
  int _shown = 20;

  int _createdMs(Json p) {
    final t = p['created_at'];
    return t is Timestamp ? t.millisecondsSinceEpoch : 0;
  }

  Widget _trust(IconData icon, String title, String sub) => Expanded(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: kGold.withValues(alpha: 0.16), shape: BoxShape.circle),
              child: Icon(icon, color: kPrimary, size: 22),
            ),
            const SizedBox(height: 5),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            Text(sub, textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: Colors.grey[600])),
          ],
        ),
      );

  Widget _trustStrip() => Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: _cardDeco(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _trust(Icons.shield_outlined, 'شراء بالضمان', 'حماية كاملة لطلبك'),
            _trust(Icons.verified_outlined, 'تاجر موثّق', 'هوية وسجل تجاري موثّقان'),
            _trust(Icons.local_shipping_outlined, 'شحن للمحافظات', 'حسب التاجر'),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final base = appData.products.where((p) {
      final okText = q.isEmpty ||
          (p['title'] ?? '').toString().toLowerCase().contains(q) ||
          (p['company_name'] ?? '').toString().toLowerCase().contains(q);
      final okCat = _cat == 'الكل' || p['category'] == _cat;
      return okText && okCat;
    }).toList();
    final filtering = _q.isNotEmpty || _cat != 'الكل';

    final children = <Widget>[
      Container(
        decoration: _cardDeco(),
        child: TextField(
          decoration: InputDecoration(
            hintText: 'ابحث عن منتج أو تاجر...',
            prefixIcon: const Icon(Icons.search, color: kPrimary),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onChanged: (v) => setState(() {
            _q = v.trim();
            _shown = 20;
          }),
        ),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 42,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            CategoryChip(
              label: 'الكل',
              icon: Icons.apps,
              selected: _cat == 'الكل',
              onTap: () => setState(() {
                _cat = 'الكل';
                _shown = 20;
              }),
            ),
            ...kCategories.map((c) => CategoryChip(
                  label: c,
                  icon: kCategoryIcons[c] ?? Icons.category,
                  selected: _cat == c,
                  onTap: () => setState(() {
                    _cat = c;
                    _shown = 20;
                  }),
                )),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (!filtering) AdsBanner(),
    ];

    if (appData.products.isEmpty) {
      children.add(const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('لا توجد منتجات معتمدة حالياً.'))));
    } else if (filtering) {
      children.add(SectionHeader(title: 'النتائج', subtitle: '${base.length} منتج'));
      if (base.isEmpty) {
        children.add(const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('لا توجد نتائج مطابقة.'))));
      } else {
        children.add(productGrid(base));
      }
    } else {
      children.add(_trustStrip());

      // وصل حديثاً
      final fresh = base.where((p) => _createdMs(p) > 0).toList()..sort((a, b) => _createdMs(b).compareTo(_createdMs(a)));
      final freshTop = fresh.take(10).toList();
      final freshIds = freshTop.map((p) => p['id']).toSet();
      if (freshTop.isNotEmpty) {
        children.add(SectionHeader(
          title: 'وصل حديثاً',
          onMore: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductsScreen(title: 'وصل حديثاً', items: fresh))),
        ));
        children.add(SizedBox(
          height: 215,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: freshTop.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) => SizedBox(width: 150, child: ProductCard(product: freshTop[i])),
          ),
        ));
      }

      // متاجر موثّقة
      final shops = appData.stores.where((s) => (s['company_name'] ?? '').toString().isNotEmpty).toList();
      if (shops.isNotEmpty) {
        children.add(SectionHeader(
          title: 'متاجر موثّقة',
          onMore: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoresScreen())),
        ));
        children.add(SizedBox(
          height: 100,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: shops.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) => storeTile(context, shops[i]),
          ),
        ));
      }

      // اكتشف المزيد
      final rest = base.where((p) => !freshIds.contains(p['id'])).toList();
      final discover = fairShuffle(rest, appData.sessionSeed);
      if (discover.isNotEmpty) {
        children.add(const SectionHeader(title: 'اكتشف المزيد', subtitle: 'يتجدد مع كل زيارة'));
        children.add(productGrid(discover.take(_shown).toList()));
        if (discover.length > _shown) {
          children.add(Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton(
              onPressed: () => setState(() => _shown += 20),
              child: Text('عرض المزيد (${discover.length - _shown} منتج)'),
            ),
          ));
        }
      }
    }

    children.add(const SizedBox(height: 20));
    return ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 0), children: children);
  }
}

class CategoriesTab extends StatefulWidget {
  const CategoriesTab({super.key});
  @override
  State<CategoriesTab> createState() => _CategoriesTabState();
}

class _CategoriesTabState extends State<CategoriesTab> {
  String _q = '';

  Widget _card(BuildContext context, String cat) {
    final items = appData.products.where((p) => p['category'] == cat).toList();
    final img = appData.categoryImage(cat);
    final hasItems = items.isNotEmpty;
    return Container(
      decoration: _cardDeco(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          if (hasItems) {
            Navigator.push(context, MaterialPageRoute(builder: (_) => ProductsScreen(title: cat, items: items)));
          } else {
            toast('قريباً: لا توجد منتجات في هذا القسم بعد. يمكنك طلب تسعير RFQ.');
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 92,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  img.isNotEmpty
                      ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: kPrimary.withValues(alpha: 0.12)))
                      : Container(
                          decoration: const BoxDecoration(gradient: LinearGradient(colors: [kPrimaryDark, kPrimary])),
                          child: Stack(
                            children: [
                              Positioned.fill(child: CustomPaint(painter: PatternPainter(Colors.white.withValues(alpha: 0.08)))),
                              Center(child: Icon(kCategoryIcons[cat] ?? Icons.category, color: Colors.white54, size: 44)),
                            ],
                          ),
                        ),
                  Positioned(
                    bottom: 6,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(color: kPrimary, shape: BoxShape.circle, border: Border.all(color: kGold, width: 1.5)),
                      child: Icon(kCategoryIcons[cat] ?? Icons.category, color: Colors.white, size: 18),
                    ),
                  ),
                  if (appData.isAdmin)
                    Positioned(
                      top: 4,
                      left: 4,
                      child: GestureDetector(
                        onTap: () => uploadCategoryImage(cat),
                        child: const CircleAvatar(radius: 14, backgroundColor: Colors.black54, child: Icon(Icons.photo_camera, size: 14, color: Colors.white)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cat, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  Text(kCategorySubtitles[cat] ?? '', style: TextStyle(fontSize: 11, color: Colors.grey[600])),
                  const SizedBox(height: 6),
                  if (hasItems)
                    StatusChip2(label: '${items.length} منتج', color: kPrimary)
                  else
                    Row(
                      children: [
                        const StatusChip2(label: 'قريباً', color: kGold),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => tabIndex.value = 2,
                          child: const Text('اطلب تسعير RFQ', style: TextStyle(color: kPrimary, fontSize: 10.5, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cats = kCategories.where((c) => _q.isEmpty || c.contains(_q)).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      children: [
        Container(
          decoration: _cardDeco(),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'ابحث في الأقسام...',
              prefixIcon: Icon(Icons.search, color: kPrimary),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: 14),
            ),
            onChanged: (v) => setState(() => _q = v.trim()),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [kPrimaryDark, kPrimary]),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: PatternPainter(Colors.white.withValues(alpha: 0.07)))),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('اكتشف أقسام الجملة', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text('لطلبات الجملة والكميات من تجار موثّقين', style: TextStyle(color: kGoldLight, fontSize: 12.5)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (cats.isEmpty)
          const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('لا توجد أقسام مطابقة.')))
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 210,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.82,
            ),
            itemCount: cats.length,
            itemBuilder: (context, i) => _card(context, cats[i]),
          ),
      ],
    );
  }
}

// شارة صغيرة (تُستخدم في بطاقات الأقسام)
class StatusChip2 extends StatelessWidget {
  final String label;
  final Color color;
  const StatusChip2({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }
}
