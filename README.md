<div align="center">

<img src="assets/images/logo.png" alt="Logo de TuEscaner" width="150">

# TuEscaner

**Escanea documentos con la cámara de tu teléfono y llévalos a PDF o imágenes. Todo se procesa en el dispositivo, sin internet.**

![Flutter](https://img.shields.io/badge/Flutter-3.44-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.12-0175C2?logo=dart&logoColor=white)
![OpenCV](https://img.shields.io/badge/OpenCV-opencv__dart-5C3EE8?logo=opencv&logoColor=white)
![Plataforma](https://img.shields.io/badge/Plataforma-Android-3DDC84?logo=android&logoColor=white)
![Estado](https://img.shields.io/badge/Estado-funcional-brightgreen)

<a href="#descripcion">Descripción</a> ·
<a href="#caracteristicas">Características</a> ·
<a href="#tecnologias">Tecnologías</a> ·
<a href="#arquitectura">Arquitectura</a> ·
<a href="#capturas">Capturas</a> ·
<a href="#instalacion">Instalación</a> ·
<a href="#apk">APK</a> ·
<a href="#requisitos">Requisitos</a> ·
<a href="#uso">Uso</a> ·
<a href="#autor">Autor</a> ·
<a href="#licencia">Licencia</a>

</div>

<br>

| 🔍 Recorte inteligente | 🎨 6 filtros de imagen | 📚 Biblioteca local | 📄 PDF e imágenes |
|:---:|:---:|:---:|:---:|
| Detección automática de bordes y ajuste manual con lupa | Mejoran, aclaran y limpian la hoja | Los escaneos se guardan y se pueden volver a editar | Guardar en el teléfono o compartir por WhatsApp |

<a id="descripcion"></a>

##  Descripción general

**TuEscaner** es una aplicación Android, desarrollada con Flutter, que convierte fotos de documentos en escaneos limpios y listos para compartir.

### El problema

Una foto tomada a una hoja casi nunca sale bien: queda torcida, con el fondo de la mesa, sombras de la mano o del teléfono y una iluminación despareja. Enviarla así resulta poco profesional, y los escáneres comerciales suelen exigir una cuenta o subir los archivos a un servidor.

### La solución

TuEscaner detecta el documento en la imagen, corrige la perspectiva para dejarlo rectangular, permite ajustar el recorte con precisión, limpia la imagen con filtros y la guarda en una biblioteca local. Desde ahí se puede volver a editar, ordenar y exportar a PDF o imágenes.

Todo el procesamiento ocurre en el teléfono. La aplicación no necesita conexión a internet para funcionar.

<a id="caracteristicas"></a>

##  Características principales

### Captura
- **Cámara trasera** a la máxima resolución disponible, con vista previa en vivo.
- **Flash con cuatro modos:** apagado, automático, encendido (dispara al tomar la foto) y linterna (luz continua, útil con poca luz).
- **Enfoque y exposición al tocar:** al tocar la vista previa se enfoca y se mide la luz en ese punto, con un aro que indica dónde.
- **Importación desde la galería** de fotos ya tomadas.

### Recorte
- **Detección automática del documento** con OpenCV. Si no encuentra uno, deja un rectángulo editable.
- **Ajuste manual con cuatro esquinas** arrastrables, y botones para volver a las esquinas automáticas o usar la imagen completa.
- **Lupa de precisión:** al mantener pulsada una esquina aparece una ventana circular con la imagen ampliada 3×, una mira y los bordes del recorte, que sigue al dedo.
- **Corrección de perspectiva:** el documento queda rectangular y sin deformar.

### Edición
- **Rotación** en pasos de 90° hacia ambos lados.
- **Seis filtros**, con vista previa de cada uno:

| Filtro | Qué hace |
|---|---|
| Original | La imagen recortada, sin cambios. |
| Mejorado | Parejiza la iluminación y sube el contraste del texto con CLAHE suave, conservando los colores y el tono del papel. |
| Sin sombras | Estima el fondo de cada canal de color y divide la imagen por él: el papel queda blanco y desaparece el tinte amarillento. |
| Nítido | Máscara de enfoque para acentuar los bordes del texto. |
| Grises | Conversión a escala de grises. |
| Blanco y negro | Umbral adaptativo por zonas, para que las sombras no tiñan la hoja. |

### Documentos y biblioteca
- **Documentos de varias páginas:** agregar, reordenar arrastrando, eliminar con opción de deshacer y revisar en un visor con zoom.
- **Biblioteca "Mis escaneos":** los documentos se guardan solos en el almacenamiento de la app y siguen ahí al cerrarla.
- **Ordenamiento** por fecha, nombre o número de páginas, en ambos sentidos. El orden por nombre ignora tildes y entiende números ("Factura 2" va antes que "Factura 10").
- **Reedición:** cada página permite volver a editar el recorte, o solo el filtro y el giro, porque se conservan la foto de trabajo, las esquinas y los ajustes.
- **Renombrar y eliminar** documentos, este último con confirmación.

### Exportación
- **PDF** de todo el documento, o **imágenes JPG** (una por página).
- **Calidad** Alta, Media (hasta 2000 px de lado) o Baja (hasta 1400 px) para controlar el tamaño del archivo.
- **Guardar** en la carpeta que elija el usuario, mediante el selector del sistema.
- **Compartir** con la hoja de compartir de Android (WhatsApp, correo, etc.).

### Interfaz
- Tema propio (colores, tipografías e íconos) con tipografías incluidas en la app.
- Navegación inferior con dos pestañas: **Escanear** y **Mis escaneos**.
- Logo e ícono adaptable de Android.

<a id="tecnologias"></a>

##  Tecnologías utilizadas

| Tecnología | Uso en el proyecto |
|---|---|
| [Flutter](https://flutter.dev) y Dart | Framework y lenguaje de la aplicación (Material 3). Desarrollado con Flutter 3.44 y Dart 3.12. |
| [`opencv_dart`](https://pub.dev/packages/opencv_dart) | OpenCV mediante FFI: detección de bordes, corrección de perspectiva, rotación y filtros. |
| [`camera`](https://pub.dev/packages/camera) | Vista previa, captura, flash y enfoque. |
| [`image_picker`](https://pub.dev/packages/image_picker) | Selección de imágenes de la galería. |
| [`pdf`](https://pub.dev/packages/pdf) | Generación de los archivos PDF. |
| [`share_plus`](https://pub.dev/packages/share_plus) | Hoja de compartir de Android. |
| [`flutter_file_dialog`](https://pub.dev/packages/flutter_file_dialog) | Diálogos del sistema para guardar archivos y elegir carpetas. |
| [`path_provider`](https://pub.dev/packages/path_provider) | Ubicación del almacenamiento de la app, donde vive la biblioteca. |
| [`flutter_launcher_icons`](https://pub.dev/packages/flutter_launcher_icons) | Generación del ícono de la app (herramienta de desarrollo). |
| DM Serif Display e Inter | Tipografías incluidas como archivos en `assets/fonts`. |

Las versiones exactas de cada paquete están en `pubspec.yaml` y `pubspec.lock`.

**Técnicas de Dart y Flutter empleadas:** procesamiento de imágenes en *isolates* (`Isolate.run`) para no bloquear la interfaz, persistencia en archivos JSON, `ChangeNotifier` con `ListenableBuilder` para el estado (sin paquetes de estado externos) y características de Dart 3 como *records*, *patterns* y expresiones `switch`.

<a id="arquitectura"></a>

##  Arquitectura del proyecto

El código se organiza por capas: `core` (tema y elementos visuales compartidos), `data` (modelos y almacenamiento) y `features` (una carpeta por funcionalidad).

```text
.
├── android/                          # Proyecto Android generado por Flutter
├── assets/
│   ├── fonts/                        # DM Serif Display, Inter y sus licencias (OFL)
│   ├── icon/                         # Imágenes base del ícono (clásico y adaptable)
│   └── images/
│       └── logo.png                  # Logo usado dentro de la app
├── docs/
│   └── screenshots/                  # Capturas para este README (por agregar)
├── lib/
│   ├── main.dart                     # Arranque: limpia temporales y carga la biblioteca
│   ├── core/
│   │   ├── theme.dart                # Colores, tipografías y estilo de los componentes
│   │   └── widgets.dart              # Logo, confeti decorativo y resaltado de texto
│   ├── data/
│   │   ├── models.dart               # Documento, página y resultado del flujo de escaneo
│   │   ├── scan_filter.dart          # Enumeración de los filtros
│   │   ├── library_store.dart        # Biblioteca en disco (JSON atómico, cola de escritura)
│   │   ├── library_controller.dart   # Conecta el almacén con la interfaz
│   │   ├── library_sort.dart         # Criterios de ordenamiento
│   │   └── formatting.dart           # Fechas y textos
│   └── features/
│       ├── home/
│       │   └── home_shell.dart       # Navegación inferior (Escanear / Mis escaneos)
│       ├── capture/
│       │   └── capture_screen.dart   # Cámara, flash, enfoque y galería
│       ├── crop/
│       │   ├── crop_screen.dart      # Recorte manual con lupa
│       │   └── document_scanner.dart # Detección de bordes y perspectiva (OpenCV)
│       ├── edit/
│       │   ├── edit_screen.dart      # Rotación y selector de filtros
│       │   └── image_processor.dart  # Filtros y rotación (OpenCV)
│       ├── document/
│       │   └── document_screen.dart  # Páginas de un documento y reedición
│       ├── library/
│       │   ├── library_screen.dart   # Mis escaneos: cuadrícula y ordenamiento
│       │   └── dialogs.dart          # Diálogos de renombrar y confirmar
│       └── export/
│           ├── export_screen.dart    # Opciones de exportación
│           └── export_service.dart   # Generación del PDF y de las imágenes
├── pubspec.yaml
└── README.md
```

### Decisiones de diseño

- **Una carpeta por documento.** Cada escaneo vive en `scans/<id>/` dentro del almacenamiento de la app, con un `doc.json` y las imágenes de sus páginas. El archivo se escribe en uno temporal y se renombra, de modo que una interrupción no deja datos a medias. Al iniciar, la app descarta documentos dañados y limpia archivos huérfanos.
- **Copia de trabajo reducida.** Las cámaras actuales entregan fotos de decenas de megapíxeles. La app trabaja con una copia de hasta 3600 px de lado (unos 300 ppp en una hoja A4), que también es la que se conserva para poder volver a recortar.
- **Reedición sin perder calidad.** De cada página se guardan la foto de trabajo, las esquinas normalizadas, el filtro y el giro; la imagen final se regenera a partir de ellos.
- **Datos independientes de Flutter.** Los modelos, el almacenamiento y el ordenamiento están escritos en Dart puro. Solo `library_controller.dart` usa Flutter (`ChangeNotifier`).
- **Procesamiento fuera del hilo principal.** La detección, el recorte, los filtros y el armado del PDF corren en *isolates*.

<a id="capturas"></a>

##  Capturas de pantalla

Las imágenes deben guardarse en `docs/screenshots/` con los nombres indicados. Mientras no existan, se muestran los marcadores.

| Escanear | Cámara | Recorte con lupa |
|:---:|:---:|:---:|
|  *Captura pendiente*<br><sub>`docs/screenshots/01-escanear.png`</sub> | 📷 *Captura pendiente*<br><sub>`docs/screenshots/02-camara.png`</sub> | 📷 *Captura pendiente*<br><sub>`docs/screenshots/03-recorte-lupa.png`</sub> |

| Filtros | Documento | Mis escaneos |
|:---:|:---:|:---:|
|  *Captura pendiente*<br><sub>`docs/screenshots/04-filtros.png`</sub> | 📷 *Captura pendiente*<br><sub>`docs/screenshots/05-documento.png`</sub> | 📷 *Captura pendiente*<br><sub>`docs/screenshots/06-mis-escaneos.png`</sub> |

<!--
Cuando las capturas estén listas, reemplaza el contenido de cada celda por, por ejemplo:
<img src="docs/screenshots/01-escanear.png" alt="Pantalla Escanear" width="220">
-->

<a id="instalacion"></a>

##  Instalación y ejecución

1. **Clonar el repositorio**

   ```bash
   git clone <URL-DEL-REPOSITORIO>
   ```

2. **Acceder al directorio del proyecto**

   ```bash
   cd <carpeta-del-proyecto>
   ```

3. **Instalar las dependencias**

   ```bash
   flutter pub get
   ```

4. **Conectar un teléfono Android** con la depuración USB activada (o iniciar un emulador) y comprobar que Flutter lo detecta:

   ```bash
   flutter devices
   ```

5. **Ejecutar la aplicación**

   ```bash
   flutter run
   ```

> [!NOTE]
> La primera compilación puede tardar varios minutos porque se descarga y compila OpenCV. Las siguientes son mucho más rápidas.

> [!TIP]
> Para medir el rendimiento real usa el modo *release*: `flutter run --release`. El modo de depuración es bastante más lento, sobre todo con la cámara y el procesamiento de imágenes.

### Regenerar el ícono de la app (opcional)

La configuración está en `pubspec.yaml`, en la sección `flutter_launcher_icons`:

```bash
dart run flutter_launcher_icons
```

<a id="apk"></a>

##  Generación de APK

Para generar la versión de producción:

```bash
flutter build apk --release --split-per-abi
```

El comando compila la aplicación en modo *release* y produce **un APK por arquitectura de procesador**, en lugar de un único archivo grande. Cada APK solo incluye las librerías nativas (entre ellas OpenCV) de su arquitectura, por lo que pesa menos.

Los archivos quedan en `build/app/outputs/flutter-apk/`:

| Archivo | Arquitectura | Para qué dispositivos |
|---|---|---|
| `app-arm64-v8a-release.apk` | ARM de 64 bits | La mayoría de los teléfonos Android actuales |
| `app-armeabi-v7a-release.apk` | ARM de 32 bits | Dispositivos más antiguos |
| `app-x86_64-release.apk` | x86 de 64 bits | Emuladores y algunos equipos x86 |

Para instalarlo, copia el APK correspondiente al teléfono y ábrelo (Android pedirá permiso para instalar apps de este origen). Si no sabes cuál usar, el de `arm64-v8a` es la opción habitual.

> [!IMPORTANT]
> Con la configuración predeterminada de Flutter, el APK *release* se firma con la clave de depuración. Sirve para instalarlo en tu propio dispositivo, pero para publicar la app en una tienda hay que firmarla con un *keystore* propio.

<a id="requisitos"></a>

##  Requisitos del sistema

| Herramienta | Versión |
|---|---|
| Flutter | 3.38.1 o superior (desarrollado con 3.44.4, canal *stable*) |
| Dart | 3.10 o superior (desarrollado con 3.12.2) |
| JDK | 17 |
| Android Gradle Plugin | 8.12.1 o superior |
| Gradle | 8.13 o superior |
| Android | 7.0 (API 24) o superior |

Los mínimos de Flutter, JDK, Gradle y el plugin de Gradle de Android provienen de los requisitos publicados por los paquetes `share_plus` 13.x y `opencv_dart` 2.x. El mínimo de Android (API 24) coincide con el que declara el paquete `camera`.

Además se necesita el SDK de Android (por ejemplo, mediante Android Studio) y, para probar la cámara, un teléfono físico. El proyecto se desarrolló y probó en un Redmi Note 8 Pro.

Puedes comprobar tu entorno con:

```bash
flutter doctor
```

<a id="uso"></a>

##  Uso de la aplicación

1. **Escanear.** En la pestaña *Escanear*, toca **Escanear** y fotografía la hoja con la cámara, o elige una imagen de la galería. Puedes activar el flash o la linterna, y tocar la pantalla para enfocar.
2. **Revisar la foto.** Toca **Usar** para continuar o **Repetir** para volver a tomarla.
3. **Recortar.** La app propone las esquinas del documento. Arrástralas para ajustarlas; al mantener pulsada una esquina aparece la lupa. Con **Automático** vuelves a la propuesta inicial y con **Completa** usas toda la imagen. Toca **Recortar**.
4. **Editar.** Elige un filtro, gira la imagen si hace falta y toca **Listo**. La página se guarda sola.
5. **Agregar más páginas.** Con **Agregar página** repites el proceso. Puedes reordenar las páginas arrastrándolas, abrir una para verla con zoom o eliminarla (con opción de deshacer).
6. **Exportar.** Con el botón de exportar elige PDF o imágenes, la calidad y el nombre del archivo. Luego **Compartir** (por ejemplo, por WhatsApp) o **Guardar** en la carpeta que prefieras.
7. **Volver a tus escaneos.** En la pestaña *Mis escaneos* están todos los documentos. Ordénalos por fecha, nombre o número de páginas, ábrelos, renómbralos, expórtalos o elimínalos. Dentro de un documento, el menú de cada página permite **Editar recorte** o **Editar filtro y giro**.

El botón de nota con "+" de la pestaña *Escanear* termina el documento actual (queda guardado) y empieza uno nuevo.

<a id="autor"></a>

##  Autor y contacto

**[Tu nombre]**
Estudiante de Ingeniería de Sistemas

| | |
|---|---|
| GitHub | `https://github.com/<tu-usuario>` |
| LinkedIn | `https://www.linkedin.com/in/<tu-perfil>` |
| Correo | `<tu-correo>` |

<!-- Reemplaza los valores entre < > por tus datos y conviértelos en enlaces: [texto](url) -->

<a id="licencia"></a>

##  Licencia

Este repositorio **todavía no incluye un archivo `LICENSE`**, por lo que no se concede ninguna licencia de uso, copia, modificación o distribución del código. Si deseas habilitarlas, agrega el archivo con la licencia elegida y actualiza esta sección.

### Material de terceros

Las tipografías incluidas en `assets/fonts` se distribuyen con la licencia SIL Open Font License; el texto de cada una se conserva junto a los archivos:

- DM Serif Display: `assets/fonts/OFL-DMSerifDisplay.txt`
- Inter: `assets/fonts/OFL-Inter.txt`

<br>

<div align="center">

Hecho con Flutter y OpenCV · **TuEscaner**

</div>
