/// ═════════════════════════════════════════════
/// FILE: patient_detail_screen.dart
/// PURPOSE: Expediente clínico integral del paciente (Información, Contacto de emergencia, Consultas y Citas)
/// STATUS: READY
/// NEXT PHASE: Archivos adjuntos y recetas en PDF en Fase 3
/// ═════════════════════════════════════════════

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../widgets/clinical_layout.dart';
import '../../models/appointment_model.dart';
import '../../models/consulta_model.dart';
import '../../models/contacto_emergencia_model.dart';
import '../../models/especialidad_model.dart';
import '../../models/especialidad_tipo.dart';
import '../../models/patient_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/consulta_provider.dart';
import '../../providers/especialidad_provider.dart';
import '../../providers/patient_provider.dart';
import '../../repositories/organization_repository.dart';
import '../../utils/app_logger.dart';
import '../../widgets/appointment_card.dart';
import '../../widgets/consulta_card.dart';
import 'consulta_form_screen.dart';
import 'patient_historico_tab.dart';

// ╔════════════════════════╗
// ║ SCREENS / CLINIC       ║
// ╚════════════════════════╝

class PatientDetailScreen extends ConsumerStatefulWidget {
  final Patient patient;
  final ClinicScope scopeInicial;

  const PatientDetailScreen({
    super.key,
    required this.patient,
    this.scopeInicial = ClinicScope.todas,
  });

  @override
  ConsumerState<PatientDetailScreen> createState() =>
      _PatientDetailScreenState();
}

