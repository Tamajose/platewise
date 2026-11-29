/// Converts typed Bangla digits to ASCII for parsing, keeping punctuation.
String toAsciiDigits(String text) => text.replaceAllMapped(
  RegExp('[০-৯]'),
  (match) => (match.group(0)!.codeUnitAt(0) - 0x09E6).toString(),
);
