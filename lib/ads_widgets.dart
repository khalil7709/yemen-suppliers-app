import 'dart:async';
import 'package:flutter/material.dart';
import 'app_data.dart';
import 'constants.dart';
import 'product_widgets.dart';
import 'shell_widgets.dart';
import 'utils.dart';

// مستطيل العروض في أعلى الرئيسية: يتبدل تلقائياً ويصعد مع التمرير
class AdsBanner extends StatefulWidget {
  const AdsBanner({super.key});

  @override
  State<AdsBanner> createState() => _AdsBannerState();
}

class _AdsBannerState extends State<AdsBanner> {
  final PageController _pc = PageController();
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(Duration(seconds: appData.adRotateSeconds), (_) {
      final n = appData.activeAds.length;
      if (n < 2 || !_pc.hasClients) return;
      final next = (_page + 1) % n;
      _pc.animateToPage(next, duration: const Duration(milliseconds: 450), curve: Curves.easeInOut);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pc.dispose();
    super.dispose();
  }

  Json? _findProduct(dynamic id) {
    for (final p in appData.products) {
      if (p['id'] == id) return p;
    }
    return null;
  }

  Widget _slide(BuildContext context, Json ad) {
    final img = (ad['product_image'] ?? '').toString();
    final Json? product = _findProduct(ad['product_id']);
    void open() {
      final pr = product;
      if (pr != null) showProductDetails(context, pr);
    }

    return GestureDetector(
      onTap: open,
      child: Stack(
        fit: StackFit.expand,
        children: [
          img.isNotEmpty
              ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: Colors.grey[300]))
              : Container(color: Colors.grey[300]),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
                colors: [Color(0xE6064436), Color(0x99064436), Color(0x11064436)],
              ),
            ),
          ),
          Positioned(
            top: 10,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: kGold),
                color: Colors.black26,
              ),
              child: const Text('إعلان تاجر', style: TextStyle(fontSize: 10.5, color: kGoldLight, fontWeight: FontWeight.bold)),
            ),
          ),
          Positioned(
            bottom: 12,
            right: 12,
            left: 110,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  (ad['product_title'] ?? '').toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (product != null) fmtPrice(product['base_price'], product['currency']?.toString()),
                    (ad['company_name'] ?? '').toString(),
                  ].where((e) => e.isNotEmpty).join('  •  '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: kGoldLight, fontSize: 12),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 12,
            left: 12,
            child: GoldPill(label: 'تسوّق الآن', onTap: open),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ads = appData.activeAds;
    if (ads.isEmpty) return const SizedBox.shrink();
    final page = _page >= ads.length ? 0 : _page;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 7,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: PageView.builder(
                controller: _pc,
                itemCount: ads.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => _slide(context, ads[i]),
              ),
            ),
          ),
          if (ads.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  ads.length,
                  (i) => Container(
                    width: i == page ? 16 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: i == page ? kPrimary : Colors.grey[400],
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
