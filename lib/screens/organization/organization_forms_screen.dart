import '../../widgets/application_scaffold.dart';

import 'package:flutter/material.dart';

import '../../widgets/clinical_layout.dart';
import '../../repositories/organization_repository.dart';
import '../../widgets/consultation_template_editor.dart';
import '../../widgets/organization_form_dialog.dart';

class OrganizationFormsScreen extends StatefulWidget {
  const OrganizationFormsScreen({
    super.key,
    required this.empresaId,
    required this.sucursalId,
  });

  final String empresaId, sucursalId;

  @override
  State<OrganizationFormsScreen> createState() =>
      _OrganizationFormsScreenState();
}

class _OrganizationFormsScreenState extends State<OrganizationFormsScreen> {
  final repo = OrganizationRepository();
  Map<String, dynamic>? catalog;
  Map<String, dynamic>? definition;
  String? specialtyId, templateId;
  String message = '';
  bool busy = true, dirty = false, fieldsEdited = false;
  int revision = 0;

  List<Map<String, dynamic>> get specialties => List<Map<String, dynamic>>.from(
    catalog?['especialidades'] as List? ?? [],
  );
  List<Map<String, dynamic>> get allTemplates =>
      List<Map<String, dynamic>>.from(catalog?['plantillas'] as List? ?? []);
  List<Map<String, dynamic>> get templates {
    final specialty = specialties
        .where((s) => s['id'] == specialtyId)
        .firstOrNull;
    return allTemplates
        .where(
          (t) =>
              t['especialidad_id'] == specialtyId ||
              t['id'] == specialty?['plantilla_base_id'],
        )
        .toList();
  }

