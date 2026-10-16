import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../repositories/organization_repository.dart';

class OrganizationPreparationScreen extends StatefulWidget {
  const OrganizationPreparationScreen({
    super.key,
    required this.hospitalName,
    required this.empresaId,
    required this.sucursalId,
  });

  final String hospitalName;
  final String empresaId;
  final String sucursalId;

  @override
  State<OrganizationPreparationScreen> createState() =>
      _OrganizationPreparationScreenState();
}

class _OrganizationPreparationScreenState
    extends State<OrganizationPreparationScreen> {
  final repo = OrganizationRepository();
  bool busy = false;
  String message = '';

  Future<Map<String, String>?> _fields(
    String title,
    List<String> labels, {
    Map<String, Map<String, String>> choices = const {},
    Map<String, String> initial = const {},
    bool password = false,
  }) async {
    final key = GlobalKey<FormState>();
    final selected = <String, String>{
      for (final entry in choices.entries)
        entry.key: initial[entry.key] ?? entry.value.keys.first,
    };
    return showDialog<Map<String, String>>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(title),
          content: Form(
            key: key,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final label in labels) ...[
                    if (choices.containsKey(label))
                      DropdownButtonFormField<String>(
                        initialValue: selected[label],
                        decoration: InputDecoration(
                          labelText: label,
                          border: const OutlineInputBorder(),
                        ),
                        items: choices[label]!.entries
                            .map(
                              (e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setLocal(() => selected[label] = value!),
                      )
                    else
                      TextFormField(
                        initialValue: initial[label] ?? '',
                        onSaved: (value) => selected[label] = value!.trim(),
                        obscureText: password && label.contains('Contraseña'),
                        keyboardType: label == 'Correo'
                            ? TextInputType.emailAddress
                            : TextInputType.text,
                        decoration: InputDecoration(
                          labelText: label,
                          border: const OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Requerido';
                          }
                          if (label.contains('Contraseña') &&
                              value.length < 8) {
                            return 'Use al menos 8 caracteres';
                          }
                          return null;
                        },
                      ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (!key.currentState!.validate()) return;
                key.currentState!.save();
                Navigator.pop(context, selected);
              },
              child: const Text('Continuar'),
            ),
          ],
        ),
      ),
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
  ) async {
    String defaultTemplate(Map<String, dynamic> specialty) {
      final name = (specialty['nombre'] as String).toLowerCase();
      final code = name.contains('gine') || name.contains('obst')
          ? 'ginecologia'
          : specialty['es_emergencia'] == true || name.contains('emerg')
          ? 'emergencia'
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

  Future<Map<String, dynamic>?> _prepareClinicRecord() async {
    final data = await _fields(
      'Datos de la nueva clínica',
      ['Código', 'Nombre', 'Dirección', 'Departamento', 'Municipio'],
      initial: {
        'Código': 'CLINICA-${DateTime.now().millisecondsSinceEpoch}',
        'Nombre': 'Nueva clínica',
      },
    );
    if (data == null || !mounted) return null;
    final result = await repo.client.rpc(
      'preparar_sede',
      params: {
        'p_empresa_id': widget.empresaId,
        'p_sucursal_id': null,
        'p_datos': {
          'codigo': data['Código'],
          'nombre': data['Nombre'],
          'direccion': data['Dirección'],
          'departamento': data['Departamento'],
          'municipio': data['Municipio'],
          'tipo_sede': 'clinica',
        },
      },
    );
    return Map<String, dynamic>.from(result as Map);
  }

  Future<void> _createClinic() async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final clinic = await _prepareClinicRecord();
      if (mounted && clinic != null) {
        setState(() => message = 'Clínica registrada correctamente.');
      }
    } catch (error) {
      if (mounted) {
        setState(() => message = OrganizationRepository.describeError(error));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _registerStaff() async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final snapshot = await repo.loadOrganization();
      final branches = snapshot != null
          ? List<Map<String, dynamic>>.from(snapshot['sucursales'] as List)
          : await repo.rows('sucursales', empresaId: widget.empresaId);
      if (!mounted) return;
      final clinics = {
        for (final branch in branches)
          if (branch['empresa_id'] == widget.empresaId &&
              branch['is_active'] == true &&
              branch['tipo_sede'] != 'bodega')
            branch['id'] as String: '${branch['nombre']} · ${branch['codigo']}',
      };
      if (clinics.isEmpty) {
        setState(
          () => message = 'Registra una clínica antes de agregar personal.',
        );
        return;
      }
      final selectedClinic = await _fields(
        'Seleccionar clínica',
        ['Clínica'],
        choices: {'Clínica': clinics},
        initial: {
          'Clínica': clinics.containsKey(widget.sucursalId)
              ? widget.sucursalId
              : clinics.keys.first,
        },
      );
      if (selectedClinic == null || !mounted) return;
      final clinicId = selectedClinic['Clínica']!;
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
      while (addMore && mounted) {
        final staff = await _fields(
          'Registrar personal',
          ['Correo', 'Contraseña temporal', 'Rol'],
          password: true,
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
        if (staff == null) break;

        List<String> specialtyIds = [];
        Map<String, String> templateIds = {};
        if (staff['Rol'] == 'medico') {
          if (specialties.isEmpty || templates.isEmpty) {
            throw StateError(
              'Registra al menos una especialidad antes de agregar doctores.',
            );
          }
          final picked = await _pickSpecialties(specialties);
          if (picked == null) break;
          specialtyIds = picked;
          final pickedTemplates = await _pickTemplates(
            specialtyIds,
            specialties,
            templates,
          );
          if (pickedTemplates == null) break;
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
        await repo.client.functions.invoke(
          'provision-staff',
          body: {
            'empresa_id': widget.empresaId,
            'email': staff['Correo'],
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

  Future<void> _prepareWarehouse() async {
    final data = await _fields('Registrar bodega', [
      'Código',
      'Nombre',
      'Dirección',
      'Departamento',
      'Municipio',
    ]);
    if (data == null) return;
    setState(() => busy = true);
    try {
      await repo.client.rpc(
        'preparar_sede',
        params: {
          'p_empresa_id': widget.empresaId,
          'p_sucursal_id': null,
          'p_datos': {
            'codigo': data['Código'],
            'nombre': data['Nombre'],
            'direccion': data['Dirección'],
            'departamento': data['Departamento'],
            'municipio': data['Municipio'],
            'tipo_sede': 'bodega',
          },
        },
      );
      if (mounted) setState(() => message = 'Bodega registrada correctamente.');
    } catch (error) {
      if (mounted)
        setState(() => message = OrganizationRepository.describeError(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Preparar organización')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
        child: ListView(
          padding: AppTheme.pagePadding,
          children: [
            Text(widget.hospitalName, style: AppTheme.sectionTitle),
            const SizedBox(height: 8),
            const Text(
              '¿Qué deseas registrar?',
              style: AppTheme.supportingText,
            ),
            const SizedBox(height: 24),
            Card(
              child: ListTile(
                leading: const Icon(Icons.local_hospital_rounded),
                title: const Text('Registrar nueva clínica'),
                subtitle: const Text(
                  'Crear una clínica con sus datos generales',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: busy ? null : _createClinic,
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.person_add_rounded),
                title: const Text('Registrar personal'),
                subtitle: const Text(
                  'Asignar personal a una clínica existente',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: busy ? null : _registerStaff,
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.warehouse_rounded),
                title: const Text('Registrar bodega'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: busy ? null : _prepareWarehouse,
              ),
            ),
            if (busy) ...[
              const SizedBox(height: 20),
              const LinearProgressIndicator(),
            ],
            if (message.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(message),
            ],
          ],
        ),
      ),
    ),
  );
}
