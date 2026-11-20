import 'package:flutter/material.dart';

import '../../repositories/organization_repository.dart';
import '../../config/theme.dart';
import '../../widgets/warehouse_bento.dart';
import '../../widgets/clinical_layout.dart';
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
    this.staffActions = const [],
    this.settingsActions = const [],
    this.clinicalActions = const [],
    this.sites = const [],
    this.showSites = false,
  });

  final List<Widget> staffActions, settingsActions, clinicalActions;
  final List<Map<String, dynamic>> sites;
  final bool showSites;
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
  List<Map<String, dynamic>> _team = [];
  bool _teamLoading = true;
  String _teamError = '';

  String get _uid => repo.client.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _loadTeam();
  }

  @override
  void didUpdateWidget(OrganizationManagementSection old) {
    super.didUpdateWidget(old);
    if (!old.enabled && widget.enabled) _loadTeam();
  }

  Future<void> _loadTeam() async {
    if (!mounted || widget.empresaId.isEmpty) return;
    setState(() {
      _teamLoading = true;
      _teamError = '';
    });
    try {
      final rows = await repo.client.rpc(
        'equipo_empresa',
        params: {'p_empresa_id': widget.empresaId},
      );
      if (mounted) {
        setState(() {
          _team = List<Map<String, dynamic>>.from(rows as List);
          _teamLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _teamError = OrganizationRepository.describeError(e);
          _teamLoading = false;
        });
      }
    }
  }

  String _displayName(Map<String, dynamic> m) {
    final nombre = (m['nombre'] as String? ?? '').trim();
    final apellido = (m['apellido'] as String? ?? '').trim();
    final full = '$nombre $apellido'.trim();
    return full.isNotEmpty ? full : (m['email'] as String? ?? '—');
  }

  String _memberInitials(Map<String, dynamic> m) {
    final nombre = (m['nombre'] as String? ?? '').trim();
    final apellido = (m['apellido'] as String? ?? '').trim();
    if (nombre.isNotEmpty && apellido.isNotEmpty) {
      return '${nombre[0]}${apellido[0]}'.toUpperCase();
    }
    if (nombre.isNotEmpty) return nombre[0].toUpperCase();
    final email = m['email'] as String? ?? '';
    return email.isNotEmpty ? email[0].toUpperCase() : '?';
  }

  Future<void> _memberAction(Map<String, dynamic> member) async {
    if (busy) return;
    final userId = member['usuario_id'] as String;
    if (userId == _uid) return;

    final rolEmpresa = member['rol_empresa'] as String? ?? 'miembro';
    final isActive = member['is_active_empresa'] as bool? ?? true;

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(_displayName(member)),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'role'),
            child: Text(
              rolEmpresa == 'administrador'
                  ? 'Quitar administrador'
                  : 'Hacer administrador',
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'status'),
            child: Text(isActive ? 'Suspender membresía' : 'Activar membresía'),
          ),
        ],
      ),
    );
    if (action == null || !mounted) return;

    setState(() {
      busy = true;
      message = '';
    });
    try {
      if (action == 'role') {
        await repo.client.rpc(
          'cambiar_rol_empresa',
          params: {
            'p_empresa_id': widget.empresaId,
            'p_usuario_id': userId,
            'p_nuevo_rol':
                rolEmpresa == 'administrador' ? 'miembro' : 'administrador',
          },
        );
      } else {
        await repo.operate('estado_membresia', {
          'empresa_id': widget.empresaId,
          'usuario_id': userId,
          'is_active': !isActive,
        });
      }
      widget.onChanged?.call();
      await _loadTeam();
    } catch (e) {
      if (mounted) {
        setState(() => message = OrganizationRepository.describeError(e));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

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

  Widget _link(String label, IconData icon, VoidCallback? onTap) => ListTile(
    contentPadding: EdgeInsets.zero,
    enabled: onTap != null,
    leading: Icon(
      icon,
      color: onTap != null ? AppTheme.colors(context).primary : null,
    ),
    title: Text(label),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && !busy;
    final sites = WarehouseBentoCard(
      title: widget.clinical ? 'Clínicas y sucursales' : 'Sucursales',
      subtitle: 'La estructura de tu organización y sus sedes activas.',
      accent: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showSites && widget.sites.isEmpty)
            const Text('Todavía no hay clínicas o sucursales activas.'),
          for (final site in widget.sites.where((s) => widget.showSites))
            Padding(
              padding: const EdgeInsets.only(bottom: AppTheme.spaceSM),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.apartment_rounded),
                title: Text('${site['nombre'] ?? ''}'),
                subtitle: Text('${site['codigo'] ?? ''}'),
              ),
            ),
          _link(
            widget.clinical ? 'Registrar nueva clínica' : 'Crear sucursal',
            Icons.add_business_outlined,
            enabled ? () => _createSite('clinica') : null,
          ),
        ],
      ),
    );
    final colors = AppTheme.colors(context);
    final staff = WarehouseBentoCard(
      title: 'Equipo',
      subtitle: 'Miembros, invitaciones y acceso.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_teamLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(),
            )
          else if (_teamError.isNotEmpty) ...[
            Text(_teamError),
            TextButton(onPressed: _loadTeam, child: const Text('Reintentar')),
          ] else
            for (final member in _team)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: member['rol_empresa'] == 'administrador'
                      ? colors.primary
                      : colors.primary.withValues(alpha: 0.18),
                  child: Text(
                    _memberInitials(member),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: member['rol_empresa'] == 'administrador'
                          ? Colors.white
                          : colors.primary,
                    ),
                  ),
                ),
                title: Text(_displayName(member)),
                subtitle: Text(
                  [
                    if (member['rol_empresa'] == 'administrador')
                      'Administrador'
                    else
                      'Miembro',
                    if (member['is_active_empresa'] == false) '· Suspendido',
                  ].join(' '),
                ),
                trailing: member['usuario_id'] == _uid
                    ? const Tooltip(
                        message: 'Tú',
                        child: Icon(Icons.person_pin_outlined, size: 18),
                      )
                    : IconButton(
                        icon: const Icon(Icons.more_vert),
                        tooltip: 'Acciones',
                        onPressed: enabled
                            ? () => _memberAction(member)
                            : null,
                      ),
              ),
          if (_team.isNotEmpty) const Divider(),
          if (widget.clinical)
            _link(
              'Registrar personal',
              Icons.person_add_outlined,
              enabled ? _registerStaff : null,
            ),
          ...widget.staffActions,
        ],
      ),
    );
    final warehouse = WarehouseBentoCard(
      title: 'Bodegas',
      subtitle: 'Sedes destinadas al almacenamiento de tu empresa.',
      child: _link(
        'Registrar bodega',
        Icons.warehouse_outlined,
        enabled ? () => _createSite('bodega') : null,
      ),
    );
    final settings = WarehouseBentoCard(
      title: 'Configuración empresarial',
      subtitle: 'Herramientas administrativas según tu autorización.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.clinical)
            _link(
              'Formularios por especialidad',
              Icons.edit_document,
              enabled && widget.clinicEnabled ? _editForms : null,
            ),
          ...widget.settingsActions,
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Gestión de organización',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: AppTheme.spaceMD),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
            if (constraints.maxWidth < 820 * scale) {
              return AdaptiveClinicalPanels(
                minPanelWidth: 300,
                children: [sites, staff, warehouse, settings],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    children: [
                      sites,
                      const SizedBox(height: AppTheme.spaceMD),
                      settings,
                    ],
                  ),
                ),
                const SizedBox(width: AppTheme.spaceMD),
                Expanded(
                  flex: 2,
                  child: Column(
                    children: [
                      staff,
                      const SizedBox(height: AppTheme.spaceMD),
                      warehouse,
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        if (busy) ...[
          const SizedBox(height: AppTheme.spaceMD),
          const LinearProgressIndicator(),
        ],
        if (message.isNotEmpty) ...[
          const SizedBox(height: AppTheme.spaceMD),
          Semantics(liveRegion: true, child: Text(message)),
        ],
      ],
    );
  }
}
