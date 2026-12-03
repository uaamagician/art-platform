import 'package:flutter/services.dart';

class IntegerAmountInputFormatter extends TextInputFormatter {
  final bool disallowLeadingZero;

  const IntegerAmountInputFormatter({this.disallowLeadingZero = false});

  static final _wholeNumber = RegExp(r'^\d*$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!_wholeNumber.hasMatch(newValue.text)) return oldValue;
    if (disallowLeadingZero && newValue.text.startsWith('0')) return oldValue;
    return newValue;
  }
}
