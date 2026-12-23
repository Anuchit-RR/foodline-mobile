/// Small, forgiving readers for server JSON. A missing or oddly typed field must not crash a shop's screen.
typedef Json = Map<String, dynamic>;

Json asJson(Object? v) => v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
List<Json> asJsonList(Object? v) => v is List ? v.map(asJson).toList() : <Json>[];
int asInt(Object? v, [int fallback = 0]) => v is num ? v.toInt() : int.tryParse('$v') ?? fallback;
double? asDouble(Object? v) => v is num ? v.toDouble() : null;
String asString(Object? v, [String fallback = '']) => v is String ? v : fallback;
String? asStringOrNull(Object? v) => v is String && v.isNotEmpty ? v : null;
bool asBool(Object? v, [bool fallback = false]) => v is bool ? v : fallback;
DateTime? asDate(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
