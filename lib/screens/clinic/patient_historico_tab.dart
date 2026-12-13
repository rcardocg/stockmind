/// ═════════════════════════════════════════════
/// FILE: patient_historico_tab.dart
/// PURPOSE: Pestaña de series de tiempo de métricas clínicas por paciente
/// STATUS: READY
/// ═════════════════════════════════════════════

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../models/consulta_model.dart';

// ╔════════════════════════╗
// ║ SCREENS / CLINIC       ║
// ╚════════════════════════╝

/// Pestaña "Histórico" del expediente clínico.
/// Extrae métricas numéricas de las consultas del paciente y las grafica
/// como series de tiempo. El doctor elige qué métrica visualizar.
class PatientHistoricoTab extends StatefulWidget {
  final List<Consulta> consultas;

  const PatientHistoricoTab({super.key, required this.consultas});

  @override
  State<PatientHistoricoTab> createState() => _PatientHistoricoTabState();
}

class _PatientHistoricoTabState extends State<PatientHistoricoTab> {
  // Métricas fijas del modelo Consulta
  static const _fixedMetrics = <_MetricDef>[
    _MetricDef('peso', 'Peso', 'lb'),
    _MetricDef('altura', 'Altura', 'cm'),
    _MetricDef('temperatura', 'Temperatura', '°C'),
    _MetricDef('frecuencia_cardiaca', 'Frec. cardiaca', 'lpm'),
    _MetricDef('presion_sistolica', 'Presión sistólica', 'mmHg'),
    _MetricDef('presion_diastolica', 'Presión diastólica', 'mmHg'),
  ];

  late List<_MetricDef> _availableMetrics;
  _MetricDef? _selected;

  @override
  void initState() {
    super.initState();
    _buildAvailableMetrics();
  }

  @override
  void didUpdateWidget(PatientHistoricoTab old) {
    super.didUpdateWidget(old);
    if (old.consultas != widget.consultas) _buildAvailableMetrics();
  }

  void _buildAvailableMetrics() {
    final available = <_MetricDef>[];

    // Métricas fijas: agregar solo si hay al menos un punto
    for (final m in _fixedMetrics) {
      if (_extractSeries(m).isNotEmpty) available.add(m);
    }

    // Métricas dinámicas desde datos_adicionales (JSONB)
    final dynamicKeys = <String>{};
    for (final c in widget.consultas) {
      final extra = c.datosAdicionales;
      if (extra == null) continue;
      for (final entry in extra.entries) {
        final v = double.tryParse(entry.value.toString());
        if (v != null && !dynamicKeys.contains(entry.key)) {
          dynamicKeys.add(entry.key);
        }
      }
    }
    for (final key in dynamicKeys) {
      final label = _labelFromKey(key);
      final def = _MetricDef(key, label, '');
      if (_extractSeries(def).isNotEmpty) available.add(def);
    }

    _availableMetrics = available;
    _selected = available.isNotEmpty ? available.first : null;
  }

  String _labelFromKey(String key) =>
      key.replaceAll('_', ' ').split(' ').map((w) {
        if (w.isEmpty) return w;
        return '${w[0].toUpperCase()}${w.substring(1)}';
      }).join(' ');

  List<_DataPoint> _extractSeries(_MetricDef metric) {
    final points = <_DataPoint>[];
    for (final c in widget.consultas) {
      final v = _valueFor(c, metric.key);
      if (v != null) {
        points.add(_DataPoint(c.fechaConsulta, v));
      }
    }
    points.sort((a, b) => a.date.compareTo(b.date));
    return points;
  }

  double? _valueFor(Consulta c, String key) {
    switch (key) {
      case 'peso':
        return c.peso;
      case 'altura':
        return c.altura;
      case 'temperatura':
        return c.temperatura;
      case 'frecuencia_cardiaca':
        return c.frecuenciaCardiaca?.toDouble();
      case 'presion_sistolica':
        final parts = c.presionArterial?.split('/');
        return parts != null && parts.isNotEmpty
            ? double.tryParse(parts[0].trim())
            : null;
      case 'presion_diastolica':
        final parts = c.presionArterial?.split('/');
        return parts != null && parts.length >= 2
            ? double.tryParse(parts[1].trim())
            : null;
      default:
        final raw = c.datosAdicionales?[key];
        if (raw == null) return null;
        return double.tryParse(raw.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);

    if (widget.consultas.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.show_chart_rounded,
                size: 48, color: colors.textMuted),
            const SizedBox(height: 12),
            Text(
              'Sin consultas registradas',
              style: TextStyle(color: colors.textSecondary),
            ),
          ],
        ),
      );
    }

    if (_availableMetrics.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.bar_chart_outlined, size: 48, color: colors.textMuted),
            const SizedBox(height: 12),
            Text(
              'No hay métricas numéricas en las consultas',
              style: TextStyle(color: colors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final series =
        _selected != null ? _extractSeries(_selected!) : <_DataPoint>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        // Selector de métrica
        _MetricSelector(
          metrics: _availableMetrics,
          selected: _selected,
          onChanged: (m) => setState(() => _selected = m),
        ),
        const SizedBox(height: 20),
        if (series.length < 2)
          _EmptyChart(
            message: series.isEmpty
                ? 'Sin datos para esta métrica'
                : 'Se necesitan al menos 2 puntos para graficar',
            colors: colors,
          )
        else ...[
          _TimeSeriesChart(
            series: series,
            metric: _selected!,
            lineColor: colors.primary,
          ),
          const SizedBox(height: 16),
          _DataTable(series: series, metric: _selected!),
        ],
      ],
    );
  }
}

// ── Selector de métrica ────────────────────────────────────────────────────────

class _MetricSelector extends StatelessWidget {
  final List<_MetricDef> metrics;
  final _MetricDef? selected;
  final ValueChanged<_MetricDef> onChanged;

