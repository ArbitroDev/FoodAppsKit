import 'package:flutter_test/flutter_test.dart';
import 'package:food_data/product_name.dart';
import 'package:protein_calculator/core/widgets/name_input_formatters.dart';

void main() {
  String type(String text) {
    var value = TextEditingValue(text: text);
    for (final formatter in nameInputFormatters()) {
      value = formatter.formatEditUpdate(TextEditingValue.empty, value);
    }
    return value.text;
  }

  test('drops control characters', () {
    expect(type('\u0001Créatine'), 'Créatine');
    expect(type('Whey\u007F vanille\u0009'), 'Whey vanille');
  });

  test('keeps a name to its length', () {
    expect(type('Œufs brouillés'), 'Œufs brouillés');
    expect(type('a' * (maxNameLength + 5)), hasLength(maxNameLength));
  });
}
