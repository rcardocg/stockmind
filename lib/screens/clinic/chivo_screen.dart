/// Hospital census (chivo) — list of all active hospitalizations.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../models/inventory_qr.dart';
import '../../navigation/route_names.dart';
import '../../repositories/chivo_repository.dart';
import '../../repositories/organization_repository.dart';
import '../../repositories/patient_repository.dart';
import '../../models/chivo_model.dart';
import '../../models/patient_model.dart';
import '../../screens/warehouse/qr_scanner_screen.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/clinical_layout.dart';
import '../../widgets/custom_app_bar.dart';

class ChivoScreen extends ConsumerStatefulWidget {
  const ChivoScreen({super.key});

  @override
  ConsumerState<ChivoScreen> createState() => _ChivoScreenState();
}

class _ChivoScreenState extends ConsumerState<ChivoScreen> {
  final _repo = ChivoRepository();

  List<Hospitalizacion> _censo = [];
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
      final censo = await _repo.censo(ctx.empresaId);
      if (mounted) setState(() => _censo = censo);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _admitirPaciente() async {
    final ctx = OrganizationRepository.context;

    // Pick patient
    final patient = await showSearch<Patient?>(
      context: context,
      delegate: _PatientSearchDelegate(),
    );
    if (!mounted || patient == null) return;

    // Pick bed (optional) — only unoccupied beds
    final camas = await _repo.camasDisponibles(ctx.sucursalId);
    if (!mounted) return;

    String? camaId;
    String? motivoIngreso;

    await showDialog<void>(
      context: context,
      builder: (ctx2) => _AdmitirDialog(
        paciente: patient,
        camas: camas,
        onConfirm: (cId, motivo) {
          camaId = cId;
          motivoIngreso = motivo;
          Navigator.pop(ctx2);
        },
        onCancel: () => Navigator.pop(ctx2),
      ),
    );

    if (!mounted || (camaId == null && motivoIngreso == null)) return;

    try {
      await _repo.admitir(
        empresaId: ctx.empresaId,
        sucursalId: ctx.sucursalId,
        pacienteId: patient.id,
        camaId: camaId,
        motivoIngreso: motivoIngreso,
      );
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al ingresar paciente: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctx = OrganizationRepository.current;
    final esMedico = ctx?.medico == true || ctx?.administrador == true;

    return ApplicationScaffold(
      module: AppModule.clinic,
      appBar: const CustomAppBar(title: 'Censo hospitalario', role: UserRole.CLINIC),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _admitirPaciente,
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Ingresar paciente'),
      ),
      body: ClinicalContent(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pacientes hospitalizados',
                      style: AppTheme.styles(context).sectionTitle,
                    ),
                  ),
                  if (esMedico)
                    IconButton(
                      onPressed: () => Navigator.pushNamed(
                        context,
                        RouteNames.solicitarInsumo,
                      ),
                      icon: const Icon(Icons.medication_outlined),
                      tooltip: 'Solicitar insumo',
                    ),
                  IconButton(
                    onPressed: () => Navigator.pushNamed(
                      context,
                      RouteNames.camasGestion,
                    ),
                    icon: const Icon(Icons.bed_outlined),
                    tooltip: 'Gestionar camas',
                  ),
                  IconButton(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_outlined),
                    tooltip: 'Actualizar',
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error.isNotEmpty
                  ? _ErrorView(error: _error, onRetry: _load)
                  : _censo.isEmpty
                  ? _EmptyView(onAdmit: _admitirPaciente)
                  : _CensoList(censo: _censo, onRefresh: _load, repo: _repo),
            ),
          ],
        ),
      ),
    );
  }
}

class _CensoList extends StatelessWidget {
  const _CensoList({
    required this.censo,
    required this.onRefresh,
    required this.repo,
  });

  final List<Hospitalizacion> censo;
  final VoidCallback onRefresh;
  final ChivoRepository repo;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 100),
        itemCount: censo.length,
        separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
        itemBuilder: (context, i) {
          final h = censo[i];
          final pendientes = h.pendientesActivos;
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            leading: _BedChip(
              codigo: h.camaCodigo ?? '—',
              hasPendientes: pendientes > 0,
            ),
            title: Text(
              h.pacienteNombre ?? 'Paciente',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (h.diagnosticoPrincipal != null)
                  Text(
                    h.diagnosticoPrincipal!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                Text(
                  h.ubicacion,
                  style: AppTheme.styles(context).supportingText,
                ),
              ],
            ),
            trailing: pendientes > 0
                ? Badge(
                    label: Text('$pendientes'),
                    child: const Icon(Icons.checklist_outlined),
                  )
                : const Icon(Icons.chevron_right, size: 20),
            onTap: () => Navigator.pushNamed(
              context,
              RouteNames.chivoDetalle,
              arguments: h,
            ).then((_) => onRefresh()),
          );
        },
      ),
    );
  }
}

class _BedChip extends StatelessWidget {
  const _BedChip({
    required this.codigo,
    required this.hasPendientes,
  });

