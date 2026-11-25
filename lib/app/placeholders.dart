/// Temporary page used for routes whose feature is not built yet.
/// Feature agents replace the builder in router.dart.
library;

import 'package:flutter/material.dart';

class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage(this.name, {super.key});
  final String name;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(name, textDirection: TextDirection.ltr)),
        body: Center(child: Text(name, textDirection: TextDirection.ltr)),
      );
}
