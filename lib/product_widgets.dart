import 'package:flutter/material.dart';
import 'constants.dart';
import 'utils.dart';
import 'chat_screens.dart';
import 'deals_service.dart';
import 'store_screen.dart';
import 'shoply_logo_image.dart';

// بديل محترم عند فقد صورة المنتج: هوية شوبلي بدل شعار Flutter أو مربع رمادي
class ImageFallback extends StatelessWidget {
  const ImageFallback({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [kPrimaryDark, kPrimary]),
        ),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 54, height: 54, child: ShoplyLogoImage()),
              SizedBox(height: 4),
              Text('شوبلي | Shoply', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      );
}

class ProductCard extends StatelessWidget {
  final Json product;
  final bool showStoreButton;
  const ProductCard({super.key, required this.product, this.showStoreButton = true});

  @override
  Widget build(BuildContext context) {
    final p = product;
    final img = (p['image_url'] ?? '').toString();
    final store = (p['company_name'] ?? '').toString();
    return GestureDetector(
      onTap: () => showProductDetails(context, p, showStoreButton: showStoreButton),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: img.isNotEmpty
                  ? Image.network(
                      img,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const ImageFallback(),
                    )
                  : const ImageFallback(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (p['title'] ?? '').toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    fmtPrice(p['base_price'], p['currency']?.toString()),
                    style: const TextStyle(color: kPrimary, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  Row(
                    children: [
                      Icon(Icons.inventory_2_outlined, size: 12, color: Colors.grey[600]),
                      const SizedBox(width: 3),
                      Text('أقل طلب: ${p['moq']}', style: TextStyle(color: Colors.grey[600], fontSize: 10.5)),
                    ],
                  ),
                  if (store.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(Icons.verified, size: 13, color: Color(0xFF1E88E5)),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(store, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey[700], fontSize: 10.5, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// شبكة منتجات مرنة: بطاقات أصغر، وعدد الأعمدة يتكيف مع عرض الشاشة
Widget productGrid(List<Json> items, {bool showStoreButton = true}) {
  return GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 190,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.70,
    ),
    itemCount: items.length,
    itemBuilder: (context, i) => ProductCard(product: items[i], showStoreButton: showStoreButton),
  );
}

void showProductDetails(BuildContext context, Json p, {bool showStoreButton = true}) {
  final nav = Navigator.of(context);
  final img = (p['image_url'] ?? '').toString();
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (img.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(img, height: 200, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(height: 200, child: ImageFallback())),
              ),
            const SizedBox(height: 12),
            Text((p['title'] ?? '').toString(), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kPrimary)),
            const SizedBox(height: 8),
            Text('السعر: ${fmtPrice(p['base_price'], p['currency']?.toString())}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text('أقل كمية: ${p['moq']}'),
            Text('المورد: ${p['company_name'] ?? ''}'),
            const SizedBox(height: 12),
            const Text('الوصف:', style: TextStyle(fontWeight: FontWeight.bold)),
            Text((p['description'] ?? '').toString().isEmpty ? 'لا يوجد وصف' : p['description'].toString()),
            const SizedBox(height: 16),
            if (showStoreButton)
              OutlinedButton.icon(
                icon: const Icon(Icons.storefront),
                label: const Text('زيارة المتجر'),
                onPressed: () {
                  Navigator.pop(sheetCtx);
                  nav.push(MaterialPageRoute(
                    builder: (_) => StoreScreen(
                      supplierId: (p['supplier_id'] ?? '').toString(),
                      fallbackName: (p['company_name'] ?? '').toString(),
                    ),
                  ));
                },
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text('مراسلة التاجر'),
              onPressed: () {
                Navigator.pop(sheetCtx);
                openChatWithSupplier(
                  context,
                  supplierId: (p['supplier_id'] ?? '').toString(),
                  supplierUid: (p['owner_uid'] ?? '').toString(),
                  supplierName: (p['company_name'] ?? '').toString(),
                  productTitle: (p['title'] ?? '').toString(),
                );
              },
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: kPrimary, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12)),
              icon: const Icon(Icons.shield),
              label: const Text('شراء بالضمان'),
              onPressed: () {
                Navigator.pop(sheetCtx);
                showBuyDialog(context, p);
              },
            ),
          ],
        ),
      ),
    ),
  );
}
