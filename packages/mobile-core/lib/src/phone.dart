/// Turns the ways people write a Sri Lankan mobile number, such as 077 123 4567, into +94771234567.
String? parseMobileNumber(String text) {
  final match = RegExp(r'^(?:\+94|0094|94|0)?(7\d{8})$').firstMatch(text.replaceAll(RegExp(r'[\s()-]'), ''));
  return match == null ? null : '+94${match[1]}';
}
