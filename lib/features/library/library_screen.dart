import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/formatting.dart';
import '../../data/library_controller.dart';
import '../../data/library_sort.dart';
import '../../data/models.dart';
import '../document/document_screen.dart';
import '../export/export_screen.dart';
import 'dialogs.dart';

enum _CardAction { open, rename, export, delete }

/// Pestaña Mis escaneos: todos los documentos guardados, ordenables.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.controller,
    required this.onGoScan,
  });

  final LibraryController controller;

  /// Lleva a la pestaña Escanear (botón de la pantalla vacía).
  final VoidCallback onGoScan;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  SortKey _key = SortKey.date;
  bool _ascending = false; // por defecto: más recientes primero

  LibraryController get _c => widget.controller;

  void _selectKey(SortKey key) {
    setState(() {
      if (key == _key) {
        _ascending = !_ascending; // tocar el criterio activo invierte el sentido
      } else {
        _key = key;
        _ascending = key.defaultAscending;
      }
    });
  }

  void _open(ScanDocument doc) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DocumentScreen(controller: _c, docId: doc.id),
      ),
    );
  }

  Future<void> _rename(ScanDocument doc) async {
    final name = await showRenameDialog(context, doc.name);
    if (name != null) _c.store.renameDocument(doc.id, name);
  }

  void _export(ScanDocument doc) {
    if (doc.pages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Este escaneo no tiene páginas.')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ExportScreen(
          pages: [for (final p in doc.pages) doc.imagePath(p)],
          initialName: doc.name,
        ),
      ),
    );
  }

  Future<void> _delete(ScanDocument doc) async {
    final ok = await confirmDelete(
      context,
      title: '¿Eliminar este escaneo?',
      message: 'Se borrarán el documento y todas sus páginas. No se puede deshacer.',
    );
    if (!ok) return;
    if (_c.currentId == doc.id) _c.currentId = null;
    await _c.store.deleteDocument(doc.id);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final docs = sortDocuments(_c.store.documents, _key, ascending: _ascending);
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppLogo(size: 36),
                SizedBox(width: 10),
                Text('Mis escaneos'),
              ],
            ),
          ),
          body: docs.isEmpty ? _buildEmpty() : _buildContent(docs),
        );
      },
    );
  }

  Widget _buildEmpty() {
    return Stack(
      children: [
        const Positioned.fill(child: ConfettiDots()),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(32, 16, 32, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppLogo(size: 120),
                const SizedBox(height: 24),
                Text(
                  'Aún no tienes',
                  style: AppText.serif(32, height: 1.2),
                  textAlign: TextAlign.center,
                ),
                SwashText('escaneos', style: AppText.serif(32, height: 1.2)),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: Text(
                    'Los documentos que escanees se guardan aquí solos, y '
                    'podrás ordenarlos, volver a editarlos y exportarlos.',
                    textAlign: TextAlign.center,
                    style: AppText.body,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: widget.onGoScan,
                  child: const Text('Escanear'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContent(List<ScanDocument> docs) {
    return Column(
      children: [
        _buildSortBar(docs.length),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.68,
            ),
            itemCount: docs.length,
            itemBuilder: (context, i) => _DocumentCard(
              doc: docs[i],
              onOpen: () => _open(docs[i]),
              onAction: (action) {
                switch (action) {
                  case _CardAction.open:
                    _open(docs[i]);
                  case _CardAction.rename:
                    _rename(docs[i]);
                  case _CardAction.export:
                    _export(docs[i]);
                  case _CardAction.delete:
                    _delete(docs[i]);
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSortBar(int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final key in SortKey.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(key.label),
                            selected: key == _key,
                            onSelected: (_) => _selectKey(key),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              IconButton.outlined(
                tooltip: 'Invertir el orden',
                onPressed: () => setState(() => _ascending = !_ascending),
                icon: Icon(_ascending ? Icons.arrow_upward : Icons.arrow_downward),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$count ${count == 1 ? 'escaneo' : 'escaneos'} · '
            '${_key.label}: ${_key.describe(ascending: _ascending)}',
            style: AppText.caption,
          ),
        ],
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.doc,
    required this.onOpen,
    required this.onAction,
  });

  final ScanDocument doc;
  final VoidCallback onOpen;
  final void Function(_CardAction) onAction;

  @override
  Widget build(BuildContext context) {
    final cover = doc.coverPath;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      color: AppColors.cream,
                      border: Border(bottom: BorderSide(color: AppColors.ink)),
                    ),
                    child: cover == null
                        ? const Center(
                            child: Icon(Icons.description_outlined, size: 40),
                          )
                        : Image.file(
                            File(cover),
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            cacheWidth: 420,
                          ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: _CardMenu(onAction: onAction),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doc.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label,
                  ),
                  const SizedBox(height: 2),
                  Text(pagesLabel(doc.pages.length), style: AppText.caption),
                  Text(formatDate(doc.updatedAt), style: AppText.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Botón de tres puntos sobre la portada, con fondo blanco para que se vea
/// sobre cualquier imagen.
class _CardMenu extends StatelessWidget {
  const _CardMenu({required this.onAction});

  final void Function(_CardAction) onAction;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.white,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.ink),
      ),
      child: PopupMenuButton<_CardAction>(
        tooltip: 'Más opciones',
        padding: EdgeInsets.zero,
        iconSize: 20,
        icon: const Icon(Icons.more_vert),
        onSelected: onAction,
        itemBuilder: (_) => const [
          PopupMenuItem(value: _CardAction.open, child: Text('Abrir')),
          PopupMenuItem(value: _CardAction.rename, child: Text('Cambiar nombre')),
          PopupMenuItem(value: _CardAction.export, child: Text('Exportar')),
          PopupMenuItem(value: _CardAction.delete, child: Text('Eliminar')),
        ],
      ),
    );
  }
}