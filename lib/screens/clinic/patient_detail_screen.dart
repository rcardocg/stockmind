/// ═════════════════════════════════════════════
/// FILE: patient_detail_screen.dart
/// PURPOSE: Expediente del paciente con pestañas (Información personal / Consultas)
/// STATUS: READY
/// NEXT PHASE: Contactos de emergencia y archivos en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/consulta_model.dart';
import '../../models/patient_model.dart';
import '../../providers/consulta_provider.dart';
import '../../providers/patient_provider.dart';
import '../../utils/app_logger.dart';
import '../../widgets/consulta_card.dart';

// ╔════════════════════════╗
// ║ SCREENS / CLINIC       ║
// ╚════════════════════════╝

class PatientDetailScreen extends ConsumerStatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: PatientDetailScreen
  /// PURPOSE: Expediente detallado del paciente
  /// ROLE: CLINIC
  /// ─────────────────────────────────────
  final Patient patient;

  const PatientDetailScreen({super.key, required this.patient});

  @override
  ConsumerState<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends ConsumerState<PatientDetailScreen>
    with SingleTickerProviderStateMixin {
  // ╔═══════════════════════════════════════╗
  // ║ VARIABLES DE ESTADO
  // ╚═══════════════════════════════════════╝
  late Patient _patient = widget.patient;
  late bool _isEditing = false;
  bool _isSaving = false;
  String _errorMessage = '';

  late final TabController _tabController;
  int _tabIndex = 0;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _expedienteCtrl;
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _telefonoCtrl;
  late final TextEditingController _direccionCtrl;
  late final TextEditingController _profesionCtrl;
  late final TextEditingController _nitCtrl;
  late final TextEditingController _dpiCtrl;
  late final TextEditingController _seguroCompaniaCtrl;
  late final TextEditingController _seguroPolizaCtrl;
  DateTime? _fechaNacimiento;
  String _tipoSangre = '';
  String _estadoCivil = '';

  // ╔═══════════════════════════════════════╗
  // ║ LIFECYCLE
  // ╚═══════════════════════════════════════╝
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabIndex != _tabController.index) {
        setState(() => _tabIndex = _tabController.index);
      }
    });
    _syncControllers();
    AppLogger.log('PATIENT_DETAIL: Expediente de ${widget.patient.nombre}');
  }

  void _syncControllers() {
    _expedienteCtrl = TextEditingController(text: _patient.numeroExpediente);
    _nombreCtrl = TextEditingController(text: _patient.nombre);
    _emailCtrl = TextEditingController(text: _patient.email ?? '');
    _telefonoCtrl = TextEditingController(text: _patient.telefono ?? '');
    _direccionCtrl = TextEditingController(text: _patient.direccion ?? '');
    _profesionCtrl = TextEditingController(text: _patient.profesion ?? '');
    _nitCtrl = TextEditingController(text: _patient.nit ?? '');
    _dpiCtrl = TextEditingController(text: _patient.dpi ?? '');
    _seguroCompaniaCtrl =
        TextEditingController(text: _patient.seguroCompania ?? '');
    _seguroPolizaCtrl =
        TextEditingController(text: _patient.seguroPoliza ?? '');
    _fechaNacimiento = _patient.fechaNacimiento;
    _tipoSangre = _patient.tipoSangre ?? '';
    _estadoCivil = _patient.estadoCivil ?? '';
  }

  @override
  void dispose() {
    _expedienteCtrl.dispose();
    _nombreCtrl.dispose();
    _emailCtrl.dispose();
    _telefonoCtrl.dispose();
    _direccionCtrl.dispose();
    _profesionCtrl.dispose();
    _nitCtrl.dispose();
    _dpiCtrl.dispose();
    _seguroCompaniaCtrl.dispose();
    _seguroPolizaCtrl.dispose();
    _tabController.dispose();
    super.dispose();
  }

  // ╔═══════════════════════════════════════╗
  // ║ MÉTODOS DE NEGOCIO
  // ╚═══════════════════════════════════════╝
  String? _fmt(DateTime? d) =>
      d == null ? null : '${d.day}/${d.month}/${d.year}';

  Future<void> _pickFechaNacimiento() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaNacimiento ?? DateTime.now(),
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
      helpText: 'Fecha de nacimiento',
    );
    if (picked != null) setState(() => _fechaNacimiento = picked);
  }

  Future<void> _toggleEdit() async {
    if (!_isEditing) {
      setState(() {
        _isEditing = true;
        _errorMessage = '';
      });
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    await _save();
  }

  Future<void> _save() async {
    setState(() {
      _isSaving = true;
      _errorMessage = '';
    });
    try {
      final updated = Patient(
        id: _patient.id,
        numeroExpediente: _expedienteCtrl.text.trim(),
        nombre: _nombreCtrl.text.trim(),
        email: _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
        telefono:
            _telefonoCtrl.text.trim().isEmpty ? null : _telefonoCtrl.text.trim(),
        fechaNacimiento: _fechaNacimiento,
        direccion:
            _direccionCtrl.text.trim().isEmpty ? null : _direccionCtrl.text.trim(),
        tipoSangre: _tipoSangre.isEmpty ? null : _tipoSangre,
        estadoCivil: _estadoCivil.isEmpty ? null : _estadoCivil,
        profesion: _profesionCtrl.text.trim().isEmpty
            ? null
            : _profesionCtrl.text.trim(),
        nit: _nitCtrl.text.trim().isEmpty ? null : _nitCtrl.text.trim(),
        dpi: _dpiCtrl.text.trim().isEmpty ? null : _dpiCtrl.text.trim(),
        seguroCompania: _seguroCompaniaCtrl.text.trim().isEmpty
            ? null
            : _seguroCompaniaCtrl.text.trim(),
        seguroPoliza: _seguroPolizaCtrl.text.trim().isEmpty
            ? null
            : _seguroPolizaCtrl.text.trim(),
      );

      await ref.read(patientsProvider.notifier).updatePatient(updated);
      if (mounted) {
        setState(() {
          _patient = updated;
          _isEditing = false;
        });
      }
    } catch (e) {
      setState(() => _errorMessage = 'No se pudo actualizar: $e');
      AppLogger.error('ERROR_UPDATE_PATIENT', e);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar paciente?'),
        content: Text(
          'Se eliminará el expediente de "${_patient.nombre}" junto con sus citas y consultas asociadas. Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(patientsProvider.notifier).deletePatient(_patient.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _errorMessage = 'No se pudo eliminar: $e');
      AppLogger.error('ERROR_DELETE_PATIENT', e);
    }
  }

  Future<void> _showConsultaForm([Consulta? consulta]) async {
    final isEditing = consulta != null;
    final result = await showDialog<Consulta>(
      context: context,
      builder: (context) => _ConsultaDialog(
        pacienteId: _patient.id,
        consultaOriginal: consulta,
      ),
    );
    if (result == null || !mounted) return;
    try {
      final notifier = ref.read(consultasProvider(_patient.id).notifier);
      if (isEditing) {
        await notifier.updateConsulta(result);
      } else {
        await notifier.addConsulta(result);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEditing
                ? 'No se pudo actualizar la consulta: $e'
                : 'No se pudo registrar la consulta: $e'),
          ),
        );
      }
      AppLogger.error(
          isEditing ? 'ERROR_UPDATE_CONSULTA' : 'ERROR_ADD_CONSULTA', e);
    }
  }

  Future<void> _confirmDeleteConsulta(Consulta consulta) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar consulta?'),
        content: Text(
          'Se eliminará la consulta del ${_fmt(consulta.fechaConsulta)}. Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(consultasProvider(_patient.id).notifier)
          .deleteConsulta(consulta.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo eliminar: $e')),
        );
      }
      AppLogger.error('ERROR_DELETE_CONSULTA', e);
    }
  }

  // ╔═══════════════════════════════════════╗
  // ║ UI HELPERS
  // ╚═══════════════════════════════════════╝
  Widget _infoRow(IconData icon, String label, String value) {
    return ListTile(
      dense: true,
      leading: Icon(icon, size: 20, color: AppTheme.primary),
      title: Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
      subtitle: Text(
        value,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _buildInformacionTab() {
    if (!_isEditing) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          const SizedBox(height: 8),
          _infoRow(Icons.numbers_rounded, 'Número de expediente', _patient.numeroExpediente),
          _infoRow(Icons.person_rounded, 'Nombre completo', _patient.nombre),
          _infoRow(Icons.email_rounded, 'Correo', _patient.email ?? '—'),
          _infoRow(Icons.phone_rounded, 'Teléfono', _patient.telefono ?? '—'),
          _infoRow(Icons.cake_rounded, 'Fecha de nacimiento', _fmt(_patient.fechaNacimiento) ?? '—'),
          _infoRow(Icons.bloodtype_rounded, 'Tipo de sangre', _patient.tipoSangre ?? '—'),
          _infoRow(Icons.family_restroom_rounded, 'Estado civil', _patient.estadoCivil ?? '—'),
          _infoRow(Icons.work_rounded, 'Profesión', _patient.profesion ?? '—'),
          _infoRow(Icons.home_rounded, 'Dirección', _patient.direccion ?? '—'),
          _infoRow(Icons.badge_rounded, 'NIT', _patient.nit ?? '—'),
          _infoRow(Icons.credit_card_rounded, 'DPI', _patient.dpi ?? '—'),
          _infoRow(Icons.health_and_safety_rounded, 'Seguro (compañía)', _patient.seguroCompania ?? '—'),
          _infoRow(Icons.description_rounded, 'Seguro (póliza)', _patient.seguroPoliza ?? '—'),
          if (_errorMessage.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(_errorMessage,
                  style: const TextStyle(color: AppTheme.error, fontSize: 13)),
            ),
          ],
        ],
      );
    }

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _expedienteCtrl,
            decoration: const InputDecoration(
                labelText: 'Número de expediente *',
                border: OutlineInputBorder(),
                isDense: true),
            textCapitalization: TextCapitalization.characters,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nombreCtrl,
            decoration: const InputDecoration(
                labelText: 'Nombre completo *',
                border: OutlineInputBorder(),
                isDense: true),
            textCapitalization: TextCapitalization.words,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _emailCtrl,
            decoration: const InputDecoration(
                labelText: 'Correo', border: OutlineInputBorder(), isDense: true),
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _telefonoCtrl,
            decoration: const InputDecoration(
                labelText: 'Teléfono', border: OutlineInputBorder(), isDense: true),
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: _pickFechaNacimiento,
            child: InputDecorator(
              decoration: const InputDecoration(
                  labelText: 'Fecha de nacimiento',
                  border: OutlineInputBorder(),
                  isDense: true),
              child: Text(_fmt(_fechaNacimiento) ?? 'Seleccionar…'),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _tipoSangre,
            decoration: const InputDecoration(
                labelText: 'Tipo de sangre',
                border: OutlineInputBorder(),
                isDense: true),
            items: const ['', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']
                .map((t) =>
                    DropdownMenuItem(value: t, child: Text(t.isEmpty ? '—' : t)))
                .toList(),
            onChanged: (v) => setState(() => _tipoSangre = v ?? ''),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _estadoCivil,
            decoration: const InputDecoration(
                labelText: 'Estado civil',
                border: OutlineInputBorder(),
                isDense: true),
            items: const ['', 'Soltera', 'Casada', 'Divorciada', 'Viuda', 'Unión Libre']
                .map((e) =>
                    DropdownMenuItem(value: e, child: Text(e.isEmpty ? '—' : e)))
                .toList(),
            onChanged: (v) => setState(() => _estadoCivil = v ?? ''),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _profesionCtrl,
            decoration: const InputDecoration(
                labelText: 'Profesión', border: OutlineInputBorder(), isDense: true),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _direccionCtrl,
            decoration: const InputDecoration(
                labelText: 'Dirección', border: OutlineInputBorder(), isDense: true),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                    controller: _nitCtrl,
                    decoration: const InputDecoration(
                        labelText: 'NIT', border: OutlineInputBorder(), isDense: true)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                    controller: _dpiCtrl,
                    decoration: const InputDecoration(
                        labelText: 'DPI', border: OutlineInputBorder(), isDense: true)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                    controller: _seguroCompaniaCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Seguro (compañía)',
                        border: OutlineInputBorder(),
                        isDense: true)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                    controller: _seguroPolizaCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Seguro (póliza)',
                        border: OutlineInputBorder(),
                        isDense: true)),
              ),
            ],
          ),
          if (_errorMessage.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_errorMessage,
                style: const TextStyle(color: AppTheme.error, fontSize: 13)),
          ],
        ],
      ),
    );
  }

  Widget _buildConsultasTab() {
    final consultasAsync = ref.watch(consultasProvider(_patient.id));

    return consultasAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Error al cargar consultas:\n$e',
              textAlign: TextAlign.center),
        ),
      ),
      data: (consultas) {
        if (consultas.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.medical_services_outlined,
                      size: 48, color: AppTheme.textMuted),
                  const SizedBox(height: 12),
                  const Text('Sin consultas registradas.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _showConsultaForm,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Nueva Consulta'),
                  ),
                ],
              ),
            ),
          );
        }
        return Column(
          children: [
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(top: 8, bottom: 96),
                itemCount: consultas.length,
                itemBuilder: (context, index) {
                  final consulta = consultas[index];
                  return ConsultaCard(
                    consulta: consulta,
                    onEdit: () => _showConsultaForm(consulta),
                    onDelete: () => _confirmDeleteConsulta(consulta),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_patient.nombre,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Información'),
            Tab(text: 'Consultas'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildInformacionTab(),
          _buildConsultasTab(),
        ],
      ),
      floatingActionButton: _isEditing
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.medical_information_rounded),
              label: const Text('Nueva Consulta'),
              onPressed: _showConsultaForm,
            ),
      bottomNavigationBar: _tabIndex == 0
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isSaving ? null : _toggleEdit,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primary,
                          side: const BorderSide(color: AppTheme.primary),
                        ),
                        icon: Icon(_isEditing
                            ? Icons.save_rounded
                            : Icons.edit_rounded),
                        label: Text(_isEditing
                            ? (_isSaving ? 'Guardando…' : 'Guardar Cambios')
                            : 'Editar Datos'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    IconButton.filled(
                      tooltip: 'Eliminar paciente',
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.error,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.delete_forever_rounded),
                      onPressed: _isSaving ? null : _confirmDelete,
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}

