/// Parses a typed number, accepting a comma as the decimal separator
/// ("72,5"). Returns null for anything that isn't a finite number, and for
/// "1,000", which would otherwise silently become 1.
double? parseDecimal(String text) {
  final trimmed = text.trim();
  if (_groupedThousands.hasMatch(trimmed)) return null;
  final value = double.tryParse(trimmed.replaceAll(',', '.'));
  return value != null && value.isFinite ? value : null;
}

final _groupedThousands = RegExp(r'^[-+]?[1-9]\d{0,2},\d{3}$');

/// Formats a number with up to [digits] decimals and no trailing zeros:
/// 30.0 → "30", 1.5 → "1.5".
String formatDecimal(num value, {int digits = 1}) {
  final text = value.toStringAsFixed(digits);
  return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
}
