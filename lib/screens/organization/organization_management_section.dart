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
    this.bodegas = const [],
    this.showSites = false,
  });

  final List<Widget> staffActions, settingsActions, clinicalActions;
  final List<Map<String, dynamic>> sites;
  final List<Map<String, dynamic>> bodegas;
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
  final _searchController = TextEditingController();
  bool busy = false;
  String message = '';
  String _searchQuery = '';
  List<Map<String, dynamic>> _team = [];
  bool _teamLoading = true;
  String _teamError = '';
  List<Map<String, dynamic>> _allSpecialties = [];
  bool _specialtiesLoading = false;

  String get _uid => repo.client.auth.currentUser?.id ?? '';

  List<Map<String, dynamic>> get _filteredTeam {
    if (_searchQuery.isEmpty) return _team;
    final q = _searchQuery.toLowerCase();
    return _team.where((m) {
      final name = '${m['nombre'] ?? ''} ${m['apellido'] ?? ''}'.toLowerCase();
      final email = (m['email'] as String? ?? '').toLowerCase();
      return name.contains(q) || email.contains(q);
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _loadTeam();
    if (widget.clinical) _loadAllSpecialties();
    _searchController.addListener(
      () => setState(() => _searchQuery = _searchController.text.trim()),
    );
  }

  @override
  void didUpdateWidget(OrganizationManagementSection old) {
    super.didUpdateWidget(old);
    if (!old.enabled && widget.enabled) _loadTeam();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
      final team = List<Map<String, dynamic>>.from(rows as List);

      // Enriquecer con rol de sede y especialidades desde usuarios_sucursales
      try {
        var q = repo.client
            .from('usuarios_sucursales')
            .select('usuario_id, rol, especialidades')
            .eq('empresa_id', widget.empresaId)
            .eq('is_active', true);
        if (widget.sucursalId != null) {
          q = q.eq('sucursal_id', widget.sucursalId!);
        }
        final sedeRows = List<Map<String, dynamic>>.from(await q as List);
        final rolesByUser = <String, Set<String>>{};
        final especialidadesByUser = <String, Set<String>>{};
        for (final r in sedeRows) {
          final uid = r['usuario_id'] as String;
          final rol = r['rol'] as String;
          rolesByUser.putIfAbsent(uid, Set.new).add(rol);
          final ids = List<String>.from(r['especialidades'] as List? ?? []);
          especialidadesByUser.putIfAbsent(uid, Set.new).addAll(ids);
        }

        // Catálogo de especialidades para resolver nombres
        if (_allSpecialties.isEmpty) await _loadAllSpecialties();
        final espById = {
          for (final e in _allSpecialties)
            e['id'] as String: e['nombre'] as String,
        };

        for (var i = 0; i < team.length; i++) {
          final uid = team[i]['usuario_id'] as String;
          final espIds = especialidadesByUser[uid]?.toList() ?? [];
          final espNombres =
              espIds.map((id) => espById[id]).whereType<String>().toList();
          team[i] = {
            ...team[i],
            'roles_sede': rolesByUser[uid]?.toList() ?? [],
            'especialidades_nombres': espNombres,
          };
        }
      } catch (_) {
        // Si falla la consulta de roles de sede, seguir con datos básicos
      }

      if (mounted) {
        setState(() {
          _team = team;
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

  Future<void> _loadAllSpecialties() async {
    if (!mounted) return;
    setState(() => _specialtiesLoading = true);
    try {
      final rows = await repo.client
          .from('especialidades')
          .select()
          .order('nombre');
      if (mounted) {
        setState(() {
          _allSpecialties =
              List<Map<String, dynamic>>.from(rows as List);
          _specialtiesLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _specialtiesLoading = false);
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
    final rolesSede = List<String>.from(member['roles_sede'] as List? ?? []);
    final esMedico = rolesSede.contains('medico');

    final colors = AppTheme.colors(context);
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(_displayName(member)),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'role'),
            child: Text(
              rolEmpresa == 'administrador'
                  ? 'Quitar administrador de empresa'
                  : 'Hacer administrador de empresa',
            ),
          ),
          if (widget.clinical && esMedico)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 'especialidades'),
              child: const Text('Cambiar especialidades médicas'),
            ),
          const Divider(height: 8),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'remove'),
            child: Text(
              'Remover del equipo',
              style: TextStyle(color: colors.error),
            ),
          ),
        ],
      ),
    );
    if (action == null || !mounted) return;

    if (action == 'especialidades') {
      await _editMemberSpecialties(member);
      return;
    }
    if (action == 'remove') {
      await _removeMember(member);
      return;
    }

    // action == 'role'
    setState(() {
      busy = true;
      message = '';
    });
    try {
      await repo.client.rpc(
        'cambiar_rol_empresa',
        params: {
          'p_empresa_id': widget.empresaId,
          'p_usuario_id': userId,
          'p_nuevo_rol':
              rolEmpresa == 'administrador' ? 'miembro' : 'administrador',
        },
      );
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

  Future<void> _removeMember(Map<String, dynamic> member) async {
    final userId = member['usuario_id'] as String;
    final name = _displayName(member);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover del equipo'),
        content: Text(
          '¿Remover a $name de la organización? '
          'Se eliminarán todas sus asignaciones de sucursal y especialidades.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.colors(context).error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() { busy = true; message = ''; });
    try {
      await repo.client.rpc(
        'remover_miembro_empresa',
        params: {
          'p_empresa_id': widget.empresaId,
          'p_usuario_id': userId,
        },
      );
      widget.onChanged?.call();
      await _loadTeam();
      if (mounted) setState(() => message = '$name fue removido del equipo.');
    } catch (e) {
      if (mounted) setState(() => message = OrganizationRepository.describeError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _editMemberSpecialties(Map<String, dynamic> member) async {
    final userId = member['usuario_id'] as String;
    if (_allSpecialties.isEmpty) await _loadAllSpecialties();
    if (!mounted) return;

    if (_allSpecialties.isEmpty) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sin especialidades'),
          content: const Text(
            'No hay especialidades registradas en el catálogo. '
            'Crea especialidades en la sección "Especialidades médicas" primero.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
          ],
        ),
      );
      return;
    }

    // Especialidades almacenadas como uuid[] en usuarios_sucursales
    List<Map<String, dynamic>> rows = [];
    final sucursalId = widget.sucursalId;
    try {
      var q = repo.client
          .from('usuarios_sucursales')
          .select('especialidades, sucursal_id')
          .eq('empresa_id', widget.empresaId)
          .eq('usuario_id', userId);
      if (sucursalId != null) {
        rows = await q.eq('sucursal_id', sucursalId);
      } else {
        rows = await q;
      }
    } catch (e) {
      if (mounted) setState(() => message = OrganizationRepository.describeError(e));
      return;
    }

    if (!mounted) return;

    // Elegir sucursal objetivo
    final targetSucursal = sucursalId ??
        (rows.isNotEmpty ? rows.first['sucursal_id'] as String? : null);

    if (targetSucursal == null) {
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(_displayName(member)),
          content: const Text('Este usuario no tiene asignaciones de sede en esta empresa.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
          ],
        ),
      );
      return;
    }

    final row = rows.firstWhere(
      (r) => r['sucursal_id'] == targetSucursal,
      orElse: () => {},
    );
    final selected = List<String>.from(row['especialidades'] as List? ?? []);

    final picked = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => _SpecialtyPickerDialog(
        title: 'Especialidades de ${_displayName(member)}',
        allSpecialties: _allSpecialties,
        initialSelected: selected,
      ),
    );
    if (picked == null || !mounted) return;

    setState(() { busy = true; message = ''; });
    try {
      await repo.client.rpc(
        'actualizar_especialidades_medico',
        params: {
          'p_empresa_id': widget.empresaId,
          'p_sucursal_id': targetSucursal,
          'p_medico_id': userId,
          'p_especialidades': picked,
        },
      );
      if (mounted) setState(() => message = 'Especialidades actualizadas.');
    } catch (e) {
      if (mounted) setState(() => message = OrganizationRepository.describeError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // ── Gestión del catálogo de especialidades ────────────────────────
  Future<void> _createEspecialidad() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => const _EspecialidadDialog(),
    );
    if (result == null || !mounted) return;
    setState(() { busy = true; message = ''; });
    try {
      await repo.client.rpc(
        'gestionar_especialidad',
        params: {
          'p_accion': 'crear',
          'p_datos': {
            'nombre': (result['nombre'] as String).trim(),
            'es_emergencia': result['esEmergencia'] as bool,
          },
        },
      );
      await _loadAllSpecialties();
      if (mounted) setState(() => message = 'Especialidad creada.');
    } catch (e) {
      if (mounted) setState(() => message = OrganizationRepository.describeError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _editEspecialidad(Map<String, dynamic> esp) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => _EspecialidadDialog(
        initialName: esp['nombre'] as String,
        initialEmergencia: esp['es_emergencia'] as bool? ?? false,
      ),
    );
    if (result == null || !mounted) return;
    setState(() { busy = true; message = ''; });
    try {
      await repo.client.rpc(
        'gestionar_especialidad',
        params: {
          'p_accion': 'actualizar',
          'p_datos': {
            'id': esp['id'] as String,
            'nombre': (result['nombre'] as String).trim(),
            'es_emergencia': result['esEmergencia'] as bool,
          },
        },
      );
      await _loadAllSpecialties();
    } catch (e) {
      if (mounted) setState(() => message = OrganizationRepository.describeError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _deleteEspecialidad(Map<String, dynamic> esp) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar especialidad'),
        content: Text(
          '¿Eliminar "${esp['nombre']}"? '
          'Se eliminarán también sus asignaciones en sedes y médicos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.colors(context).error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() { busy = true; message = ''; });
    try {
      await repo.client.rpc(
        'gestionar_especialidad',
        params: {
          'p_accion': 'eliminar',
          'p_datos': {'id': esp['id'] as String},
        },
      );
      await _loadAllSpecialties();
    } catch (e) {
      if (mounted) setState(() => message = OrganizationRepository.describeError(e));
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

  Future<String?> _pickProfileType() async {
    final result = await _fields(
      'Tipo de perfil',
      ['Perfil'],
      choices: const {
        'Perfil': {
          'medico': 'Médico',
          'bodega': 'Personal de bodega',
          'asistente_medico': 'Asistente / Secretaría',
        },
      },
    );
    return result?['Perfil'];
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
        // Paso 1: tipo de perfil
        final perfilType = registerSelf ? 'medico' : await _pickProfileType();
        if (perfilType == null || !mounted) break;

        // Paso 2: datos del personal con roles filtrados según perfil
        final roleChoices = switch (perfilType) {
          'medico' => const <String, String>{'medico': 'Doctor'},
          'bodega' => const <String, String>{
              'inventario': 'Inventario',
              'lector': 'Consulta / lector',
            },
          _ => const <String, String>{
              'secretaria': 'Asistente / secretaría',
              'administrador_sucursal': 'Administrador de clínica',
              'lector': 'Consulta / lector',
            },
        };

        final staff = registerSelf
            ? null
            : await _fields(
                'Registrar personal',
                perfilType == 'medico'
                    ? ['Correo', 'Contraseña temporal']
                    : ['Correo', 'Contraseña temporal', 'Rol'],
                choices:
                    perfilType == 'medico' ? const {} : {'Rol': roleChoices},
              );
        if ((!registerSelf && staff == null) || !mounted) break;

        final effectiveRol =
            perfilType == 'medico' ? 'medico' : staff!['Rol']!;

        List<String> specialtyIds = [];
        Map<String, String> templateIds = {};
        if (registerSelf || effectiveRol == 'medico') {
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
                'rol': effectiveRol,
                'especialidades': specialtyIds,
                'perfil': perfilType,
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final filtered = _filteredTeam;
    final staff = WarehouseBentoCard(
      title: 'Equipo',
      subtitle: 'Miembros, invitaciones y acceso.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Barra: búsqueda + botón invitar
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Buscar por nombre o correo…',
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: colors.textMuted,
                    ),
                    prefixIcon: Icon(
                      Icons.search,
                      size: 18,
                      color: colors.textMuted,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: () => _searchController.clear(),
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 12,
                    ),
                    filled: true,
                    fillColor: scheme.surfaceContainerLowest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusSM),
                      borderSide: BorderSide(color: scheme.outlineVariant),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusSM),
                      borderSide: BorderSide(color: scheme.outlineVariant),
                    ),
                  ),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              if (widget.clinical) ...[
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: enabled ? _registerStaff : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusSM),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.person_add_outlined, size: 16),
                      const SizedBox(width: 6),
                      const Text('Invitar', style: TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppTheme.spaceSM),
          if (_teamLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: LinearProgressIndicator(),
            )
          else if (_teamError.isNotEmpty) ...[
            Text(_teamError),
            TextButton(onPressed: _loadTeam, child: const Text('Reintentar')),
          ] else if (filtered.isEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  _searchQuery.isEmpty
                      ? 'No hay miembros registrados.'
                      : 'Sin resultados para "$_searchQuery".',
                  style: TextStyle(color: colors.textMuted, fontSize: 13),
                ),
              ),
            ),
          ] else
            for (final member in filtered)
              _MemberTile(
                member: member,
                initials: _memberInitials(member),
                displayName: _displayName(member),
                isCurrentUser: member['usuario_id'] == _uid,
                enabled: enabled,
                onAction: () => _memberAction(member),
              ),
          if (!widget.clinical && widget.staffActions.isNotEmpty)
            const Divider(height: 24),
          ...widget.staffActions,
        ],
      ),
    );
    final warehouse = WarehouseBentoCard(
      title: 'Bodegas',
      subtitle: 'Sedes destinadas al almacenamiento de tu empresa.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showSites && widget.bodegas.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: AppTheme.spaceSM),
              child: Text('Todavía no hay bodegas registradas.'),
            ),
          for (final bod in widget.bodegas.where((_) => widget.showSites))
            Padding(
              padding: const EdgeInsets.only(bottom: AppTheme.spaceSM),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.warehouse_rounded),
                title: Text('${bod['nombre'] ?? ''}'),
                subtitle: Text('${bod['codigo'] ?? ''}'),
              ),
            ),
          _link(
            'Registrar bodega',
            Icons.warehouse_outlined,
            enabled ? () => _createSite('bodega') : null,
          ),
        ],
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
    final specialties = widget.clinical
        ? WarehouseBentoCard(
            title: 'Especialidades médicas',
            subtitle: 'Catálogo global de tipos de especialidad.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    FilledButton.tonal(
                      onPressed: enabled ? _createEspecialidad : null,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppTheme.radiusSM),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add, size: 15),
                          SizedBox(width: 4),
                          Text('Nueva', style: TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.spaceSM),
                if (_specialtiesLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: LinearProgressIndicator(),
                  )
                else if (_allSpecialties.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Sin especialidades. Crea la primera.',
                      style: TextStyle(
                        color: AppTheme.colors(context).textMuted,
                        fontSize: 13,
                      ),
                    ),
                  )
                else
                  for (final esp in _allSpecialties)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        esp['nombre'] as String,
                        style: const TextStyle(fontSize: 13),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (esp['es_emergencia'] == true)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Tooltip(
                                message: 'Urgencias',
                                child: Icon(
                                  Icons.emergency_outlined,
                                  size: 14,
                                  color: AppTheme.colors(context).error,
                                ),
                              ),
                            ),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            tooltip: 'Editar',
                            visualDensity: VisualDensity.compact,
                            onPressed: enabled
                                ? () => _editEspecialidad(esp)
                                : null,
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 16),
                            tooltip: 'Eliminar',
                            visualDensity: VisualDensity.compact,
                            onPressed: enabled
                                ? () => _deleteEspecialidad(esp)
                                : null,
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          )
        : const SizedBox.shrink();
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
                children: [
                  sites,
                  staff,
                  warehouse,
                  settings,
                  if (widget.clinical) specialties,
                ],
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
                      if (widget.clinical) ...[
                        specialties,
                        const SizedBox(height: AppTheme.spaceMD),
                      ],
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

