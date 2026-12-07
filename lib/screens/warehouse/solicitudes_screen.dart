/// Warehouse requests screen — shows incoming clinical supply requests in real time.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/theme.dart';
import '../../models/solicitud_insumo_model.dart';
import '../../providers/solicitud_insumo_provider.dart';
import '../../repositories/organization_repository.dart';
import '../../repositories/solicitud_insumo_repository.dart';
import '../../widgets/application_scaffold.dart';

class SolicitudesScreen extends ConsumerStatefulWidget {
  const SolicitudesScreen({super.key});

  @override
  ConsumerState<SolicitudesScreen> createState() => _SolicitudesScreenState();
}

class _SolicitudesScreenState extends ConsumerState<SolicitudesScreen>
    with SingleTickerProviderStateMixin {
  late final _tab = TabController(length: 2, vsync: this);
  final _repo = SolicitudInsumoRepository();

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _cambiarEstado(SolicitudInsumo s, String estado) async {
    try {
      await _repo.updateEstado(s.id, estado);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _despachar(SolicitudInsumo solicitud) async {
    final ctx = OrganizationRepository.context;
    List<Map<String, dynamic>> lotes;
    try {
      lotes = await _repo.lotesDisponibles(solicitud.productoId, ctx.empresaId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar lotes: $e')),
        );
      }
      return;
    }

    if (!mounted) return;

    if (lotes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sin stock disponible para ${solicitud.productoNombre ?? solicitud.productoId}',
          ),
        ),
      );
      return;
    }

    String? loteId;
    if (lotes.length == 1) {
      loteId = lotes.first['id'] as String;
    } else {
      loteId = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => _LoteSelector(lotes: lotes),
      );
    }

    if (loteId == null || !mounted) return;

    final notasCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar despacho'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${solicitud.cantidad} ${solicitud.displayUnidad} de ${solicitud.displayNombre}',
            ),
            if (solicitud.pacienteNombre != null) ...[
              const SizedBox(height: 4),
              Text(
                'Para: ${solicitud.pacienteNombre}',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: notasCtrl,
              decoration: const InputDecoration(
                labelText: 'Notas (opcional)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Despachar'),
          ),
        ],
      ),
    );
    final notas = notasCtrl.text.trim().isEmpty ? null : notasCtrl.text.trim();
    notasCtrl.dispose();

    if (confirmed != true || !mounted) return;

    try {
      await _repo.despachar(solicitud, loteId, notasBodega: notas);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Despacho registrado y salida de inventario aplicada')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al despachar: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(solicitudesBodegaProvider);
    final topAsync = ref.watch(topSolicitadosProvider);

    return ApplicationScaffold(
      module: AppModule.warehouse,
      appBar: AppBar(
        title: const Text('Solicitudes de insumos'),
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Pendientes'),
            Tab(text: 'Todas'),
          ],
        ),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (todas) {
          final pendientes =
              todas.where((s) => s.estado == 'pendiente' || s.estado == 'preparando').toList();
          return Column(
            children: [
              Expanded(
                child: TabBarView(
                  controller: _tab,
                  children: [
                    _SolicitudesList(
                      solicitudes: pendientes,
                      onCambiarEstado: _cambiarEstado,
                      onDespachar: _despachar,
                    ),
                    _SolicitudesList(
                      solicitudes: todas,
                      onCambiarEstado: _cambiarEstado,
                      onDespachar: _despachar,
                    ),
                  ],
                ),
              ),
              topAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
                data: (top) => top.isEmpty
                    ? const SizedBox.shrink()
                    : _TopSolicitados(items: top),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SolicitudesList extends StatelessWidget {
  const _SolicitudesList({
    required this.solicitudes,
    required this.onCambiarEstado,
    required this.onDespachar,
  });

  final List<SolicitudInsumo> solicitudes;
  final Future<void> Function(SolicitudInsumo, String) onCambiarEstado;
  final Future<void> Function(SolicitudInsumo) onDespachar;

  @override
  Widget build(BuildContext context) {
    if (solicitudes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.inbox_outlined,
                size: 56,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 12),
              Text(
                'Sin solicitudes',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 100),
      itemCount: solicitudes.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
      itemBuilder: (_, i) => _SolicitudTile(
        solicitud: solicitudes[i],
        onCambiarEstado: onCambiarEstado,
        onDespachar: onDespachar,
      ),
    );
  }
}

class _SolicitudTile extends StatelessWidget {
  const _SolicitudTile({
    required this.solicitud,
    required this.onCambiarEstado,
    required this.onDespachar,
  });

  final SolicitudInsumo solicitud;
  final Future<void> Function(SolicitudInsumo, String) onCambiarEstado;
  final Future<void> Function(SolicitudInsumo) onDespachar;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = solicitud;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: _EstadoIcon(estado: s.estado),
      title: Text(
        s.displayNombre,
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${s.cantidad} ${s.displayUnidad}'),
          if (s.pacienteNombre != null)
            Text(
              s.pacienteNombre!,
              style: AppTheme.styles(context).supportingText,
            ),
          if (s.motivo != null)
            Text(
              s.motivo!,
              style: AppTheme.styles(context).supportingText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
      trailing: _AccionesMenu(
        solicitud: s,
        onCambiarEstado: onCambiarEstado,
        onDespachar: onDespachar,
        scheme: scheme,
      ),
    );
  }
}

class _EstadoIcon extends StatelessWidget {
  const _EstadoIcon({required this.estado});
  final String estado;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (estado) {
      'pendiente' => (Icons.hourglass_top_outlined, scheme.error),
      'preparando' => (Icons.inventory_2_outlined, scheme.primary),
      'despachado' => (Icons.check_circle_outline, Colors.green),
      'cancelado' => (Icons.cancel_outlined, scheme.outline),
      _ => (Icons.help_outline, scheme.outline),
    };
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 20, color: color),
    );
  }
}

