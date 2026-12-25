// The test cases of the JavaScript and Python library (https://github.com/taza-ae/makani),
// copied to test/data/vectors.json. Expected values come from PROJ, not from this package.
import 'dart:convert';
import 'dart:io';

import 'package:makani/makani.dart';
import 'package:test/test.dart';

void main() {
  final v = jsonDecode(File('test/data/vectors.json').readAsStringSync())
      as Map<String, dynamic>;
  final tol = (v['tolerance_deg'] as num).toDouble();

  test('shared encode vectors', () {
    final rows = v['encode'] as List<dynamic>;
    expect(rows.length, greaterThanOrEqualTo(300));
    for (final c in rows) {
      final lat = (c['lat'] as num).toDouble();
      final lon = (c['lon'] as num).toDouble();
      expect(encodeMakani(lat, lon), equals(c['makani']), reason: '$c');
      expect(toMgrsFromCoords(lat, lon), equals(c['mgrs']), reason: '$c');
    }
  });

  test('shared decode vectors', () {
    final rows = v['decode'] as List<dynamic>;
    expect(rows.length, greaterThanOrEqualTo(300));
    for (final c in rows) {
      final lat = (c['lat'] as num).toDouble();
      final lon = (c['lon'] as num).toDouble();
      final d = decodeMakani(c['makani'] as String);
      final pos = d.candidates.indexWhere(
        (x) => (x.lat - lat).abs() <= tol && (x.lon - lon).abs() <= tol,
      );
      expect(pos, isNot(equals(-1)), reason: 'no reading matches $c');
      expect(d.candidates[pos].square, equals(c['square']), reason: '$c');
      if (c['hatta'] == true) {
        expect(d.candidates[pos].region, equals('hatta'), reason: '$c');
      } else {
        expect(pos, equals(0), reason: '$c');
      }
    }
  });

  test('shared ambiguous and outside vectors', () {
    for (final c in v['decode_ambiguous'] as List<dynamic>) {
      final d = decodeMakani(c['makani'] as String);
      expect(d.ambiguous, isTrue, reason: '$c');
      expect(
        d.candidates.map((x) => x.square).toList(),
        equals(c['squares']),
        reason: '$c',
      );
    }
    for (final mk in v['decode_outside'] as List<dynamic>) {
      expect(isValidMakani(mk as String), isFalse, reason: mk);
      expect(() => decodeMakani(mk), throwsA(isA<MakaniException>()));
    }
  });

  test('shared parse and link vectors', () {
    for (final c in v['parse'] as List<dynamic>) {
      final input = c['in'] as String;
      if (c['out'] == null) {
        expect(() => formatMakani(input), throwsA(isA<MakaniException>()),
            reason: '$c');
        expect(isValidMakani(input), isFalse, reason: '$c');
      } else {
        expect(formatMakani(input), equals(c['out']), reason: '$c');
      }
    }
    for (final c in v['mgrs'] as List<dynamic>) {
      expect(fromMgrs(c['in'] as String).makani, equals(c['makani']));
    }
    for (final c in v['urls'] as List<dynamic>) {
      expect(makaniUrl(c['makani'] as String), equals(c['makani_url']));
    }
    for (final c in v['taza_url'] as List<dynamic>) {
      final lat = (c['lat'] as num).toDouble();
      final lon = (c['lon'] as num).toDouble();
      expect(tazaUrlFromCoords(lat, lon), equals(c['out']));
    }
  });

  test('outside zone 40R throws', () {
    for (final p in [
      [25.2, 53.9],
      [23.9, 55.3],
      [51.5, -0.1],
    ]) {
      expect(() => encodeMakani(p[0], p[1]), throwsA(isA<MakaniException>()));
    }
  });
}
