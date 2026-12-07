import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'ui.dart';

// ═════════════ فتح صفقة ضمان ═════════════
// تنبيه: السعر الإجمالي هنا يُحسب في التطبيق للعرض فقط.
// عند ربط Cloud Functions يجب أن يُعاد حسابه من السيرفر.
Future<void> startEscrowDeal(BuildContext context, Map<String, dynamic> p) async {
  final user = fauth.currentUser;
  if (user == null) {
    snack(context, 'سجّل الدخول من تبويب حسابي أولاً');
    return;
  }
  final moq = p['moq'] is num ? (p['moq'] as num).toInt() : 1;
  final ctrl = TextEditingController(text: '$moq');
  final qty = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('كمية الصفقة'),
      content: TextField(
        controller: ctrl,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: 'الكمية (الحد الأدنى $moq)'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        ElevatedButton(
          onPressed: () {
            final q = int.tryParse(ctrl.text) ?? 0;
            if (q < moq) return;
            Navigator.pop(ctx, q);
          },
          child: const Text('متابعة'),
        ),
      ],
    ),
  );
  if (qty == null || !context.mounted) return;
  final price = p['base_price'] is num ? p['base_price'] as num : 0;
  try {
    await fdb.collection('escrow_deals').add({
      'buyer_id': user.uid,
      'supplier_id': p['supplier_id'],
      'product_id': p['id'],
      'product_title': p['title'],
      'quantity': qty,
      'unit_price': price,
      'currency': p['currency'] ?? 'YER',
      'total_amount': price * qty,
      'status': 'pending',
      'created_at': FieldValue.serverTimestamp(),
    });
    if (context.mounted) snack(context, 'تم فتح الصفقة، تابعها من تبويب الضمان');
  } catch (e) {
    if (context.mounted) snack(context, 'تعذر فتح الصفقة: $e');
  }
}

// ═════════════ تفاصيل المنتج ═════════════
void showProductSheet(BuildContext context, Map<String, dynamic> p) {
  final img = (p['image_url'] ?? '').toString();
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (sheetCtx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (img.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(img, height: 240, fit: BoxFit.cover),
            ),
          const SizedBox(height: 14),
          Text((p['title'] ?? '').toString(),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(fmtPrice(p['base_price'], p['currency']),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.teal)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            InfoChip(Icons.inventory_2_outlined, 'أقل كمية: ${p['moq'] ?? 1}'),
            if (p['category'] != null) InfoChip(Icons.category_outlined, '${p['category']}'),
          ]),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.storefront, color: C.gold),
              title: Text((p['company_name'] ?? '').toString(),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('زيارة المتجر ومشاهدة كل منتجاته'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () {
                Navigator.pop(sheetCtx);
                if (p['supplier_id'] != null) {
                  Navigator.push(context, MaterialPageRoute(
                      builder: (_) => StorePage(supplierId: p['supplier_id'].toString())));
                }
              },
            ),
          ),
          const SizedBox(height: 14),
          const Text('الوصف', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text((p['description'] ?? '').toString().isEmpty
              ? 'لا يوجد وصف'
              : p['description'].toString()),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            icon: const Icon(Icons.shield_outlined),
            label: const Text('فتح صفقة ضمان'),
            onPressed: () {
              Navigator.pop(sheetCtx);
              startEscrowDeal(context, p);
            },
          ),
        ]),
      ),
    ),
  );
}

