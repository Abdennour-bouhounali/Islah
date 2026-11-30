import 'package:flutter_test/flutter_test.dart';
import 'package:islah/core/data/communes.dart';

void main() {
  test('wilaya 16 has 58 communes (57 + El Hamiz) and wilaya 35 has 32', () {
    expect(communes[16]!.length, 58);
    expect(communes[35]!.length, 32);
  });

  test(
    'communeName returns the Arabic name for ar and the French one otherwise',
    () {
      expect(communeName(16, 'Hydra', 'ar'), 'حيدرة');
      expect(communeName(16, 'Hydra', 'fr'), 'Hydra');
      expect(communeName(35, 'Boumerdès', 'ar'), 'بومرداس');
    },
  );

  test('communeName falls back to the given French name when unknown', () {
    expect(communeName(16, 'Nowhere', 'ar'), 'Nowhere');
    expect(communeName(99, 'Hydra', 'ar'), 'Hydra');
  });
}
