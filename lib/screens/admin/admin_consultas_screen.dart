import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../repositories/organization_repository.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/custom_app_bar.dart';

class AdminConsultasScreen extends StatefulWidget {
  const AdminConsultasScreen({super.key});
  @override
  State<AdminConsultasScreen> createState() => _AdminConsultasScreenState();
}

class _AdminConsultasScreenState extends State<AdminConsultasScreen> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _citas = [];
  bool _loading = true;
  String _error = '';
  String? _filterEstado;
  String? _filterSucursal;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final ctx = OrganizationRepository.context;
      final rows = await _client
          .from('citas')
          .select(
            'id, fecha_cita, hora_cita, estado, motivo, '
            'sucursales(nombre), '
            'pacientes(nombre, numero_expediente), '
            'medico_usuario_id, '
            'especialidades(nombre)',
          )
          .eq('empresa_id', ctx.empresaId)
          .order('fecha_cita', ascending: false)
          .order('hora_cita', ascending: false)
          .limit(500);
      if (mounted) {
        setState(() {
          _citas = List<Map<String, dynamic>>.from(rows);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = OrganizationRepository.describeError(e);
          _loading = false;
        });
      }
    }
  }

  Color _statusColor(BuildContext context, String estado) => switch (estado) {
        'triaje' => AppTheme.colors(context).info,
        'en_atencion' => AppTheme.colors(context).brandPurple,
        'atendida' => AppTheme.colors(context).success,
        'cancelada' => AppTheme.colors(context).error,
        _ => AppTheme.colors(context).pending,
      };

  String _statusLabel(String estado) => switch (estado) {
        'triaje' => 'En Triaje',
        'en_atencion' => 'En Atención',
        'atendida' => 'Atendida',
        'cancelada' => 'Cancelada',
        _ => 'Programada',
      };

  List<Map<String, dynamic>> get _filtered {
    return _citas.where((c) {
      if (_filterEstado != null && c['estado'] != _filterEstado) return false;
      if (_filterSucursal != null) {
        final nombre = (c['sucursales'] as Map?)?['nombre'] as String?;
        if (nombre != _filterSucursal) return false;
      }
      return true;
    }).toList();
  }

  Set<String> get _sucursales => _citas
      .map((c) => (c['sucursales'] as Map?)?['nombre'] as String? ?? '—')
      .toSet();

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return ApplicationScaffold(
      module: AppModule.organization,
      adminSection: AdminSection.organizacion,
      appBar: CustomAppBar(
        title: 'Consultas de la organización',
        role: UserRole.ADMIN,
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          // Barra de filtros
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Text('Filtrar: ', style: TextStyle(fontSize: 13)),
                const SizedBox(width: 8),
                for (final estado in [
                  null,
                  'pendiente',
                  'triaje',
                  'en_atencion',
                  'atendida',
                  'cancelada',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(
                        estado == null ? 'Todos' : _statusLabel(estado),
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: _filterEstado == estado,
                      onSelected: (_) =>
                          setState(() => _filterEstado = estado),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                if (_sucursales.length > 1) ...[
                  const SizedBox(width: 8),
                  const Text('Sede: ', style: TextStyle(fontSize: 13)),
                  const SizedBox(width: 4),
                  FilterChip(
                    label: const Text('Todas', style: TextStyle(fontSize: 12)),
                    selected: _filterSucursal == null,
                    onSelected: (_) => setState(() => _filterSucursal = null),
                    visualDensity: VisualDensity.compact,
                  ),
                  for (final s in _sucursales)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: FilterChip(
                        label: Text(s, style: const TextStyle(fontSize: 12)),
                        selected: _filterSucursal == s,
                        onSelected: (_) =>
                            setState(() => _filterSucursal = s),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: AppTheme.colors(context).borderSubtle),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error.isNotEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  )
                : filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.event_available_outlined,
                          size: 48,
                          color: AppTheme.colors(context).textMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Sin citas para los filtros seleccionados',
                          style: TextStyle(
                            color: AppTheme.colors(context).textSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 0,
                      ),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: AppTheme.colors(context).borderSubtle,
                      ),
                      itemBuilder: (context, i) {
                        final c = filtered[i];
                        final estado = c['estado'] as String? ?? 'pendiente';
                        final statusColor = _statusColor(context, estado);
                        final paciente = c['pacientes'] as Map?;
                        final sucursal = c['sucursales'] as Map?;
                        final especialidad = c['especialidades'] as Map?;
                        final hora = (c['hora_cita'] as String? ?? '')
                            .length >= 5
                            ? (c['hora_cita'] as String).substring(0, 5)
                            : c['hora_cita'] as String? ?? '--:--';
                        final fecha = c['fecha_cita'] as String? ?? '—';

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: statusColor,
                            ),
                          ),
                          title: Text(
                            paciente?['nombre'] as String? ?? 'Paciente sin nombre',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            '${especialidad?['nombre'] ?? '—'}'
                            '${sucursal?['nombre'] != null ? ' · ${sucursal!['nombre']}' : ''}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '$fecha  $hora',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.colors(context).textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  _statusLabel(estado),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: statusColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