class _AccionesMenu extends StatelessWidget {
  const _AccionesMenu({
    required this.solicitud,
    required this.onCambiarEstado,
    required this.onDespachar,
    required this.scheme,
  });

  final SolicitudInsumo solicitud;
  final Future<void> Function(SolicitudInsumo, String) onCambiarEstado;
  final Future<void> Function(SolicitudInsumo) onDespachar;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final estado = solicitud.estado;
    if (estado == 'despachado' || estado == 'cancelado') {
      return Chip(
        label: Text(
          solicitud.estadoLabel,
          style: const TextStyle(fontSize: 11),
        ),
        padding: EdgeInsets.zero,
      );
    }
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert),
      onSelected: (action) async {
        switch (action) {
          case 'preparar':
            await onCambiarEstado(solicitud, 'preparando');
          case 'despachar':
            await onDespachar(solicitud);
          case 'cancelar':
            await onCambiarEstado(solicitud, 'cancelado');
        }
      },
      itemBuilder: (_) => [
        if (estado == 'pendiente')
          const PopupMenuItem(
            value: 'preparar',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.inventory_2_outlined),
              title: Text('Preparar'),
            ),
          ),
        const PopupMenuItem(
          value: 'despachar',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.local_shipping_outlined),
            title: Text('Despachar'),
          ),
        ),
        const PopupMenuItem(
          value: 'cancelar',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.cancel_outlined),
            title: Text('Cancelar'),
          ),
        ),
      ],
    );
  }
}

class _LoteSelector extends StatelessWidget {
  const _LoteSelector({required this.lotes});
  final List<Map<String, dynamic>> lotes;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'Seleccionar lote',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const Divider(height: 1),
        ...lotes.map(
          (l) => ListTile(
            title: Text(l['numero_lote'] as String? ?? 'Lote'),
            subtitle: Text(
              'Disponible: ${l['cantidad']} · Vence: ${_fmtDate(l['fecha_vencimiento'])}',
            ),
            onTap: () => Navigator.pop(context, l['id'] as String),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  String _fmtDate(dynamic raw) {
    if (raw == null) return 'Sin fecha';
    try {
      final d = DateTime.parse(raw as String);
      return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    } catch (_) {
      return raw.toString();
    }
  }
}

class _TopSolicitados extends StatelessWidget {
  const _TopSolicitados({required this.items});
  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
      ),
      child: ExpansionTile(
        leading: Icon(Icons.trending_up_outlined, color: colors.primary),
        title: Text(
          'Más solicitados (últimos 30 días)',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: items
            .map(
              (item) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item['nombre'] as String? ?? item['producto_id'] as String),
                trailing: Chip(
                  label: Text('${item['solicitudes']}'),
                  backgroundColor: colors.primary.withValues(alpha: 0.1),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}
