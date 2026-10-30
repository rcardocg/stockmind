import 'package:flutter/material.dart';

import '../../repositories/organization_repository.dart';
import '../../widgets/organization_form_dialog.dart';
import 'organization_forms_screen.dart';

class OrganizationManagementSection extends StatefulWidget {
  const OrganizationManagementSection({
    super.key,
    required this.empresaId,
    this.sucursalId,
    this.enabled = true,
    this.clinical = true,
    this.clinicEnabled = true,
    this.onChanged,
    this.onDoctorAssigned,
  });

  final String empresaId;
  final String? sucursalId;
  final bool enabled, clinical, clinicEnabled;
  final VoidCallback? onChanged;
  final Future<void> Function(String clinicId)? onDoctorAssigned;

  @override
  State<OrganizationManagementSection> createState() =>
      _OrganizationManagementSectionState();
}

class _OrganizationManagementSectionState
    extends State<OrganizationManagementSection> {
  final repo = OrganizationRepository();
  bool busy = false;
  String message = '';

  Future<Map<String, String>?> _fields(
    String title,
    List<String> labels, {
    Map<String, Map<String, String>> choices = const {},
    Map<String, String> initial = const {},
  }) async {
    return showOrganizationForm(
      context,
      title: title,
      fields: labels,
      choices: choices,
      initial: initial,
      selectFirst: true,
      confirmLabel: 'Continuar',
    );
  }

  Future<List<String>?> _pickSpecialties(
    List<Map<String, dynamic>> specialties,
  ) async {
    final selected = <String>[];
    return showDialog<List<String>>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Especialidades del doctor'),
          content: SizedBox(
            width: 420,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final specialty in specialties)
                  CheckboxListTile(
                    value: selected.contains(specialty['id']),
                    title: Text(specialty['nombre']),
                    onChanged: (checked) => setLocal(() {
                      if (checked == true) {
                        selected.add(specialty['id']);
                      } else {
                        selected.remove(specialty['id']);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(context, selected),
              child: const Text('Continuar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<Map<String, String>?> _pickTemplates(
    List<String> selectedIds,
    List<Map<String, dynamic>> specialties,
    List<Map<String, dynamic>> templates,
    Map<String, dynamic> currentTemplates,
  ) async {
    String defaultTemplate(Map<String, dynamic> specialty) {
      final current = currentTemplates[specialty['id']];
      if (templates.any(
        (template) =>
            template['id'] == current &&
            (!specialty.containsKey('plantilla_base_id') ||
                template['especialidad_id'] == specialty['id'] ||
                template['id'] == specialty['plantilla_base_id']),
      )) {
        return current as String;
      }
      if (specialty['plantilla_base_id'] is String) {
        return specialty['plantilla_base_id'] as String;
      }
      final name = (specialty['nombre'] as String).toLowerCase();
      final code = name.contains('gine') || name.contains('obst')
          ? 'ginecologia'
          : specialty['es_emergencia'] == true || name.contains('emerg')
          ? 'emergencia'
          : name.contains('pediatr')
          ? 'pediatria'
          : name.contains('interna')
          ? 'medicina_interna'
          : name.contains('trauma')
          ? 'traumatologia'
          : 'general';
      return templates.firstWhere(
        (template) => template['codigo'] == code,
        orElse: () => templates.first,
      )['id'];
    }

    final selected = <String, String>{
      for (final id in selectedIds)
        id: defaultTemplate(
          specialties.firstWhere((specialty) => specialty['id'] == id),
        ),
    };
    return showDialog<Map<String, String>>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Plantillas de consulta'),
          content: SizedBox(
            width: 460,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final id in selectedIds) ...[
                  DropdownButtonFormField<String>(
                    initialValue: selected[id],
                    decoration: InputDecoration(
                      labelText: specialties.firstWhere(
                        (specialty) => specialty['id'] == id,
                      )['nombre'],
                      border: const OutlineInputBorder(),
                    ),
                    items: templates
                        .where((t) {
                          final specialty = specialties.firstWhere(
                            (s) => s['id'] == id,
                          );
                          return !specialty.containsKey('plantilla_base_id') ||
                              t['especialidad_id'] == id ||
                              t['id'] == specialty['plantilla_base_id'];
                        })
                        .map(
                          (template) => DropdownMenuItem<String>(
                            value: template['id'],
                            child: Text(
                              '${template['nombre']} · v${template['version']}',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setLocal(() => selected[id] = value!),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, selected),
              child: const Text('Continuar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createSite(String type) async {
    if (busy || !widget.enabled) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final data = await _fields(
        type == 'bodega'
            ? 'Registrar bodega'
            : widget.clinical
            ? 'Datos de la nueva clínica'
            : 'Crear sucursal',
        ['Código', 'Nombre', 'Dirección', 'Departamento', 'Municipio'],
        initial: type == 'clinica' && widget.clinical
            ? {
                'Código': 'CLINICA-${DateTime.now().millisecondsSinceEpoch}',
                'Nombre': 'Nueva clínica',
              }
            : const {},
      );
      if (data == null || !mounted) return;
      final site = <String, dynamic>{
        'codigo': data['Código'],
        'nombre': data['Nombre'],
        'direccion': data['Dirección'],
        'departamento': data['Departamento'],
        'municipio': data['Municipio'],
      };
      if (!widget.clinical && type != 'bodega') {
        await repo.operate('crear_sucursal', {
          'empresa_id': widget.empresaId,
          ...site,
        });
      } else {
        await repo.client.rpc(
          'preparar_sede',
          params: {
            'p_empresa_id': widget.empresaId,
            'p_sucursal_id': null,
            'p_datos': {...site, 'tipo_sede': type},
          },
        );
      }
      if (!mounted) return;
      setState(
        () => message = type == 'bodega'
            ? 'Bodega registrada correctamente.'
            : widget.clinical
            ? 'Clínica registrada correctamente.'
            : 'Sucursal registrada correctamente.',
      );
      widget.onChanged?.call();
    } catch (error) {
      if (mounted) {
        setState(() => message = OrganizationRepository.describeError(error));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<String?> _selectClinic() async {
    final snapshot = await repo.loadOrganization();
    final branches = snapshot != null
        ? List<Map<String, dynamic>>.from(snapshot['sucursales'] as List)
        : await repo.rows('sucursales', empresaId: widget.empresaId);
    if (!mounted) return null;
    final clinics = {
      for (final branch in branches)
        if (branch['empresa_id'] == widget.empresaId &&
            branch['is_active'] == true &&
            branch['tipo_sede'] != 'bodega')
          branch['id'] as String: '${branch['nombre']} · ${branch['codigo']}',
    };
    if (clinics.isEmpty) {
      setState(() => message = 'Registra una clínica para continuar.');
      return null;
    }
    final selectedClinic = await _fields(
      'Seleccionar clínica',
      ['Clínica'],
      choices: {'Clínica': clinics},
      initial: {
        'Clínica': clinics.containsKey(widget.sucursalId)
            ? widget.sucursalId!
            : clinics.keys.first,
      },
    );
    if (selectedClinic == null || !mounted) return null;
    return selectedClinic['Clínica'];
  }

  Future<void> _editForms() async {
    if (busy || !widget.enabled || !widget.clinicEnabled) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final clinicId = await _selectClinic();
      if (clinicId == null || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OrganizationFormsScreen(
            empresaId: widget.empresaId,
            sucursalId: clinicId,
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() => message = OrganizationRepository.describeError(error));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _registerStaff({bool registerSelf = false}) async {
    if (busy || !widget.enabled) return;
    if (registerSelf && (!widget.clinical || !widget.clinicEnabled)) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final clinicId = await _selectClinic();
      if (clinicId == null || !mounted) return;
      final catalog = Map<String, dynamic>.from(
        await repo.client.rpc(
          'catalogo_preparacion',
          params: {'p_empresa_id': widget.empresaId, 'p_sucursal_id': clinicId},
        ) as Map,
      );
      if (!mounted) return;
      final specialties = List<Map<String, dynamic>>.from(
        catalog['especialidades'] as List,
      );
      final templates = List<Map<String, dynamic>>.from(
        catalog['plantillas'] as List,
      );
      var addMore = true;
      var registered = false;
      while (addMore && mounted) {
        final staff = registerSelf
            ? null
            : await _fields(
                'Registrar personal',
                ['Correo', 'Contraseña temporal', 'Rol'],
                choices: const {
                  'Rol': {
                    'medico': 'Doctor',
                    'secretaria': 'Asistente / secretaría',
                    'administrador_sucursal': 'Administrador de clínica',
                    'inventario': 'Inventario',
                    'lector': 'Consulta / lector',
                  },
                },
              );
        if ((!registerSelf && staff == null) || !mounted) break;

        List<String> specialtyIds = [];
        Map<String, String> templateIds = {};
        if (registerSelf || staff!['Rol'] == 'medico') {
          if (specialties.isEmpty || templates.isEmpty) {
            throw StateError(
              'Registra al menos una especialidad antes de agregar doctores.',
            );
          }
          final picked = await _pickSpecialties(specialties);
          if (picked == null || !mounted) break;
          specialtyIds = picked;
          final pickedTemplates = await _pickTemplates(
            specialtyIds,
            specialties,
            templates,
            Map<String, dynamic>.from(
              catalog['sucursal']?['plantillas_consulta'] as Map? ?? {},
            ),
          );
          if (pickedTemplates == null || !mounted) break;
          templateIds = pickedTemplates;
        }

        for (final specialtyId in specialtyIds) {
          await repo.client.rpc(
            'configurar_especialidad_sede',
            params: {
              'p_empresa_id': widget.empresaId,
              'p_sucursal_id': clinicId,
              'p_especialidad_id': specialtyId,
              'p_plantilla_id': templateIds[specialtyId],
            },
          );
        }
        if (registerSelf) {
          await repo.registerCurrentUserAsDoctor(
            empresaId: widget.empresaId,
            sucursalId: clinicId,
            especialidades: specialtyIds,
          );
          if (!mounted) return;
          setState(
            () => message = 'Ya puedes atender como médico en esta clínica. Conservas la administración de tu empresa.',
          );
          if (widget.onDoctorAssigned != null) {
            await widget.onDoctorAssigned!(clinicId);
          } else {
            widget.onChanged?.call();
          }
          return;
        }
        await repo.client.functions.invoke(
          'provision-staff',
          body: {
            'empresa_id': widget.empresaId,
            'email': staff!['Correo'],
            'temporary_password': staff['Contraseña temporal'],
            'rol_empresa': 'miembro',
            'asignaciones': [
              {
                'sucursal_id': clinicId,
                'rol': staff['Rol'],
                'especialidades': specialtyIds,
              },
            ],
          },
        );
        if (!mounted) return;
        registered = true;
        addMore =
            await showDialog<bool>(
              context: context,
              barrierDismissible: false,
              builder: (context) => AlertDialog(
                title: const Text('Personal registrado'),
                content: const Text(
                  '¿Quieres registrar más personal en esta clínica?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('No, terminar clínica'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Sí, agregar personal'),
                  ),
                ],
              ),
            ) ??
            false;
      }
      if (mounted && registered) widget.onChanged?.call();
      if (mounted && !addMore) {
        setState(() {
          message = 'Registro de personal completado.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => message = OrganizationRepository.describeError(error));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Card(
        child: ListTile(
          leading: const Icon(Icons.local_hospital_rounded),
          title: Text(
            widget.clinical ? 'Registrar nueva clínica' : 'Crear sucursal',
          ),
          subtitle: Text(
            widget.clinical
                ? 'Crear una clínica con sus datos generales'
                : 'Registrar una sede de la empresa',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: busy || !widget.enabled ? null : () => _createSite('clinica'),
        ),
      ),
      if (widget.clinical)
        Card(
          child: ListTile(
            leading: const Icon(Icons.person_add_rounded),
            title: const Text('Registrar personal'),
            subtitle: const Text('Asignar personal a una clínica existente'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: busy || !widget.enabled ? null : _registerStaff,
          ),
        ),
      if (widget.clinical)
        Card(
          child: ListTile(
            leading: const Icon(Icons.medical_services_outlined),
            title: const Text('Atender como médico'),
            subtitle: Text(
              widget.clinicEnabled
                  ? 'Asignarme a una clínica y sus especialidades con mi cuenta actual'
                  : 'El módulo clínico todavía no está disponible',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: busy || !widget.enabled || !widget.clinicEnabled
                ? null
                : () => _registerStaff(registerSelf: true),
          ),
        ),
      if (widget.clinical)
        Card(
          child: ListTile(
            leading: const Icon(Icons.edit_document),
            title: const Text('Formularios por especialidad'),
            subtitle: const Text(
              'Editar campos y publicar nuevas versiones por clínica',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: busy || !widget.enabled || !widget.clinicEnabled
                ? null
                : _editForms,
          ),
        ),
      Card(
        child: ListTile(
          leading: const Icon(Icons.warehouse_rounded),
          title: const Text('Registrar bodega'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: busy || !widget.enabled ? null : () => _createSite('bodega'),
        ),
      ),
      if (busy) ...[
        const SizedBox(height: 20),
        const LinearProgressIndicator(),
      ],
      if (message.isNotEmpty) ...[const SizedBox(height: 16), Text(message)],
    ],
  );
}
