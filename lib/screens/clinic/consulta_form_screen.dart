/// ═════════════════════════════════════════════
/// FILE: consulta_form_screen.dart
/// PURPOSE: Formulario integral de atención médica (Cita o Emergencia → Diagnóstico → Resultado)
/// STATUS: READY
/// NEXT PHASE: Vinculación con catálogo de medicamentos para prescripción electrónica
/// ═════════════════════════════════════════════

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/theme.dart';
import '../../widgets/clinical_layout.dart';
import '../../models/appointment_model.dart';
import '../../models/consulta_model.dart';
import '../../models/especialidad_tipo.dart';
import '../../models/patient_model.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/consulta_provider.dart';
import '../../providers/especialidad_provider.dart';
import '../../utils/app_logger.dart';
import '../../widgets/especialidad_sections.dart';
import '../../widgets/referral_agenda_section.dart';
import '../../widgets/transfer_context_card.dart';
import '../../repositories/referral_repository.dart';
import '../../repositories/organization_repository.dart';

// ╔════════════════════════╗
// ║ SCREENS / CLINIC       ║
// ╚════════════════════════╝

/// Parámetros para iniciar o editar una consulta médica.
class ConsultaFormParams {
  final Patient patient;
  final Consulta? consultaOriginal;
  final Appointment? citaOrigen;
  final bool isEmergencia;
  final String? especialidadIdInicial;

  /// Cuando el módulo entra con scope (gine/emer), la FK queda fijada
  /// y el dropdown se bloquea para no fugar pacientes a otras áreas.
  final bool bloquearEspecialidad;
  final Map<String, dynamic>? contextoPrevio;

  // Signos vitales precargados desde el triaje
  final String? presionArterialInicial;
  final int? frecuenciaCardiacaInicial;
  final double? temperaturaInicial;
  final double? pesoInicial;
  final double? alturaInicial;
  final String? quejaPrincipalInicial;
  // Ubicación inicial (cuarto, box, cama)
  final String? ubicacionInicial;

  const ConsultaFormParams({
    required this.patient,
    this.consultaOriginal,
    this.citaOrigen,
    this.isEmergencia = false,
    this.especialidadIdInicial,
    this.bloquearEspecialidad = false,
    this.contextoPrevio,
    this.ubicacionInicial,
    this.presionArterialInicial,
    this.frecuenciaCardiacaInicial,
    this.temperaturaInicial,
    this.pesoInicial,
    this.alturaInicial,
    this.quejaPrincipalInicial,
  });
}

class ConsultaFormScreen extends ConsumerStatefulWidget {
  final ConsultaFormParams params;

  const ConsultaFormScreen({super.key, required this.params});

  @override
  ConsumerState<ConsultaFormScreen> createState() => _ConsultaFormScreenState();
}

