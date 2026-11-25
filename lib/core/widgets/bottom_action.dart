import 'package:flutter/material.dart';

/// The full-width primary action of a screen, meant for the `bottom` of a
/// [WizardScaffold]. It is at least 48 px high. While [busy] it shows a
/// progress indicator and cannot be pressed.
class BottomAction extends StatelessWidget {
  const BottomAction({
    super.key,
    required this.label,
    this.onPressed,
    this.busy = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    // The spinner takes the foreground of the filled button style (white).
    final foreground =
        Theme.of(context).filledButtonTheme.style?.foregroundColor
            ?.resolve({}) ??
        Colors.white;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: foreground,
                ),
              )
            else if (icon != null)
              Icon(icon, size: 18),
            if (busy || icon != null) const SizedBox(width: 8),
            Text(label, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
