import 'package:flutter/material.dart';
import 'chat_screens.dart';
import 'constants.dart';
import 'utils.dart';
import 'product_widgets.dart';

// صفحة المتجر: بيانات التاجر وكل منتجاته المعتمدة
class StoreScreen extends StatefulWidget {
  final String supplierId;
  final String fallbackName;
  const StoreScreen({super.key, required this.supplierId, required this.fallbackName});

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  bool _loading = true;
  Json? _store;
  List<Json> _products = [];
  String _q = '';
  String _cat = 'الكل';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.supplierId.isNotEmpty) {
      try {
        final s = await db.collection('stores').doc(widget.supplierId).get();
        if (s.exists) _store = s.data();
      } catch (_) {}
      try {
        final snap = await db
            .collection('products')
            .where('supplier_id', isEqualTo: widget.supplierId)
            .where('moderation_status', isEqualTo: 'approved')
            .get();
        _products = snap.docs.map(docMap).toList();
      } catch (e) {
        toast('تعذر تحميل المتجر: $e');
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final name = (_store?['company_name'] ?? widget.fallbackName).toString();
    final desc = (_store?['description'] ?? '').toString();
    final city = (_store?['city'] ?? '').toString();
    final logo = (_store?['logo_url'] ?? '').toString();
    final verified = _store != null;

    final q = _q.toLowerCase();
    final items = _products.where((p) {
      final okTitle = q.isEmpty || (p['title'] ?? '').toString().toLowerCase().contains(q);
      final okCat = _cat == 'الكل' || p['category'] == _cat;
      return okTitle && okCat;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundColor: Colors.grey[200],
                          backgroundImage: logo.isNotEmpty ? NetworkImage(logo) : null,
                          child: logo.isEmpty ? const Icon(Icons.storefront, size: 32, color: kPrimary) : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                              if (verified)
                                const Padding(
                                  padding: EdgeInsets.only(top: 4),
                                  child: Text('تاجر موثّق ✅', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                                ),
                              if (city.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('المدينة: $city')),
                              if (desc.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(desc)),
                              Padding(padding: const EdgeInsets.only(top: 6), child: Text('عدد المنتجات: ${_products.length}', style: TextStyle(color: Colors.grey[600]))),
                              if ((_store?['owner_uid'] ?? '').toString().isNotEmpty && _store?['owner_uid'] != auth.currentUser?.uid)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: OutlinedButton.icon(
                                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                                    label: const Text('مراسلة المتجر'),
                                    onPressed: () => openChatWithSupplier(
                                      context,
                                      supplierId: widget.supplierId,
                                      supplierUid: _store!['owner_uid'].toString(),
                                      supplierName: name,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  decoration: InputDecoration(
                    hintText: 'ابحث داخل المتجر...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                  onChanged: (v) => setState(() => _q = v.trim()),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _cat,
                  items: ['الكل', ...kCategories].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) => setState(() => _cat = v ?? 'الكل'),
                  decoration: InputDecoration(
                    labelText: 'القسم',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('لا توجد منتجات.')))
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.75,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, i) => ProductCard(product: items[i], showStoreButton: false),
                  ),
              ],
            ),
    );
  }
}
