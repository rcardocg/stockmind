/// ═════════════════════════════════════════════
/// FILE: emergency_screen.dart
/// PURPOSE: Flujo de recepción y triaje de emergencias médicas (sin duplicación de paciente)
/// STATUS: READY
/// NEXT PHASE: Priorización Manchester / Escala de Triage en Fase 2
/// ═════════════════════════════════════════════

import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../widgets/clinical_layout.dart';
import '../../models/enums.dart';
import '../../models/patient_model.dart';
import '../../navigation/route_names.dart';
import '../../models/especialidad_tipo.dart';
import '../../providers/especialidad_provider.dart';
import '../../providers/patient_provider.dart';
import '../../widgets/custom_app_bar.dart';
import 'consulta_form_screen.dart';

// ╔════════════════════════╗
// ║ SCREENS / CLINIC       ║
// ╚════════════════════════╝

class EmergencyScreen extends ConsumerStatefulWidget {
  final ClinicScope scopeInicial;

  const EmergencyScreen({super.key, this.scopeInicial = ClinicScope.todas});

  @override
  ConsumerState<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends ConsumerState<EmergencyScreen> {
  final _searchCtrl = TextEditingController();
  Patient? _selectedPatient;

  // Triaje rápido de emergencia
  final _paCtrl = TextEditingController();
  final _fcCtrl = TextEditingController();
  final _tempCtrl = TextEditingController();
  final _pesoCtrl = TextEditingController();
  final _altCtrl = TextEditingController();
  final _quejaCtrl = TextEditingController();

  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _searchCtrl.dispose();
    _paCtrl.dispose();
    _fcCtrl.dispose();
    _tempCtrl.dispose();
    _pesoCtrl.dispose();
    _altCtrl.dispose();
    _quejaCtrl.dispose();
    super.dispose();
  }

  ClinicScope _scope() {
    if (widget.scopeInicial != ClinicScope.todas) return widget.scopeInicial;
    return ClinicScope.fromArg(ModalRoute.of(context)?.settings.arguments);
  }

  void _pasarAConsulta() {
    if (_selectedPatient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Por favor busca y selecciona un paciente o regístralo.',
          ),
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    // Con scope, la FK queda fijada al área del módulo.
    final scope = _scope();
    final espLista = ref.read(especialidadesProvider).valueOrNull ?? const [];
    final scopeId = scopeEspecialidadId(espLista, scope);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ConsultaFormScreen(
          params: ConsultaFormParams(
            patient: _selectedPatient!,
            isEmergencia: scope == ClinicScope.todas
                ? true
                : scope == ClinicScope.emergencia,
            especialidadIdInicial: scopeId,
            bloquearEspecialidad: scope != ClinicScope.todas,
            presionArterialInicial: _paCtrl.text.trim().isEmpty
                ? null
                : _paCtrl.text.trim(),
            frecuenciaCardiacaInicial: int.tryParse(_fcCtrl.text.trim()),
            temperaturaInicial: double.tryParse(_tempCtrl.text.trim()),
            pesoInicial: double.tryParse(_pesoCtrl.text.trim()),
            alturaInicial: double.tryParse(_altCtrl.text.trim()),
            quejaPrincipalInicial: _quejaCtrl.text.trim().isEmpty
                ? null
                : _quejaCtrl.text.trim(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final patientsAsync = ref.watch(patientsProvider);

    return ApplicationScaffold(
      module: AppModule.clinic,
      appBar: const CustomAppBar(
        title: 'Atención de Emergencia',
        role: UserRole.CLINIC,
      ),
      body: ClinicalContent(
        form: true,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Banner de urgencia
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.colors(context).errorSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.colors(context).error.withOpacity(0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: AppTheme.colors(context).error,
                      size: 28,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Ingreso de Emergencia: Triaje inmediato y apertura de consulta de urgencia.',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.colors(context).error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // PASO 1: Identificación del Paciente
              Text(
                '1. IDENTIFICACIÓN DEL PACIENTE',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  color: AppTheme.colors(context).textSecondary,
                ),
              ),
              const SizedBox(height: 8),

              if (_selectedPatient == null) ...[
                patientsAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error: $e'),
                  data: (patients) {
                    final query = _searchCtrl.text.trim().toLowerCase();
                    final matching = query.isEmpty
                        ? <Patient>[]
                        : patients
                              .where(
                                (p) =>
                                    p.nombre.toLowerCase().contains(query) ||
                                    p.numeroExpediente.toLowerCase().contains(
                                      query,
                                    ) ||
                                    (p.dpi != null && p.dpi!.contains(query)),
                              )
                              .take(5)
                              .toList();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Buscar paciente existente (DPI, expediente o nombre)',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() {});
                                    },
                                  )
                                : null,
                            isDense: true,
                          ),
                        ),
                        if (matching.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Card(
                            child: ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: matching.length,
                              separatorBuilder: (context, index) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, idx) {
                                final p = matching[idx];
                                return ListTile(
                                  dense: true,
                                  leading: Icon(
                                    Icons.person_rounded,
                                    color: AppTheme.colors(context).primary,
                                  ),
                                  title: Text(
                                    p.nombre,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'Exp: ${p.numeroExpediente} · DPI: ${p.dpi ?? '—'}',
                                  ),
                                  trailing: FilledButton.tonal(
                                    onPressed: () {
                                      setState(() {
                                        _selectedPatient = p;
                                        _searchCtrl.clear();
                                      });
                                    },
                                    child: const Text('Seleccionar'),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () async {
                            await Navigator.pushNamed(
                              context,
                              RouteNames.ADD_PATIENT,
                            );
                          },
                          icon: const Icon(Icons.person_add_rounded),
                          label: const Text(
                            '¿Paciente nuevo no registrado? Dar de alta',
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ] else ...[
                Card(
                  color: AppTheme.colors(context).primarySoft,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: AppTheme.colors(context).primary,
                          foregroundColor: Theme.of(context)
                              .colorScheme
                              .onPrimary,
                          child: Icon(Icons.person_rounded),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedPatient!.nombre,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                'Exp: ${_selectedPatient!.numeroExpediente} · DPI: ${_selectedPatient!.dpi ?? '—'} · Sangre: ${_selectedPatient!.tipoSangre ?? '—'}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.colors(context).textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Cambiar paciente',
                          icon: Icon(
                            Icons.close_rounded,
                            color: AppTheme.colors(context).textSecondary,
                          ),
                          onPressed: () =>
                              setState(() => _selectedPatient = null),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 20),

              // PASO 2: Triaje Rápido
              Text(
                '2. TRIAJE Y SIGNOS VITALES DE URGENCIA',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  color: AppTheme.colors(context).textSecondary,
                ),
              ),
              const SizedBox(height: 12),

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
                      labelText: 'Peso (kg)',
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
                  labelText: 'Motivo de urgencia / Queja principal *',
                  isDense: true,
                ),
                maxLines: 2,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'El motivo de urgencia es obligatorio'
                    : null,
              ),

              const SizedBox(height: 24),

              FilledButton.icon(
                onPressed: _pasarAConsulta,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.colors(context).error,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: const Icon(Icons.medical_services_rounded),
                label: const Text(
                  'Pasar a Consulta Médica de Urgencia',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
