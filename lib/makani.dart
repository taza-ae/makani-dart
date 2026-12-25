/// Offline Dubai Makani <-> WGS 84 coordinate converter via MGRS Zone 40R.
///
/// Zero external dependencies. Implements the Krueger Transverse Mercator
/// series to order n^3 on WGS 84 (error < 1 mm inside zone 40R), including
/// mainland Dubai and Hatta enclave polygon disambiguation (~100 km overlap).
///
/// The JavaScript and Python library with the shared test vectors is
/// https://github.com/taza-ae/makani.
///
/// Source: Taza (https://taza.ae), makani-dart. MIT licence.
library makani;

import 'dart:math' as math;

const double _aAxis = 6378137.0;
const double _f = 1.0 / 298.257223563;
const double _k0 = 0.9996;
const double _falseEasting = 500000.0;
const double _lon0 = 57.0 * math.pi / 180.0;
const String _colLetters = 'ABCDEFGH';
const String _rowLetters = 'ABCDEFGHJKLMNPQRSTUV';
const int _rowOffset = 5;

/// Coarse `(lon, lat)` polygon covering mainland Dubai for 100 km disambiguation.
const List<(double, double)> dubaiRegion = [
  (54.76, 25.14),
  (54.84, 24.94),
  (54.88, 24.90),
  (55.20, 24.65),
  (55.335, 24.61),
  (55.53, 24.64),
  (55.75, 24.75),
  (55.64, 25.22),
  (55.26, 25.40),
  (55.20, 25.40),
  (54.89, 25.26),
];

/// Coarse `(lon, lat)` polygon covering the Hatta enclave for 100 km disambiguation.
const List<(double, double)> hattaRegion = [
  (56.05, 24.88),
  (56.07, 24.73),
  (56.115, 24.725),
  (56.215, 24.78),
  (56.22, 24.86),
];

double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2.0;
double _cosh(double x) => (math.exp(x) + math.exp(-x)) / 2.0;
double _atanh(double x) => 0.5 * math.log((1.0 + x) / (1.0 - x));
double _round7(double x) => (x * 1e7).roundToDouble() / 1e7;

/// Exception thrown for invalid Makani codes, MGRS strings, or out-of-zone coordinates.
class MakaniException implements Exception {
  final String message;
  const MakaniException(this.message);

  @override
  String toString() => 'MakaniException: $message';
}

/// One 100 km grid square reading of a 10-digit Makani code.
class MakaniCandidate {
  final String makani;
  final double lat;
  final double lon;
  final String square;
  final String mgrs;
  final int easting;
  final int northing;
  final String? region;

  const MakaniCandidate({
    required this.makani,
    required this.lat,
    required this.lon,
    required this.square,
    required this.mgrs,
    required this.easting,
    required this.northing,
    required this.region,
  });
}

/// Decoded Dubai Makani location, including all matching candidates when Hatta collides with CN.
class MakaniLocation {
  final String makani;
  final double lat;
  final double lon;
  final String square;
  final String mgrs;
  final int easting;
  final int northing;
  final String region;
  final bool ambiguous;
  final List<MakaniCandidate> candidates;

  const MakaniLocation({
    required this.makani,
    required this.lat,
    required this.lon,
    required this.square,
    required this.mgrs,
    required this.easting,
    required this.northing,
    required this.region,
    this.ambiguous = false,
    this.candidates = const [],
  });
}

/// Result returned by [fromMgrs].
class MgrsLocation {
  final double lat;
  final double lon;
  final String makani;

  const MgrsLocation({
    required this.lat,
    required this.lon,
    required this.makani,
  });
}

