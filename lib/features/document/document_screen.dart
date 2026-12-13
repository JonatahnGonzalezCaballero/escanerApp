import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/formatting.dart';
import '../../data/library_controller.dart';
import '../../data/models.dart';
import '../capture/capture_screen.dart';
import '../crop/crop_screen.dart';
import '../crop/document_scanner.dart';
import '../edit/edit_screen.dart';
import '../export/export_screen.dart';
import '../library/dialogs.dart';

enum _PageAction { editCrop, editFilter, delete }

enum _DocAction { rename, delete }

/// Un documento y sus páginas: agregar, reordenar, eliminar, volver a editar y
/// exportar. Se usa en dos sitios:
///  - Pestaña Escanear ([docId] nulo): muestra el documento en el que se está
///    escaneando; la primera página que se agrega lo crea.
///  - Abierto desde Mis escaneos ([docId] dado): muestra ese documento.
/// Todo cambio se guarda en disco al instante.
class DocumentScreen extends StatefulWidget {
  const DocumentScreen({super.key, required this.controller, this.docId});

  final LibraryController controller;
  final String? docId;

  @override
  State<DocumentScreen> createState() => _DocumentScreenState();
}

class _DocumentScreenState extends State<DocumentScreen> {
  /// true mientras se guarda o se prepara algo que tarda un momento.
  bool _busy = false;

