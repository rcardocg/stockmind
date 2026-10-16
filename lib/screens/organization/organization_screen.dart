/// FILE: organization_screen.dart
/// PURPOSE: Selección de membresías, onboarding y administración de organización.
/// STATUS: READY
library;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../auth/login_screen.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/inventory_qr.dart';
import '../../widgets/qr_configuration_dialog.dart';
import '../../repositories/organization_repository.dart';
import '../../navigation/route_names.dart';
import '../../providers/auth_provider.dart';
import '../../providers/inventory_flow_provider.dart';
import 'staff_agenda_screen.dart';

class OrganizationScreen extends ConsumerStatefulWidget {
  const OrganizationScreen({super.key});
  @override
  ConsumerState<OrganizationScreen> createState() => _OrganizationScreenState();
}

class _OrganizationScreenState extends ConsumerState<OrganizationScreen> {
  final repo = OrganizationRepository();
  List<Map<String, dynamic>> companies = [],
      branches = [],
      members = [],
      invitations = [],
      sentInvitations = [],
      ownBranches = [];
  String? company, branch;
  bool busy = true;
  String error = '';
  String get uid => repo.client.auth.currentUser!.id;
  Map<String, dynamic>? get selected =>
      companies.where((x) => x['id'] == company).firstOrNull;
  bool get admin => members.any(
    (m) =>
        m['empresa_id'] == company &&
        m['usuario_id'] == uid &&
        m['rol'] == 'administrador' &&
        m['is_active'] == true,
  );
  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    try {
      final c = await repo.rows('empresa');
      final m = await repo.rows('usuarios_empresa');
      final b = await repo.rows('sucursales');
      final i = await repo.rows('invitaciones_personal');
      final ub = await repo.rows('usuarios_sucursales');
      if (!mounted) return;
      setState(() {
        companies = c.where((x) => x['is_active'] == true).toList();
        members = m;
        ownBranches = ub
            .where((x) => x['usuario_id'] == uid && x['is_active'] == true)
            .toList();
        branches = b.where((x) => x['is_active'] == true).toList();
        sentInvitations = i;
        invitations = i
            .where(
              (x) =>
                  x['aceptado_en'] == null &&
                  x['revocado'] == false &&
                  x['email'] ==
                      repo.client.auth.currentUser!.email?.toLowerCase() &&
                  DateTime.parse(x['vence_en']).isAfter(DateTime.now()),
            )
            .toList();
        if (!companies.any((x) => x['id'] == company)) company = null;
        busy = false;
      });
      final ctx = OrganizationRepository.current;
      if (ctx != null &&
          (!companies.any((c) => c['id'] == ctx.empresaId) ||
              !ownBranches.any(
                (u) =>
                    u['empresa_id'] == ctx.empresaId &&
                    u['sucursal_id'] == ctx.sucursalId &&
                    u['rol'] == ctx.rol,
              ) ||
              !branches.any((b) => b['id'] == ctx.sucursalId))) {
        OrganizationRepository.current = null;
        ref.read(organizationContextProvider.notifier).state = null;
        setState(() => branch = null);
      }
    } catch (e) {
      if (mounted)
        setState(() {
          error = '$e';
          busy = false;
        });
    }
  }

  Future<void> action(Future<void> Function() work) async {
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await work();
      if (mounted && repo.client.auth.currentSession != null) await reload();
    } catch (e) {
      if (mounted)
        setState(() {
          error = '$e';
          busy = false;
        });
    }
  }

  Future<Map<String, String>?> form(
    String title,
    List<String> fields, {
    Map<String, Map<String, String>> choices = const {},
  }) async {
    final controllers = {for (final f in fields) f: TextEditingController()};
    final values = <String, String>{};
    final key = GlobalKey<FormState>();
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 480,
          child: Form(
            key: key,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final f in fields)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: choices.containsKey(f)
                          ? DropdownButtonFormField<String>(
                              isExpanded: true,
                              decoration: InputDecoration(labelText: f),
                              items: choices[f]!.entries
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e.key,
                                      child: Text(
                                        e.value,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => values[f] = v!,
                              validator: (v) => v == null ? 'Requerido' : null,
                            )
                          : TextFormField(
                              controller: controllers[f],
                              decoration: InputDecoration(labelText: f),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Requerido'
                                  : null,
                            ),
                    ),
                ],
              ),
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
              if (key.currentState!.validate())
                Navigator.pop(context, {
                  for (final f in fields)
                    f: choices.containsKey(f)
                        ? values[f]!
                        : controllers[f]!.text.trim(),
                });
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    // Dialog route may still animate: controllers are released after it leaves.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    for (final c in controllers.values) {
      c.dispose();
    }
    return result;
  }

  Future<void> createCompany() async {
    final v = await form(
      'Registrar mi empresa',
      [
        'Nombre',
        'Tipo',
        'Primera sucursal',
        'Código de sucursal',
        'Dirección',
        'Departamento',
        'Municipio',
      ],
      choices: {
        'Tipo': {
          for (final t in [
            'hospital',
            'clinica',
            'sanatorio',
            'restaurante',
            'laboratorio',
            'otro',
          ])
            t: t,
        },
      },
    );
    if (v == null) return;
    final types = await showQrConfiguration(context);
    if (types == null || !mounted) return;
    await action(() async {
      await repo.client.rpc(
        'crear_empresa_con_qr',
        params: {
          'p_tipos': types.map((t) => t.key).toList(),
          'p_datos': {
            'nombre': v['Nombre'],
            'tipo': v['Tipo'],
            'sucursal': v['Primera sucursal'],
            'codigo_sucursal': v['Código de sucursal'],
            'direccion': v['Dirección'],
            'departamento': v['Departamento'],
            'municipio': v['Municipio'],
          },
        },
      );
    });
  }

  Future<void> configureQr() async {
    final types = await showQrConfiguration(
      context,
      initial: InventoryQrType.values
          .where(
            (t) => (selected?['qr_tipos'] as List? ?? ['lote', 'estanteria'])
                .contains(t.key),
          )
          .toSet(),
    );
    if (types == null || !mounted) return;
    await action(() async {
      await repo.client.rpc(
        'configurar_qr',
        params: {
          'p_empresa_id': company,
          'p_tipos': types.map((t) => t.key).toList(),
        },
      );
      ref.invalidate(inventoryQrTypesProvider);
    });
  }

  Future<void> chooseBranch(String id) async {
    await action(() async {
      final rows = await repo.rows('usuarios_sucursales', empresaId: company);
      final membership = rows
          .where(
            (r) =>
                r['usuario_id'] == uid &&
                r['sucursal_id'] == id &&
                r['is_active'] == true,
          )
          .firstOrNull;
      if (membership == null)
        throw StateError('No tiene una membresía activa en esta sucursal');
      final ctx = OrganizationContext(
        empresaId: company!,
        sucursalId: id,
        tipo: selected!['tipo'],
        rol: membership['rol'],
        administrador: admin,
      );
      OrganizationRepository.current = ctx;
      ref.read(organizationContextProvider.notifier).state = ctx;
      ref.invalidate(pendingInventoryCommandProvider);
      await ref.read(authProvider.notifier).loadCurrentUser();
      if (mounted) setState(() => branch = id);
    });
  }

  Future<void> createBranch() async {
    final v = await form('Crear sucursal', [
      'Código',
      'Nombre',
      'Dirección',
      'Departamento',
      'Municipio',
    ]);
    if (v == null) return;
    await action(() async {
      await repo.operate('crear_sucursal', {
        'empresa_id': company,
        'codigo': v['Código'],
        'nombre': v['Nombre'],
        'direccion': v['Dirección'],
        'departamento': v['Departamento'],
        'municipio': v['Municipio'],
      });
    });
  }

  Future<void> enableSpecialty() async {
    await action(() async {
      final specialties = await repo.rows('especialidades');
      final v = await form(
        'Habilitar especialidad',
        ['Sucursal', 'Especialidad'],
        choices: {
          'Sucursal': {
            for (final b in branches.where((b) => b['empresa_id'] == company))
              b['id']: b['nombre'],
          },
          'Especialidad': {for (final e in specialties) e['id']: e['nombre']},
        },
      );
      if (v == null) return;
      await repo.operate('habilitar_especialidad', {
        'empresa_id': company,
        'sucursal_id': v['Sucursal'],
        'especialidad_id': v['Especialidad'],
      });
    });
  }

  Future<void> invite() async {
    final v = await form(
      'Invitar personal',
      ['Correo', 'Rol empresa'],
      choices: {
        'Rol empresa': {
          'miembro': 'Miembro',
          'administrador': 'Administrador de empresa',
        },
      },
    );
    if (v == null) return;
    final assignments = <Map<String, dynamic>>[];
    for (final b in branches.where((b) => b['empresa_id'] == company)) {
      if (!mounted) return;
      final a = await form(
        'Asignar ${b['nombre']} (cancelar para omitir)',
        ['Rol'],
        choices: {
          'Rol': {
            for (final r in [
              'administrador_sucursal',
              if (const [
                'hospital',
                'clinica',
                'sanatorio',
                'laboratorio',
              ].contains(selected!['tipo'])) ...[
                'medico',
                'secretaria',
              ],
              'inventario',
              'lector',
            ])
              r: r,
          },
        },
      );
      if (a == null) continue;
      final specs = <String>[];
      if (a['Rol'] == 'medico') {
        final enabled = await repo.client
            .from('sucursal_especialidades')
            .select('especialidad_id,especialidades(nombre)')
            .eq('empresa_id', company!)
            .eq('sucursal_id', b['id'])
            .eq('is_active', true);
        if (!mounted) return;
        final picked = await showDialog<List<String>>(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, setLocal) => AlertDialog(
              title: const Text('Especialidades del médico'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final s in enabled)
                      CheckboxListTile(
                        title: Text(s['especialidades']['nombre']),
                        value: specs.contains(s['especialidad_id']),
                        onChanged: (v) => setLocal(() {
                          if (v == true) {
                            specs.add(s['especialidad_id']);
                          } else {
                            specs.remove(s['especialidad_id']);
                          }
                        }),
                      ),
                  ],
                ),
              ),
              actions: [
                FilledButton(
                  onPressed: specs.isEmpty
                      ? null
                      : () => Navigator.pop(context, specs),
                  child: const Text('Asignar'),
                ),
              ],
            ),
          ),
        );
        if (picked == null) continue;
      }
      assignments.add({
        'sucursal_id': b['id'],
        'rol': a['Rol'],
        'especialidades': specs,
      });
    }
    if (assignments.isEmpty) return;
    await action(() async {
      final inv = await repo.operate('invitar', {
        'empresa_id': company,
        'email': v['Correo'],
        'rol_empresa': v['Rol empresa'],
        'asignaciones': assignments,
      });
      try {
        await repo.client.functions.invoke(
          'send-staff-invitation',
          body: {'invitation_id': inv['id']},
        );
      } catch (e) {
        throw StateError(
          'Invitación guardada y disponible al iniciar sesión con ese correo. No se pudo enviar el correo: $e',
        );
      }
    });
  }

  Future<void> assignPatient() async {
    await action(() async {
      if (branch == null) throw StateError('Seleccione una sucursal');
      final patients = await repo.client.rpc(
        'directorio_pacientes',
        params: {'p_empresa_id': company},
      );
      final doctors = await repo.client.rpc(
        'directorio_medicos',
        params: {'p_empresa_id': company, 'p_sucursal_id': branch},
      );
      final v = await form(
        'Compartir atención autorizada',
        ['Paciente', 'Médico', 'Estado'],
        choices: {
          'Paciente': {
            for (final p in patients)
              p['id']: '${p['numero_expediente']} · ${p['nombre']}',
          },
          'Médico': {for (final d in doctors) d['id']: d['email']},
          'Estado': {'true': 'Activo', 'false': 'Revocar'},
        },
      );
      if (v == null) return;
      await repo.operate('asignar_paciente', {
        'empresa_id': company,
        'sucursal_id': branch,
        'paciente_id': v['Paciente'],
        'medico_usuario_id': v['Médico'],
        'is_active': v['Estado'] == 'true',
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctx = ref.watch(organizationContextProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi organización'),
        actions: [
          if (kDebugMode)
            IconButton(
              tooltip: 'Ver perfiles de desarrollo',
              icon: const Icon(Icons.switch_account_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      const LoginScreen(showDevelopmentAccess: true),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: busy
                ? null
                : () => action(() async {
                    await repo.client.auth.signOut();
                  }),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
          child: ListView(
            padding: AppTheme.pagePadding,
            children: [
              Card(
                child: Padding(
                  padding: AppTheme.sectionPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children:
                        [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.business_rounded,
                                    color: AppTheme.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Empresa y sucursal',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              if (busy) const LinearProgressIndicator(),
                              if (error.isNotEmpty) Text(error),
                              for (final i in invitations)
                                Card(
                                  child: ListTile(
                                    title: Text(
                                      'Invitación pendiente: ${i['email']}',
                                    ),
                                    subtitle: Text('Vence ${i['vence_en']}'),
                                    trailing: FilledButton(
                                      onPressed: busy
                                          ? null
                                          : () => action(() async {
                                              await repo.operate(
                                                'aceptar_invitacion',
                                                {'id': i['id']},
                                              );
                                            }),
                                      child: const Text('Aceptar'),
                                    ),
                                  ),
                                ),
                              if (companies.isEmpty && !busy)
                                const Text(
                                  'No tienes membresías activas. Registra tu empresa o acepta una invitación.',
                                ),
                              FilledButton(
                                onPressed: busy ? null : createCompany,
                                child: const Text('Registrar mi empresa'),
                              ),
                              const Text(
                                'El tipo de empresa es una clasificación; no acredita verificación legal. La membresía es independiente de una suscripción comercial.',
                              ),
                              DropdownButtonFormField<String>(
                                key: ValueKey('empresa-$company'),
                                initialValue: company,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Empresa',
                                ),
                                items: companies
                                    .map(
                                      (c) => DropdownMenuItem<String>(
                                        value: c['id'],
                                        child: Text(
                                          '${c['codigo']} · ${c['nombre']}',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  OrganizationRepository.current = null;
                                  ref
                                          .read(
                                            organizationContextProvider
                                                .notifier,
                                          )
                                          .state =
                                      null;
                                  setState(() {
                                    company = v;
                                    branch = null;
                                  });
                                },
                              ),
                              if (company != null)
                                DropdownButtonFormField<String>(
                                  key: ValueKey('$company-$branch'),
                                  initialValue: branch,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Sucursal autorizada',
                                  ),
                                  items: branches
                                      .where(
                                        (b) =>
                                            b['empresa_id'] == company &&
                                            ownBranches.any(
                                              (u) =>
                                                  u['sucursal_id'] == b['id'],
                                            ),
                                      )
                                      .map(
                                        (b) => DropdownMenuItem<String>(
                                          value: b['id'],
                                          child: Text(
                                            b['nombre'],
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) chooseBranch(v);
                                  },
                                ),
                              if (admin) ...[
                                TextButton.icon(
                                  onPressed: busy ? null : configureQr,
                                  icon: const Icon(Icons.qr_code),
                                  label: const Text('Configurar códigos QR'),
                                ),
                                const Divider(),
                                const Text(
                                  'ADMINISTRACIÓN',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                for (final inv in sentInvitations.where(
                                  (i) =>
                                      i['empresa_id'] == company &&
                                      i['aceptado_en'] == null &&
                                      i['revocado'] == false,
                                ))
                                  Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text('Invitación: ${inv['email']}'),
                                          Text('Vence ${inv['vence_en']}'),
                                          Wrap(
                                            spacing: 12,
                                            children: [
                                              TextButton(
                                                onPressed: busy
                                                    ? null
                                                    : () => action(() async {
                                                        await repo
                                                            .client
                                                            .functions
                                                            .invoke(
                                                              'send-staff-invitation',
                                                              body: {
                                                                'invitation_id':
                                                                    inv['id'],
                                                              },
                                                            );
                                                      }),
                                                child: const Text(
                                                  'Reenviar correo',
                                                ),
                                              ),
                                              TextButton(
                                                onPressed: busy
                                                    ? null
                                                    : () => action(() async {
                                                        await repo.operate(
                                                          'revocar_invitacion',
                                                          {
                                                            'empresa_id':
                                                                company,
                                                            'id': inv['id'],
                                                          },
                                                        );
                                                      }),
                                                child: const Text(
                                                  'Revocar invitación',
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                TextButton(
                                  onPressed: busy ? null : createBranch,
                                  child: const Text('Crear sucursal'),
                                ),
                                if (const [
                                  'hospital',
                                  'clinica',
                                  'sanatorio',
                                  'laboratorio',
                                ].contains(selected?['tipo']))
                                  TextButton(
                                    onPressed: busy ? null : enableSpecialty,
                                    child: const Text(
                                      'Habilitar especialidad por sede',
                                    ),
                                  ),
                                TextButton(
                                  onPressed: busy ? null : invite,
                                  child: const Text('Invitar personal'),
                                ),
                                if (ctx?.salud == true)
                                  TextButton(
                                    onPressed: busy ? null : assignPatient,
                                    child: const Text(
                                      'Asignar o revocar médico de paciente',
                                    ),
                                  ),
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => action(() async {
                                          final staff = await repo.rows(
                                            'usuarios_empresa',
                                            empresaId: company,
                                          );
                                          final v = await form(
                                            'Activar o suspender membresía',
                                            ['Usuario', 'Estado'],
                                            choices: {
                                              'Usuario': {
                                                for (final m in staff.where(
                                                  (m) => m['usuario_id'] != uid,
                                                ))
                                                  m['usuario_id']:
                                                      m['usuario_id'],
                                              },
                                              'Estado': {
                                                'false': 'Suspender',
                                                'true': 'Activar',
                                              },
                                            },
                                          );
                                          if (v != null)
                                            await repo.operate(
                                              'estado_membresia',
                                              {
                                                'empresa_id': company,
                                                'usuario_id': v['Usuario'],
                                                'is_active':
                                                    v['Estado'] == 'true',
                                              },
                                            );
                                        }),
                                  child: const Text(
                                    'Gestionar estado de personal',
                                  ),
                                ),
                              ],
                              if (ctx?.medico == true)
                                FilledButton(
                                  onPressed: () => Navigator.pushNamed(
                                    context,
                                    RouteNames.CLINIC_HOME,
                                  ),
                                  child: const Text(
                                    'Mis pacientes y consultas',
                                  ),
                                ),
                              if (ctx?.rol == 'inventario')
                                FilledButton(
                                  onPressed: () => Navigator.pushNamed(
                                    context,
                                    RouteNames.WAREHOUSE_HOME,
                                  ),
                                  child: const Text('Inventario'),
                                ),
                              if (ctx?.salud == true &&
                                  (ctx?.rol == 'secretaria' || admin))
                                FilledButton(
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const StaffAgendaScreen(),
                                    ),
                                  ),
                                  child: const Text(
                                    'Registro administrativo y agenda',
                                  ),
                                ),
                              if (company != null)
                                TextButton(
                                  onPressed: reload,
                                  child: const Text(
                                    'Actualizar membresías e invitaciones',
                                  ),
                                ),
                            ]
                            .map(
                              (child) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: child,
                              ),
                            )
                            .toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
