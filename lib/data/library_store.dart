import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'formatting.dart';
import 'models.dart';

/// Biblioteca de escaneos guardada en disco: una carpeta por documento con un
/// `doc.json` y las imágenes de sus páginas. No depende de Flutter.
///
/// Los cambios en memoria (reordenar, quitar, renombrar) son inmediatos para
/// que la interfaz responda al instante; el guardado en disco va en una cola,
/// una operación tras otra, y siempre escribe el estado más reciente.
class LibraryStore {
  LibraryStore(this.rootPath);

  /// Carpeta que contiene un subdirectorio por documento.
  final String rootPath;

  /// Se llama cada vez que cambia algo visible.
  void Function()? onChanged;

  final List<ScanDocument> _documents = [];
  Future<void> _tail = Future<void>.value();
  int _lastStamp = 0;

  List<ScanDocument> get documents => List.unmodifiable(_documents);

  ScanDocument? byId(String? id) {
    if (id == null) return null;
    for (final d in _documents) {
      if (d.id == id) return d;
    }
    return null;
  }

  ScanDocument _require(String id) {
    final doc = byId(id);
    if (doc == null) throw StateError('No existe el documento $id.');
    return doc;
  }

  void _notify() => onChanged?.call();

  /// Identificador único y creciente, corto y seguro para nombres de archivo.
  String _newId() {
    var t = DateTime.now().microsecondsSinceEpoch;
    if (t <= _lastStamp) t = _lastStamp + 1;
    _lastStamp = t;
    return t.toRadixString(36);
  }