/// Convert WGS 84 `(lat, lon)` degrees to UTM Zone 40N `(easting, northing)` in metres.
(double, double) toUtm(double lat, double lon) {
  if (lat < -80.0 || lat > 84.0 || lon < -180.0 || lon > 180.0) {
    throw const MakaniException('Latitude or longitude out of range.');
  }
  const n = _f / (2.0 - _f);
  const n2 = n * n;
  const n3 = n2 * n;
  final e = math.sqrt(_f * (2.0 - _f));
  const a = (_aAxis / (1.0 + n)) * (1.0 + n2 / 4.0 + (n2 * n2) / 64.0);
  const alpha = [
    n / 2.0 - 2.0 * n2 / 3.0 + 5.0 * n3 / 16.0,
    13.0 * n2 / 48.0 - 3.0 * n3 / 5.0,
    61.0 * n3 / 240.0,
  ];
  final phi = lat * math.pi / 180.0;
  final lam = lon * math.pi / 180.0 - _lon0;
  final s = math.sin(phi);
  final t = _sinh(_atanh(s) - e * _atanh(e * s));
  final xiP = math.atan2(t, math.cos(lam));
  final etaP = _atanh(math.sin(lam) / math.sqrt(1.0 + t * t));
  var xi = xiP;
  var eta = etaP;
  for (var i = 0; i < 3; i++) {
    final j = i + 1;
    xi += alpha[i] * math.sin(2 * j * xiP) * _cosh(2 * j * etaP);
    eta += alpha[i] * math.cos(2 * j * xiP) * _sinh(2 * j * etaP);
  }
  return (_falseEasting + _k0 * a * eta, _k0 * a * xi);
}

/// Convert UTM Zone 40N `(easting, northing)` in metres to WGS 84 `(lat, lon)` degrees.
(double, double) fromUtm(double easting, double northing) {
  const n = _f / (2.0 - _f);
  const n2 = n * n;
  const n3 = n2 * n;
  const a = (_aAxis / (1.0 + n)) * (1.0 + n2 / 4.0 + (n2 * n2) / 64.0);
  const beta = [
    n / 2.0 - 2.0 * n2 / 3.0 + 37.0 * n3 / 96.0,
    n2 / 48.0 + n3 / 15.0,
    17.0 * n3 / 480.0,
  ];
  const delta = [
    2.0 * n - 2.0 * n2 / 3.0 - 2.0 * n3,
    7.0 * n2 / 3.0 - 8.0 * n3 / 5.0,
    56.0 * n3 / 15.0,
  ];
  final xi = northing / (_k0 * a);
  final eta = (easting - _falseEasting) / (_k0 * a);
  var xiP = xi;
  var etaP = eta;
  for (var i = 0; i < 3; i++) {
    final j = i + 1;
    xiP -= beta[i] * math.sin(2 * j * xi) * _cosh(2 * j * eta);
    etaP -= beta[i] * math.cos(2 * j * xi) * _sinh(2 * j * eta);
  }
  final chi = math.asin(math.sin(xiP) / _cosh(etaP));
  var phi = chi;
  for (var i = 0; i < 3; i++) {
    final j = i + 1;
    phi += delta[i] * math.sin(2 * j * chi);
  }
  final lam = math.atan2(_sinh(etaP), math.cos(xiP));
  return (phi * 180.0 / math.pi, (lam + _lon0) * 180.0 / math.pi);
}

bool _inside(List<(double, double)> poly, double lon, double lat) {
  var hit = false;
  for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    final (xi, yi) = poly[i];
    final (xj, yj) = poly[j];
    if ((yi > lat) != (yj > lat) &&
        lon < (xj - xi) * (lat - yi) / (yj - yi) + xi) {
      hit = !hit;
    }
  }
  return hit;
}

/// Returns `true` if `(lat, lon)` lies inside the coarse Dubai mainland or Hatta polygon.
bool inDubai(double lat, double lon) =>
    _inside(dubaiRegion, lon, lat) || _inside(hattaRegion, lon, lat);

String? _regionOf(double lat, double lon) {
  if (_inside(dubaiRegion, lon, lat)) return 'dubai';
  if (_inside(hattaRegion, lon, lat)) return 'hatta';
  return null;
}

String _squareCode(int easting, int northing) {
  final col = easting ~/ 100000;
  final row = northing ~/ 100000;
  return _colLetters[col - 1] + _rowLetters[(row + _rowOffset) % 20];
}

String _pad5(int v) => v.toString().padLeft(5, '0');

