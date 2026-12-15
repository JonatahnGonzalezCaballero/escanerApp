import 'package:permission_handler/permission_handler.dart';

/// Estado del permiso de la cámara, simplificado a lo que la app necesita
/// distinguir.
enum CameraAccess {
  /// Concedido: la cámara se puede abrir.
  granted,

  /// Todavía no se pidió o se negó una vez: se puede volver a pedir.
  denied,

  /// Bloqueado: Android ya no muestra el diálogo y el usuario debe activarlo
  /// a mano en los ajustes de la app.
  permanentlyDenied,
}

abstract final class CameraPermission {
  static Future<CameraAccess> status() async =>
      _map(await Permission.camera.status);

  /// Muestra el diálogo del sistema (si Android todavía lo permite) y devuelve
  /// el resultado.
  static Future<CameraAccess> request() async =>
      _map(await Permission.camera.request());

  /// Abre los ajustes de la app en el teléfono.
  static Future<bool> openSettings() => openAppSettings();

  static CameraAccess _map(PermissionStatus status) {
    if (status.isGranted) return CameraAccess.granted;
    if (status.isPermanentlyDenied) return CameraAccess.permanentlyDenied;
    return CameraAccess.denied;
  }
}