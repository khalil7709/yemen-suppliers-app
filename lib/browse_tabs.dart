import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'ads_widgets.dart';
import 'app_data.dart';
import 'constants.dart';
import 'product_widgets.dart';
import 'store_screen.dart';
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

  Widget _title(String t, {String? subtitle}) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: kPrimary)),
            if (subtitle != null) ...[
              const SizedBox(width: 8),
              Text(subtitle, style: TextStyle(fontSize: 11, color: Colors.grey[600])),
            ],
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final base = appData.products.where((p) {
      final okTitle = q.isEmpty || (p['title'] ?? '').toString().toLowerCase().contains(q);
      final okCat = _cat == 'الكل' || p['category'] == _cat;
      return okTitle && okCat;
    }).toList();
    final filtering = _q.isNotEmpty || _cat != 'الكل';

    final children = <Widget>[
      TextField(
        decoration: InputDecoration(
          hintText: 'ابحث عن منتج...',
          prefixIcon: const Icon(Icons.search),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        ),
        onChanged: (v) => setState(() {
          _q = v.trim();
          _shown = 20;
        }),
      ),
      const SizedBox(height: 10),
      if (!filtering) AdsBanner(),
      SizedBox(
        height: 38,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: ['الكل', ...kCategories]
              .map((c) => Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text(c, style: const TextStyle(fontSize: 12)),
                      selected: _cat == c,
                      onSelected: (_) => setState(() {
                        _cat = c;
                        _shown = 20;
                      }),
                    ),
                  ))
              .toList(),
        ),
      ),
    ];

    if (appData.products.isEmpty) {
      children.add(const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('لا توجد منتجات معتمدة حالياً.'))));
    } else if (filtering) {
      children.add(_title('النتائج', subtitle: '${base.length} منتج'));
      if (base.isEmpty) {
        children.add(const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('لا توجد نتائج مطابقة.'))));
      } else {
        children.add(productGrid(base));
      }
    } else {
      // وصل حديثاً: أحدث المنتجات (تظهر دائماً في الأعلى مهما كثرت المنتجات)
      final fresh = base.where((p) => _createdMs(p) > 0).toList()..sort((a, b) => _createdMs(b).compareTo(_createdMs(a)));
      final freshTop = fresh.take(10).toList();
      final freshIds = freshTop.map((p) => p['id']).toSet();

      if (freshTop.isNotEmpty) {
        children.add(_title('وصل حديثاً'));
        children.add(SizedBox(
          height: 190,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: freshTop.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) => SizedBox(width: 135, child: ProductCard(product: freshTop[i])),
          ),
        ));
      }

      // متاجر موثّقة
      final shops = appData.stores.where((s) => (s['company_name'] ?? '').toString().isNotEmpty).toList();
      if (shops.isNotEmpty) {
        children.add(_title('متاجر موثّقة'));
        children.add(SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: shops.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final s = shops[i];
              final logo = (s['logo_url'] ?? '').toString();
              final name = (s['company_name'] ?? '').toString();
              return GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => StoreScreen(supplierId: s['id'].toString(), fallbackName: name)),
                ),
                child: SizedBox(
                  width: 72,
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: Colors.white,
                        backgroundImage: logo.isNotEmpty ? NetworkImage(logo) : null,
                        child: logo.isEmpty ? const Icon(Icons.storefront, color: kPrimary) : null,
                      ),
                      const SizedBox(height: 4),
                      Text(name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
              );
            },
          ),
        ));
      }

      // اكتشف: خلط عادل يتغير مع كل زيارة
      final rest = base.where((p) => !freshIds.contains(p['id'])).toList();
      final discover = fairShuffle(rest, appData.sessionSeed);
      if (discover.isNotEmpty) {
        children.add(_title('اكتشف المزيد', subtitle: 'يتجدد مع كل زيارة'));
        final shown = discover.take(_shown).toList();
        children.add(productGrid(shown));
        if (discover.length > _shown) {
          children.add(Padding(
            padding: const EdgeInsets.only(top: 10),
            child: OutlinedButton(
              onPressed: () => setState(() => _shown += 20),
              child: Text('عرض المزيد (${discover.length - _shown} منتج)'),
            ),
          ));
        }
      }
    }

    children.add(const SizedBox(height: 16));
    return ListView(padding: const EdgeInsets.all(12), children: children);
  }
}

class CategoriesTab extends StatelessWidget {
  const CategoriesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final cat in kCategories)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(cat, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${appData.products.where((p) => p['category'] == cat).length} منتج'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                final filtered = appData.products.where((p) => p['category'] == cat).toList();
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => SafeArea(
                    child: ListView(
                      padding: const EdgeInsets.all(12),
                      shrinkWrap: true,
                      children: [
                        Text(cat, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 8),
                        if (filtered.isEmpty)
                          const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('لا توجد منتجات في هذا القسم')))
                        else
                          productGrid(filtered),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