/// Replace Eastern Arabic (`٠-٩`) and Persian (`۰-۹`) digits with ASCII `0-9`.
String westernDigits(String input) {
  const arabic = '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹';
  const ascii = '01234567890123456789';
  var s = input;
  for (var i = 0; i < arabic.length; i++) {
    s = s.replaceAll(arabic[i], ascii[i]);
  }
  return s;
}

/// Parse any accepted Makani spelling into `(easting5, northing5)`.
(int, int) parseMakani(String raw) {
  var s = westernDigits(raw).trim();
  s = s.replaceFirst(
    RegExp(r'^(makani|مكاني)\s*(no\.?|number|رقم)?\s*:?\s*',
        caseSensitive: false),
    '',
  );
  s = s.replaceAll(RegExp('[\u00A0\u200F\u200E\\s\\-_.,/]+'), '');
  if (!RegExp(r'^\d{10}$').hasMatch(s)) {
    throw MakaniException('A Makani number has exactly 10 digits, got "$raw"');
  }
  return (int.parse(s.substring(0, 5)), int.parse(s.substring(5, 10)));
}

/// Normalise any accepted Makani spelling to `"EEEEE NNNNN"`.
String formatMakani(String raw) {
  final (ed, nd) = parseMakani(raw);
  return '${_pad5(ed)} ${_pad5(nd)}';
}

(int, int) _roundMetres(double lat, double lon) {
  if (lon < 54.0 || lon >= 60.0 || lat < 24.0 || lat >= 32.0) {
    throw MakaniException(
      'Point ($lat, $lon) is outside grid zone 40R (54-60 E, 24-32 N).',
    );
  }
  final (e, n) = toUtm(lat, lon);
  return ((e + 0.5).floor(), (n + 0.5).floor());
}

/// Encode WGS 84 coordinates in zone 40R into a 10-digit Makani grid code (`"EEEEE NNNNN"`).
String encodeMakani(double lat, double lon) {
  final (e, n) = _roundMetres(lat, lon);
  return '${_pad5(e % 100000)} ${_pad5(n % 100000)}';
}

/// Encode WGS 84 coordinates in zone 40R into a 1 m MGRS string (e.g. `"40R CN 26132 87899"`).
String toMgrsFromCoords(double lat, double lon) {
  final (e, n) = _roundMetres(lat, lon);
  final sq = _squareCode(e, n);
  return '40R $sq ${_pad5(e % 100000)} ${_pad5(n % 100000)}';
}

/// Convert a 10-digit Makani code into an MGRS Zone 40R string.
String toMgrs(String raw, {String? square}) {
  final (ed, nd) = parseMakani(raw);
  final sq = (square ?? decodeMakani(raw).square).toUpperCase();
  return '40R $sq ${_pad5(ed)} ${_pad5(nd)}';
}

MakaniCandidate _buildCandidate(int ed, int nd, int col, int row) {
  final e = col * 100000 + ed;
  final n = row * 100000 + nd;
  final (lat, lon) = fromUtm(e.toDouble(), n.toDouble());
  final sq = _squareCode(e, n);
  final fmt = '${_pad5(ed)} ${_pad5(nd)}';
  return MakaniCandidate(
    makani: fmt,
    lat: _round7(lat),
    lon: _round7(lon),
    square: sq,
    mgrs: '40R $sq $fmt',
    easting: e,
    northing: n,
    region: _regionOf(lat, lon),
  );
}

int _regionRank(String? r) {
  if (r == 'dubai') return 0;
  if (r == 'hatta') return 1;
  return 2;
}