// ═════════════ صفحة المتجر العامة ═════════════
class StorePage extends StatefulWidget {
  final String supplierId;
  const StorePage({super.key, required this.supplierId});
  @override
  State<StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<StorePage> {
  String _q = '';
  String _cat = 'الكل';

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: fdb.collection('suppliers').doc(widget.supplierId).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return _unavailable('تعذر تحميل المتجر');
        if (!snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final data = snap.data!.data();
        if (data == null || data['status'] != 'approved') {
          return _unavailable('هذا المتجر غير متاح حالياً');
        }
        final s = {'id': snap.data!.id, ...data};
        return Scaffold(body: _products(s));
      },
    );
  }

  Widget _unavailable(String msg) => Scaffold(
        appBar: AppBar(),
        body: EmptyState(Icons.store_mall_directory_outlined, msg),
      );

  Widget _products(Map<String, dynamic> s) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: fdb
          .collection('products')
          .where('supplier_id', isEqualTo: s['id'])
          .where('moderation_status', isEqualTo: 'approved')
          .snapshots(),
      builder: (context, ps) {
        final all = ps.data?.docs.map((d) => {'id': d.id, ...d.data()}).toList() ?? [];
        final cats = <String>{
          for (final p in all)
            if (p['category'] != null) p['category'].toString()
        }.toList();
        final q = _q.toLowerCase();
        final shown = all.where((p) {
          final okCat = _cat == 'الكل' || p['category'] == _cat;
          final okQ = q.isEmpty || (p['title'] ?? '').toString().toLowerCase().contains(q);
          return okCat && okQ;
        }).toList();

        return CustomScrollView(slivers: [
          SliverToBoxAdapter(child: _header(s, all.length, cats.length)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _q = v.trim()),
                decoration: const InputDecoration(
                  hintText: 'ابحث داخل المتجر',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
          ),
          if (cats.length > 1)
            SliverToBoxAdapter(
              child: SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final c in ['الكل', ...cats])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          label: Text(c),
                          selected: _cat == c,
                          onSelected: (_) => setState(() => _cat = c),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (shown.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 40),
                child: EmptyState(
                  Icons.inventory_2_outlined,
                  all.isEmpty ? 'لم يضف هذا المتجر منتجات بعد' : 'لا توجد نتائج مطابقة',
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.72,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => ProductCard(p: shown[i], onTap: () => showProductSheet(context, shown[i])),
                  childCount: shown.length,
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ]);
      },
    );
  }

  Widget _header(Map<String, dynamic> s, int productCount, int catCount) {
    final cover = (s['cover_url'] ?? '').toString();
    final desc = (s['description'] ?? '').toString();
    final city = (s['city'] ?? '').toString();
    final top = MediaQuery.of(context).padding.top;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Stack(clipBehavior: Clip.none, children: [
        Container(
          height: 170 + top * 0.3,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [C.ink, C.teal],
            ),
            image: cover.isEmpty
                ? null
                : DecorationImage(image: NetworkImage(cover), fit: BoxFit.cover),
          ),
        ),
        PositionedDirectional(
          top: top + 6,
          start: 6,
          child: Container(
            decoration: const BoxDecoration(color: Colors.black38, shape: BoxShape.circle),
            child: const BackButton(color: Colors.white),
          ),
        ),
        PositionedDirectional(
          bottom: -36,
          start: 16,
          child: StoreAvatar(s, size: 84),
        ),
      ]),
      const SizedBox(height: 44),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Flexible(
              child: Text((s['company_name'] ?? '').toString(),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 8),
            const VerifiedBadge(),
          ]),
          if (city.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.place_outlined, size: 16, color: C.muted),
              const SizedBox(width: 4),
              Text(city, style: const TextStyle(color: C.muted)),
            ]),
          ],
          if (desc.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(desc, style: const TextStyle(height: 1.6)),
          ],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: StatCard(Icons.inventory_2_outlined, 'منتج', '$productCount', C.teal)),
            const SizedBox(width: 10),
            Expanded(child: StatCard(Icons.category_outlined, 'قسم', '$catCount', C.gold)),
          ]),
          if ((s['whatsapp'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: C.whatsapp),
                icon: const Icon(Icons.chat),
                label: const Text('تواصل عبر واتساب'),
                onPressed: () => openWhatsApp(
                    context, s['whatsapp'].toString(), 'مرحباً، أتواصل معكم من تطبيق شوبلي بخصوص منتجاتكم'),
              ),
            ),
          ],
        ]),
      ),
    ]);
  }
}

// ═════════════ بطاقة متجر (للمول) ═════════════
class StoreCard extends StatelessWidget {
  final Map<String, dynamic> s;
  const StoreCard(this.s, {super.key});
  @override
  Widget build(BuildContext context) {
    final cover = (s['cover_url'] ?? '').toString();
    final city = (s['city'] ?? '').toString();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => StorePage(supplierId: s['id']))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              height: 70,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [C.ink, C.teal]),
                image: cover.isEmpty
                    ? null
                    : DecorationImage(image: NetworkImage(cover), fit: BoxFit.cover),
              ),
            ),
            PositionedDirectional(bottom: -22, start: 10, child: StoreAvatar(s, size: 52)),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 28, 10, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((s['company_name'] ?? '').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Row(children: [
                const Icon(Icons.verified, size: 13, color: C.gold),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(city.isEmpty ? 'متجر موثّق' : city,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: C.muted)),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ═════════════ شريط "متاجر المول" في الرئيسية ═════════════
class StoresStrip extends StatelessWidget {
  const StoresStrip({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: fdb.collection('suppliers').where('status', isEqualTo: 'approved').limit(12).snapshots(),
      builder: (context, snap) {
        final stores = snap.data?.docs.map((d) => {'id': d.id, ...d.data()}).toList() ?? [];
        if (stores.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionHeader(
            'متاجر المول',
            trailing: TextButton(
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const StoresDirectoryPage())),
              child: const Text('عرض الكل'),
            ),
          ),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: stores.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) {
                final s = stores[i];
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => StorePage(supplierId: s['id']))),
                  child: SizedBox(
                    width: 84,
                    child: Column(children: [
                      StoreAvatar(s, size: 72),
                      const SizedBox(height: 6),
                      Text((s['company_name'] ?? '').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                );
              },
            ),
          ),
        ]);
      },
    );
  }
}

// ═════════════ دليل متاجر المول ═════════════
class StoresDirectoryPage extends StatefulWidget {
  const StoresDirectoryPage({super.key});
  @override
  State<StoresDirectoryPage> createState() => _StoresDirectoryPageState();
}

class _StoresDirectoryPageState extends State<StoresDirectoryPage> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('متاجر المول')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: fdb.collection('suppliers').where('status', isEqualTo: 'approved').snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final q = _q.toLowerCase();
          final stores = snap.data!.docs
              .map((d) => {'id': d.id, ...d.data()})
              .where((s) =>
                  q.isEmpty ||
                  (s['company_name'] ?? '').toString().toLowerCase().contains(q) ||
                  (s['city'] ?? '').toString().toLowerCase().contains(q))
              .toList();
          return Column(children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                onChanged: (v) => setState(() => _q = v.trim()),
                decoration: const InputDecoration(
                  hintText: 'ابحث باسم المتجر أو المدينة',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Expanded(
              child: stores.isEmpty
                  ? const EmptyState(Icons.store_mall_directory_outlined, 'لا توجد متاجر مطابقة')
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.15,
                      ),
                      itemCount: stores.length,
                      itemBuilder: (_, i) => StoreCard(stores[i]),
                    ),
            ),
          ]);
        },
      ),
    );
  }
}
