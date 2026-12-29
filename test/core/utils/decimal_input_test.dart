import 'package:fitness_app/core/utils/decimal_input.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseDecimal', () {
    const cases = <String, double?>{
      '100': 100,
      '0': 0,
      '30.0': 30,
      '1.5': 1.5,
      '-2.5': -2.5,
      '72,5': 72.5,
      ' 72,5 ': 72.5,
      '': null,
      '   ': null,
      'NaN': null,
      'Infinity': null,
      '-Infinity': null,
      '1e999': null,
      'abc': null,
      '1,2,3': null,
      '1,234.5': null,
    };
    cases.forEach((text, expected) {
      test('"$text" → $expected', () => expect(parseDecimal(text), expected));
    });

    // "1,000" is how a thousand is grouped in English, Hindi and Marathi.
    // Refusing it or reading 1000 are both safe; logging 1 g is not.
    test('"1,000" is not silently read as 1', () {
      expect(parseDecimal('1,000'), anyOf(isNull, 1000));
    });
  });

  group('formatDecimal', () {
    final cases = <(num, int), String>{
      (100, 1): '100',
      (100.0, 2): '100',
      (100, 0): '100',
      (0, 1): '0',
      (0.0, 2): '0',
      (30.0, 1): '30',
      (1.5, 1): '1.5',
      (1.5, 2): '1.5',
      (10.05, 2): '10.05',
      (0.25, 2): '0.25',
      (-1.5, 1): '-1.5',
      (-30.0, 1): '-30',
      (99.96, 1): '100',
    };
    cases.forEach((input, expected) {
      test('${input.$1} with ${input.$2} digits → $expected', () {
        expect(formatDecimal(input.$1, digits: input.$2), expected);
      });
    });
  });
}
