/// Hospital census patient detail — collapsible sections per data category.
library;

import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../models/chivo_model.dart';
import '../../models/inventory_qr.dart';
import '../../repositories/chivo_repository.dart';
import '../../screens/warehouse/qr_scanner_screen.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/clinical_layout.dart';

class ChivoPatientScreen extends StatefulWidget {
  const ChivoPatientScreen({super.key, required this.hospitalizacion});

  final Hospitalizacion hospitalizacion;

  @override
  State<ChivoPatientScreen> createState() => _ChivoPatientScreenState();
}

class _ChivoPatientScreenState extends State<ChivoPatientScreen> {
  final _repo = ChivoRepository();
  Hospitalizacion get _h => widget.hospitalizacion;

  String? _camaCodigoActual;

  @override
  void initState() {
    super.initState();
    _camaCodigoActual = _h.camaCodigo;
  }

  Future<void> _escanearQrCama() async {
    // Only show available (unoccupied) beds
    final camas = await _repo.camasDisponibles(_h.sucursalId);
    if (!mounted) return;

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

    final cama = camas.where((c) => c['id'] == qr.id).firstOrNull;
    if (cama == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cama no disponible o no encontrada en esta sucursal'),
        ),
      );
      return;
    }

    try {
      await _repo.reasignarCama(_h.id, qr.id);
      if (mounted) {
        setState(() => _camaCodigoActual = cama['codigo'] as String);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Cama asignada: ${cama['codigo']}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _darDeAlta() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dar de alta'),
        content: Text(
          'El paciente ${_h.pacienteNombre ?? ''} será dado de alta y la cama quedará libre.'
              .trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar alta'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _repo.darDeAlta(_h.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _snack('Error al dar de alta: $e');
    }
  }

  // ── Per-section state ───────────────────────────────────────────────────────
  List<ChivoDiagnostico> _diagnosticos = [];
  bool _dxLoading = false;
  bool _dxLoaded = false;

  List<ChivoSignosVitales> _vitales = [];
  bool _vitLoading = false;
  bool _vitLoaded = false;

  List<ChivoLaboratorio> _labs = [];
  bool _labLoading = false;
  bool _labLoaded = false;

  String? _dieta;
  bool _dietaLoading = false;
  bool _dietaLoaded = false;

  List<Map<String, dynamic>> _especiales = [];
  bool _espLoading = false;
  bool _espLoaded = false;

  String? _tratamiento;
  bool _tratLoading = false;
  bool _tratLoaded = false;

  List<ChivoPendiente> _pendientes = [];
  bool _pendLoading = false;
  bool _pendLoaded = false;

  List<ChivoProcedimiento> _procedimientos = [];
  bool _procLoading = false;
  bool _procLoaded = false;

  // ── Loaders ──────────────────────────────────────────────────────────────────

  Future<void> _loadDiagnosticos() async {
    setState(() => _dxLoading = true);
    try {
      final data = await _repo.diagnosticos(_h.id);
      if (mounted) setState(() => _diagnosticos = data);
    } finally {
      if (mounted) setState(() { _dxLoading = false; _dxLoaded = true; });
    }
  }

  Future<void> _loadVitales() async {
    setState(() => _vitLoading = true);
    try {
      final data = await _repo.signosVitales(_h.id);
      if (mounted) setState(() => _vitales = data);
    } finally {
      if (mounted) setState(() { _vitLoading = false; _vitLoaded = true; });
    }
  }

  Future<void> _loadLabs() async {
    setState(() => _labLoading = true);
    try {
      final data = await _repo.laboratorios(_h.id);
      if (mounted) setState(() => _labs = data);
    } finally {
      if (mounted) setState(() { _labLoading = false; _labLoaded = true; });
    }
  }

  Future<void> _loadDieta() async {
    setState(() => _dietaLoading = true);
    try {
      final row = await _repo.dieta(_h.id);
      if (mounted) setState(() => _dieta = row?['descripcion'] as String?);
    } finally {
      if (mounted) setState(() { _dietaLoading = false; _dietaLoaded = true; });
    }
  }

  Future<void> _loadEspeciales() async {
    setState(() => _espLoading = true);
    try {
      final data = await _repo.especiales(_h.id);
      if (mounted) setState(() => _especiales = data);
    } finally {
      if (mounted) setState(() { _espLoading = false; _espLoaded = true; });
    }
  }

  Future<void> _loadTratamiento() async {
    setState(() => _tratLoading = true);
    try {
      final row = await _repo.tratamiento(_h.id);
      if (mounted) setState(() => _tratamiento = row?['indicacion'] as String?);
    } finally {
      if (mounted) setState(() { _tratLoading = false; _tratLoaded = true; });
    }
  }

  Future<void> _loadPendientes() async {
    setState(() => _pendLoading = true);
    try {
      final data = await _repo.pendientes(_h.id);
      if (mounted) setState(() => _pendientes = data);
    } finally {
      if (mounted) setState(() { _pendLoading = false; _pendLoaded = true; });
    }
  }

  Future<void> _loadProcedimientos() async {
    setState(() => _procLoading = true);
    try {
      final data = await _repo.procedimientos(_h.id);
      if (mounted) setState(() => _procedimientos = data);
    } finally {
      if (mounted) setState(() { _procLoading = false; _procLoaded = true; });
    }
  }

  // ── Add helpers ──────────────────────────────────────────────────────────────

  Future<void> _addDiagnostico() async {
    final ctrl = TextEditingController();
    String? estado;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Agregar diagnóstico'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Descripción',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: estado,
              decoration: const InputDecoration(
                labelText: 'Estado (opcional)',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: null, child: Text('—')),
                DropdownMenuItem(value: 'activo', child: Text('Activo')),
                DropdownMenuItem(value: 'en_seguimiento', child: Text('En seguimiento')),
                DropdownMenuItem(value: 'resuelto', child: Text('Resuelto')),
              ],
              onChanged: (v) => estado = v,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim().isNotEmpty),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (!mounted || confirmed != true) return;
    try {
      final d = await _repo.addDiagnostico(_h.id, ctrl.text.trim(), estado: estado);
      setState(() => _diagnosticos = [..._diagnosticos, d]);
    } catch (e) {
      _snack('Error al guardar diagnóstico: $e');
    }
  }

  Future<void> _addVitales() async {
    final controllers = {
      'pa_sistolica': TextEditingController(),
      'pa_diastolica': TextEditingController(),
      'frecuencia_cardiaca': TextEditingController(),
      'frecuencia_respiratoria': TextEditingController(),
      'temperatura': TextEditingController(),
      'saturacion_oxigeno': TextEditingController(),
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Registrar signos vitales'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: _VitalField(ctrl: controllers['pa_sistolica']!, label: 'PA sistólica', hint: 'mmHg')),
                  const SizedBox(width: 8),
                  Expanded(child: _VitalField(ctrl: controllers['pa_diastolica']!, label: 'PA diastólica', hint: 'mmHg')),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _VitalField(ctrl: controllers['frecuencia_cardiaca']!, label: 'FC', hint: 'lpm')),
                  const SizedBox(width: 8),
                  Expanded(child: _VitalField(ctrl: controllers['frecuencia_respiratoria']!, label: 'FR', hint: 'rpm')),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _VitalField(ctrl: controllers['temperatura']!, label: 'Temperatura', hint: '°C')),
                  const SizedBox(width: 8),
                  Expanded(child: _VitalField(ctrl: controllers['saturacion_oxigeno']!, label: 'SpO₂', hint: '%')),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
        ],
      ),
    );
    double? parse(String key) {
      final v = controllers[key]!.text.trim();
      return v.isEmpty ? null : double.tryParse(v);
    }
    for (final c in controllers.values) c.dispose();
    if (!mounted || confirmed != true) return;
    try {
      final sv = await _repo.addSignosVitales(
        _h.id,
        paSistolica: parse('pa_sistolica'),
        paDiastolica: parse('pa_diastolica'),
        frecuenciaCardiaca: parse('frecuencia_cardiaca'),
        frecuenciaRespiratoria: parse('frecuencia_respiratoria'),
        temperatura: parse('temperatura'),
        saturacionOxigeno: parse('saturacion_oxigeno'),
      );
      setState(() => _vitales = [sv, ..._vitales]);
    } catch (e) {
      _snack('Error al guardar signos vitales: $e');
    }
  }

  Future<void> _addLab() async {
    final estudCtrl = TextEditingController();
    final resCtrl = TextEditingController();
    final unidadCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Agregar laboratorio'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: estudCtrl, autofocus: true,
                decoration: const InputDecoration(labelText: 'Estudio *', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: resCtrl,
                decoration: const InputDecoration(labelText: 'Resultado', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: unidadCtrl,
                decoration: const InputDecoration(labelText: 'Unidad', border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, estudCtrl.text.trim().isNotEmpty),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    final estudio = estudCtrl.text.trim();
    final resultado = resCtrl.text.trim();
    final unidad = unidadCtrl.text.trim();
    estudCtrl.dispose(); resCtrl.dispose(); unidadCtrl.dispose();
    if (!mounted || confirmed != true) return;
    try {
      final lab = await _repo.addLaboratorio(
        _h.id,
        nombreEstudio: estudio,
        resultado: resultado.isEmpty ? null : resultado,
        unidad: unidad.isEmpty ? null : unidad,
      );
      setState(() => _labs = [lab, ..._labs]);
    } catch (e) {
      _snack('Error al guardar laboratorio: $e');
    }
  }

  Future<void> _editDieta() async {
    final ctrl = TextEditingController(text: _dieta);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dieta y soluciones'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 5,
          decoration: const InputDecoration(
            hintText: 'Ej: Dieta blanda, suero fisiológico 500 mL IV…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
        ],
      ),
    );
    final texto = ctrl.text.trim();
    ctrl.dispose();
    if (!mounted || confirmed != true || texto.isEmpty) return;
    try {
      await _repo.setDieta(_h.id, texto);
      setState(() => _dieta = texto);
    } catch (e) {
      _snack('Error al guardar dieta: $e');
    }
  }

  Future<void> _addEspecial() async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Agregar especial'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 2,
          decoration: const InputDecoration(
            hintText: 'Ej: Aislamiento de contacto, O₂ a 2 L/min…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim().isNotEmpty),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    final texto = ctrl.text.trim();
    ctrl.dispose();
    if (!mounted || confirmed != true) return;
    try {
      await _repo.addEspecial(_h.id, texto);
      await _loadEspeciales();
    } catch (e) {
      _snack('Error al guardar especial: $e');
    }
  }

  Future<void> _editTratamiento() async {
    final ctrl = TextEditingController(text: _tratamiento);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tratamiento'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'Indicaciones de tratamiento…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
        ],
      ),
    );
    final texto = ctrl.text.trim();
    ctrl.dispose();
    if (!mounted || confirmed != true || texto.isEmpty) return;
    try {
      await _repo.setTratamiento(_h.id, texto);
      setState(() => _tratamiento = texto);
    } catch (e) {
      _snack('Error al guardar tratamiento: $e');
    }
  }

  Future<void> _addPendiente() async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Agregar pendiente'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 2,
          decoration: const InputDecoration(
            hintText: 'Ej: Resultado de hemograma, valoración por cardiología…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim().isNotEmpty),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    final texto = ctrl.text.trim();
    ctrl.dispose();
    if (!mounted || confirmed != true) return;
    try {
      final p = await _repo.addPendiente(_h.id, texto);
      setState(() => _pendientes = [..._pendientes, p]);
    } catch (e) {
      _snack('Error al guardar pendiente: $e');
    }
  }

  Future<void> _addProcedimiento() async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Agregar procedimiento'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Ej: Colocación de catéter venoso central…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim().isNotEmpty),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    final texto = ctrl.text.trim();
    ctrl.dispose();
    if (!mounted || confirmed != true) return;
    try {
      final proc = await _repo.addProcedimiento(_h.id, texto);
      setState(() => _procedimientos = [proc, ..._procedimientos]);
    } catch (e) {
      _snack('Error al guardar procedimiento: $e');
    }
  }

  void _snack(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final nombre = _h.pacienteNombre ?? 'Paciente';
    final expediente = _h.pacienteExpediente ?? '';

    return ApplicationScaffold(
      module: AppModule.clinic,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(nombre, style: const TextStyle(fontSize: 16)),
            if (expediente.isNotEmpty)
              Text(
                expediente,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Dar de alta',
            icon: const Icon(Icons.exit_to_app_outlined),
            onPressed: _darDeAlta,
          ),
        ],
      ),
      body: ClinicalContent(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            // ── Header: location + admission ──────────────────────────────────
            _SectionHeader(
              icon: Icons.bed_outlined,
              title: 'Ubicación e ingreso',
              trailing: IconButton.outlined(
                tooltip: 'Escanear QR de cama',
                icon: const Icon(Icons.qr_code_scanner_outlined, size: 20),
                onPressed: _escanearQrCama,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _InfoChip(label: 'Cama', value: _camaCodigoActual ?? 'Sin asignar'),
                  if (_h.habitacionCodigo != null)
                    _InfoChip(label: 'Habitación', value: _h.habitacionCodigo!),
                  _InfoChip(
                    label: 'Ingreso',
                    value: _formatDate(_h.ingresoEn),
                  ),
                  if (_h.motivoIngreso != null)
                    _InfoChip(label: 'Motivo', value: _h.motivoIngreso!),
                ],
              ),
            ),

            const Divider(height: 24),

            // ── Diagnósticos ──────────────────────────────────────────────────
            _ChivoSection(
              icon: Icons.medical_information_outlined,
              title: 'Diagnósticos',
              badgeCount: _dxLoaded ? _diagnosticos.length : null,
              initiallyExpanded: true,
              onExpand: () { if (!_dxLoaded) _loadDiagnosticos(); },
              loading: _dxLoading,
              onAdd: _addDiagnostico,
              emptyText: 'Sin diagnósticos registrados',
              children: _diagnosticos.map((d) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(d.descripcion),
                subtitle: d.estado != null ? Text(d.estado!) : null,
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: () async {
                    await _repo.deleteDiagnostico(d.id);
                    setState(() => _diagnosticos.remove(d));
                  },
                ),
              )).toList(),
            ),

            // ── Signos Vitales ────────────────────────────────────────────────
            _ChivoSection(
              icon: Icons.monitor_heart_outlined,
              title: 'Signos vitales',
              badgeCount: _vitLoaded ? _vitales.length : null,
              onExpand: () { if (!_vitLoaded) _loadVitales(); },
              loading: _vitLoading,
              onAdd: _addVitales,
              emptyText: 'Sin signos vitales registrados',
              children: _vitales.map((sv) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(sv.resumen),
                subtitle: Text(_formatDateTime(sv.medidoEn)),
              )).toList(),
            ),

            // ── Laboratorios ──────────────────────────────────────────────────
            _ChivoSection(
              icon: Icons.science_outlined,
              title: 'Laboratorios',
              badgeCount: _labLoaded ? _labs.length : null,
              onExpand: () { if (!_labLoaded) _loadLabs(); },
              loading: _labLoading,
              onAdd: _addLab,
              emptyText: 'Sin estudios registrados',
              children: _labs.map((lab) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(lab.nombreEstudio),
                subtitle: lab.resultado != null
                    ? Text('${lab.resultado}${lab.unidad != null ? ' ${lab.unidad}' : ''}')
                    : null,
                trailing: Text(
                  lab.fechaMuestra != null ? _formatDate(lab.fechaMuestra!) : '',
                  style: AppTheme.styles(context).supportingText,
                ),
              )).toList(),
            ),

            // ── Dieta y soluciones ────────────────────────────────────────────
            _ChivoSection(
              icon: Icons.restaurant_outlined,
              title: 'Dieta y soluciones',
              onExpand: () { if (!_dietaLoaded) _loadDieta(); },
              loading: _dietaLoading,
              addLabel: 'Editar',
              onAdd: _editDieta,
              emptyText: 'Sin dieta registrada',
              children: _dieta != null
                  ? [Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(_dieta!),
                    )]
                  : [],
            ),

            // ── Especiales ────────────────────────────────────────────────────
            _ChivoSection(
              icon: Icons.star_outline_rounded,
              title: 'Especiales',
              badgeCount: _espLoaded ? _especiales.length : null,
              onExpand: () { if (!_espLoaded) _loadEspeciales(); },
              loading: _espLoading,
              onAdd: _addEspecial,
              emptyText: 'Sin indicaciones especiales',
              children: _especiales.map((e) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(e['descripcion'] as String),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: () async {
                    await _repo.deleteEspecial(e['id'] as String);
                    setState(() => _especiales.remove(e));
                  },
                ),
              )).toList(),
            ),

            // ── Tratamiento ───────────────────────────────────────────────────
            _ChivoSection(
              icon: Icons.medication_outlined,
              title: 'Tratamiento',
              onExpand: () { if (!_tratLoaded) _loadTratamiento(); },
              loading: _tratLoading,
              addLabel: 'Editar',
              onAdd: _editTratamiento,
              emptyText: 'Sin tratamiento registrado',
              children: _tratamiento != null
                  ? [Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(_tratamiento!),
                    )]
                  : [],
            ),

            // ── Pendientes ────────────────────────────────────────────────────
            _ChivoSection(
              icon: Icons.checklist_outlined,
              title: 'Pendientes',
              badgeCount: _pendLoaded
                  ? _pendientes.where((p) => p.activo).length
                  : null,
              onExpand: () { if (!_pendLoaded) _loadPendientes(); },
              loading: _pendLoading,
              onAdd: _addPendiente,
              emptyText: 'Sin pendientes',
              children: _pendientes.map((p) => CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: !p.activo,
                title: Text(
                  p.descripcion,
                  style: TextStyle(
                    decoration: !p.activo ? TextDecoration.lineThrough : null,
                  ),
                ),
                subtitle: p.venceEn != null
                    ? Text('Vence: ${_formatDate(p.venceEn!)}')
                    : null,
                onChanged: (v) async {
                  final nuevoEstado = (v == true) ? 'completed' : 'pending';
                  await _repo.updatePendienteEstado(p.id, nuevoEstado);
                  _loadPendientes();
                },
              )).toList(),
            ),

            // ── Procedimientos ────────────────────────────────────────────────
            _ChivoSection(
              icon: Icons.engineering_outlined,
              title: 'Procedimientos',
              badgeCount: _procLoaded ? _procedimientos.length : null,
              onExpand: () { if (!_procLoaded) _loadProcedimientos(); },
              loading: _procLoading,
              onAdd: _addProcedimiento,
              emptyText: 'Sin procedimientos registrados',
              children: _procedimientos.map((proc) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(proc.descripcion),
                subtitle: Text(_formatDateTime(proc.realizadoEn)),
              )).toList(),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  String _formatDateTime(DateTime dt) {
    return '${_formatDate(dt)} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

// ── Shared section widget ─────────────────────────────────────────────────────

class _ChivoSection extends StatefulWidget {
  const _ChivoSection({
    required this.icon,
    required this.title,
    required this.onExpand,
    required this.loading,
    required this.onAdd,
    required this.children,
    required this.emptyText,
    this.badgeCount,
    this.addLabel = 'Agregar',
    this.initiallyExpanded = false,
    // colors is unused — theme is read from context in State
  });

  final IconData icon;
  final String title;
  final VoidCallback onExpand;
  final bool loading;
  final VoidCallback onAdd;
  final List<Widget> children;
  final String emptyText;
  final int? badgeCount;
  final String addLabel;
  final bool initiallyExpanded;

  @override
  State<_ChivoSection> createState() => _ChivoSectionState();
}

class _ChivoSectionState extends State<_ChivoSection> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
    if (_expanded) WidgetsBinding.instance.addPostFrameCallback((_) => widget.onExpand());
  }

  @override
  Widget build(BuildContext context) {
    final badge = widget.badgeCount;
    final colors = AppTheme.colors(context);
    return ExpansionTile(
      initiallyExpanded: widget.initiallyExpanded,
      leading: Icon(widget.icon, color: colors.primary),
      title: Row(
        children: [
          Text(widget.title),
          if (badge != null && badge > 0) ...[
            const SizedBox(width: 8),
            Badge(label: Text('$badge')),
          ],
        ],
      ),
      onExpansionChanged: (expanded) {
        _expanded = expanded;
        if (expanded) widget.onExpand();
      },
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      children: [
        if (widget.loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(),
          )
        else if (widget.children.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              widget.emptyText,
              style: AppTheme.styles(context).supportingText,
            ),
          )
        else
          ...widget.children,
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: widget.onAdd,
          icon: const Icon(Icons.add, size: 18),
          label: Text(widget.addLabel),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(20),
    ),
    child: RichText(
      text: TextSpan(
        style: Theme.of(context).textTheme.bodySmall,
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          TextSpan(text: value),
        ],
      ),
    ),
  );
}

class _VitalField extends StatelessWidget {
  const _VitalField({
    required this.ctrl,
    required this.label,
    required this.hint,
  });

  final TextEditingController ctrl;
  final String label, hint;

  @override
  Widget build(BuildContext context) => TextField(
    controller: ctrl,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      border: const OutlineInputBorder(),
      isDense: true,
    ),
  );
}