class _PatientDetailScreenState extends ConsumerState<PatientDetailScreen>
    with SingleTickerProviderStateMixin {
  late Patient _patient = widget.patient;
  late bool _isEditing = false;
  bool _isSaving = false;
  String _errorMessage = '';

  late bool _isAsistente;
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

  // Contacto de Emergencia
  ContactoEmergencia? _contactoEmergencia;
  bool _isLoadingContacto = false;
  final _contactoNombreCtrl = TextEditingController();
  final _contactoTelCtrl = TextEditingController();
  String _contactoTipoSangre = '';

  @override
  void initState() {
    super.initState();
    _isAsistente = ref.read(organizationContextProvider)?.agenda ?? false;
    _tabController = TabController(length: _isAsistente ? 2 : 4, vsync: this);
    _tabController.addListener(() {
      if (_tabIndex != _tabController.index) {
        setState(() => _tabIndex = _tabController.index);
      }
    });
    _syncControllers();
    _loadContactoEmergencia();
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
    _seguroCompaniaCtrl = TextEditingController(
      text: _patient.seguroCompania ?? '',
    );
    _seguroPolizaCtrl = TextEditingController(
      text: _patient.seguroPoliza ?? '',
    );
    _fechaNacimiento = _patient.fechaNacimiento;
    _tipoSangre = _patient.tipoSangre ?? '';
    _estadoCivil = _patient.estadoCivil ?? '';
  }

  Future<void> _loadContactoEmergencia() async {
    setState(() => _isLoadingContacto = true);
    try {
      final repo = ref.read(patientRepositoryProvider);
      final c = await repo.getContactoEmergencia(_patient.id);
      if (mounted) {
        setState(() {
          _contactoEmergencia = c;
          if (c != null) {
            _contactoNombreCtrl.text = c.nombre;
            _contactoTelCtrl.text = c.telefono;
            _contactoTipoSangre = c.tipoSangre ?? '';
          }
        });
      }
    } catch (e) {
      AppLogger.warning('No se pudo cargar contacto de emergencia: $e');
    } finally {
      if (mounted) setState(() => _isLoadingContacto = false);
    }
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
    _contactoNombreCtrl.dispose();
    _contactoTelCtrl.dispose();
    _tabController.dispose();
    super.dispose();
  }

  String? _fmt(DateTime? d) =>
      d == null ? null : '${d.day}/${d.month}/${d.year}';

  Future<void> _pickFechaNacimiento() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaNacimiento ?? DateTime.now(),
      firstDate: DateTime(1920),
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

      await ref.read(patientsProvider.notifier).updatePatient(updated);

      // Guardar contacto de emergencia si se llenó
      if (_contactoNombreCtrl.text.trim().isNotEmpty &&
          _contactoTelCtrl.text.trim().isNotEmpty) {
        final nuevoContacto = ContactoEmergencia(
          id:
              _contactoEmergencia?.id ??
              'pending-${DateTime.now().microsecondsSinceEpoch}',
          pacienteId: _patient.id,
          nombre: _contactoNombreCtrl.text.trim(),
          telefono: _contactoTelCtrl.text.trim(),
          tipoSangre: _contactoTipoSangre.isEmpty ? null : _contactoTipoSangre,
        );
        await ref
            .read(patientRepositoryProvider)
            .saveContactoEmergencia(nuevoContacto);
        _contactoEmergencia = nuevoContacto;
      }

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
        title: const Text('¿Dar de baja al paciente?'),
        content: Text(
          'Se marcará como inactivo el expediente de "${_patient.nombre}". Su historial se preservará para trazabilidad.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.colors(context).error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmar Baja'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(patientsProvider.notifier).deletePatient(_patient.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _errorMessage = 'No se pudo dar de baja: $e');
      AppLogger.error('ERROR_DELETE_PATIENT', e);
    }
  }

  ClinicScope _scope() {
    if (widget.scopeInicial != ClinicScope.todas) return widget.scopeInicial;
    // El scope puede llegar por argumentos de ruta junto al paciente.
    // Se lee en build (con context); aquí fallback sin filtro.
    return ClinicScope.todas;
  }

  String? _scopeId() {
    final scope = _scope();
    final lista =
        ref.read(especialidadesProvider).valueOrNull ?? const <Especialidad>[];
    return scopeEspecialidadId(lista, scope);
  }

  Future<void> _abrirFormularioConsulta([Consulta? consulta]) async {
    final scope = _scope();
    final scopeId = _scopeId();
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => ConsultaFormScreen(
          params: ConsultaFormParams(
            patient: _patient,
            consultaOriginal: consulta,
            // Con scope, la FK queda fijada al área del módulo.
            especialidadIdInicial: consulta?.especialidadId ?? scopeId,
            bloquearEspecialidad: scope != ClinicScope.todas,
          ),
        ),
      ),
    );

    if (result == true) {
      ref.read(consultasProvider(_patient.id).notifier).refresh();
      ref.read(appointmentsProvider.notifier).refresh();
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
              backgroundColor: AppTheme.colors(context).error,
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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo eliminar: $e')));
      }
      AppLogger.error('ERROR_DELETE_CONSULTA', e);
    }
  }

  Widget _infoRow(IconData icon, String label, String value,
      {String? waPhone}) {
    final showWa =
        waPhone != null && waPhone.isNotEmpty && _isAsistente;
    return ListTile(
      dense: true,
      leading: Icon(icon, size: 20, color: AppTheme.colors(context).primary),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: AppTheme.colors(context).textSecondary,
        ),
      ),
      subtitle: Text(
        value,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
      trailing: showWa
          ? Tooltip(
              message: 'Enviar WhatsApp',
              child: IconButton(
                icon: const Icon(
                  Icons.chat_rounded,
                  color: Color(0xFF25D366),
                ),
                onPressed: () {
                  final clean =
                      waPhone.replaceAll(RegExp(r'[^\d+]'), '');
                  launchUrl(
                    Uri.parse('https://wa.me/$clean'),
                    mode: LaunchMode.externalApplication,
                  );
                },
              ),
            )
          : null,
    );
  }

  Widget _buildInformacionTab() {
    if (!_isEditing) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          const SizedBox(height: 8),
          _infoRow(
            Icons.numbers_rounded,
            'Número de expediente',
            _patient.numeroExpediente,
          ),
          _infoRow(Icons.person_rounded, 'Nombre completo', _patient.nombre),
          _infoRow(Icons.email_rounded, 'Correo', _patient.email ?? '—'),
          _infoRow(
            Icons.phone_rounded,
            'Teléfono',
            _patient.telefono ?? '—',
            waPhone: _patient.telefono,
          ),
          _infoRow(
            Icons.cake_rounded,
            'Fecha de nacimiento',
            _fmt(_patient.fechaNacimiento) ?? '—',
          ),
          _infoRow(
            Icons.bloodtype_rounded,
            'Tipo de sangre',
            _patient.tipoSangre ?? '—',
          ),
          _infoRow(
            Icons.family_restroom_rounded,
            'Estado civil',
            _patient.estadoCivil ?? '—',
          ),
          _infoRow(Icons.work_rounded, 'Profesión', _patient.profesion ?? '—'),
          _infoRow(Icons.home_rounded, 'Dirección', _patient.direccion ?? '—'),
          _infoRow(Icons.badge_rounded, 'NIT', _patient.nit ?? '—'),
          _infoRow(Icons.credit_card_rounded, 'DPI', _patient.dpi ?? '—'),
          _infoRow(
            Icons.health_and_safety_rounded,
            'Seguro (compañía)',
            _patient.seguroCompania ?? '—',
          ),
          _infoRow(
            Icons.description_rounded,
            'Seguro (póliza)',
            _patient.seguroPoliza ?? '—',
          ),

          const Divider(height: 32),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'CONTACTO DE EMERGENCIA',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.6,
                color: AppTheme.colors(context).textSecondary,
              ),
            ),
          ),
          if (_isLoadingContacto) ...[
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          ] else if (_contactoEmergencia != null) ...[
            _infoRow(
              Icons.contact_phone_rounded,
              'Contacto',
              _contactoEmergencia!.nombre,
            ),
            _infoRow(
              Icons.phone_in_talk_rounded,
              'Teléfono de urgencia',
              _contactoEmergencia!.telefono,
              waPhone: _contactoEmergencia!.telefono,
            ),
            if (_contactoEmergencia!.tipoSangre != null)
              _infoRow(
                Icons.bloodtype_outlined,
                'Tipo de sangre',
                _contactoEmergencia!.tipoSangre!,
              ),
          ] else ...[
            Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Sin contacto de emergencia registrado. Pulsa "Editar Datos" para agregar uno.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppTheme.colors(context).textMuted,
                ),
              ),
            ),
          ],

          if (_errorMessage.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _errorMessage,
                style: TextStyle(
                  color: AppTheme.colors(context).error,
                  fontSize: 13,
                ),
              ),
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
              isDense: true,
            ),
            textCapitalization: TextCapitalization.words,
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Requerido' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _emailCtrl,
            decoration: const InputDecoration(
              labelText: 'Correo',
              isDense: true,
            ),
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _telefonoCtrl,
            decoration: const InputDecoration(
              labelText: 'Teléfono',
              isDense: true,
            ),
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: _pickFechaNacimiento,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Fecha de nacimiento',
                isDense: true,
              ),
              child: Text(_fmt(_fechaNacimiento) ?? 'Seleccionar…'),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _tipoSangre,
            decoration: const InputDecoration(
              labelText: 'Tipo de sangre',
              isDense: true,
            ),
            items: const ['', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-']
                .map(
                  (t) => DropdownMenuItem(
                    value: t,
                    child: Text(t.isEmpty ? '—' : t),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _tipoSangre = v ?? ''),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _estadoCivil,
            decoration: const InputDecoration(
              labelText: 'Estado civil',
              isDense: true,
            ),
            items:
                const [
                      '',
                      'Soltera',
                      'Casada',
                      'Divorciada',
                      'Viuda',
                      'Unión Libre',
                    ]
                    .map(
                      (e) => DropdownMenuItem(
                        value: e,
                        child: Text(e.isEmpty ? '—' : e),
                      ),
                    )
                    .toList(),
            onChanged: (v) => setState(() => _estadoCivil = v ?? ''),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _profesionCtrl,
            decoration: const InputDecoration(
              labelText: 'Profesión',
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _direccionCtrl,
            decoration: const InputDecoration(
              labelText: 'Dirección',
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          AdaptiveClinicalPanels(
            minPanelWidth: 220,
            maxColumns: 3,
            children: [
              TextFormField(
                controller: _nitCtrl,
                decoration: const InputDecoration(
                  labelText: 'NIT',
                  isDense: true,
                ),
              ),
              TextFormField(
                controller: _dpiCtrl,
                decoration: const InputDecoration(
                  labelText: 'DPI',
                  isDense: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AdaptiveClinicalPanels(
            minPanelWidth: 220,
            maxColumns: 3,
            children: [
              TextFormField(
                controller: _seguroCompaniaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Seguro (compañía)',
                  isDense: true,
                ),
              ),
              TextFormField(
                controller: _seguroPolizaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Seguro (póliza)',
                  isDense: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 8),
          const Text(
            'Contacto de Emergencia',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _contactoNombreCtrl,
            decoration: const InputDecoration(
              labelText: 'Nombre del contacto de emergencia',
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _contactoTelCtrl,
            decoration: const InputDecoration(
              labelText: 'Teléfono de urgencia',
              isDense: true,
            ),
            keyboardType: TextInputType.phone,
          ),
          if (_errorMessage.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage,
              style: TextStyle(
                color: AppTheme.colors(context).error,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConsultasTab() {
    final consultasAsync = ref.watch(consultasProvider(_patient.id));
    final especialidadesAsync = ref.watch(especialidadesProvider);
    final scope = _scope();
    final scopeId = _scopeId();
    // Emergencia no maneja citas: se oculta la acción de agendar seguimiento.

    return consultasAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Error al cargar consultas:\n$e',
            textAlign: TextAlign.center,
          ),
        ),
      ),
      data: (consultas) {
        final visibles = scopeId == null
            ? consultas
            : consultas.where((c) => c.especialidadId == scopeId).toList();
        if (visibles.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.medical_services_outlined,
                    size: 48,
                    color: AppTheme.colors(context).textMuted,
                  ),
                  const SizedBox(height: 12),
                  const Text('Sin atenciones clínicas registradas.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => _abrirFormularioConsulta(),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Iniciar Atención Médica'),
                  ),
                ],
              ),
            ),
          );
        }

        final espMap = {
          for (final e in especialidadesAsync.valueOrNull ?? <Especialidad>[])
            e.id: e.nombre,
        };

        return ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: 96),
          itemCount: visibles.length,
          itemBuilder: (context, index) {
            final consulta = visibles[index];
            return ConsultaCard(
              consulta: consulta,
              especialidadNombre: espMap[consulta.especialidadId],
              derivadoANombre: espMap[consulta.derivadoAEspecialidadId],
              onEdit: () => _abrirFormularioConsulta(consulta),
              onDelete: () => _confirmDeleteConsulta(consulta),
              onAgendarSeguimiento: scope == ClinicScope.emergencia
                  ? null
                  : () async {
                      if (consulta.fechaSeguimiento == null) return;
                      final nuevaCita = Appointment(
                        id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
                        patientId: _patient.id,
                        especialidadId: consulta.especialidadId,
                        fechaCita: consulta.fechaSeguimiento!,
                        horaCita: '09:00:00',
                        motivo:
                            'Seguimiento de consulta del ${_fmt(consulta.fechaConsulta)}',
                        estado: 'pendiente',
                      );
                      await ref
                          .read(appointmentsProvider.notifier)
                          .addAppointment(nuevaCita);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppTheme.colors(context).success,
                            content: Text(
                              'Cita de seguimiento agendada en el calendario',
                            ),
                          ),
                        );
                      }
                    },
            );
          },
        );
      },
    );
  }

  Widget _buildHistoricoTab() {
    final consultasAsync = ref.watch(consultasProvider(_patient.id));
    return consultasAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (consultas) => PatientHistoricoTab(consultas: consultas),
    );
  }

  Widget _buildCitasTab() {
    final citasAsync = ref.watch(appointmentsProvider);
    final especialidadesAsync = ref.watch(especialidadesProvider);
    final scope = _scope();
    final scopeId = _scopeId();

    // Emergencia no maneja citas: toda atención es por ingreso directo.
    if (scope == ClinicScope.emergencia) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Emergencia no maneja citas.\nLas atenciones se registran por ingreso directo en el historial.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.colors(context).textSecondary),
          ),
        ),
      );
    }

    return citasAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (citas) {
        final citasPaciente = citas
            .where((c) => c.patientId == _patient.id)
            .where((c) => scopeId == null || c.especialidadId == scopeId)
            .toList();

        if (citasPaciente.isEmpty) {
          return Center(
            child: Text(
              'No hay citas programadas para este paciente.',
              style: TextStyle(color: AppTheme.colors(context).textSecondary),
            ),
          );
        }

        final espMap = {
          for (final e in especialidadesAsync.valueOrNull ?? <Especialidad>[])
            e.id: e.nombre,
        };

        return ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: 96),
          itemCount: citasPaciente.length,
          itemBuilder: (context, index) {
            final cita = citasPaciente[index];
            return AppointmentCard(
              appointment: cita,
              patientName: _patient.nombre,
              especialidadNombre: espMap[cita.especialidadId],
              onIniciarConsulta:
                  cita.estado != 'atendida' && cita.estado != 'cancelada'
                  ? () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ConsultaFormScreen(
                          params: ConsultaFormParams(
                            patient: _patient,
                            citaOrigen: cita,
                            especialidadIdInicial: cita.especialidadId,
                            bloquearEspecialidad: scope != ClinicScope.todas,
                          ),
                        ),
                      ),
                    )
                  : null,
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ApplicationScaffold(
      module: AppModule.clinic,
      clinicalSection: ClinicalSection.patients,
      appBar: AppBar(
        title: Text(
          _patient.nombre,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        bottom: TabBar(
          isScrollable: true,
          controller: _tabController,
          tabs: _isAsistente
              ? const [Tab(text: 'Información'), Tab(text: 'Citas')]
              : const [
                  Tab(text: 'Información'),
                  Tab(text: 'Historial Clínico'),
                  Tab(text: 'Histórico'),
                  Tab(text: 'Citas'),
                ],
        ),
      ),
      body: ClinicalContent(
        child: TabBarView(
          controller: _tabController,
          children: _isAsistente
              ? [_buildInformacionTab(), _buildCitasTab()]
              : [
                  _buildInformacionTab(),
                  _buildConsultasTab(),
                  _buildHistoricoTab(),
                  _buildCitasTab(),
                ],
        ),
      ),
      floatingActionButton: (_isEditing || _isAsistente)
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.medical_information_rounded),
              label: const Text('Iniciar Atención'),
              onPressed: () => _abrirFormularioConsulta(),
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
                          foregroundColor: AppTheme.colors(context).primary,
                          side: BorderSide(
                            color: AppTheme.colors(context).primary,
                          ),
                        ),
                        icon: Icon(
                          _isEditing ? Icons.save_rounded : Icons.edit_rounded,
                        ),
                        label: Text(
                          _isEditing
                              ? (_isSaving ? 'Guardando…' : 'Guardar Cambios')
                              : 'Editar Datos',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    IconButton.filled(
                      tooltip: 'Dar de baja',
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.colors(context).error,
                        foregroundColor: Theme.of(context).colorScheme.onError,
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
