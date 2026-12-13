import 'scan_filter.dart';

/// Resultado del flujo cámara → recorte → edición. Todavía son archivos
/// temporales: la biblioteca los adopta (los mueve a su carpeta) al guardar.
class ScannedPage {
  const ScannedPage({
    required this.sourcePath,
    required this.corners,
    required this.filter,
    required this.turns,
    required this.finalPath,
  });

  /// Foto de trabajo, sin recortar. Se conserva para poder volver a recortar.
  final String sourcePath;

  /// Esquinas del documento, normalizadas (0 a 1): 8 valores en el orden
  /// arriba-izquierda, arriba-derecha, abajo-derecha, abajo-izquierda (x, y).
  final List<double> corners;

  final ScanFilter filter;

  /// Giro aplicado, en cuartos de vuelta en sentido horario (0 a 3).
  final int turns;

  /// Imagen terminada: recortada, con filtro y girada.
  final String finalPath;
}

/// Una página ya guardada. Los archivos se nombran relativos a la carpeta del
/// documento, así los datos no dependen de la ruta absoluta de la app.
class ScanPage {
  const ScanPage({
    required this.id,
    required this.sourceFile,
    required this.corners,
    required this.filter,
    required this.turns,
    required this.imageFile,
  });

  final String id;
  final String sourceFile;
  final List<double> corners;
  final ScanFilter filter;
  final int turns;
  final String imageFile;

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': sourceFile,
        'corners': corners,
        'filter': filter.name,
        'turns': turns,
        'image': imageFile,
      };

  /// Lanza [FormatException] si los datos no tienen la forma esperada.
  factory ScanPage.fromJson(Map<String, dynamic> json) {
    try {
      final corners = [
        for (final v in json['corners'] as List) (v as num).toDouble(),
      ];
      if (corners.length != 8) {
        throw const FormatException('Una página debe tener 8 valores de esquinas.');
      }
      return ScanPage(
        id: json['id'] as String,
        sourceFile: json['source'] as String,
        corners: corners,
        filter: ScanFilter.values.asNameMap()[json['filter']] ?? ScanFilter.original,
        turns: ((json['turns'] as num?)?.toInt() ?? 0).clamp(0, 3),
        imageFile: json['image'] as String,
      );
    } on TypeError {
      throw const FormatException('Datos de página con tipos inesperados.');
    }
  }
}

/// Un documento: varias páginas con nombre y fechas.
class ScanDocument {
  ScanDocument({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    required this.dir,
    List<ScanPage>? pages,
  }) : pages = pages ?? [];

  final String id;
  String name;
  final DateTime createdAt;

  /// Última modificación (páginas, orden o nombre).
  DateTime updatedAt;

  /// Carpeta del documento en el almacenamiento de la app.
  final String dir;

  final List<ScanPage> pages;

  String pathOf(String file) => '$dir/$file';
  String imagePath(ScanPage page) => pathOf(page.imageFile);
  String sourcePath(ScanPage page) => pathOf(page.sourceFile);

  /// Imagen de portada: la primera página.
  String? get coverPath => pages.isEmpty ? null : imagePath(pages.first);

  Map<String, dynamic> toJson() => {
        'version': 1,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'pages': [for (final p in pages) p.toJson()],
      };

  /// Lanza [FormatException] si los datos no tienen la forma esperada.
  factory ScanDocument.fromJson(
    Map<String, dynamic> json, {
    required String id,
    required String dir,
  }) {
    try {
      return ScanDocument(
        id: id,
        name: json['name'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        dir: dir,
        pages: [
          for (final p in json['pages'] as List)
            ScanPage.fromJson(p as Map<String, dynamic>),
        ],
      );
    } on TypeError {
      throw const FormatException('Datos de documento con tipos inesperados.');
    }
  }
}