  /// Ejecuta las operaciones de disco de a una, en orden.
  Future<T> _locked<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    return completer.future;
  }

  // ---------------------------------------------------------------- lectura

  /// Lee todos los documentos. Los que estén dañados se omiten, y las páginas
  /// cuya imagen ya no existe se descartan.
  Future<void> load() async {
    _documents.clear();
    final root = Directory(rootPath);
    if (!await root.exists()) {
      await root.create(recursive: true);
      _notify();
      return;
    }
    await for (final entity in root.list()) {
      if (entity is! Directory) continue;
      final doc = await _readDocument(entity);
      if (doc == null) continue;
      _documents.add(doc);
      await _cleanOrphans(doc);
    }
    _notify();
  }

  Future<ScanDocument?> _readDocument(Directory dir) async {
    final file = File('${dir.path}/doc.json');
    try {
      if (!await file.exists()) return null;
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final id = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
      final doc = ScanDocument.fromJson(json, id: id, dir: dir.path);
      doc.pages.removeWhere((p) => !File(doc.imagePath(p)).existsSync());
      return doc;
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  /// Borra los archivos de la carpeta que ninguna página usa (restos de
  /// guardados interrumpidos o de páginas eliminadas).
  Future<void> _cleanOrphans(ScanDocument doc) async {
    final used = <String>{
      'doc.json',
      for (final p in doc.pages) ...[p.imageFile, p.sourceFile],
    };
    try {
      await for (final e in Directory(doc.dir).list()) {
        if (e is! File) continue;
        final name = e.uri.pathSegments.last;
        if (!used.contains(name)) await _tryDelete(e.path);
      }
    } on FileSystemException {
      // Si no se puede limpiar, se deja para la próxima vez.
    }
  }

  // ------------------------------------------------------------- documentos

  Future<ScanDocument> createDocument({String? name}) => _locked(() async {
        final now = DateTime.now();
        final id = _newId();
        final dir = '$rootPath/$id';
        await Directory(dir).create(recursive: true);
        final doc = ScanDocument(
          id: id,
          name: name ?? defaultDocumentName(now),
          createdAt: now,
          updatedAt: now,
          dir: dir,
        );
        _documents.add(doc);
        await _save(doc);
        _notify();
        return doc;
      });

  void renameDocument(String docId, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final doc = _require(docId);
    doc.name = trimmed;
    doc.updatedAt = DateTime.now();
    _notify();
    _scheduleSave(doc);
  }

  Future<void> deleteDocument(String docId) {
    final doc = byId(docId);
    if (doc == null) return Future.value();
    _documents.remove(doc);
    _notify();
    return _locked(() async {
      try {
        await Directory(doc.dir).delete(recursive: true);
      } on FileSystemException {
        // Ya no existía.
      }
    });
  }

  // ---------------------------------------------------------------- páginas

  /// Guarda una página nueva al final del documento, moviendo sus archivos
  /// temporales a la carpeta del documento.
  Future<ScanPage> addPage(String docId, ScannedPage scanned) => _locked(() async {
        final doc = _require(docId);
        final pageId = _newId();
        final sourceFile = await _adoptSource(doc, pageId, scanned.sourcePath);
        final imageFile = await _adoptFinal(doc, pageId, scanned.finalPath);
        final page = ScanPage(
          id: pageId,
          sourceFile: sourceFile,
          corners: scanned.corners,
          filter: scanned.filter,
          turns: scanned.turns,
          imageFile: imageFile,
        );
        doc.pages.add(page);
        doc.updatedAt = DateTime.now();
        _notify();
        await _save(doc);
        return page;
      });

  /// Reemplaza una página tras volver a editarla. La imagen nueva recibe un
  /// nombre distinto para que la interfaz no siga mostrando la anterior.
  Future<void> replacePage(String docId, String pageId, ScannedPage scanned) =>
      _locked(() async {
        final doc = byId(docId);
        if (doc == null) return;
        final before = doc.pages.indexWhere((p) => p.id == pageId);
        if (before < 0) return;
        final old = doc.pages[before];

        final sourceFile = await _adoptSource(doc, pageId, scanned.sourcePath);
        final imageFile = await _adoptFinal(doc, pageId, scanned.finalPath);

        // La página pudo borrarse mientras se movían los archivos.
        final index = doc.pages.indexWhere((p) => p.id == pageId);
        if (index < 0) {
          await _tryDelete(doc.pathOf(imageFile));
          if (sourceFile != old.sourceFile) await _tryDelete(doc.pathOf(sourceFile));
          return;
        }

        doc.pages[index] = ScanPage(
          id: pageId,
          sourceFile: sourceFile,
          corners: scanned.corners,
          filter: scanned.filter,
          turns: scanned.turns,
          imageFile: imageFile,
        );
        doc.updatedAt = DateTime.now();
        _notify();
        await _save(doc);

        if (old.imageFile != imageFile) await _tryDelete(doc.pathOf(old.imageFile));
        if (old.sourceFile != sourceFile) await _tryDelete(doc.pathOf(old.sourceFile));
      });

  /// Cambia el orden. [newIndex] ya debe estar ajustado (el que resulta de
  /// quitar la página de su sitio anterior).
  void reorderPages(String docId, int oldIndex, int newIndex) {
    final doc = _require(docId);
    final page = doc.pages.removeAt(oldIndex);
    doc.pages.insert(newIndex, page);
    doc.updatedAt = DateTime.now();
    _notify();
    _scheduleSave(doc);
  }

  /// Quita la página del documento pero conserva sus archivos, para poder
  /// deshacer. Si no se deshace, llamar a [deletePageFiles].
  ScanPage removePageAt(String docId, int index) {
    final doc = _require(docId);
    final page = doc.pages.removeAt(index);
    doc.updatedAt = DateTime.now();
    _notify();
    _scheduleSave(doc);
    return page;
  }

  void restorePage(String docId, int index, ScanPage page) {
    final doc = byId(docId);
    if (doc == null) return;
    doc.pages.insert(math.min(index, doc.pages.length), page);
    doc.updatedAt = DateTime.now();
    _notify();
    _scheduleSave(doc);
  }

  /// Borra los archivos de una página ya quitada, salvo que otra página (por
  /// ejemplo, la misma restaurada) los siga usando.
  Future<void> deletePageFiles(String docId, ScanPage page) => _locked(() async {
        final doc = byId(docId);
        final dir = doc?.dir ?? '$rootPath/$docId';
        final inUse = <String>{
          if (doc != null)
            for (final p in doc.pages) ...[p.imageFile, p.sourceFile],
        };
        for (final file in {page.imageFile, page.sourceFile}) {
          if (!inUse.contains(file)) await _tryDelete('$dir/$file');
        }
      });

  // ------ archivos

  /// Guarda doc.json de forma atómica: se escribe en un archivo temporal y se
  /// renombra, así un corte a mitad no deja el documento a medias.
  Future<void> _save(ScanDocument doc) async {
    final tmp = File('${doc.dir}/doc.json.tmp');
    await tmp.writeAsString(
      const JsonEncoder.withIndent('  ').convert(doc.toJson()),
      flush: true,
    );
    await tmp.rename('${doc.dir}/doc.json');
  }

  Future<void> _scheduleSave(ScanDocument doc) =>
      _locked(() => _save(doc)).catchError((Object _) {});

  /// Devuelve el nombre (relativo) del archivo de origen dentro del documento.
  /// Si ya está en la carpeta del documento no se mueve.
  Future<String> _adoptSource(ScanDocument doc, String pageId, String path) async {
    final prefix = '${doc.dir}/';
    if (path.startsWith(prefix)) return path.substring(prefix.length);
    final name = '${pageId}_s${_newId()}.jpg';
    await _moveFile(path, doc.pathOf(name));
    return name;
  }

  Future<String> _adoptFinal(ScanDocument doc, String pageId, String path) async {
    final name = '${pageId}_i${_newId()}.jpg';
    await _moveFile(path, doc.pathOf(name));
    return name;
  }

  Future<void> _moveFile(String from, String to) async {
    final src = File(from);
    if (!await src.exists()) {
      throw FileSystemException('El archivo no existe', from);
    }
    try {
      await src.rename(to);
    } on FileSystemException {
      // Entre sistemas de archivos distintos rename falla: se copia y se borra.
      await src.copy(to);
      await src.delete();
    }
  }

  Future<void> _tryDelete(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // Si ya no existe no hay nada que hacer.
    }
  }
}