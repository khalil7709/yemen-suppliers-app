import 'package:flutter/material.dart';
import '../core/app_data.dart';
import '../core/constants.dart';
import '../widgets/product_widgets.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final items = appData.products.where((p) {
      final title = (p['title'] ?? '').toString().toLowerCase();
      return q.isEmpty || title.contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        TextField(
          decoration: InputDecoration(
            hintText: 'ابحث عن منتج...',
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          ),
          onChanged: (v) => setState(() => _q = v.trim()),
        ),
        const SizedBox(height: 16),
        const Text('عروض الجملة المعتمدة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: kPrimary)),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('لا توجد منتجات معتمدة حالياً.')))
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
            itemBuilder: (context, i) => ProductCard(product: items[i]),
          ),
      ],
    );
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
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                final filtered = appData.products.where((p) => p['category'] == cat).toList();
                showModalBottomSheet(
                  context: context,
                  builder: (_) => ListView(
                    padding: const EdgeInsets.all(12),
                    children: filtered.isEmpty
                        ? [const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('لا توجد منتجات في هذا القسم')))]
                        : filtered.map((p) => SizedBox(height: 260, child: ProductCard(product: p))).toList(),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