  LibraryController get _c => widget.controller;
  bool get _embedded => widget.docId == null;
  ScanDocument? get _doc => _embedded ? _c.current : _c.store.byId(widget.docId);

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Ejecuta [action] mostrando el indicador de espera y avisando si falla.
  Future<void> _guard(Future<void> Function() action, String errorPrefix) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      _toast('$errorPrefix: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ------------------------------------------------------------------ acciones

  Future<void> _addPage() async {
    final scanned = await Navigator.of(context).push<ScannedPage>(
      MaterialPageRoute(builder: (_) => const CaptureScreen()),
    );
    if (scanned == null || !mounted) return;
    await _guard(() async {
      final doc = _doc ?? await _c.ensureCurrent();
      await _c.store.addPage(doc.id, scanned);
    }, 'No se pudo guardar la página');
  }

  /// Vuelve a abrir el recorte con las esquinas guardadas y, después, la
  /// edición con el filtro y el giro guardados.
  Future<void> _editCrop(ScanDocument doc, ScanPage page) async {
    final scanned = await Navigator.of(context).push<ScannedPage>(
      MaterialPageRoute(
        builder: (_) => CropScreen(
          imagePath: doc.sourcePath(page),
          initialCorners: cornersFromFlat(page.corners),
          initialFilter: page.filter,
          initialTurns: page.turns,
        ),
      ),
    );
    if (scanned == null || !mounted) return;
    await _guard(
      () => _c.store.replacePage(doc.id, page.id, scanned),
      'No se pudieron guardar los cambios',
    );
  }

  /// Abre directamente la edición de filtro y giro, sin pasar por el recorte.
  Future<void> _editFilter(ScanDocument doc, ScanPage page) async {
    setState(() => _busy = true);
    final String cropped;
    try {
      cropped = await DocumentScanner.crop(
        doc.sourcePath(page),
        cornersFromFlat(page.corners),
      );
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      _toast('No se pudo abrir la página: $e');
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);

    final edit = await Navigator.of(context).push<EditResult>(
      MaterialPageRoute(
        builder: (_) => EditScreen(
          imagePath: cropped,
          initialFilter: page.filter,
          initialTurns: page.turns,
        ),
      ),
    );
    if (edit == null || !mounted) return;
    await _guard(
      () => _c.store.replacePage(
        doc.id,
        page.id,
        ScannedPage(
          sourcePath: doc.sourcePath(page),
          corners: page.corners,
          filter: edit.filter,
          turns: edit.turns,
          finalPath: edit.path,
        ),
      ),
      'No se pudieron guardar los cambios',
    );
  }

  void _reorder(ScanDocument doc, int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    _c.store.reorderPages(doc.id, oldIndex, newIndex);
  }

  /// Quita la página y ofrece deshacer. Sus archivos solo se borran cuando el
  /// aviso se cierra sin que se haya pulsado "Deshacer".
  void _removePage(ScanDocument doc, int index) {
    final messenger = ScaffoldMessenger.of(context);
    final store = _c.store;
    final page = store.removePageAt(doc.id, index);

    messenger.clearSnackBars();
    messenger
        .showSnackBar(
          SnackBar(
            content: const Text('Página eliminada'),
            action: SnackBarAction(
              label: 'Deshacer',
              onPressed: () => store.restorePage(doc.id, index, page),
            ),
          ),
        )
        .closed
        .then((reason) {
      if (reason != SnackBarClosedReason.action) {
        store.deletePageFiles(doc.id, page);
      }
    });
  }

  Future<void> _rename(ScanDocument doc) async {
    final name = await showRenameDialog(context, doc.name);
    if (name != null) _c.store.renameDocument(doc.id, name);
  }

  Future<void> _deleteDocument(ScanDocument doc) async {
    final ok = await confirmDelete(
      context,
      title: '¿Eliminar este escaneo?',
      message: 'Se borrarán el documento y todas sus páginas. No se puede deshacer.',
    );
    if (!ok || !mounted) return;
    if (_c.currentId == doc.id) _c.currentId = null;
    await _c.store.deleteDocument(doc.id);
    if (!_embedded && mounted) Navigator.of(context).pop();
  }

  /// Termina el documento actual (queda guardado) y empieza uno nuevo.
  void _newDocument(ScanDocument doc) {
    // Un documento sin páginas no vale la pena conservarlo.
    if (doc.pages.isEmpty) _c.store.deleteDocument(doc.id);
    _c.startNewDocument();
  }

  void _export(ScanDocument doc) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ExportScreen(
          pages: [for (final p in doc.pages) doc.imagePath(p)],
          initialName: doc.name,
        ),
      ),
    );
  }

  void _view(ScanDocument doc, int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _PageViewer(
          pages: [for (final p in doc.pages) doc.imagePath(p)],
          initialIndex: index,
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ interfaz

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final doc = _doc;
        return Stack(
          children: [
            Scaffold(
              appBar: _buildAppBar(doc),
              body: (doc == null || doc.pages.isEmpty)
                  ? _buildEmpty()
                  : _buildList(doc),
              floatingActionButton: FloatingActionButton.extended(
                onPressed: _busy ? null : _addPage,
                icon: const Icon(Icons.add_a_photo_outlined),
                label: Text(
                  (doc == null || doc.pages.isEmpty) ? 'Escanear' : 'Agregar página',
                ),
              ),
            ),
            if (_busy)
              const Positioned.fill(
                child: AbsorbPointer(
                  child: ColoredBox(
                    color: Color(0x66F5F4F0),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(ScanDocument? doc) {
    return AppBar(
      titleSpacing: 16,
      title: doc == null
          ? const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppLogo(size: 36),
                SizedBox(width: 10),
                Text('TuEscaner'),
              ],
            )
          : InkWell(
              onTap: () => _rename(doc),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(doc.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.edit_outlined, size: 18),
                  ],
                ),
              ),
            ),
      actions: [
        if (doc != null && doc.pages.isNotEmpty)
          IconButton(
            tooltip: 'Exportar',
            onPressed: () => _export(doc),
            icon: const Icon(Icons.ios_share),
          ),
        if (_embedded && doc != null)
          IconButton(
            tooltip: 'Documento nuevo',
            onPressed: () => _newDocument(doc),
            icon: const Icon(Icons.note_add_outlined),
          ),
        if (doc != null)
          PopupMenuButton<_DocAction>(
            tooltip: 'Más opciones',
            onSelected: (action) {
              switch (action) {
                case _DocAction.rename:
                  _rename(doc);
                case _DocAction.delete:
                  _deleteDocument(doc);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: _DocAction.rename, child: Text('Cambiar nombre')),
              PopupMenuItem(value: _DocAction.delete, child: Text('Eliminar escaneo')),
            ],
          ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildEmpty() {
    return Stack(
      children: [
        const Positioned.fill(child: ConfettiDots()),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(32, 16, 32, 96),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppLogo(size: 160),
                const SizedBox(height: 28),
                Text(
                  'Escanea tus',
                  style: AppText.serif(32, height: 1.2),
                  textAlign: TextAlign.center,
                ),
                SwashText('documentos', style: AppText.serif(32, height: 1.2)),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: Text(
                    'Toma una foto, recórtala y expórtala en PDF o imágenes. '
                    'Todo se procesa en tu teléfono, sin internet y se guarda '
                    'solo en Mis escaneos.',
                    textAlign: TextAlign.center,
                    style: AppText.body,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildList(ScanDocument doc) {
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      buildDefaultDragHandles: false,
      // Sin la sombra que Flutter pone por defecto al arrastrar: el diseño no
      // usa sombras.
      proxyDecorator: (child, index, animation) =>
          Material(type: MaterialType.transparency, child: child),
      header: Padding(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
        child: Text(
          _embedded
              ? '${pagesLabel(doc.pages.length)} · guardado en Mis escaneos'
              : '${pagesLabel(doc.pages.length)} · ${formatDate(doc.updatedAt)}',
          style: AppText.caption,
        ),
      ),
      itemCount: doc.pages.length,
      onReorder: (o, n) => _reorder(doc, o, n),
      itemBuilder: (context, i) {
        final page = doc.pages[i];
        return Padding(
          key: ValueKey(page.id),
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _view(doc, i),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    _Thumbnail(path: doc.imagePath(page)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Página ${i + 1}', style: AppText.label),
                          Text(page.filter.label, style: AppText.caption),
                        ],
                      ),
                    ),
                    PopupMenuButton<_PageAction>(
                      tooltip: 'Más opciones',
                      onSelected: (action) {
                        switch (action) {
                          case _PageAction.editCrop:
                            _editCrop(doc, page);
                          case _PageAction.editFilter:
                            _editFilter(doc, page);
                          case _PageAction.delete:
                            _removePage(doc, i);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: _PageAction.editCrop,
                          child: Text('Editar recorte'),
                        ),
                        PopupMenuItem(
                          value: _PageAction.editFilter,
                          child: Text('Editar filtro y giro'),
                        ),
                        PopupMenuItem(
                          value: _PageAction.delete,
                          child: Text('Eliminar'),
                        ),
                      ],
                    ),
                    ReorderableDragStartListener(
                      index: i,
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(Icons.drag_handle),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 68,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.ink),
      ),
      child: Image.file(File(path), fit: BoxFit.cover, cacheWidth: 160),
    );
  }
}

/// Visor a pantalla completa: se pasa de página deslizando y se amplía con
/// dos dedos.
class _PageViewer extends StatefulWidget {
  const _PageViewer({required this.pages, required this.initialIndex});

  final List<String> pages;
  final int initialIndex;

  @override
  State<_PageViewer> createState() => _PageViewerState();
}

class _PageViewerState extends State<_PageViewer> {
  late final PageController _controller =
      PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Página ${_index + 1} de ${widget.pages.length}'),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.pages.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) => InteractiveViewer(
          maxScale: 8,
          child: Center(
            child: Image.file(File(widget.pages[i]), cacheWidth: 2400),
          ),
        ),
      ),
    );
  }
}