import 'package:flutter/material.dart';

import '../data/search_index.dart' show normalize;
import 'phone_actions.dart' show LatinDigitsFormatter, latinDigits;

/// True when every word of [query] is found in one of [fields], ignoring case,
/// accents, Arabic diacritics and spaces/dashes in numbers ("dcd 771" finds
/// "DCD-771", "0558 47" finds "0558471266"). An empty query matches everything.
bool matchesQuery(String query, Iterable<String?> fields) {
  final q = normalize(latinDigits(query));
  if (q.isEmpty) return true;
  final hay = [
    for (final f in fields)
      if (f != null && f.isNotEmpty) normalize(latinDigits(f)),
  ];
  final compact = [for (final h in hay) h.replaceAll(RegExp(r'[\s\-_./]'), '')];
  for (final word in q.split(RegExp(r'\s+'))) {
    final w = word.replaceAll(RegExp(r'[\-_./]'), '');
    if (w.isEmpty) continue;
    if (!hay.any((h) => h.contains(word)) && !compact.any((h) => h.contains(w))) return false;
  }
  return true;
}

/// A search box that filters a list already on screen: magnifier, clear
/// button, digits always 0-9. Calls [onChanged] with the raw text.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.onChanged,
    required this.hint,
    this.padding = const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 4),
    this.autofocus = false,
  });

  final ValueChanged<String> onChanged;
  final String hint;
  final EdgeInsetsGeometry padding;
  final bool autofocus;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: widget.padding,
      child: TextField(
        controller: _ctrl,
        autofocus: widget.autofocus,
        inputFormatters: const [LatinDigitsFormatter()],
        textInputAction: TextInputAction.search,
        onChanged: (v) {
          setState(() {});
          widget.onChanged(v);
        },
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: widget.hint,
          isDense: true,
          suffixIcon: _ctrl.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _ctrl.clear();
                    setState(() {});
                    widget.onChanged('');
                  },
                ),
        ),
      ),
    );
  }
}

/// A [SearchField] on top of a list: [builder] gets the current text and
/// builds the (filtered) list below it.
class SearchableBody extends StatefulWidget {
  const SearchableBody({super.key, required this.hint, required this.builder, this.fieldKey});

  final String hint;
  final Widget Function(BuildContext context, String query) builder;
  final Key? fieldKey;

  @override
  State<SearchableBody> createState() => _SearchableBodyState();
}

class _SearchableBodyState extends State<SearchableBody> {
  String _q = '';

  @override
  Widget build(BuildContext context) => Column(
        children: [
          SearchField(key: widget.fieldKey, hint: widget.hint, onChanged: (v) => setState(() => _q = v)),
          Expanded(child: widget.builder(context, _q)),
        ],
      );
}
