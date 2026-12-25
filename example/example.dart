import 'package:makani/makani.dart';

void main() {
  final code = encodeMakani(25.1972, 55.2744);
  print('Burj Khalifa Makani: $code');

  final loc = decodeMakani('30032 95320');
  print('Decoded: ${loc.lat}, ${loc.lon} (${loc.mgrs})');

  final ambig = decodeMakani('11054 43089');
  print('Ambiguous: ${ambig.ambiguous} (${ambig.candidates.length} readings)');
}
