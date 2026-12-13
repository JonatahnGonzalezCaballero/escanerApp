const _months = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// 4 dic 2026
String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// 09:05
String formatTime(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

/// Nombre con el que nace un documento: "Escaneo 4 dic 09:05".
String defaultDocumentName(DateTime d) =>
    'Escaneo ${d.day} ${_months[d.month - 1]} ${formatTime(d)}';

String pagesLabel(int n) => n == 1 ? '1 página' : '$n páginas';