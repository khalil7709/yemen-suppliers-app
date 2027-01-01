// إعلانات الإدارة الثابتة في الهيدر: قائمة محفوظة في مستند settings/app
// تحت مفتاح header_ads. كل إعلان له مدة ظهور بالثواني ومدة حملة بالأيام
// تنتهي بعدها تلقائيًا. منطق نقي قابل للاختبار بلا Firebase.

class HeaderAd {
  final String id;
  final String url;
  final int seconds; // مدة الظهور في الشريط (2–30)
  final int days; // مدة الحملة بالأيام (0 = بلا انتهاء، للإعلان القديم فقط)
  final bool enabled;
  final int createdAtMs;
  final int endsAtMs; // 0 = بلا انتهاء

  const HeaderAd({
    required this.id,
    required this.url,
    this.seconds = 6,
    this.days = 1,
    this.enabled = true,
    this.createdAtMs = 0,
    this.endsAtMs = 0,
  });

  bool isActiveAt(DateTime now) =>
      enabled && url.isNotEmpty && (endsAtMs == 0 || endsAtMs > now.millisecondsSinceEpoch);

  bool isExpiredAt(DateTime now) => endsAtMs != 0 && endsAtMs <= now.millisecondsSinceEpoch;

  Duration remainingAt(DateTime now) {
    if (endsAtMs == 0) return Duration.zero;
    final ms = endsAtMs - now.millisecondsSinceEpoch;
    return ms <= 0 ? Duration.zero : Duration(milliseconds: ms);
  }

  String remainingLabel(DateTime now) {
    if (endsAtMs == 0) return 'بلا تاريخ انتهاء';
    final r = remainingAt(now);
    if (r == Duration.zero) return 'انتهى';
    if (r.inDays >= 1) {
      final h = r.inHours - r.inDays * 24;
      return h > 0 ? 'باقي ${r.inDays} يوم و$h ساعة' : 'باقي ${r.inDays} يوم';
    }
    if (r.inHours >= 1) return 'باقي ${r.inHours} ساعة';
    return 'باقي ${r.inMinutes} دقيقة';
  }

  HeaderAd copyWith({String? url, int? seconds, int? days, bool? enabled, int? endsAtMs}) {
    return HeaderAd(
      id: id,
      url: url ?? this.url,
      seconds: seconds ?? this.seconds,
      days: days ?? this.days,
      enabled: enabled ?? this.enabled,
      createdAtMs: createdAtMs,
      endsAtMs: endsAtMs ?? this.endsAtMs,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'url': url,
        'seconds': seconds,
        'days': days,
        'enabled': enabled,
        'created_at_ms': createdAtMs,
        'ends_at_ms': endsAtMs,
      };

  static HeaderAd? fromMap(dynamic raw) {
    if (raw is! Map) return null;
    final url = (raw['url'] ?? '').toString();
    if (url.isEmpty) return null;
    int asInt(dynamic v, int fallback) => v is num ? v.toInt() : fallback;
    return HeaderAd(
      id: (raw['id'] ?? '').toString().isEmpty
          ? 'ad_${url.hashCode.abs()}'
          : raw['id'].toString(),
      url: url,
      seconds: asInt(raw['seconds'], 6).clamp(2, 30).toInt(),
      days: asInt(raw['days'], 1),
      enabled: raw['enabled'] != false,
      createdAtMs: asInt(raw['created_at_ms'], 0),
      endsAtMs: asInt(raw['ends_at_ms'], 0),
    );
  }
}

// قراءة القائمة من الإعدادات، مع ضم الإعلان الواحد القديم
// (header_ad_url/enabled/seconds) إن لم توجد قائمة بعد، دون كسره.
List<HeaderAd> parseHeaderAds(Map<String, dynamic> settings) {
  final raw = settings['header_ads'];
  if (raw is List) {
    return raw.map(HeaderAd.fromMap).whereType<HeaderAd>().toList();
  }
  final legacyUrl = (settings['header_ad_url'] ?? '').toString();
  if (legacyUrl.isEmpty) return const [];
  final secs = settings['header_ad_seconds'];
  return [
    HeaderAd(
      id: 'legacy',
      url: legacyUrl,
      seconds: secs is num ? secs.toInt().clamp(2, 30).toInt() : 6,
      days: 0,
      enabled: settings['header_ad_enabled'] == true,
    ),
  ];
}

List<HeaderAd> activeHeaderAds(List<HeaderAd> ads, DateTime now) =>
    ads.where((a) => a.isActiveAt(now)).toList();

// الإعلان التالي في التناوب بعد الحالي (دائري)، أو الأول إن لم يوجد حالي.
HeaderAd? nextHeaderAd(List<HeaderAd> active, String? currentId) {
  if (active.isEmpty) return null;
  final i = active.indexWhere((a) => a.id == currentId);
  if (i < 0) return active.first;
  return active[(i + 1) % active.length];
}