// ╔════════════════════════════════════════════
// ║ DIALOG: NUEVA / EDICIÓN DE CONSULTA
// ╚════════════════════════════════════════════

/// Formulario (modal) para registrar o editar una consulta obstétrica.
/// Si recibe `consultaOriginal`, precarga los datos y al guardar conserva
/// el mismo `id`. Aplica un ancho fijo para que el contenido (ej. palabras
/// largas) no modifique el tamaño del diálogo.
class _ConsultaDialog extends StatefulWidget {
  final String pacienteId;
  final Consulta? consultaOriginal;

  const _ConsultaDialog({required this.pacienteId, this.consultaOriginal});

  @override
  State<_ConsultaDialog> createState() => _ConsultaDialogState();
}

class _ConsultaDialogState extends State<_ConsultaDialog> {
  final _formKey = GlobalKey<FormState>();
  late DateTime _fecha;
  late DateTime? _fpp;

  late final TextEditingController _gCtrl;
  late final TextEditingController _pCtrl;
  late final TextEditingController _aCtrl;
  late final TextEditingController _cCtrl;
  late final TextEditingController _urCtrl;
  late final TextEditingController _pesoCtrl;
  late final TextEditingController _paCtrl;
  late final TextEditingController _auCtrl;
  late final TextEditingController _fcfCtrl;
  late final TextEditingController _dxCtrl;
  late final TextEditingController _ttoCtrl;
  late final TextEditingController _planCtrl;

