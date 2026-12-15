import 'package:flutter/material.dart';

import '../../core/permissions.dart';
import '../../core/theme.dart';
import '../../data/library_controller.dart';
import '../document/document_screen.dart';
import '../library/library_screen.dart';

/// Estructura principal: dos pestañas abajo, Escanear y Mis escaneos. Las dos
/// se mantienen vivas (IndexedStack) para no perder el lugar al cambiar.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final LibraryController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    // El permiso de la cámara se pide al abrir la app, una vez dibujada la
    // primera pantalla: así el diálogo del sistema aparece sobre algo
    // reconocible y nunca en medio de la apertura de la cámara.
    WidgetsBinding.instance.addPostFrameCallback((_) => _askCameraPermission());
  }

  Future<void> _askCameraPermission() async {
    final access = await CameraPermission.status();
    // Concedido: no hay nada que pedir. Bloqueado: Android ya no muestra el
    // diálogo; la pantalla de la cámara explica cómo activarlo en los ajustes.
    if (!mounted || access != CameraAccess.denied) return;

    final proceed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Permiso de cámara'),
        content: const Text(
          'TuEscaner necesita usar la cámara para escanear tus documentos. '
          'Las fotos se procesan y se guardan solo en tu teléfono.\n\n'
          'A continuación Android te pedirá permiso: toca «Permitir» '
          '(o «Mientras la app está en uso»).',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Continuar'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Ahora no'),
          ),
        ],
      ),
    );
    if (proceed == true) await CameraPermission.request();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          DocumentScreen(controller: widget.controller),
          LibraryScreen(
            controller: widget.controller,
            onGoScan: () => setState(() => _tab = 0),
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.cream,
          border: Border(top: BorderSide(color: AppColors.ink)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.document_scanner_outlined),
              selectedIcon: Icon(Icons.document_scanner),
              label: 'Escanear',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_outlined),
              selectedIcon: Icon(Icons.folder),
              label: 'Mis escaneos',
            ),
          ],
        ),
      ),
    );
  }
}