/// `1234567890` menjadi `•••• 7890`. Nilai pendek (4 karakter atau kurang)
/// disamarkan penuh supaya tidak terbaca utuh.
String maskValue(String value) {
  final v = value.trim();
  if (v.isEmpty) return '';
  if (v.length <= 4) return '••••';
  return '•••• ${v.substring(v.length - 4)}';
}