  bool get _isEditing => widget.consultaOriginal != null;

  @override
  void initState() {
    super.initState();
    final c = widget.consultaOriginal;
    _fecha = c?.fechaConsulta ?? DateTime.now();
    _fpp = c?.fpp;

    _gCtrl = TextEditingController(text: c?.g ?? '');
    _pCtrl = TextEditingController(text: c?.p ?? '');
    _aCtrl = TextEditingController(text: c?.a ?? '');
    _cCtrl = TextEditingController(text: c?.c ?? '');
    _urCtrl = TextEditingController(text: c?.ur ?? '');
    _pesoCtrl = TextEditingController(text: c?.peso ?? '');
    _paCtrl = TextEditingController(text: c?.presionArterial ?? '');
    _auCtrl = TextEditingController(text: c?.alturaUterina ?? '');
    _fcfCtrl = TextEditingController(text: c?.frecuenciaFetal ?? '');
    _dxCtrl = TextEditingController(text: c?.diagnostico ?? '');
    _ttoCtrl = TextEditingController(text: c?.tratamiento ?? '');
    _planCtrl = TextEditingController(text: c?.plan ?? '');
  }

  @override
  void dispose() {
    _gCtrl.dispose();
    _pCtrl.dispose();
    _aCtrl.dispose();
    _cCtrl.dispose();
    _urCtrl.dispose();
    _pesoCtrl.dispose();
    _paCtrl.dispose();
    _auCtrl.dispose();
    _fcfCtrl.dispose();
    _dxCtrl.dispose();
    _ttoCtrl.dispose();
    _planCtrl.dispose();
    super.dispose();
  }