/// Return all six 100 km square readings around Dubai, ranked best first.
List<MakaniCandidate> decodeAllMakani(String raw) {
  final (ed, nd) = parseMakani(raw);
  final indexed = <(int, MakaniCandidate)>[];
  var idx = 0;
  for (final row in [27, 28]) {
    for (final col in [2, 3, 4]) {
      indexed.add((idx++, _buildCandidate(ed, nd, col, row)));
    }
  }
  indexed.sort((a, b) {
    final ca = a.$2;
    final cb = b.$2;
    final rCmp = _regionRank(ca.region).compareTo(_regionRank(cb.region));
    if (rCmp != 0) return rCmp;
    final pCmp = (ca.northing ~/ 100000 != 27 ? 1 : 0)
        .compareTo(cb.northing ~/ 100000 != 27 ? 1 : 0);
    if (pCmp != 0) return pCmp;
    final cCmp = (ca.easting ~/ 100000 != 3 ? 1 : 0)
        .compareTo(cb.easting ~/ 100000 != 3 ? 1 : 0);
    if (cCmp != 0) return cCmp;
    return a.$1.compareTo(b.$1);
  });
  return indexed.map((e) => e.$2).toList();
}

/// Decode a 10-digit Dubai Makani number (Western or Arabic-Indic digits).
///
/// When Hatta (`DN`) collides with inland mainland Dubai (`CN`), [MakaniLocation.ambiguous]
/// is `true` and both readings are returned in [MakaniLocation.candidates] (mainland first).
MakaniLocation decodeMakani(String raw) {
  final hits =
      decodeAllMakani(raw).where((c) => c.region != null).toList(growable: false);
  if (hits.isEmpty) {
    throw MakaniException(
      'No grid reading for "${formatMakani(raw)}" falls inside Dubai or Hatta.',
    );
  }
  final best = hits.first;
  return MakaniLocation(
    makani: best.makani,
    lat: best.lat,
    lon: best.lon,
    square: best.square,
    mgrs: best.mgrs,
    easting: best.easting,
    northing: best.northing,
    region: best.region!,
    ambiguous: hits.length > 1,
    candidates: hits,
  );
}

/// Returns `true` if [raw] is a valid 10-digit Makani code with a reading in Dubai or Hatta.
bool isValidMakani(String raw) {
  try {
    return decodeAllMakani(raw).any((c) => c.region != null);
  } on MakaniException {
    return false;
  }
}

/// Parse a 1 m MGRS Zone 40R string (e.g. `"40R CN 26036 71492"`) into coordinates and Makani.
MgrsLocation fromMgrs(String raw) {
  final s = westernDigits(raw).replaceAll(RegExp(r'\s+'), '').toUpperCase();
  final m = RegExp(r'^40R([A-H])([A-V])(\d{5})(\d{5})$').firstMatch(s);
  if (m == null) {
    throw MakaniException(
      'Expected a 1 m MGRS reference in zone 40R, e.g. "40R CN 26036 71492".',
    );
  }
  final col = _colLetters.indexOf(m.group(1)!) + 1;
  final rowIdx = _rowLetters.indexOf(m.group(2)!);
  if (col <= 0 || rowIdx < 0) {
    throw const MakaniException('Invalid MGRS 100 km square letters.');
  }
  final ed = int.parse(m.group(3)!);
  final nd = int.parse(m.group(4)!);
  for (var row = 26; row < 36; row++) {
    if ((row + _rowOffset) % 20 == rowIdx) {
      final c = _buildCandidate(ed, nd, col, row);
      if (c.lat >= 24.0 && c.lat < 32.0) {
        return MgrsLocation(
          lat: c.lat,
          lon: c.lon,
          makani: '${_pad5(ed)} ${_pad5(nd)}',
        );
      }
    }
  }
  throw MakaniException('Square ${m.group(1)}${m.group(2)} is not in latitude band R.');
}

/// Official makani.ae map lookup URL.
String makaniUrl(String raw) =>
    'https://www.makani.ae/q?l=E&m=${formatMakani(raw).replaceAll(' ', '%20')}';

/// Taza Dubai map deep-link for a Makani number.
String tazaUrl(String raw, {int zoom = 16}) {
  final d = decodeMakani(raw);
  return tazaUrlFromCoords(d.lat, d.lon, zoom: zoom);
}

/// Taza Dubai map deep-link for WGS 84 coordinates.
String tazaUrlFromCoords(double lat, double lon, {int zoom = 16}) =>
    'https://taza.ae/map/#@${lat.toStringAsFixed(5)},${lon.toStringAsFixed(5)},${zoom}z';
