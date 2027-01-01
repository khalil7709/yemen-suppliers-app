import 'package:flutter/material.dart';
import 'app_data.dart';
import 'constants.dart';
import 'product_widgets.dart';
import 'store_screen.dart';
import 'utils.dart';

// شاشة قائمة منتجات (وصل حديثاً، قسم معيّن...)
class ProductsScreen extends StatelessWidget {
  final String title;
  final List<Json> items;
  const ProductsScreen({super.key, required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: items.isEmpty
          ? const Center(child: Text('لا توجد منتجات.'))
          : ListView(padding: const EdgeInsets.all(12), children: [productGrid(items)]),
    );
  }
}

// بطاقة متجر دائرية (شعار + اسم + علامة توثيق)
Widget storeTile(BuildContext context, Json s) {
  final logo = (s['logo_url'] ?? '').toString();
  final name = (s['company_name'] ?? '').toString();
  return GestureDetector(
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StoreScreen(supplierId: s['id'].toString(), fallbackName: name)),
    ),
    child: SizedBox(
      width: 78,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kGold, width: 1.6)),
            child: ClipOval(
              child: SizedBox(
                width: 56,
                height: 56,
                child: logo.isNotEmpty
                    ? Image.network(logo, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(color: kCream, child: Icon(Icons.storefront, color: kPrimary)))
                    : const ColoredBox(color: kCream, child: Icon(Icons.storefront, color: kPrimary)),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600))),
              const SizedBox(width: 3),
              const Icon(Icons.verified, size: 13, color: Color(0xFF1E88E5)),
            ],
          ),
        ],
      ),
    ),
  );
}

// كل المتاجر الموثّقة
class StoresScreen extends StatelessWidget {
  const StoresScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final shops = appData.uniqueStores;
    return Scaffold(
      appBar: AppBar(title: const Text('المتاجر الموثّقة')),
      body: shops.isEmpty
          ? const Center(child: Text('لا توجد متاجر بعد.'))
          : GridView.builder(
              padding: const EdgeInsets.all(14),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 110,
                mainAxisSpacing: 16,
                crossAxisSpacing: 8,
                childAspectRatio: 0.82,
              ),
              itemCount: shops.length,
              itemBuilder: (context, i) => storeTile(context, shops[i]),
            ),
    );
  }
}