  const _MetricSelector({
    required this.metrics,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Métrica',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: AppTheme.colors(context).textSecondary,
                letterSpacing: 0.4,
              ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in metrics)
              ChoiceChip(
                label: Text(m.label),
                selected: selected == m,
                onSelected: (_) => onChanged(m),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
      ],
    );
  }
}

// ── Gráfico ────────────────────────────────────────────────────────────────────

class _TimeSeriesChart extends StatefulWidget {
  final List<_DataPoint> series;
  final _MetricDef metric;
  final Color lineColor;

  const _TimeSeriesChart({
    required this.series,
    required this.metric,
    required this.lineColor,
  });

  @override
  State<_TimeSeriesChart> createState() => _TimeSeriesChartState();
}

class _TimeSeriesChartState extends State<_TimeSeriesChart> {
  int? _touchedIndex;

  @override
  Widget build(BuildContext context) {
    final series = widget.series;
    final colors = AppTheme.colors(context);

    final minY = series.map((p) => p.value).reduce((a, b) => a < b ? a : b);
    final maxY = series.map((p) => p.value).reduce((a, b) => a > b ? a : b);
    final rangeY = (maxY - minY).abs();
    final paddingY = rangeY == 0 ? 2.0 : rangeY * 0.15;
    final chartMinY = minY - paddingY;
    final chartMaxY = maxY + paddingY;

    final firstDate = series.first.date;
    final spots = series.asMap().entries.map((e) {
      final days = e.value.date.difference(firstDate).inDays.toDouble();
      return FlSpot(days, e.value.value);
    }).toList();

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        side: BorderSide(color: colors.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 20, 20, 12),
        child: SizedBox(
          height: 240,
          child: LineChart(
            LineChartData(
              minY: chartMinY,
              maxY: chartMaxY,
              clipData: const FlClipData.all(),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: rangeY == 0 ? 1 : rangeY / 4,
                getDrawingHorizontalLine: (v) => FlLine(
                  color: colors.borderSubtle,
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 44,
                    getTitlesWidget: (v, meta) => Text(
                      v.toStringAsFixed(v == v.truncate() ? 0 : 1),
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 32,
                    interval: spots.length <= 6
                        ? null
                        : (spots.last.x / 5).ceilToDouble(),
                    getTitlesWidget: (v, meta) {
                      final date =
                          firstDate.add(Duration(days: v.toInt()));
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${date.day}/${date.month}',
                          style: TextStyle(
                            fontSize: 10,
                            color: colors.textMuted,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
              ),
              lineTouchData: LineTouchData(
                touchCallback: (event, response) {
                  final idx =
                      response?.lineBarSpots?.first.spotIndex;
                  if (mounted) setState(() => _touchedIndex = idx);
                },
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) =>
                      Theme.of(context).colorScheme.surfaceContainerHigh,
                  getTooltipItems: (spots) => spots.map((s) {
                    final date =
                        firstDate.add(Duration(days: s.x.toInt()));
                    final unit = widget.metric.unit;
                    return LineTooltipItem(
                      '${_fmt(s.y)}${unit.isNotEmpty ? ' $unit' : ''}\n'
                      '${date.day}/${date.month}/${date.year}',
                      TextStyle(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  }).toList(),
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  curveSmoothness: 0.3,
                  color: widget.lineColor,
                  barWidth: 2.5,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, _, _, index) =>
                        FlDotCirclePainter(
                      radius: _touchedIndex == index ? 6 : 4,
                      color: widget.lineColor,
                      strokeWidth: 2,
                      strokeColor: Theme.of(context)
                          .colorScheme
                          .surface,
                    ),
                  ),
                  belowBarData: BarAreaData(
                    show: true,
                    color: widget.lineColor.withValues(alpha: 0.08),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _fmt(double v) =>
      v == v.truncate() ? v.toInt().toString() : v.toStringAsFixed(1);
}

// ── Tabla de valores ───────────────────────────────────────────────────────────

class _DataTable extends StatelessWidget {
  final List<_DataPoint> series;
  final _MetricDef metric;

  const _DataTable({required this.series, required this.metric});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final theme = Theme.of(context);
    final reversed = series.reversed.toList();

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        side: BorderSide(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(
              'Registros',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.textSecondary,
                letterSpacing: 0.4,
              ),
            ),
          ),
          const Divider(height: 1),
          for (var i = 0; i < reversed.length; i++) ...[
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _fmtDate(reversed[i].date),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: colors.textSecondary),
                    ),
                  ),
                  Text(
                    '${_fmtVal(reversed[i].value)}'
                    '${metric.unit.isNotEmpty ? ' ${metric.unit}' : ''}',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            if (i < reversed.length - 1)
              Divider(height: 1, color: colors.borderSubtle),
          ],
        ],
      ),
    );
  }

  static String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static String _fmtVal(double v) =>
      v == v.truncate() ? v.toInt().toString() : v.toStringAsFixed(1);
}

// ── Estado vacío ───────────────────────────────────────────────────────────────

class _EmptyChart extends StatelessWidget {
  final String message;
  final dynamic colors;

  const _EmptyChart({required this.message, required this.colors});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 160,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.show_chart_rounded, size: 36, color: colors.textMuted),
            const SizedBox(height: 8),
            Text(message,
                style: TextStyle(color: colors.textSecondary, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

// ── Tipos de datos ─────────────────────────────────────────────────────────────

class _MetricDef {
  final String key;
  final String label;
  final String unit;

  const _MetricDef(this.key, this.label, this.unit);

  @override
  bool operator ==(Object other) =>
      other is _MetricDef && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

class _DataPoint {
  final DateTime date;
  final double value;
  const _DataPoint(this.date, this.value);
}
