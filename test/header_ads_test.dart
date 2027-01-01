import 'package:flutter_test/flutter_test.dart';
import 'package:shoply_app/header_ads.dart';

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
  HeaderAd ad(String id, {bool enabled = true, int endsInDays = 1, int seconds = 6}) {
    return HeaderAd(
      id: id,
      url: 'https://example.com/$id.gif',
      seconds: seconds,
      days: endsInDays,
      enabled: enabled,
      createdAtMs: now.millisecondsSinceEpoch,
      endsAtMs: now.millisecondsSinceEpoch + endsInDays * 24 * 60 * 60 * 1000,
    );
  }

  test('active ads exclude disabled and expired', () {
    final ads = [ad('a'), ad('b', enabled: false), ad('c', endsInDays: -1)];
    expect(activeHeaderAds(ads, now).map((a) => a.id), ['a']);
  });

  test('rotation cycles through active ads', () {
    final active = [ad('a'), ad('b'), ad('c')];
    expect(nextHeaderAd(active, null)?.id, 'a');
    expect(nextHeaderAd(active, 'a')?.id, 'b');
    expect(nextHeaderAd(active, 'c')?.id, 'a');
    expect(nextHeaderAd(const [], 'a'), isNull);
  });

  test('remaining label and expiry', () {
    expect(ad('a', endsInDays: 2).remainingLabel(now), contains('2 يوم'));
    expect(ad('a', endsInDays: -1).isExpiredAt(now), isTrue);
    expect(ad('a', endsInDays: -1).remainingLabel(now), 'انتهى');
  });

  test('legacy single ad is read as a one-item list', () {
    final ads = parseHeaderAds({
      'header_ad_url': 'https://example.com/old.gif',
      'header_ad_enabled': true,
      'header_ad_seconds': 8,
    });
    expect(ads.length, 1);
    expect(ads.first.seconds, 8);
    expect(ads.first.isActiveAt(now), isTrue);
  });

  test('saved list round-trips through maps', () {
    final ads = [ad('a', seconds: 6), ad('b', seconds: 10, endsInDays: 3)];
    final parsed = parseHeaderAds({'header_ads': ads.map((a) => a.toMap()).toList()});
    expect(parsed.map((a) => a.id), ['a', 'b']);
    expect(parsed[1].seconds, 10);
    expect(parsed[1].days, 3);
  });
}
