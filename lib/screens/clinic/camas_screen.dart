/// Gestión de camas clínicas y generación de etiquetas QR por cama.
library;

import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../models/inventory_qr.dart';
import '../../repositories/chivo_repository.dart';
import '../../repositories/organization_repository.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/clinical_layout.dart';
import '../../widgets/inventory_qr_dialog.dart';

class CamasScreen extends StatefulWidget {
  const CamasScreen({super.key});

  @override
  State<CamasScreen> createState() => _CamasScreenState();
}

class _CamasScreenState extends State<CamasScreen> {
  final _repo = ChivoRepository();

  List<Map<String, dynamic>> _camas = [];
  List<Map<String, dynamic>> _habitaciones = [];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final ctx = OrganizationRepository.context;
      final results = await Future.wait([
        _repo.camas(ctx.sucursalId),
        _repo.habitaciones(ctx.sucursalId),
      ]);
      if (mounted) {
        setState(() {
          _camas = results[0];
          _habitaciones = results[1];
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _nuevaCama() async {
    final codigoCtrl = TextEditingController();
    final nombreCtrl = TextEditingController();
    String? habitacionId;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Nueva cama'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codigoCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Código *',
                    hintText: 'Ej: A-01',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nombreCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre (opcional)',
                    hintText: 'Ej: Cama individual',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_habitaciones.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: habitacionId,
                    decoration: const InputDecoration(
                      labelText: 'Habitación (opcional)',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('—')),
                      ..._habitaciones.map(
                        (h) => DropdownMenuItem(
                          value: h['id'] as String,
                          child: Text(
                            h['nombre'] != null
                                ? '${h['codigo']} – ${h['nombre']}'
                                : h['codigo'] as String,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) => setS(() => habitacionId = v),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, codigoCtrl.text.trim().isNotEmpty),
              child: const Text('Crear'),
            ),
          ],
        ),
      ),
    );

    final codigo = codigoCtrl.text.trim();
    final nombre = nombreCtrl.text.trim();
    codigoCtrl.dispose();
    nombreCtrl.dispose();

    if (!mounted || confirmed != true) return;

    try {
      final ctx = OrganizationRepository.context;
      await _repo.crearCama(
        empresaId: ctx.empresaId,
        sucursalId: ctx.sucursalId,
        codigo: codigo,
        nombre: nombre.isEmpty ? null : nombre,
        habitacionId: habitacionId,
      );
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al crear la cama: $e')),
        );
      }
    }
  }

  void _verQr(Map<String, dynamic> cama) {
    final id = cama['id'] as String;
    final codigo = cama['codigo'] as String;
    final nombre = cama['nombre'] as String?;
    final qr = InventoryQr(type: InventoryQrType.cama, id: id);
    showInventoryQrDialog(
      context,
      qr: qr,
      title: nombre != null ? '$codigo – $nombre' : codigo,
      description: 'Pega esta etiqueta en la cama. Al escanearla, el sistema la identifica automáticamente.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ApplicationScaffold(
      module: AppModule.clinic,
      appBar: AppBar(
        title: const Text('Gestión de camas'),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh_outlined),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _nuevaCama,
        icon: const Icon(Icons.add_outlined),
        label: const Text('Nueva cama'),
      ),
      body: ClinicalContent(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error.isNotEmpty
            ? _ErrorView(error: _error, onRetry: _load)
            : _camas.isEmpty
            ? _EmptyView(onNew: _nuevaCama)
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 100),
                itemCount: _camas.length,
                separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                itemBuilder: (context, i) {
                  final cama = _camas[i];
                  final codigo = cama['codigo'] as String;
                  final nombre = cama['nombre'] as String?;
                  final hab = cama['habitaciones'] as Map<String, dynamic>?;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    leading: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        codigo,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    title: Text(nombre ?? codigo),
                    subtitle: hab != null
                        ? Text(
                            'Hab. ${hab['codigo']}${hab['nombre'] != null ? ' – ${hab['nombre']}' : ''}',
                            style: AppTheme.styles(context).supportingText,
                          )
                        : null,
                    trailing: IconButton(
                      tooltip: 'Ver QR de esta cama',
                      icon: const Icon(Icons.qr_code_2_outlined),
                      onPressed: () => _verQr(cama),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.onNew});
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.bed_outlined,
            size: 64,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 16),
          Text(
            'No hay camas registradas',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Crea la primera cama para empezar a generar etiquetas QR.',
            style: AppTheme.styles(context).supportingText,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onNew,
            icon: const Icon(Icons.add_outlined),
            label: const Text('Nueva cama'),
          ),
        ],
      ),
    ),
  );
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error, required this.onRetry});
  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            size: 48,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 12),
          Text(error, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    ),
  );
}
