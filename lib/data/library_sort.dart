import 'models.dart';

enum SortKey {
  date('Fecha'),
  name('Nombre'),
  pages('Páginas');

  const SortKey(this.label);

  final String label;

  /// Sentido con el que conviene empezar al elegir este criterio.
  bool get defaultAscending => this == SortKey.name;

  String describe({required bool ascending}) => switch (this) {
        SortKey.date => ascending ? 'más antiguos primero' : 'más recientes primero',
        SortKey.name => ascending ? 'de la A a la Z' : 'de la Z a la A',
        SortKey.pages => ascending ? 'menos páginas primero' : 'más páginas primero',
      };
}

/// Ordena los documentos. Los empates se resuelven siempre igual (más reciente
/// primero) para que el orden sea estable.
List<ScanDocument> sortDocuments(
  Iterable<ScanDocument> docs,
  SortKey key, {
  required bool ascending,
}) {
  int primary(ScanDocument a, ScanDocument b) => switch (key) {
        SortKey.date => a.updatedAt.compareTo(b.updatedAt),
        SortKey.name => compareNatural(normalizeName(a.name), normalizeName(b.name)),
        SortKey.pages => a.pages.length.compareTo(b.pages.length),
      };

  final list = docs.toList();
  list.sort((a, b) {
    final c = primary(a, b);
    if (c != 0) return ascending ? c : -c;
    final t = b.updatedAt.compareTo(a.updatedAt);
    if (t != 0) return t;
    return a.id.compareTo(b.id);
  });
  return list;
}

const _fold = {
  'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a',
  'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
  'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
  'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o',
  'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
  // La ñ va después de la n y antes de la o: "{" va después de "z" en ASCII.
  'ñ': 'n{',
};

/// Minúsculas y sin tildes, para que "Árbol" no quede después de "Zapato".
String normalizeName(String s) {
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    b.write(_fold[c] ?? c);
  }
  return b.toString();
}

/// Orden "natural": "Factura 2" va antes que "Factura 10".
int compareNatural(String a, String b) {
  final pa = _chunks(a);
  final pb = _chunks(b);
  for (var i = 0; i < pa.length && i < pb.length; i++) {
    final x = pa[i];
    final y = pb[i];
    final xn = int.tryParse(x);
    final yn = int.tryParse(y);
    final c = (xn != null && yn != null) ? xn.compareTo(yn) : x.compareTo(y);
    if (c != 0) return c;
  }
  return pa.length.compareTo(pb.length);
}

List<String> _chunks(String s) =>
    [for (final m in RegExp(r'\d+|\D+').allMatches(s)) m.group(0)!];