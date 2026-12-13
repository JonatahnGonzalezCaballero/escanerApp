import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'core/theme.dart';
import 'data/library_controller.dart';
import 'data/library_store.dart';
import 'features/home/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _cleanTempFiles();

  // Los escaneos viven en el almacenamiento de la app (no en la caché), así
  // que sobreviven aunque el sistema limpie la caché.
  final docs = await getApplicationDocumentsDirectory();
  final store = LibraryStore('${docs.path}/scans');
  await store.load();

  runApp(EscanerApp(controller: LibraryController(store)));
}

/// Borra los JPG sueltos y las carpetas de exportación de la caché (fotos,
/// recortes, vistas previas y exportaciones de sesiones anteriores). Los
/// escaneos guardados no están ahí, así que no se tocan.
Future<void> _cleanTempFiles() async {
  try {
    await for (final entity in Directory.systemTemp.list()) {
      if (entity is File && entity.path.toLowerCase().endsWith('.jpg')) {
        await entity.delete();
      } else if (entity is Directory &&
          entity.path.split(Platform.pathSeparator).last.startsWith('export_')) {
        await entity.delete(recursive: true);
      }
    }
  } catch (_) {
    // Limpiar la caché es opcional: si falla, la app arranca igual.
  }
}

class EscanerApp extends StatelessWidget {
  const EscanerApp({super.key, required this.controller});

  final LibraryController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TuEscaner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: HomeShell(controller: controller),
    );
  }
}