  String get startingTemplateId => templates.any((t) => t['id'] == currentId)
      ? currentId!
      : defaultTemplateId;
  Map<String, dynamic>? get selectedTemplate =>
      templates.where((t) => t['id'] == templateId).firstOrNull;
  String get defaultTemplateId =>
      specialties.firstWhere((s) => s['id'] == specialtyId)['plantilla_base_id']
          as String;
  String? get currentId =>
      (catalog?['sucursal']?['plantillas_consulta'] as Map?)?[specialtyId]
          as String?;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => busy = true);
    try {
      final result = Map<String, dynamic>.from(
        await repo.client.rpc(
          'catalogo_formularios',
          params: {
            'p_empresa_id': widget.empresaId,
            'p_sucursal_id': widget.sucursalId,
          },
        ) as Map,
      );
      if (result['gestion_hospital'] != true) {
        throw StateError(
          'La edición de formularios requiere actualizar las funciones del servidor.',
        );
      }
      if (!mounted) return;
      setState(() {
        catalog = result;
        message = '';
        if (!specialties.any((s) => s['id'] == specialtyId)) {
          specialtyId = specialties.isEmpty
              ? null
              : specialties.first['id'] as String;
        }
        if (specialtyId != null) _selectTemplate(startingTemplateId);
        dirty = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() => message = OrganizationRepository.describeError(error));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _selectTemplate(String id) {
    templateId = id;
    fieldsEdited = false;
    final template = templates.firstWhere((template) => template['id'] == id);
    definition = Map<String, dynamic>.from(template['definicion'] as Map);
    revision++;
  }

  Future<bool> _discard() async {
    if (!dirty) return true;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('¿Descartar cambios sin publicar?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Seguir editando'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Descartar'),
              ),
            ],
          ),
        ) ==
        true;
  }

  Future<void> _publish() async {
    if (busy || definition == null || specialtyId == null) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final result = Map<String, dynamic>.from(
        await repo.client.rpc(
          'publicar_formulario',
          params: {
            'p_empresa_id': widget.empresaId,
            'p_sucursal_id': widget.sucursalId,
            'p_especialidad_id': specialtyId,
            'p_base_id': templateId,
            'p_actual_id': currentId,
            'p_definicion': definition,
          },
        ) as Map,
      );
      if (!mounted) return;
      setState(() {
        final updated = [...allTemplates, result];
        catalog!['plantillas'] = updated;
        final branch = Map<String, dynamic>.from(catalog!['sucursal'] as Map);
        branch['plantillas_consulta'] = {
          ...?branch['plantillas_consulta'] as Map?,
          specialtyId!: result['id'],
        };
        catalog!['sucursal'] = branch;
        _selectTemplate(result['id'] as String);
        dirty = false;
        message =
            'Versión ${result['version']} publicada. Se utilizará en consultas nuevas.';
      });
    } catch (error) {
      if (mounted) {
        setState(() => message = OrganizationRepository.describeError(error));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _activate() async {
    if (busy || fieldsEdited || templateId == null || specialtyId == null) {
      return;
    }
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final pointers = Map<String, dynamic>.from(
        await repo.client.rpc(
          'activar_formulario',
          params: {
            'p_empresa_id': widget.empresaId,
            'p_sucursal_id': widget.sucursalId,
            'p_especialidad_id': specialtyId,
            'p_plantilla_id': templateId,
            'p_actual_id': currentId,
          },
        ) as Map,
      );
      if (!mounted) return;
      setState(() {
        catalog!['sucursal']['plantillas_consulta'] = pointers;
        dirty = false;
        revision++;
        message = 'Versión activada para consultas nuevas de esta clínica.';
      });
    } catch (error) {
      if (mounted) {
        setState(() => message = OrganizationRepository.describeError(error));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _rename() async {
    final selected = selectedTemplate;
    if (busy || selected == null || (selected['version'] as int) < 2) return;
    final input = await showOrganizationForm(
      context,
      title: 'Renombrar versión del hospital',
      fields: ['Nombre'],
      initial: {'Nombre': selected['nombre'] as String},
    );
    if (input == null || !mounted) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final renamed = Map<String, dynamic>.from(
        await repo.client.rpc(
          'renombrar_formulario',
          params: {
            'p_empresa_id': widget.empresaId,
            'p_sucursal_id': widget.sucursalId,
            'p_plantilla_id': selected['id'],
            'p_nombre': input['Nombre'],
            'p_nombre_anterior': selected['nombre'],
          },
        ) as Map,
      );
      if (!mounted) return;
      setState(() {
        catalog!['plantillas'] = [
          for (final t in allTemplates)
            if (t['id'] == renamed['id']) renamed else t,
        ];
        revision++;
        message = 'Nombre actualizado para este hospital.';
      });
    } catch (error) {
      if (mounted) {
        setState(() => message = OrganizationRepository.describeError(error));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy && !dirty,
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop || busy) return;
      if (await _discard() && mounted) {
        setState(() => dirty = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.pop(context);
        });
      }
    },
    child: ApplicationScaffold(
      module: AppModule.settings,
      appBar: AppBar(title: const Text('Formularios por especialidad')),
      body: ClinicalContent(
        form: true,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (busy) const LinearProgressIndicator(),
              if (message.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(message),
                ),
              if (catalog == null && !busy)
                OutlinedButton(
                  onPressed: _load,
                  child: const Text('Reintentar'),
                ),
              if (catalog != null && specialtyId == null)
                const Text(
                  'No tiene especialidades autorizadas para gestionar formularios.',
                ),
              if (catalog != null && specialtyId != null) ...[
                Text(catalog!['sucursal']['nombre'] as String),
                const Text(
                  'Las bases son globales. Las versiones personalizadas pertenecen al hospital y se muestran según su especialidad. Editar campos publica una nueva revisión; el historial conserva sus datos.',
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: ValueKey('specialty-$revision'),
                  initialValue: specialtyId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Especialidad'),
                  items: specialties
                      .map(
                        (s) => DropdownMenuItem<String>(
                          value: s['id'],
                          child: Text(s['nombre']),
                        ),
                      )
                      .toList(),
                  onChanged: busy
                      ? null
                      : (id) async {
                          final discard = await _discard();
                          if (!mounted) return;
                          setState(() {
                            revision++;
                            if (!discard) return;
                            specialtyId = id;
                            _selectTemplate(startingTemplateId);
                            dirty = false;
                            message = '';
                          });
                        },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: ValueKey('template-$revision'),
                  initialValue: templateId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Plantilla de partida',
                  ),
                  items: templates
                      .map(
                        (t) => DropdownMenuItem<String>(
                          value: t['id'],
                          child: Text(
                            '${t['nombre']} · v${t['version']}${t['provisional'] == true ? ' · provisional' : ''}${t['id'] == currentId ? ' · vigente' : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: busy
                      ? null
                      : (id) async {
                          final discard = await _discard();
                          if (!mounted) return;
                          setState(() {
                            revision++;
                            if (!discard || id == null) return;
                            _selectTemplate(id);
                            dirty = id != currentId;
                            message = '';
                          });
                        },
                ),
                if ((selectedTemplate?['version'] as int? ?? 1) >= 2)
                  TextButton.icon(
                    onPressed: busy ? null : _rename,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Renombrar versión del hospital'),
                  ),
                const SizedBox(height: 16),
                if (definition != null)
                  AbsorbPointer(
                    absorbing: busy,
                    child: ConsultationTemplateEditor(
                      key: ValueKey('editor-$specialtyId-$templateId'),
                      definition: definition!,
                      onChanged: (value) => setState(() {
                        definition = value;
                        fieldsEdited = true;
                        dirty = true;
                      }),
                    ),
                  ),
                const SizedBox(height: 16),
                if (templateId != currentId && !fieldsEdited)
                  OutlinedButton(
                    onPressed: busy ? null : _activate,
                    child: const Text('Usar esta versión en la clínica'),
                  ),
                FilledButton.icon(
                  onPressed: busy || specialtyId == null ? null : _publish,
                  icon: const Icon(Icons.publish),
                  label: const Text('Publicar nueva versión'),
                ),
                if (dirty) const Text('Hay cambios sin publicar.'),
                TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (await _discard() && mounted) await _load();
                        },
                  child: const Text('Recargar configuración'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
