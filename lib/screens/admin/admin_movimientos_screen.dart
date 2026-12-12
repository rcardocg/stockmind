import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/theme.dart';
import '../../models/enums.dart';
import '../../repositories/organization_repository.dart';
import '../../widgets/application_scaffold.dart';
import '../../widgets/custom_app_bar.dart';

class AdminMovimientosScreen extends StatefulWidget {
  const AdminMovimientosScreen({super.key});
  @override
  State<AdminMovimientosScreen> createState() => _AdminMovimientosScreenState();
}

class _AdminMovimientosScreenState extends State<AdminMovimientosScreen> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _movimientos = [];
  bool _loading = true;
  String _error = '';
  String? _filterTipo;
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
          .from('movimientos_inventario')
          .select(
            'id, created_at, tipo, cantidad, notas, '
            'sucursales(nombre), '
            'lotes(nombre, inventario(nombre))',
          )
          .eq('empresa_id', ctx.empresaId)
          .order('created_at', ascending: false)
          .limit(500);
      if (mounted) {
        setState(() {
          _movimientos = List<Map<String, dynamic>>.from(rows);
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

  Color _tipoColor(BuildContext context, String tipo) => switch (tipo) {
        'entrada' => AppTheme.colors(context).success,
        'salida' => AppTheme.colors(context).error,
        'ajuste' => AppTheme.colors(context).info,
        _ => AppTheme.colors(context).pending,
      };

  String _tipoLabel(String tipo) => switch (tipo) {
        'entrada' => 'Entrada',
        'salida' => 'Salida',
        'ajuste' => 'Ajuste',
        _ => tipo,
      };

  List<Map<String, dynamic>> get _filtered {
    return _movimientos.where((m) {
      if (_filterTipo != null && m['tipo'] != _filterTipo) return false;
      if (_filterSucursal != null) {
        final nombre = (m['sucursales'] as Map?)?['nombre'] as String?;
        if (nombre != _filterSucursal) return false;
      }
      return true;
    }).toList();
  }

  Set<String> get _sucursales => _movimientos
      .map((m) => (m['sucursales'] as Map?)?['nombre'] as String? ?? '—')
      .toSet();

  Set<String> get _tipos =>
      _movimientos.map((m) => m['tipo'] as String? ?? '').toSet();

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return ApplicationScaffold(
      module: AppModule.organization,
      adminSection: AdminSection.organizacion,
      appBar: CustomAppBar(
        title: 'Movimientos de bodega',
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
                const Text('Tipo: ', style: TextStyle(fontSize: 13)),
                const SizedBox(width: 4),
                FilterChip(
                  label: const Text('Todos', style: TextStyle(fontSize: 12)),
                  selected: _filterTipo == null,
                  onSelected: (_) => setState(() => _filterTipo = null),
                  visualDensity: VisualDensity.compact,
                ),
                for (final tipo in _tipos)
                  if (tipo.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: FilterChip(
                        label: Text(
                          _tipoLabel(tipo),
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _filterTipo == tipo,
                        onSelected: (_) => setState(() => _filterTipo = tipo),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                if (_sucursales.length > 1) ...[
                  const SizedBox(width: 12),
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
                          Icons.inventory_2_outlined,
                          size: 48,
                          color: AppTheme.colors(context).textMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Sin movimientos para los filtros seleccionados',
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
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: AppTheme.colors(context).borderSubtle,
                      ),
                      itemBuilder: (context, i) {
                        final m = filtered[i];
                        final tipo = m['tipo'] as String? ?? '';
                        final tipoColor = _tipoColor(context, tipo);
                        final sucursal = m['sucursales'] as Map?;
                        final lote = m['lotes'] as Map?;
                        final producto =
                            (lote?['inventario'] as Map?)?['nombre']
                                as String? ??
                            lote?['nombre'] as String? ??
                            '—';
                        final cantidad = m['cantidad'];
                        final notas = m['notas'] as String?;
                        final fecha = m['created_at'] as String? ?? '—';
                        final fechaDisplay = fecha.length >= 10
                            ? fecha.substring(0, 10)
                            : fecha;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: tipoColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _tipoLabel(tipo),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: tipoColor,
                              ),
                            ),
                          ),
                          title: Text(
                            producto,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: notas != null && notas.isNotEmpty
                              ? Text(
                                  notas,
                                  style: const TextStyle(fontSize: 12),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                )
                              : null,
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'Cantidad: $cantidad',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: tipoColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$fechaDisplay'
                                '${sucursal?['nombre'] != null ? ' · ${sucursal!['nombre']}' : ''}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.colors(context).textSecondary,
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
