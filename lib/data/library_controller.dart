import 'package:flutter/foundation.dart';

import 'library_store.dart';
import 'models.dart';

/// Une el almacén en disco con la interfaz: avisa a las pantallas cuando algo
/// cambia y recuerda cuál es el documento en el que se está escaneando.
class LibraryController extends ChangeNotifier {
  LibraryController(this.store) {
    store.onChanged = notifyListeners;
  }

  final LibraryStore store;

  /// Documento al que se agregan las páginas nuevas en la pestaña Escanear.
  /// Vive solo en memoria: al abrir la app se empieza un documento nuevo (los
  /// anteriores siguen en la biblioteca).
  String? currentId;

  ScanDocument? get current => store.byId(currentId);

  /// Deja de usar el documento actual: la próxima página crea uno nuevo.
  void startNewDocument() {
    currentId = null;
    notifyListeners();
  }

  /// Devuelve el documento actual, o crea uno si todavía no hay.
  Future<ScanDocument> ensureCurrent() async {
    final existing = current;
    if (existing != null) return existing;
    final created = await store.createDocument();
    currentId = created.id;
    notifyListeners();
    return created;
  }

  @override
  void dispose() {
    store.onChanged = null;
    super.dispose();
  }
}