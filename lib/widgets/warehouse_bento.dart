/// Reusable dashboard panels and metrics; visual tokens live in AppTheme.
library;

import 'package:flutter/material.dart';

import '../config/theme.dart';

class WarehouseBentoCard extends StatelessWidget {
  const WarehouseBentoCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.action,
    this.accent = false,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? action;
  final bool accent;

  @override
  Widget build(BuildContext context) => Container(
    decoration: AppTheme.bentoDecoration(context, accent: accent),
    padding: const EdgeInsets.all(AppTheme.spaceLG),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppTheme.spaceMD,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              ?action,
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppTheme.spaceXS),
            Text(subtitle!, style: AppTheme.styles(context).supportingText),
          ],
          const SizedBox(height: AppTheme.spaceLG),
          child,
        ],
      ),
    ),
  );
}

class WarehouseMetricCard extends StatelessWidget {
  const WarehouseMetricCard({
    super.key,
    required this.label,
    required this.icon,
    required this.detail,
    this.value,
    this.loading = false,
    this.warning = false,
  });

  final String label;
  final IconData icon;
  final String detail;
  final int? value;
  final bool loading;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    return Container(
      decoration: AppTheme.bentoDecoration(context),
      padding: const EdgeInsets.all(AppTheme.spaceLG),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: warning ? colors.warning : colors.primary),
          const SizedBox(height: AppTheme.spaceMD),
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppTheme.spaceSM),
          if (loading)
            const SizedBox(
              height: 32,
              width: 32,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Text(
              value?.toString() ?? '—',
              style: AppTheme.bentoMetricStyle(context),
            ),
          const SizedBox(height: AppTheme.spaceSM),
          Text(detail, style: AppTheme.styles(context).supportingText),
        ],
      ),
    );
  }
}
