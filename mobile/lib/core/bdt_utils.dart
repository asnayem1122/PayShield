final RegExp _bdtRegex = RegExp(r'^\d+(\.\d{1,2})?$');

/// Validates a BDT monetary string without using floating-point math.
/// Returns null if valid, or a user-facing error message if invalid.
String? validateBdtAmount(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return 'Enter a BDT amount (e.g. 49000.00).';
  }
  final trimmed = raw.trim();
  if (!_bdtRegex.hasMatch(trimmed)) {
    return 'Use a positive number with at most 2 decimal places.';
  }
  final parts = trimmed.split('.');
  final whole = BigInt.parse(parts[0]);
  final frac = parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0;
  if (whole == BigInt.zero && frac == 0) {
    return 'Amount must be greater than 0.00 BDT.';
  }
  return null;
}

/// Normalizes a valid BDT string to canonical 2 decimal places (e.g. "49000" -> "49000.00").
String normalizeBdt2dp(String raw) {
  final trimmed = raw.trim();
  final parts = trimmed.split('.');
  final whole = BigInt.parse(parts[0]).toString();
  final frac = parts.length == 2 ? parts[1].padRight(2, '0') : '00';
  return '$whole.$frac';
}

/// Pure string/int BDT formatter (zero `double` parsing): "49000.00" -> "BDT 49,000.00".
String formatBdt(String raw) {
  final trimmed = raw.trim();
  if (!_bdtRegex.hasMatch(trimmed)) {
    return 'BDT $trimmed';
  }
  final normalized = normalizeBdt2dp(trimmed);
  final parts = normalized.split('.');
  final whole = parts[0];
  final frac = parts[1];

  final buf = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    final posFromRight = whole.length - i;
    if (i > 0 && posFromRight % 3 == 0) {
      buf.write(',');
    }
    buf.write(whole[i]);
  }
  return 'BDT ${buf.toString()}.$frac';
}

/// Returns the current wall-clock DateTime in Asia/Dhaka (UTC+06:00).
DateTime nowInDhaka({DateTime? utcNow}) {
  final baseUtc = (utcNow ?? DateTime.now().toUtc());
  return baseUtc.add(const Duration(hours: 6));
}

String _two(int v) => v.toString().padLeft(2, '0');

/// Formats a Dhaka wall-clock DateTime with explicit +06:00 offset.
String formatDhakaIso(DateTime dhakaWallClock) {
  return '${dhakaWallClock.year.toString().padLeft(4, '0')}-'
      '${_two(dhakaWallClock.month)}-'
      '${_two(dhakaWallClock.day)}T'
      '${_two(dhakaWallClock.hour)}:'
      '${_two(dhakaWallClock.minute)}:'
      '${_two(dhakaWallClock.second)}+06:00';
}

/// Computes the most recent past 03:15:00+06:00 timestamp so presets never
/// trigger the backend's 5-minute future-timestamp guard.
String mostRecentPastOffHoursDhaka({DateTime? nowDhaka}) {
  final dhaka = nowDhaka ?? nowInDhaka();
  final today0315 = DateTime.utc(dhaka.year, dhaka.month, dhaka.day, 3, 15, 0);
  final dhakaComparable = DateTime.utc(
    dhaka.year,
    dhaka.month,
    dhaka.day,
    dhaka.hour,
    dhaka.minute,
    dhaka.second,
  );
  final target = dhakaComparable.isBefore(today0315)
      ? today0315.subtract(const Duration(days: 1))
      : today0315;
  return formatDhakaIso(target);
}