  String? _emptiable(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _pickFecha() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Fecha de consulta',
    );
    if (picked != null) setState(() => _fecha = picked);
  }

  Future<void> _pickFpp() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fpp ?? DateTime.now().add(const Duration(days: 280)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'FPP (fecha probable de parto)',
    );
    if (picked != null) setState(() => _fpp = picked);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final consulta = Consulta(
      id: widget.consultaOriginal?.id ??
          'pending-${DateTime.now().microsecondsSinceEpoch}',
      pacienteId: widget.pacienteId,
      fechaConsulta: _fecha,
      g: _emptiable(_gCtrl),
      p: _emptiable(_pCtrl),
      a: _emptiable(_aCtrl),
      c: _emptiable(_cCtrl),
      fpp: _fpp,
      ur: _emptiable(_urCtrl),
      peso: _emptiable(_pesoCtrl),
      presionArterial: _emptiable(_paCtrl),
      alturaUterina: _emptiable(_auCtrl),
      frecuenciaFetal: _emptiable(_fcfCtrl),
      diagnostico: _emptiable(_dxCtrl),
      tratamiento: _emptiable(_ttoCtrl),
      plan: _emptiable(_planCtrl),
    );
    Navigator.pop(context, consulta);
  }

  Widget _field(
    TextEditingController ctrl,
    String label, {
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: ctrl,
        decoration: InputDecoration(
            labelText: label, border: const OutlineInputBorder(), isDense: true),
        keyboardType: keyboardType,
        maxLines: maxLines,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
      backgroundColor: AppTheme.surface,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderSubtle),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
              child: Text(
                _isEditing ? 'Editar Consulta' : 'Nueva Consulta',
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InkWell(
                        onTap: _pickFecha,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                              labelText: 'Fecha de consulta',
                              border: OutlineInputBorder(),
                              isDense: true),
                          child: Text(
                              '${_fecha.day}/${_fecha.month}/${_fecha.year}'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _field(_gCtrl, 'G')),
                          const SizedBox(width: 8),
                          Expanded(child: _field(_pCtrl, 'P')),
                          const SizedBox(width: 8),
                          Expanded(child: _field(_aCtrl, 'A')),
                          const SizedBox(width: 8),
                          Expanded(child: _field(_cCtrl, 'C')),
                        ],
                      ),
                      InkWell(
                        onTap: _pickFpp,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                              labelText: 'FPP (fecha probable de parto)',
                              border: OutlineInputBorder(),
                              isDense: true),
                          child: Text(_fpp == null
                              ? 'Seleccionar…'
                              : '${_fpp!.day}/${_fpp!.month}/${_fpp!.year}'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _field(_urCtrl, 'UR'),
                      _field(_pesoCtrl, 'Peso (kg)',
                          keyboardType: TextInputType.number),
                      Row(
                        children: [
                          Expanded(child: _field(_paCtrl, 'Presión arterial')),
                          const SizedBox(width: 8),
                          Expanded(child: _field(_auCtrl, 'Altura uterina (cm)')),
                          const SizedBox(width: 8),
                          Expanded(child: _field(_fcfCtrl, 'Frecuencia fetal')),
                        ],
                      ),
                      _field(_dxCtrl, 'Diagnóstico', maxLines: 2),
                      _field(_ttoCtrl, 'Tratamiento', maxLines: 2),
                      _field(_planCtrl, 'Plan', maxLines: 2),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.save_rounded, size: 18),
                    label: Text(_isEditing ? 'Guardar cambios' : 'Guardar'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
