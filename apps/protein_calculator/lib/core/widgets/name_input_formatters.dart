import 'package:flutter/services.dart';
import 'package:food_data/product_name.dart';

/// Formatters of a name field: no control characters, which pasted text may
/// hold and no one sees, and at most [maxNameLength] characters.
List<TextInputFormatter> nameInputFormatters() => [
  FilteringTextInputFormatter.deny(RegExp(r'[\u0000-\u001F\u007F]')),
  LengthLimitingTextInputFormatter(maxNameLength),
];
