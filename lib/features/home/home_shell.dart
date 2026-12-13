import 'package:flutter/material.dart';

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