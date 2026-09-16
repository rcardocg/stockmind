/// ═════════════════════════════════════════════
/// FILE: add_patient_screen.dart
/// PURPOSE: Pantalla para el registro de nuevos pacientes clínicos
/// STATUS: READY
/// NEXT PHASE: Preview de antecedentes y contacto de emergencia en Fase 2
/// ═════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/enums.dart';
import '../../models/patient_model.dart';
import '../../providers/patient_provider.dart';
import '../../utils/app_logger.dart';
import '../../widgets/custom_app_bar.dart';

// ╔════════════════════════╗
// ║ SCREENS / CLINIC       ║
// ╚════════════════════════╝

/// Opciones para los listados del formulario.
const _tiposSangre = ['', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
const _estadosCiviles = [
  '',
  'Soltera',
  'Casada',
  'Divorciada',
  'Viuda',
  'Unión Libre',
];

class AddPatientScreen extends ConsumerStatefulWidget {
  /// ─────────────────────────────────────
  /// SCREEN: AddPatientScreen
  /// PURPOSE: Registrar un nuevo expediente de paciente
  /// ROLE: CLINIC
  /// ─────────────────────────────────────
  const AddPatientScreen({super.key});

  @override
  ConsumerState<AddPatientScreen> createState() => _AddPatientScreenState();
}

class _AddPatientScreenState extends ConsumerState<AddPatientScreen> {
  // ╔═══════════════════════════════════════╗
  // ║ VARIABLES DE ESTADO
  // ╚═══════════════════════════════════════╝
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;
  String _errorMessage = '';

  final _expedienteCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();
  final _direccionCtrl = TextEditingController();
  final _profesionCtrl = TextEditingController();
  final _nitCtrl = TextEditingController();
  final _dpiCtrl = TextEditingController();
  final _seguroCompaniaCtrl = TextEditingController();
  final _seguroPolizaCtrl = TextEditingController();

  DateTime? _fechaNacimiento;
  String _tipoSangre = '';
  String _estadoCivil = '';

  // ╔═══════════════════════════════════════╗
  // ║ LIFECYCLE
  // ╚═══════════════════════════════════════╝
  @override
  void initState() {
    super.initState();
    AppLogger.log('ADD_PATIENT: Pantalla de alta inicializada');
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
    super.dispose();
  }

  // ╔═══════════════════════════════════════╗
  // ║ MÉTODOS DE NEGOCIO
  // ╚═══════════════════════════════════════╝
  Future<void> _pickFechaNacimiento() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaNacimiento ?? DateTime.now(),
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
      helpText: 'Fecha de nacimiento',
    );
    if (picked != null) {
      setState(() => _fechaNacimiento = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = '';
    });

    try {
      final patient = Patient(
        // El id se ignora en el insert (lo genera Postgres); placeholder para el assert del modelo.
        id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
        numeroExpediente: _expedienteCtrl.text.trim(),
        nombre: _nombreCtrl.text.trim(),
        email: _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
        telefono: _telefonoCtrl.text.trim().isEmpty
            ? null
            : _telefonoCtrl.text.trim(),
        fechaNacimiento: _fechaNacimiento,
        direccion: _direccionCtrl.text.trim().isEmpty
            ? null
            : _direccionCtrl.text.trim(),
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

      await ref.read(patientsProvider.notifier).addPatient(patient);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _errorMessage = 'No se pudo registrar: $e');
      AppLogger.error('ERROR_ADD_PATIENT', e);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ╔═══════════════════════════════════════╗
  // ║ UI BUILD
  // ╚═══════════════════════════════════════╝
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Registrar Paciente',
        role: UserRole.CLINIC,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _expedienteCtrl,
              decoration: const InputDecoration(
                labelText: 'Número de expediente *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              textCapitalization: TextCapitalization.characters,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Requerido' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nombreCtrl,
              decoration: const InputDecoration(
                labelText: 'Nombre completo *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              textCapitalization: TextCapitalization.words,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Requerido' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Correo',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    keyboardType: TextInputType.emailAddress,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _telefonoCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Teléfono',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    keyboardType: TextInputType.phone,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _pickFechaNacimiento,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Fecha de nacimiento',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      child: Text(
                        _fechaNacimiento == null
                            ? 'Seleccionar…'
                            : '${_fechaNacimiento!.day}/${_fechaNacimiento!.month}/${_fechaNacimiento!.year}',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _tipoSangre,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de sangre',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: _tiposSangre
                        .map((t) => DropdownMenuItem(
                              value: t,
                              child: Text(t.isEmpty ? '—' : t),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _tipoSangre = v ?? ''),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _estadoCivil,
                    decoration: const InputDecoration(
                      labelText: 'Estado civil',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: _estadosCiviles
                        .map((e) => DropdownMenuItem(
                              value: e,
                              child: Text(e.isEmpty ? '—' : e),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _estadoCivil = v ?? ''),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _profesionCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Profesión',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    textCapitalization: TextCapitalization.words,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _direccionCtrl,
              decoration: const InputDecoration(
                labelText: 'Dirección',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _nitCtrl,
                    decoration: const InputDecoration(
                      labelText: 'NIT',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _dpiCtrl,
                    decoration: const InputDecoration(
                      labelText: 'DPI',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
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
                      isDense: true,
                    ),
                    textCapitalization: TextCapitalization.words,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _seguroPolizaCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Seguro (póliza)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            if (_errorMessage.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                _errorMessage,
                style: const TextStyle(color: Colors.red, fontSize: 13),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0D9488),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_isSaving ? 'Guardando…' : 'Guardar Paciente'),
            ),
          ],
        ),
      ),
    );
  }
}