// ── Dialogs ──────────────────────────────────────────────────────────────────

class _SpecialtyPickerDialog extends StatefulWidget {
  const _SpecialtyPickerDialog({
    required this.title,
    required this.allSpecialties,
    required this.initialSelected,
  });
  final String title;
  final List<Map<String, dynamic>> allSpecialties;
  final List<String> initialSelected;

  @override
  State<_SpecialtyPickerDialog> createState() =>
      _SpecialtyPickerDialogState();
}

class _SpecialtyPickerDialogState extends State<_SpecialtyPickerDialog> {
  late final Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialSelected.toSet();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title, style: const TextStyle(fontSize: 16)),
      contentPadding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
      content: SizedBox(
        width: 360,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final esp in widget.allSpecialties)
              CheckboxListTile(
                dense: true,
                value: _selected.contains(esp['id'] as String),
                title: Text(esp['nombre'] as String),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selected.add(esp['id'] as String);
                  } else {
                    _selected.remove(esp['id'] as String);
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
          onPressed: () => Navigator.pop(context, _selected.toList()),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _EspecialidadDialog extends StatefulWidget {
  const _EspecialidadDialog({this.initialName, this.initialEmergencia});
  final String? initialName;
  final bool? initialEmergencia;

  @override
  State<_EspecialidadDialog> createState() => _EspecialidadDialogState();
}

class _EspecialidadDialogState extends State<_EspecialidadDialog> {
  late final TextEditingController _nameCtrl;
  late bool _esEmergencia;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName ?? '');
    _esEmergencia = widget.initialEmergencia ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.initialName != null;
    return AlertDialog(
      title: Text(isEdit ? 'Editar especialidad' : 'Nueva especialidad'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nombre',
              hintText: 'Ej: Pediatría, Cardiología…',
            ),
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _esEmergencia,
            title: const Text('Es especialidad de urgencias / emergencias'),
            onChanged: (v) => setState(() => _esEmergencia = v ?? false),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameCtrl.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(context, {
              'nombre': name,
              'esEmergencia': _esEmergencia,
            });
          },
          child: Text(isEdit ? 'Guardar' : 'Crear'),
        ),
      ],
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.member,
    required this.initials,
    required this.displayName,
    required this.isCurrentUser,
    required this.enabled,
    required this.onAction,
  });

  final Map<String, dynamic> member;
  final String initials, displayName;
  final bool isCurrentUser, enabled;
  final VoidCallback onAction;

  static String _sedeRolLabel(String rol) => switch (rol) {
    'medico' => 'Médico',
    'secretaria' => 'Asistente',
    'administrador_sucursal' => 'Admin de clínica',
    'inventario' => 'Inventario',
    'lector' => 'Consulta',
    _ => rol,
  };

  static String _roleLabel(Map<String, dynamic> member) {
    final sedeRoles = List<String>.from(member['roles_sede'] as List? ?? []);
    final isAdmin = member['rol_empresa'] == 'administrador';

    final parts = <String>[
      if (isAdmin) 'Admin de empresa',
      ...sedeRoles.map(_sedeRolLabel),
    ];
    if (parts.isEmpty) return 'Sin asignación de sede';
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isAdmin = member['rol_empresa'] == 'administrador';
    final isActive = member['is_active_empresa'] != false;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: CircleAvatar(
          radius: 18,
          backgroundColor:
              isAdmin ? colors.primary : scheme.secondaryContainer,
          child: Text(
            initials,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: isAdmin ? Colors.white : scheme.onSecondaryContainer,
            ),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                displayName,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: isActive ? null : colors.textMuted,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isCurrentUser)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'Tú',
                  style: TextStyle(
                    fontSize: 10,
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        subtitle: () {
          final sedeRoles =
              List<String>.from(member['roles_sede'] as List? ?? []);
          final espe = List<String>.from(
              member['especialidades_nombres'] as List? ?? []);
          final esDoctor = sedeRoles.contains('medico');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _roleLabel(member),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!isActive)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: colors.errorSoft,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Suspendido',
                        style: TextStyle(
                          fontSize: 10,
                          color: colors.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              if (esDoctor && espe.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    espe.join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: colors.textMuted,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          );
        }(),
        trailing: isCurrentUser
            ? null
            : IconButton(
                icon: const Icon(Icons.more_vert, size: 18),
                tooltip: 'Acciones',
                visualDensity: VisualDensity.compact,
                onPressed: enabled ? onAction : null,
              ),
      ),
    );
  }
}
