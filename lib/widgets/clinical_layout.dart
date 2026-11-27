import 'package:flutter/material.dart';

import '../config/theme.dart';

/// Bounds clinical pages without adding a scroll view or changing focus order.
class ClinicalContent extends StatelessWidget {
  const ClinicalContent({super.key, required this.child, this.form = false});

  final Widget child;
  final bool form;

  @override
  Widget build(BuildContext context) {
    if (form) {
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.formMaxWidth),
          child: child,
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppTheme.contentMaxWidth),
      child: child,
    );
  }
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

      // Build explicit rows with IntrinsicHeight so all panels in the same
      // row share the height of the tallest one.
      final rows = <Widget>[];
      for (var i = 0; i < children.length; i += columns) {
        final rowItems = children.sublist(
          i,
          (i + columns).clamp(0, children.length),
        );
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = 0; j < rowItems.length; j++) ...[
                  if (j > 0) const SizedBox(width: AppTheme.spaceMD),
                  Expanded(child: rowItems[j]),
                ],
              ],
            ),
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: AppTheme.spaceMD),
            rows[i],
          ],
        ],
      );
    },
  );
}