  final String codigo;
  final bool hasPendientes;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final bg = hasPendientes
        ? colors.primary.withValues(alpha: 0.15)
        : Theme.of(context).colorScheme.surfaceContainerHighest;
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Text(
        codigo,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 13,
          color: hasPendientes ? colors.primary : null,
        ),
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.onAdmit});
  final VoidCallback onAdmit;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.weekend_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              'No hay pacientes hospitalizados',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'El censo está vacío. Ingresa el primer paciente.',
              style: AppTheme.styles(context).supportingText,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onAdmit,
              icon: const Icon(Icons.person_add_outlined),
              label: const Text('Ingresar paciente'),
            ),
          ],
        ),
      ),
    );
  }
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

// ── Admit Dialog ──────────────────────────────────────────────────────────────

class _AdmitirDialog extends StatefulWidget {
  const _AdmitirDialog({
    required this.paciente,
    required this.camas,
    required this.onConfirm,
    required this.onCancel,
  });

  final Patient paciente;
  final List<Map<String, dynamic>> camas;
  final void Function(String? camaId, String? motivo) onConfirm;
  final VoidCallback onCancel;

  @override
  State<_AdmitirDialog> createState() => _AdmitirDialogState();
}

class _AdmitirDialogState extends State<_AdmitirDialog> {
  String? _camaId;
  final _motivoCtrl = TextEditingController();

  @override
  void dispose() {
    _motivoCtrl.dispose();
    super.dispose();
  }

  Future<void> _escanearQrCama() async {
    final qr = await Navigator.push<InventoryQr>(
      context,
      MaterialPageRoute(
        builder: (_) => const QrScannerScreen(
          expectedType: InventoryQrType.cama,
          allowedTypes: {InventoryQrType.cama},
          module: AppModule.clinic,
        ),
      ),
    );
    if (qr == null || !mounted) return;
    final encontrada = widget.camas.any((c) => c['id'] == qr.id);
    if (encontrada) {
      setState(() => _camaId = qr.id);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cama no encontrada en esta sucursal'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final camaSeleccionada = _camaId != null
        ? widget.camas.where((c) => c['id'] == _camaId).firstOrNull
        : null;

    return AlertDialog(
      title: const Text('Ingresar paciente'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.paciente.nombre,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 16),
            if (widget.camas.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _camaId,
                      decoration: const InputDecoration(
                        labelText: 'Cama (opcional)',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Sin asignar')),
                        ...widget.camas.map(
                          (c) => DropdownMenuItem(
                            value: c['id'] as String,
                            child: Text(
                              c['nombre'] != null
                                  ? '${c['codigo']} – ${c['nombre']}'
                                  : c['codigo'] as String,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _camaId = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'Escanear QR de cama',
                    icon: const Icon(Icons.qr_code_scanner_outlined),
                    onPressed: _escanearQrCama,
                  ),
                ],
              ),
              if (camaSeleccionada != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Cama seleccionada: ${camaSeleccionada['codigo']}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _motivoCtrl,
              decoration: const InputDecoration(
                labelText: 'Motivo de ingreso',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: widget.onCancel, child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => widget.onConfirm(
            _camaId,
            _motivoCtrl.text.trim().isEmpty ? null : _motivoCtrl.text.trim(),
          ),
          child: const Text('Ingresar'),
        ),
      ],
    );
  }
}

// ── Patient Search Delegate ───────────────────────────────────────────────────

class _PatientSearchDelegate extends SearchDelegate<Patient?> {
  _PatientSearchDelegate() : super(searchFieldLabel: 'Buscar paciente...');

  final _patientRepo = PatientRepository();

  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(
      icon: const Icon(Icons.clear),
      onPressed: () => query = '',
    ),
  ];

  @override
  Widget buildLeading(BuildContext context) => IconButton(
    icon: const Icon(Icons.arrow_back),
    onPressed: () => close(context, null),
  );

  List<Patient> _filter(List<Patient> all) {
    if (query.isEmpty) return all;
    final q = query.toLowerCase();
    return all
        .where(
          (p) =>
              p.nombre.toLowerCase().contains(q) ||
              p.numeroExpediente.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Widget buildResults(BuildContext context) {
    if (query.length < 2) {
      return const Center(
        child: Text('Escribe al menos 2 caracteres para buscar.'),
      );
    }
    return FutureBuilder<List<Patient>>(
      future: _patientRepo.getPatients(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final patients = _filter(snap.data ?? []);
        if (patients.isEmpty) {
          return const Center(child: Text('No se encontraron pacientes.'));
        }
        return ListView.builder(
          itemCount: patients.length,
          itemBuilder: (context, i) {
            final p = patients[i];
            return ListTile(
              title: Text(p.nombre),
              subtitle: Text(p.numeroExpediente),
              onTap: () => close(context, p),
            );
          },
        );
      },
    );
  }

  @override
  Widget buildSuggestions(BuildContext context) => buildResults(context);
}
