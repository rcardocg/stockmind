/// ═════════════════════════════════════════════
/// FILE: qr_scanner_screen.dart
/// PURPOSE: Leer etiquetas StockMind mediante cámara o entrada manual/lector USB
/// STATUS: READY
/// NEXT PHASE: Reutilizar la lectura al registrar movimientos
/// ═════════════════════════════════════════════
library;

import '../../widgets/application_scaffold.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../config/theme.dart';
import '../../models/inventory_qr.dart';
import '../../utils/app_logger.dart';

// ╔════════════════════════╗
// ║ SCREENS / WAREHOUSE    ║
// ╚════════════════════════╝

class QrScannerScreen extends StatefulWidget {
  final InventoryQrType? expectedType;
  final Set<InventoryQrType>? allowedTypes;
  final AppModule module;

  const QrScannerScreen({
    super.key,
    this.expectedType,
    this.allowedTypes,
    this.module = AppModule.warehouse,
  });

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  bool _showCamera = false;
  bool _completed = false;
  bool _closing = false;
  bool _leaving = false;
  bool _allowPop = false;
  MobileScannerController? _camera;
  Future<void> _cameraTask = Future.value();
  Future<bool>? _closeTask;
  String? _error;

  bool get _supportsCamera =>
      kIsWeb ||
      const {
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      }.contains(defaultTargetPlatform);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  // Todas las operaciones esperan a la anterior, incluida la petición de permisos.
  void _queueCamera(Future<void> Function() operation) {
    _cameraTask = _cameraTask.then((_) => operation()).catchError((
      Object error,
    ) {
      AppLogger.error('ERROR_QR_CAMERA', error);
      if (mounted) {
        setState(
          () => _error = 'No se pudo iniciar la cámara. Usa el código manual o vuelve a intentar.',
        );
      }
    });
  }

  void _openCamera() {
    if (_showCamera || _closing) return;
    if (kIsWeb) {
      // ponytail: workaround de 7.4.2; los lectores polling no paran los tracks.
      // Volver a auto cuando el paquete libere MediaStreamTrack al cerrar.
      MobileScannerPlatform.instance.setWebBarcodeReader(
        WebBarcodeReader.zxingJs,
      );
    }
    final camera = MobileScannerController(
      autoStart: false,
      formats: const [BarcodeFormat.qrCode],
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
    setState(() {
      _camera = camera;
      _showCamera = true;
      _closeTask = null;
      _error = null;
    });
    _queueCamera(() async {
      await WidgetsBinding.instance.endOfFrame;
      if (mounted && !_closing) await camera.start();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final camera = _camera;
    if (camera == null || !_showCamera || _closing || _leaving) return;
    _queueCamera(() async {
      if (!mounted || _closing) return;
      if (state == AppLifecycleState.resumed) {
        if (camera.value.hasCameraPermission) await camera.start();
      } else {
        await camera.stop();
      }
    });
  }

  Future<bool> _closeCamera() => _closeTask ??= _releaseCamera();

  Future<bool> _releaseCamera() async {
    if (!_showCamera) return true;
    setState(() => _closing = true);
    final camera = _camera;
    try {
      // stop() durante start() puede no liberar el stream que aún no existe.
      await _cameraTask;
      await camera?.stop();
      await camera?.dispose();
      if (mounted) {
        setState(() {
          _camera = null;
          _showCamera = false;
          _closing = false;
        });
      }
      return true;
    } catch (error) {
      AppLogger.error('ERROR_QR_CAMERA_CLOSE', error);
      if (mounted) {
        setState(() {
          _closing = false;
          _closeTask = null;
          _error = 'No se pudo liberar la cámara. Pulsa Cerrar cámara para reintentar.';
        });
      }
      return false;
    }
  }

  Future<void> _leave([InventoryQr? qr]) async {
    if (_leaving) return;
    _leaving = true;
    if (!await _closeCamera()) {
      _leaving = false;
      _completed = false;
      return;
    }
    if (!mounted) return;
    setState(() => _allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.pop(context, qr);
  }

  void _accept(String value) {
    if (!mounted || _completed || _closing || _leaving) return;
    try {
      final qr = InventoryQr.parse(value);
      if (widget.expectedType != null && qr.type != widget.expectedType) {
        throw FormatException(
          'Escanea el QR de una ${widget.expectedType!.label.toLowerCase()}.',
        );
      }
      if (widget.allowedTypes != null &&
          !widget.allowedTypes!.contains(qr.type)) {
        throw const FormatException(
          'Este tipo QR no está habilitado en la organización.',
        );
      }
      _completed = true;
      unawaited(_leave(qr));
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    final camera = _camera;
    if (camera != null && !_closing) {
      unawaited(
        _cameraTask
            .then((_) async {
              await camera.stop();
              await camera.dispose();
            })
            .catchError(
              (Object error) =>
                  AppLogger.error('ERROR_QR_CAMERA_DISPOSE', error),
            ),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: _allowPop || (!_showCamera && !_closing),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_leave());
      },
      child: ApplicationScaffold(
        module: widget.module,
        appBar: AppBar(title: const Text('Leer etiqueta QR')),
        body: SafeArea(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppTheme.contentMaxWidth,
            ),
            child: ListView(
                padding: AppTheme.pagePadding,
                children: [
                  Text(
                    widget.expectedType == InventoryQrType.estanteria
                        ? 'Escanea la estantería destino'
                        : 'Escanea un producto, lote o estantería',
                    style: AppTheme.styles(context).sectionTitle,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Usa la cámara o introduce el código completo de la etiqueta.',
                    style: AppTheme.styles(context).supportingText,
                  ),
                  const SizedBox(height: 20),
                  if (_supportsCamera && !_showCamera)
                    FilledButton.icon(
                      onPressed: _openCamera,
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Activar cámara'),
                    ),
                  if (_showCamera) ...[
                    SizedBox(
                      height: AppTheme.qrCameraHeight,
                      child: MobileScanner(
                        controller: _camera,
                        useAppLifecycleState: false,
                        onDetect: (capture) {
                          final value = capture.barcodes
                              .where(
                                (barcode) =>
                                    barcode.format == BarcodeFormat.qrCode,
                              )
                              .map((barcode) => barcode.rawValue)
                              .whereType<String>()
                              .firstOrNull;
                          if (value != null) _accept(value);
                        },
                        errorBuilder: (context, error) => Center(
                          child: Padding(
                            padding: AppTheme.sectionPadding,
                            child: Text(
                              'No se pudo abrir la cámara. Revisa los permisos o usa la entrada manual. En web, abre la app con HTTPS o localhost.',
                              style: AppTheme.styles(context).supportingText,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _closing
                          ? null
                          : () => unawaited(_closeCamera()),
                      child: Text(
                        _closing ? 'Cerrando cámara…' : 'Cerrar cámara',
                      ),
                    ),
                  ],
                  if (!_supportsCamera)
                    Text(
                      'En este equipo puedes pegar el código o usar un lector USB que funcione como teclado.',
                      style: AppTheme.styles(context).supportingText,
                    ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _input,
                    decoration: const InputDecoration(
                      labelText: 'Código de la etiqueta',
                      hintText: 'stockmind:v1:…',
                      prefixIcon: Icon(Icons.qr_code),
                    ),
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    onSubmitted: _accept,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: AppTheme.styles(context).qrErrorText,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => _accept(_input.text),
                    icon: const Icon(Icons.search),
                    label: const Text('Leer código'),
                  ),
                ],
              ),
            ),
          ),
        ),
    );
  }
}
