import 'package:flutter/material.dart';

class CustomButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? textColor;

  const CustomButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final foreground =
        textColor ??
        (backgroundColor == null
            ? Theme.of(context).colorScheme.onPrimary
            : ThemeData.estimateBrightnessForColor(backgroundColor!) ==
                  Brightness.dark
            ? Colors.white
            : Theme.of(context).colorScheme.onSurface);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: isLoading ? null : onPressed,
          style: backgroundColor != null
              ? ElevatedButton.styleFrom(
                  backgroundColor: backgroundColor,
                  foregroundColor: foreground,
                )
              : null,
          child: isLoading
              ? SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    valueColor: AlwaysStoppedAnimation<Color>(foreground),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 20),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        text,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: onPressed == null
                              ? Theme.of(context).colorScheme.onSurface
                                    .withValues(alpha: 0.38)
                              : foreground,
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
