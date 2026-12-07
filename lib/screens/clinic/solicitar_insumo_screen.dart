/// Clinical supply request screen — only accessible to doctors (ctx.medico == true).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/theme.dart';
import '../../models/chivo_model.dart';
import '../../models/inventory_item_model.dart';
import '../../models/solicitud_insumo_model.dart';
import '../../providers/inventory_provider.dart';
import '../../repositories/organization_repository.dart';
import '../../repositories/solicitud_insumo_repository.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/clinical_layout.dart';

class SolicitarInsumoScreen extends ConsumerStatefulWidget {
  const SolicitarInsumoScreen({super.key});

  @override
  ConsumerState<SolicitarInsumoScreen> createState() => _SolicitarInsumoScreenState();
}

class _SolicitarInsumoScreenState extends ConsumerState<SolicitarInsumoScreen> {
  final _repo = SolicitudInsumoRepository();
  final _cantidadCtrl = TextEditingController(text: '1');
  final _motivoCtrl = TextEditingController();

  Hospitalizacion? _hospitalizacion;
  InventoryItem? _producto;
  bool _saving = false;

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _cantidadCtrl.addListener(_rebuild);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map && args['hospitalizacion'] is Hospitalizacion) {
      _hospitalizacion = args['hospitalizacion'] as Hospitalizacion;
    }
  }

  @override
  void dispose() {
    _cantidadCtrl.removeListener(_rebuild);
    _cantidadCtrl.dispose();
    _motivoCtrl.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      _producto != null &&
      (double.tryParse(_cantidadCtrl.text) ?? 0) > 0 &&
      !_saving;

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() => _saving = true);
    final ctx = OrganizationRepository.context;
    final userId = Supabase.instance.client.auth.currentUser?.id;
    final solicitud = SolicitudInsumo(
      id: '',
      empresaId: ctx.empresaId,
      sucursalId: ctx.sucursalId,
      hospitalizacionId: _hospitalizacion?.id,
      pacienteNombre: _hospitalizacion?.pacienteNombre,
      productoId: _producto!.id,
      productoNombre: _producto!.nombre ?? _producto!.sku,
      productoUnidad: _producto!.unidadBase,
      cantidad: double.parse(_cantidadCtrl.text),
      unidad: _producto!.unidadBase,
      motivo: _motivoCtrl.text.trim().isEmpty ? null : _motivoCtrl.text.trim(),
      estado: 'pendiente',
      solicitadoPor: userId,
      creadoEn: DateTime.now(),
      actualizadoEn: DateTime.now(),
    );
    try {
      await _repo.create(solicitud);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Solicitud enviada a bodega')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al enviar solicitud: $e')),
        );
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(inventoryProvider);

    return ApplicationScaffold(
      module: AppModule.clinic,
      appBar: AppBar(title: const Text('Solicitar insumo')),
      body: ClinicalContent(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_hospitalizacion != null)
              _PatientHeader(hospitalizacion: _hospitalizacion!),
            const SizedBox(height: 20),
            Text(
              'Producto',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            itemsAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Error al cargar productos: $e'),
              data: (items) {
                final activos = items.where((i) => i.isActive).toList();
                return DropdownButtonFormField<InventoryItem>(
                  value: _producto,
                  decoration: const InputDecoration(
                    hintText: 'Seleccionar producto',
                    border: OutlineInputBorder(),
                  ),
                  isExpanded: true,
                  items: activos
                      .map(
                        (item) => DropdownMenuItem(
                          value: item,
                          child: Text(
                            item.nombre ?? item.sku,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _producto = v),
                );
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _cantidadCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Cantidad',
                      border: const OutlineInputBorder(),
                      suffix: _producto != null
                          ? Text(_producto!.unidadBase)
                          : null,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _motivoCtrl,
              decoration: const InputDecoration(
                labelText: 'Motivo (opcional)',
                hintText: 'Ej: Para cirugía de cadera',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _canSubmit ? _submit : null,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_outlined),
              label: const Text('Enviar solicitud a bodega'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PatientHeader extends StatelessWidget {
  const _PatientHeader({required this.hospitalizacion});
  final Hospitalizacion hospitalizacion;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.person_outlined, color: colors.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hospitalizacion.pacienteNombre ?? 'Paciente',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (hospitalizacion.camaCodigo != null)
                  Text(
                    'Cama ${hospitalizacion.camaCodigo}',
                    style: AppTheme.styles(context).supportingText,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
