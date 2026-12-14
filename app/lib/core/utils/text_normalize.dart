/// Texto para comparar en búsquedas: minúsculas y sin tildes («Málaga» encuentra «malaga»).
String normalizeText(String s) {
  const from = 'áéíóúüàèìòùâêîôûäëïöç';
  const to = 'aeiouuaeiouaeiouaeioc';
  final lower = s.toLowerCase();
  final out = StringBuffer();
  for (final r in lower.runes) {
    final ch = String.fromCharCode(r);
    final i = from.indexOf(ch);
    out.write(i < 0 ? ch : to[i]);
  }
  return out.toString();
}
