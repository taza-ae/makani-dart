# makani (Dart & Flutter)

Zero-dependency Dart and Flutter package converting Dubai 10-digit Makani building entrance numbers to and from WGS 84 coordinates and MGRS Zone 40R strings completely offline.

- **Exact projection:** Krueger Transverse Mercator series to order `n^3` on WGS 84 (error < 1 mm in zone 40R).
- **Dubai & Hatta polygons:** detects ~100 km square collisions between mainland Dubai (`CN`) and Hatta (`DN`), setting `ambiguous: true` and returning both readings in `candidates`.
- **Arabic-Indic digits:** accepts `30032 95320`, `٣٠٠٣٢ ٩٥٣٢٠`, `Makani No. 26036-71492`, and `مكاني 26036 71492`.

## Usage

```dart
import 'package:makani/makani.dart';

void main() {
  final code = encodeMakani(25.1972, 55.2744); // "26132 87899"
  final place = decodeMakani('30032 95320');
  print('${place.lat}, ${place.lon} (${place.mgrs})');

  // Hatta ~100 km collision
  final hit = decodeMakani('11054 43089');
  print('Ambiguous: ${hit.ambiguous}, candidates: ${hit.candidates.length}');
}
```

## Open Data & Companion Packages

Maintained by **Taza** (`info@taza.ae`):

- [Taza Open Data Portal](https://taza.ae/open-data/)
- [Taza Dubai Property Map](https://taza.ae/)
- [Canonical Repository & Shared Test Vectors](https://github.com/taza-ae/makani)

## License

MIT — Copyright (c) 2026 Taza (<https://taza.ae/>).
