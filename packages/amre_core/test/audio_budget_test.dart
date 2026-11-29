// SPDX-License-Identifier: Apache-2.0
import 'package:amre_core/audio_budget.dart';
import 'package:test/test.dart';

void main() {
  test('protects immediately and delays upgrades until stable', () {
    final b = AudioBudget();
    expect(b.choose(24000, Duration.zero), 24000);
    expect(b.choose(12000, const Duration(milliseconds: 1)), 12000);
    expect(b.choose(24000, const Duration(seconds: 1)), 12000);
    expect(b.choose(24000, const Duration(seconds: 3)), 24000);
  });
  test('alternating recommendations reset the recovery hold', () {
    final b = AudioBudget();
    b.choose(12000, Duration.zero);
    b.choose(24000, const Duration(seconds: 1));
    b.choose(12000, const Duration(seconds: 2));
    expect(b.choose(24000, const Duration(seconds: 3)), 12000);
    expect(b.choose(24000, const Duration(seconds: 4)), 12000);
    expect(b.choose(16000, const Duration(seconds: 5)), 12000);
    expect(b.choose(16000, const Duration(seconds: 7)), 16000);
  });
}
