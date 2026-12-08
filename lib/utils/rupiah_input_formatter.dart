import 'package:flutter/services.dart';

/// Memformat angka input secara otomatis dengan pemisah ribuan titik Indonesia
/// (contoh: 2500000 -> 2.500.000) agar petani tidak salah mengetik angka nol.
class RupiahInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(text: '');
    }

    final formatted = formatDigits(digits);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  static String formatDigits(String digits) {
    final clean = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final buf = StringBuffer();
    for (var i = 0; i < clean.length; i++) {
      final posFromEnd = clean.length - i;
      buf.write(clean[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) {
        buf.write('.');
      }
    }
    return buf.toString();
  }

  static String formatInitial(double? amount) {
    if (amount == null || amount <= 0) return '';
    return formatDigits(amount.round().toString());
  }

  static double parse(String text) {
    final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    return double.tryParse(digits) ?? 0;
  }
}