class _ConsultaFormScreenState extends ConsumerState<ConsultaFormScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;
  String _errorMessage = '';

  late DateTime _fechaConsulta;
  String? _selectedEspecialidadId;
  late String _tipoConsulta; // 'cita' o 'emergencia'

  // Ubicación del paciente (cuarto, box, cama)
  late final TextEditingController _ubicacionCtrl;

  // Triaje / Signos vitales
  late final TextEditingController _paCtrl;
  late final TextEditingController _fcCtrl;
  late final TextEditingController _tempCtrl;
  late final TextEditingController _pesoCtrl;
  late final TextEditingController _altCtrl;

  // Anamnesis
  late final TextEditingController _quejaCtrl;
  late final TextEditingController _antecedentesCtrl;
  late final TextEditingController _alergiasCtrl;
  late final TextEditingController _medicamentosCtrl;

  // Diagnóstico y Tratamiento
  late final TextEditingController _dxCtrl;
  late final TextEditingController _ttoCtrl;
  late final TextEditingController _obsCtrl;

  // Variables Ginecológicas (datos_adicionales)
  late final TextEditingController _gCtrl;
  late final TextEditingController _pCtrl;
  late final TextEditingController _aCtrl;
  late final TextEditingController _cCtrl;
  late final TextEditingController _urCtrl;
  late final TextEditingController _auCtrl;
  late final TextEditingController _fcfCtrl;
  DateTime? _fpp;
  bool _showGinecologia = false;
  Map<String, dynamic>? _templateDefinition;
  int? _templateVersion;
  String? _templateId;
  bool _templateLoading = false;
  String? _templateError;
  final Map<String, dynamic> _templateValues = {};

  // Resultado
  String _resultado = 'alta'; // 'alta', 'seguimiento', 'derivacion'
  DateTime? _fechaSeguimiento;
  bool _crearCitaSeguimiento = true;
  String? _derivadoAEspecialidadId;
  Map<String, dynamic>? _referenceDestination;
  Map<String, dynamic>? _transferContext;
  bool _contextLoading = false;
  String? _contextError;
  bool _esEmergenciaConfirmada = false;

  bool get _isEditing => widget.params.consultaOriginal != null;

  @override
  void initState() {
    super.initState();
    final p = widget.params;
    final c = p.consultaOriginal;
    _transferContext = p.contextoPrevio;
    if (p.citaOrigen != null && p.contextoPrevio == null && c == null) {
      _contextLoading = true;
      Future.microtask(_loadTransferContext);
    }

    _tipoConsulta = c?.tipoConsulta ?? (p.isEmergencia ? 'emergencia' : 'cita');
    _fechaConsulta = c?.fechaConsulta ?? DateTime.now();
    _selectedEspecialidadId =
        c?.especialidadId ??
        p.especialidadIdInicial ??
        p.citaOrigen?.especialidadId;

    _ubicacionCtrl = TextEditingController(
      text: c?.ubicacion ?? p.ubicacionInicial ?? '',
    );
    _paCtrl = TextEditingController(
      text: c?.presionArterial ?? p.presionArterialInicial ?? '',
    );
    _fcCtrl = TextEditingController(
      text:
          (c?.frecuenciaCardiaca ?? p.frecuenciaCardiacaInicial)?.toString() ??
          '',
    );
    _tempCtrl = TextEditingController(
      text: (c?.temperatura ?? p.temperaturaInicial)?.toString() ?? '',
    );
    _pesoCtrl = TextEditingController(
      text: (c?.peso ?? p.pesoInicial)?.toString() ?? '',
    );
    _altCtrl = TextEditingController(
      text: (c?.altura ?? p.alturaInicial)?.toString() ?? '',
    );

    _quejaCtrl = TextEditingController(
      text:
          c?.quejaPrincipal ??
          p.quejaPrincipalInicial ??
          p.citaOrigen?.motivo ??
          '',
    );
    _antecedentesCtrl = TextEditingController(text: c?.antecedentes ?? '');
    _alergiasCtrl = TextEditingController(text: c?.alergias ?? '');
    _medicamentosCtrl = TextEditingController(
      text: c?.medicamentosActuales ?? '',
    );

    _dxCtrl = TextEditingController(text: c?.diagnostico ?? '');
    _ttoCtrl = TextEditingController(text: c?.tratamiento ?? '');
    _obsCtrl = TextEditingController(text: c?.observaciones ?? '');

    // Variables ginecológicas
    _gCtrl = TextEditingController(text: c?.g ?? '');
    _pCtrl = TextEditingController(text: c?.p ?? '');
    _aCtrl = TextEditingController(text: c?.a ?? '');
    _cCtrl = TextEditingController(text: c?.c ?? '');
    _urCtrl = TextEditingController(text: c?.ur ?? '');
    _auCtrl = TextEditingController(text: c?.alturaUterina ?? '');
    _fcfCtrl = TextEditingController(text: c?.frecuenciaFetal ?? '');
    _fpp = c?.fpp;

    // Si ya tiene algún dato ginecológico, abrir sección
    if (c != null &&
        (c.g != null || c.fpp != null || c.alturaUterina != null)) {
      _showGinecologia = true;
    }

    _resultado = c?.resultado ?? 'alta';
    _fechaSeguimiento = c?.fechaSeguimiento;
    _derivadoAEspecialidadId = c?.derivadoAEspecialidadId;
    _referenceDestination = c?.referenciaDestino;
    _esEmergenciaConfirmada = c?.esEmergenciaConfirmada ?? p.isEmergencia;
    _templateValues.addAll(c?.datosAdicionales ?? const {});
    _templateId = c?.plantillaId;
    _templateVersion = c?.plantillaVersion;
    if (c?.plantillaSnapshot != null) {
      _templateDefinition = c!.plantillaSnapshot;
    } else if (!_isEditing && _selectedEspecialidadId != null) {
      Future.microtask(() => _loadTemplate(_selectedEspecialidadId!));
    }
  }

  Future<void> _loadTransferContext() async {
    final originalContext = ref.read(organizationContextProvider);
    setState(() {
      _contextLoading = true;
      _contextError = null;
    });
    try {
      final data = await ref
          .read(referralRepositoryProvider)
          .contextForAppointment(widget.params.citaOrigen!.id);
      if (mounted &&
          identical(originalContext, ref.read(organizationContextProvider))) {
        setState(() {
          _transferContext = data;
          _contextLoading = false;
        });
      }
    } catch (error) {
      if (mounted &&
          identical(originalContext, ref.read(organizationContextProvider))) {
        setState(() {
          _contextError = OrganizationRepository.describeError(error);
          _contextLoading = false;
        });
      }
    }
  }

  Future<void> _loadTemplate(String especialidadId) async {
    if (_isEditing || !mounted) return;
    setState(() {
      _templateLoading = true;
      _templateError = null;
    });
    try {
      final ctx = OrganizationRepository.context;
      final template = await Supabase.instance.client.rpc(
        'plantilla_clinica',
        params: {
          'p_empresa_id': ctx.empresaId,
          'p_sucursal_id': ctx.sucursalId,
          'p_especialidad_id': especialidadId,
        },
      );
      if (!mounted || _selectedEspecialidadId != especialidadId) return;
      setState(() {
        _templateDefinition = template == null
            ? null
            : Map<String, dynamic>.from(template['definicion'] as Map);
        _templateId = template?['id'] as String?;
        _templateVersion = template?['version'] as int?;
        _templateLoading = false;
        _templateValues.clear();
      });
    } catch (error) {
      if (mounted && _selectedEspecialidadId == especialidadId) {
        setState(() {
          _templateLoading = false;
          _templateError = OrganizationRepository.describeError(error);
        });
      }
    }
  }

  @override
  void dispose() {
    _ubicacionCtrl.dispose();
    _paCtrl.dispose();
    _fcCtrl.dispose();
    _tempCtrl.dispose();
    _pesoCtrl.dispose();
    _altCtrl.dispose();
    _quejaCtrl.dispose();
    _antecedentesCtrl.dispose();
    _alergiasCtrl.dispose();
    _medicamentosCtrl.dispose();
    _dxCtrl.dispose();
    _ttoCtrl.dispose();
    _obsCtrl.dispose();
    _gCtrl.dispose();
    _pCtrl.dispose();
    _aCtrl.dispose();
    _cCtrl.dispose();
    _urCtrl.dispose();
    _auCtrl.dispose();
    _fcfCtrl.dispose();
    super.dispose();
  }

  String? _emptyToNull(String text) {
    final t = text.trim();
    return t.isEmpty ? null : t;
  }

  /// Tipo de formulario según la FK `especialidad_id`.
  /// El esqueleto es único; el slot de campos se decide aquí vía enum.
  EspecialidadTipo _tipoActual() {
    final lista = ref.read(especialidadesProvider).valueOrNull ?? const [];
    if (_selectedEspecialidadId == null) return EspecialidadTipo.general;
    for (final e in lista) {
      if (e.id == _selectedEspecialidadId) return tipoDeEspecialidad(e);
    }
    return EspecialidadTipo.general;
  }

  Future<void> _pickFechaConsulta() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _fechaConsulta,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      helpText: 'Fecha de la consulta',
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_fechaConsulta),
      helpText: 'Hora de la consulta',
    );
    setState(() {
      _fechaConsulta = DateTime(
        pickedDate.year, pickedDate.month, pickedDate.day,
        pickedTime?.hour ?? _fechaConsulta.hour,
        pickedTime?.minute ?? _fechaConsulta.minute,
      );
    });
  }

  Future<void> _pickFechaSeguimiento() async {
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _fechaSeguimiento ?? DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Fecha de cita de seguimiento',
    );
    if (picked != null) setState(() => _fechaSeguimiento = picked);
  }

  Future<void> _pickFpp() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fpp ?? DateTime.now().add(const Duration(days: 280)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Fecha probable de parto (FPP)',
    );
    if (picked != null) setState(() => _fpp = picked);
  }

  Future<void> _guardarConsulta() async {
    if (_templateLoading ||
        _templateError != null ||
        _contextLoading ||
        _contextError != null) {
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    if (_selectedEspecialidadId == null || _selectedEspecialidadId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor selecciona la especialidad.')),
      );
      return;
    }

    if (_resultado == 'derivacion' &&
        ((_derivadoAEspecialidadId == null ||
                _derivadoAEspecialidadId!.isEmpty) ||
            (!_isEditing && _referenceDestination == null))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Selecciona el receptor y consulta su ocupación antes de referir.',
          ),
        ),
      );
      return;
    }

    if (_resultado == 'seguimiento' && _fechaSeguimiento == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Especifica la fecha para el seguimiento médico.'),
        ),
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = '';
    });

    try {
      // Slot por especialidad (enum): gine empaqueta sus claves en
      // datos_adicionales; emer/general guardan solo el núcleo.
      final tipo = _tipoActual();
      final Map<String, dynamic> datosAdicionales = {
        if (_templateDefinition != null || _isEditing)
          for (final entry in _templateValues.entries)
            if (entry.value != null && entry.value.toString().trim().isNotEmpty)
              entry.key: entry.value,
      };
      if (_templateDefinition == null && tipo == EspecialidadTipo.ginecologia) {
        datosAdicionales.addAll(
          packGineDatos(
            g: _gCtrl.text,
            p: _pCtrl.text,
            a: _aCtrl.text,
            c: _cCtrl.text,
            fpp: _fpp,
            ur: _urCtrl.text,
            alturaUterina: _auCtrl.text,
            frecuenciaFetal: _fcfCtrl.text,
          ),
        );
      }

      final consulta = Consulta(
        id:
            widget.params.consultaOriginal?.id ??
            'pending-${DateTime.now().microsecondsSinceEpoch}',
        pacienteId: widget.params.patient.id,
        especialidadId: _selectedEspecialidadId!,
        tipoConsulta: _tipoConsulta,
        fechaConsulta: _fechaConsulta,
        ubicacion: _emptyToNull(_ubicacionCtrl.text),
        presionArterial: _emptyToNull(_paCtrl.text),
        frecuenciaCardiaca: int.tryParse(_fcCtrl.text.trim()),
        temperatura: double.tryParse(_tempCtrl.text.trim()),
        peso: double.tryParse(_pesoCtrl.text.trim()),
        altura: double.tryParse(_altCtrl.text.trim()),
        quejaPrincipal: _emptyToNull(_quejaCtrl.text),
        antecedentes: _emptyToNull(_antecedentesCtrl.text),
        alergias: _emptyToNull(_alergiasCtrl.text),
        medicamentosActuales: _emptyToNull(_medicamentosCtrl.text),
        diagnostico: _emptyToNull(_dxCtrl.text),
        tratamiento: _emptyToNull(_ttoCtrl.text),
        observaciones: _emptyToNull(_obsCtrl.text),
        datosAdicionales: datosAdicionales.isEmpty ? null : datosAdicionales,
        referenciaDestino: _isEditing
            ? widget.params.consultaOriginal!.referenciaDestino
            : _resultado == 'derivacion'
            ? _referenceDestination
            : null,
        plantillaId: _templateId,
        plantillaVersion: _templateVersion,
        requiereSeguimiento: _resultado == 'seguimiento',
        fechaSeguimiento: _resultado == 'seguimiento'
            ? _fechaSeguimiento
            : null,
        esEmergenciaConfirmada: _esEmergenciaConfirmada,
        resultado: _resultado,
        derivadoAEspecialidadId: _resultado == 'derivacion'
            ? _derivadoAEspecialidadId
            : null,
      );

      final notifier = ref.read(
        consultasProvider(widget.params.patient.id).notifier,
      );

      if (_isEditing) {
        await notifier.updateConsulta(consulta);
      } else {
        await notifier.addConsulta(
          consulta,
          citaOrigenId: widget.params.citaOrigen?.id,
        );

        // Si es seguimiento y se solicitó agendar nueva cita automáticamente.
        // Emergencia no maneja citas: solo se guarda la fecha de seguimiento.
        if (_resultado == 'seguimiento' &&
            _crearCitaSeguimiento &&
            _fechaSeguimiento != null &&
            _tipoConsulta != 'emergencia') {
          final nuevaCita = Appointment(
            id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
            patientId: widget.params.patient.id,
            especialidadId: _selectedEspecialidadId!,
            fechaCita: _fechaSeguimiento!,
            horaCita: '09:00:00',
            motivo:
                'Seguimiento de consulta del ${_fechaConsulta.day}/${_fechaConsulta.month}/${_fechaConsulta.year}',
            estado: 'pendiente',
          );
          await ref
              .read(appointmentsProvider.notifier)
              .addAppointment(nuevaCita);
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.colors(context).success,
            content: Text(
              _isEditing
                  ? 'Consulta médica actualizada exitosamente'
                  : 'Atención médica finalizada y registrada correctamente',
            ),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() => _errorMessage = 'Error al guardar la consulta: $e');
      AppLogger.error('ERROR_GUARDAR_CONSULTA', e);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.colors(context).primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final especialidadesAsync = ref.watch(especialidadesProvider);
    final isEmergencia = _tipoConsulta == 'emergencia';
    // Slot por FK vía enum: el esqueleto es único, cada tipo monta su sección.
    final espLista = especialidadesAsync.valueOrNull ?? const [];
    EspecialidadTipo tipoSel = EspecialidadTipo.general;
    String? nombreEspSeleccionada;
    for (final e in espLista) {
      if (e.id == _selectedEspecialidadId) {
        tipoSel = tipoDeEspecialidad(e);
        nombreEspSeleccionada = e.nombre;
        break;
      }
    }
    final bloqueada = widget.params.bloquearEspecialidad || _isEditing;

    return ApplicationScaffold(
      module: AppModule.clinic,
      appBar: AppBar(
        title: Text(
          _isEditing
              ? 'Editar Consulta'
              : (isEmergencia
                    ? 'Atención de Emergencia'
                    : 'Atención Médica / Consulta'),
        ),
      ),
      body: ClinicalContent(
        form: true,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              if (_contextLoading) const LinearProgressIndicator(),
              if (_contextError != null) ...[
                Text(
                  'No se pudo cargar el contexto de la cita: $_contextError',
                ),
                OutlinedButton(
                  onPressed: _loadTransferContext,
                  child: const Text('Reintentar contexto previo'),
                ),
              ],
              if (_transferContext != null)
                TransferContextCard(data: _transferContext!),
              // Resumen del paciente
              Card(
                color: isEmergencia
                    ? AppTheme.colors(context).errorSoft
                    : AppTheme.colors(context).primarySoft,
                child: Padding(
                  padding: const EdgeInsets.all(14.0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: isEmergencia
                            ? AppTheme.colors(context).error
                            : AppTheme.colors(context).primary,
                        foregroundColor: isEmergencia
                            ? Theme.of(context).colorScheme.onError
                            : Theme.of(context).colorScheme.onPrimary,
                        child: Icon(
                          isEmergencia
                              ? Icons.emergency_rounded
                              : Icons.person_rounded,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.params.patient.nombre,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              'Expediente: ${widget.params.patient.numeroExpediente}'
                              '${widget.params.patient.tipoSangre != null ? ' · Tipo: ${widget.params.patient.tipoSangre}' : ''}',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.colors(context).textSecondary,
                              ),
                            ),
                            if (widget.params.citaOrigen != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Cita programada vinculada: ${widget.params.citaOrigen!.fechaCita.day}/${widget.params.citaOrigen!.fechaCita.month} ${widget.params.citaOrigen!.horaCita}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.colors(context).primary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Selección de Especialidad
              const SizedBox(height: 12),
              especialidadesAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('Error al cargar especialidades: $e'),
                data: (especialidades) {
                  if (_selectedEspecialidadId == null &&
                      especialidades.isNotEmpty) {
                    // Si es emergencia, buscar especialidad marcada como tal
                    final emg = especialidades
                        .where((e) => e.esEmergencia)
                        .toList();
                    if (isEmergencia && emg.isNotEmpty) {
                      _selectedEspecialidadId = emg.first.id;
                    } else {
                      _selectedEspecialidadId = especialidades.first.id;
                    }
                    if (!_isEditing) {
                      Future.microtask(
                        () => _loadTemplate(_selectedEspecialidadId!),
                      );
                    }
                  }
                  return DropdownButtonFormField<String>(
                    initialValue: _selectedEspecialidadId,
                    decoration: InputDecoration(
                      labelText: bloqueada
                          ? 'Especialidad (fijada por el módulo) *'
                          : 'Especialidad Médica *',
                      isDense: true,
                    ),
                    items: especialidades
                        .map(
                          (e) => DropdownMenuItem(
                            value: e.id,
                            child: Text(e.nombre),
                          ),
                        )
                        .toList(),
                    onChanged: bloqueada
                        ? null
                        : (v) => setState(() {
                            _selectedEspecialidadId = v;
                            _templateDefinition = null;
                            _templateId = null;
                            _templateVersion = null;
                            _templateValues.clear();
                            // Al cambiar de especialidad, colapsar gine si ya no aplica
                            // (los controllers se conservan pero no se guardan).
                            final lista =
                                ref.read(especialidadesProvider).valueOrNull ??
                                const [];
                            var sigueGine = false;
                            for (final e in lista) {
                              if (e.id == v) {
                                sigueGine =
                                    tipoDeEspecialidad(e) ==
                                    EspecialidadTipo.ginecologia;
                                break;
                              }
                            }
                            if (!sigueGine) _showGinecologia = false;
                            if (v != null) _loadTemplate(v);
                          }),
                    validator: (v) =>
                        v == null ? 'Selecciona una especialidad' : null,
                  );
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _ubicacionCtrl,
                decoration: const InputDecoration(
                  labelText:
                      'Ubicación / Habitación / Cuarto / Cama del Paciente',
                  hintText: 'Ej. Cuarto 204, Cama 3, Box Urgencias A',
                  prefixIcon: Icon(Icons.meeting_room_outlined),
                  isDense: true,
                ),
              ),

              const SizedBox(height: 12),
              InkWell(
                onTap: _pickFechaConsulta,
                borderRadius: BorderRadius.circular(8),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Fecha y hora de la consulta',
                    prefixIcon: Icon(Icons.calendar_today_outlined),
                    isDense: true,
                  ),
                  child: Text(
                    '${_fechaConsulta.day.toString().padLeft(2, '0')}/'
                    '${_fechaConsulta.month.toString().padLeft(2, '0')}/'
                    '${_fechaConsulta.year}  '
                    '${_fechaConsulta.hour.toString().padLeft(2, '0')}:'
                    '${_fechaConsulta.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ),

              // SECCIÓN 1: Signos Vitales / Triaje
              _sectionHeader(
                'Signos Vitales y Triaje',
                Icons.monitor_heart_outlined,
              ),
              AdaptiveClinicalPanels(
                minPanelWidth: 220,
                maxColumns: 3,
                children: [
                  TextFormField(
                    controller: _paCtrl,
                    decoration: const InputDecoration(
                      labelText: 'P. Arterial (ej. 120/80)',
                      isDense: true,
                    ),
                  ),
                  TextFormField(
                    controller: _fcCtrl,
                    decoration: const InputDecoration(
                      labelText: 'F. Cardíaca (lpm)',
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  TextFormField(
                    controller: _tempCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Temp (°C)',
                      isDense: true,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AdaptiveClinicalPanels(
                minPanelWidth: 220,
                maxColumns: 3,
                children: [
                  TextFormField(
                    controller: _pesoCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Peso (lb)',
                      isDense: true,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  TextFormField(
                    controller: _altCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Altura (cm)',
                      isDense: true,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _quejaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Motivo de consulta / Queja principal *',
                  isDense: true,
                ),
                maxLines: 2,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'La queja principal es obligatoria'
                    : null,
              ),

              // SECCIÓN 2: Anamnesis
              _sectionHeader(
                'Antecedentes y Alergias',
                Icons.history_edu_rounded,
              ),
              TextFormField(
                controller: _antecedentesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Antecedentes médicos / quirúrgicos',
                  isDense: true,
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 10),
              AdaptiveClinicalPanels(
                minPanelWidth: 220,
                maxColumns: 3,
                children: [
                  TextFormField(
                    controller: _alergiasCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Alergias conocidas',
                      isDense: true,
                    ),
                  ),
                  TextFormField(
                    controller: _medicamentosCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Medicamentos actuales',
                      isDense: true,
                    ),
                  ),
                ],
              ),

              // SECCIÓN 3: Diagnóstico y Tratamiento
              _sectionHeader(
                'Diagnóstico y Tratamiento',
                Icons.medical_services_rounded,
              ),
              TextFormField(
                controller: _dxCtrl,
                decoration: const InputDecoration(
                  labelText: 'Diagnóstico clínico *',
                  isDense: true,
                ),
                maxLines: 2,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'El diagnóstico es obligatorio'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _ttoCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tratamiento e indicaciones médicas *',
                  isDense: true,
                ),
                maxLines: 3,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'El tratamiento es obligatorio'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _obsCtrl,
                decoration: const InputDecoration(
                  labelText: 'Observaciones / Notas adicionales',
                  isDense: true,
                ),
                maxLines: 2,
              ),

              if (_templateLoading) const LinearProgressIndicator(),
              if (_templateError != null) ...[
                Text('No se pudo cargar el formulario: $_templateError'),
                TextButton(
                  onPressed: _selectedEspecialidadId == null
                      ? null
                      : () => _loadTemplate(_selectedEspecialidadId!),
                  child: const Text('Reintentar cargar formulario'),
                ),
              ],
              // SECCIÓN 4: Slot por Especialidad (enum).
              // El esqueleto es único; cada tipo monta su sección dedicada.
              const SizedBox(height: 12),
              if ((_templateDefinition?['fields'] as List?)?.isNotEmpty ==
                  true) ...[
                ExpansionTile(
                  initiallyExpanded: true,
                  leading: Icon(
                    Icons.description_outlined,
                    color: AppTheme.colors(context).primary,
                  ),
                  title: Text(
                    'Formulario de ${nombreEspSeleccionada ?? 'especialidad'}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  children: [
                    DynamicSpecialtySection(
                      key: ValueKey(
                        '$_selectedEspecialidadId-$_templateId-$_templateVersion',
                      ),
                      definition: _templateDefinition!,
                      values: _templateValues,
                      onChanged: (key, value) => _templateValues[key] = value,
                    ),
                  ],
                ),
              ] else if (_templateDefinition == null &&
                  tipoSel == EspecialidadTipo.ginecologia) ...[
                ExpansionTile(
                  initiallyExpanded: _showGinecologia,
                  onExpansionChanged: (expanded) =>
                      setState(() => _showGinecologia = expanded),
                  leading: Icon(
                    Icons.pregnant_woman_rounded,
                    color: AppTheme.colors(context).primary,
                  ),
                  title: Text(
                    'Variables de Ginecología / Obstetricia'
                    '${nombreEspSeleccionada != null ? ' · $nombreEspSeleccionada' : ''}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  children: [
                    GineExtraSection(
                      gCtrl: _gCtrl,
                      pCtrl: _pCtrl,
                      aCtrl: _aCtrl,
                      cCtrl: _cCtrl,
                      urCtrl: _urCtrl,
                      auCtrl: _auCtrl,
                      fcfCtrl: _fcfCtrl,
                      fpp: _fpp,
                      onPickFpp: _pickFpp,
                    ),
                  ],
                ),
              ] else if (tipoSel == EspecialidadTipo.emergencia) ...[
                ExpansionTile(
                  initiallyExpanded: _showGinecologia,
                  onExpansionChanged: (expanded) =>
                      setState(() => _showGinecologia = expanded),
                  leading: Icon(
                    Icons.emergency_rounded,
                    color: AppTheme.colors(context).error,
                  ),
                  title: Text(
                    'Variables de Emergencia'
                    '${nombreEspSeleccionada != null ? ' · $nombreEspSeleccionada' : ''}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  children: const [EmergenciaExtraSection()],
                ),
              ] else ...[
                Card(
                  color: AppTheme.colors(context).surfaceSecondary,
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 20,
                          color: AppTheme.colors(context).textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            nombreEspSeleccionada != null
                                ? '"$nombreEspSeleccionada" usa el formato general. Cada especialidad ve solo sus propios campos por FK.'
                                : 'Esta especialidad usa el formato general.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.colors(context).textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              // SECCIÓN 5: Resultado Clínico (Alta / Seguimiento / Derivación)
              _sectionHeader(
                'Resultado de la Atención',
                Icons.assignment_turned_in_rounded,
              ),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'alta',
                    label: Text('Alta'),
                    icon: Icon(Icons.check_circle_outline),
                  ),
                  ButtonSegment(
                    value: 'seguimiento',
                    label: Text('Seguimiento'),
                    icon: Icon(Icons.replay_rounded),
                  ),
                  ButtonSegment(
                    value: 'derivacion',
                    label: Text('Derivación'),
                    icon: Icon(Icons.arrow_outward_rounded),
                  ),
                ],
                selected: {_resultado},
                onSelectionChanged: (newSelection) {
                  setState(() {
                    _resultado = newSelection.first;
                    if (!_isEditing) {
                      _referenceDestination = null;
                      _derivadoAEspecialidadId = null;
                    }
                  });
                },
              ),
              const SizedBox(height: 16),

              // Opciones específicas según el resultado seleccionado
              if (_resultado == 'seguimiento') ...[
                Card(
                  color: AppTheme.colors(context).surfaceSecondary,
                  child: Padding(
                    padding: const EdgeInsets.all(14.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Programación de Seguimiento',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        InkWell(
                          onTap: _pickFechaSeguimiento,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Fecha de Seguimiento *',
                              isDense: true,
                            ),
                            child: Text(
                              _fechaSeguimiento == null
                                  ? 'Toca para seleccionar fecha…'
                                  : '${_fechaSeguimiento!.day}/${_fechaSeguimiento!.month}/${_fechaSeguimiento!.year}',
                            ),
                          ),
                        ),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            isEmergencia
                                ? 'Solo registrar fecha de control (sin cita)'
                                : 'Agendar cita de control automáticamente',
                            style: const TextStyle(fontSize: 13),
                          ),
                          subtitle: Text(
                            isEmergencia
                                ? 'Emergencia no maneja citas en agenda.'
                                : 'Crea una nueva cita en la agenda para esa fecha sin duplicar consultas.',
                            style: const TextStyle(fontSize: 11),
                          ),
                          value: isEmergencia ? false : _crearCitaSeguimiento,
                          onChanged: isEmergencia
                              ? null
                              : (v) => setState(
                                  () => _crearCitaSeguimiento = v ?? true,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else if (_resultado == 'derivacion') ...[
                Card(
                  color: AppTheme.colors(context).secondarySoft,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: _isEditing
                        ? Text(
                            _referenceDestination == null
                                ? 'Referencia histórica a especialidad: ${espLista.where((e) => e.id == _derivadoAEspecialidadId).firstOrNull?.nombre ?? 'especialidad registrada'}. Para coordinar otra referencia, registre una nueva atención.'
                                : 'Referencia guardada: ${_referenceDestination!['sucursal_nombre']} · ${_referenceDestination!['especialidad_nombre']} · ${_referenceDestination!['medico_email']} · ${_referenceDestination!['fecha_propuesta']}. Disponibilidad sin confirmar; no se reservó cita.',
                          )
                        : false
                        ? const Text(
                            'La consulta de agenda requiere una sesión y clínica autorizadas.',
                          )
                        : ReferralAgendaSection(
                            requireTime: true,
                            onChanged: (value) {
                              _referenceDestination = value;
                              _derivadoAEspecialidadId =
                                  value?['especialidad_id'] as String?;
                            },
                          ),
                  ),
                ),
              ],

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

              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed:
                    _isSaving ||
                        _templateLoading ||
                        _templateError != null ||
                        _contextLoading ||
                        _contextError != null
                    ? null
                    : _guardarConsulta,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: isEmergencia
                      ? AppTheme.colors(context).error
                      : AppTheme.colors(context).primary,
                ),
                icon: _isSaving
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: (isEmergencia
                              ? Theme.of(context).colorScheme.onError
                              : Theme.of(context).colorScheme.onPrimary),
                        ),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(
                  _isSaving
                      ? 'Guardando atención…'
                      : (_isEditing
                            ? 'Guardar Cambios'
                            : 'Finalizar y Registrar Atención'),
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
