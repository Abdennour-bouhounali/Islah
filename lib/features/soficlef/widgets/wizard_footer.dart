import 'package:flutter/material.dart';

/// Back button next to the main action. On a narrow screen (320 px) the main
/// action, with its icon and a long label, does not fit beside the back button,
/// so the back button goes under it.
class WizardFooter extends StatelessWidget {
  const WizardFooter({super.key, required this.back, required this.main});
  final Widget back;
  final Widget main;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < 360) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [main, const SizedBox(height: 8), back],
            );
          }
          return Row(children: [back, const SizedBox(width: 10), Expanded(child: main)]);
        },
      );
}
