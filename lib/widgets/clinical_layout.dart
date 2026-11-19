import 'package:flutter/material.dart';

import '../config/theme.dart';

/// Bounds clinical pages without adding a scroll view or changing focus order.
class ClinicalContent extends StatelessWidget {
  const ClinicalContent({super.key, required this.child, this.form = false});

  final Widget child;
  final bool form;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: form ? AppTheme.formMaxWidth : AppTheme.contentMaxWidth,
      ),
      child: child,
    ),
  );
}

/// Natural-height panels collapse with narrow windows or enlarged text.
class AdaptiveClinicalPanels extends StatelessWidget {
  const AdaptiveClinicalPanels({
    super.key,
    required this.children,
    this.minPanelWidth = 320,
    this.maxColumns = 2,
  });

  final List<Widget> children;
  final double minPanelWidth;
  final int maxColumns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(
        1.0,
        3.0,
      );
      final columns =
          ((constraints.maxWidth + AppTheme.spaceMD) /
                  (minPanelWidth * scale + AppTheme.spaceMD))
              .floor()
              .clamp(1, maxColumns);
      final width =
          (constraints.maxWidth - (columns - 1) * AppTheme.spaceMD) / columns;
      return Wrap(
        spacing: AppTheme.spaceMD,
        runSpacing: AppTheme.spaceMD,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}
