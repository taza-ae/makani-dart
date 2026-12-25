import 'package:makani/makani.dart';
import 'package:test/test.dart';

void main() {
  test('Burj Khalifa reference vector', () {
    expect(encodeMakani(25.1972, 55.2744), equals('26132 87899'));
    final d = decodeMakani('26132 87899');
    expect(d.lat, closeTo(25.1972035, 2e-7));
    expect(d.lon, closeTo(55.2743971, 2e-7));
    expect(d.square, equals('CN'));
    expect(d.mgrs, equals('40R CN 26132 87899'));
    expect(d.region, equals('dubai'));
    expect(d.ambiguous, isFalse);
    expect(d.candidates, hasLength(1));
  });

  test('Dubai Municipality official manual samples', () {
    expect(
      encodeMakani(25.2646373680001, 55.3121682890001),
      equals('30032 95320'),
    );
    expect(
      encodeMakani(25.2647474540001, 55.3115426040001),
      equals('29969 95333'),
    );
    final d = decodeMakani('30032 95320');
    expect(d.lat, closeTo(25.2646384, 2e-7));
    expect(d.lon, closeTo(55.3121655, 2e-7));
  });

  test('Hatta ~100 km collision returns both candidates', () {
    for (final code in ['11054 43089', '10000 45000']) {
      final d = decodeMakani(code);
      expect(d.ambiguous, isTrue);
      expect(d.candidates, hasLength(2));
      expect(d.candidates[0].region, equals('dubai'));
      expect(d.candidates[0].square, equals('CN'));
      expect(d.candidates[1].region, equals('hatta'));
      expect(d.candidates[1].square, equals('DN'));
    }

    final hatta = fromMgrs('40R DN 11054 43089');
    expect(hatta.lat, closeTo(24.8000013, 2e-7));
    expect(hatta.lon, closeTo(56.1200003, 2e-7));
    expect(hatta.makani, equals('11054 43089'));
  });

  test('BN square, Arabic-Indic digits, and prefixes', () {
    final bn = decodeMakani('98450 69209');
    expect(bn.square, equals('BN'));
    expect(bn.ambiguous, isFalse);

    expect(formatMakani('Makani No. ٢٦٠٣٦ ٧١٤٩٢'), equals('26036 71492'));
    expect(formatMakani('مكاني 26036-71492'), equals('26036 71492'));
    final d = decodeMakani('٢٦٠٣٦ ٧١٤٩٢');
    expect(d.lat, closeTo(25.0490892, 2e-7));
    expect(d.lon, closeTo(55.2755254, 2e-7));
  });

  test('Outside Dubai and invalid formats', () {
    expect(isValidMakani('50000 20000'), isFalse);
    expect(isValidMakani('abcde fghij'), isFalse);
    expect(isValidMakani('abc 26036 71492'), isFalse);
    expect(inDubai(25.1972, 55.2744), isTrue);
    expect(inDubai(24.4539, 54.3773), isFalse);
    expect(() => decodeMakani('50000 20000'), throwsA(isA<MakaniException>()));
  });

  test('MGRS and URL helpers', () {
    expect(toMgrsFromCoords(25.1972, 55.2744), equals('40R CN 26132 87899'));
    expect(
      makaniUrl('26036 71492'),
      equals('https://www.makani.ae/q?l=E&m=26036%2071492'),
    );
    expect(
      tazaUrl('26036 71492'),
      equals('https://taza.ae/map/#@25.04909,55.27553,16z'),
    );
  });
}
