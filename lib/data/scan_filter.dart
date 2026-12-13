/// Filtros disponibles al editar una página. Vive en su propio archivo (sin
/// dependencias de OpenCV ni de Flutter) para que los datos guardados puedan
/// referirse a él.
enum ScanFilter {
  original('Original'),
  enhanced('Mejorado'),
  noShadows('Sin sombras'),
  sharp('Nítido'),
  gray('Grises'),
  blackWhite('Blanco y negro');

  const ScanFilter(this.label);

  final String label;
}