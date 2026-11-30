import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'search_field.dart';

/// One choice of a [SearchPickerField].
class PickerItem<T> {
  const PickerItem({required this.value, required this.title, this.subtitle, this.search = const []});

  final T value;
  final String title;

  /// Second line, e.g. a phone; shown left-to-right in monospace when [subtitleLtr].
  final String? subtitle;

  /// Extra text the search box looks in (besides [title] and [subtitle]).
  final List<String> search;
}

/// A form field that opens a bottom sheet with a search box and the list of
/// [items] (replaces a long dropdown). [action] adds a last line that is
/// always shown, e.g. "new agent".
class SearchPickerField<T> extends StatelessWidget {
  const SearchPickerField({
    super.key,
    required this.items,
    required this.value,
    required this.onSelected,
    required this.label,
    required this.searchHint,
    this.hint,
    this.errorText,
    this.subtitleLtr = true,
    this.action,
    this.valueText,
    this.border,
  });

  final List<PickerItem<T>> items;
  final T? value;
  final ValueChanged<T> onSelected;
  final String label;
  final String searchHint;
  final String? hint;
  final String? errorText;
  final bool subtitleLtr;
  final PickerItem<T>? action;

  /// What the closed field shows; defaults to the selected item's title.
  final String? valueText;
  final InputBorder? border;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final selected = items.where((i) => i.value == value).firstOrNull ??
        (action != null && action!.value == value ? action : null);
    final text = valueText ?? selected?.title;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final picked = await showSearchPicker<T>(
          context,
          title: label,
          items: items,
          selected: value,
          searchHint: searchHint,
          subtitleLtr: subtitleLtr,
          action: action,
        );
        if (picked != null) onSelected(picked.value);
      },
      child: InputDecorator(
        isEmpty: text == null,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          errorText: errorText,
          enabledBorder: border,
          border: border,
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
        child: text == null
            ? null
            : Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.ink)),
      ),
    );
  }
}

/// The picker sheet on its own. Returns the tapped item, or null when dismissed.
Future<PickerItem<T>?> showSearchPicker<T>(
  BuildContext context, {
  required String title,
  required List<PickerItem<T>> items,
  required String searchHint,
  T? selected,
  bool subtitleLtr = true,
  PickerItem<T>? action,
}) {
  return showModalBottomSheet<PickerItem<T>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PickerSheet<T>(
      title: title,
      items: items,
      selected: selected,
      searchHint: searchHint,
      subtitleLtr: subtitleLtr,
      action: action,
    ),
  );
}

class _PickerSheet<T> extends StatefulWidget {
  const _PickerSheet({
    required this.title,
    required this.items,
    required this.selected,
    required this.searchHint,
    required this.subtitleLtr,
    required this.action,
  });

  final String title;
  final List<PickerItem<T>> items;
  final T? selected;
  final String searchHint;
  final bool subtitleLtr;
  final PickerItem<T>? action;

  @override
  State<_PickerSheet<T>> createState() => _PickerSheetState<T>();
}

class _PickerSheetState<T> extends State<_PickerSheet<T>> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final shown = [
      for (final i in widget.items)
        if (matchesQuery(_q, [i.title, i.subtitle, ...i.search])) i,
    ];
    final action = widget.action;
    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.75,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 20),
                child: Text(widget.title, style: theme.textTheme.titleLarge),
              ),
              SearchField(
                key: const Key('picker-search'),
                hint: widget.searchHint,
                padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 6),
                onChanged: (v) => setState(() => _q = v),
              ),
              Expanded(
                child: ListView(
                  key: const Key('picker-list'),
                  padding: const EdgeInsetsDirectional.only(bottom: 12),
                  children: [
                    for (final i in shown)
                      ListTile(
                        key: Key('pick-${i.value}'),
                        minTileHeight: 52,
                        title: Text(i.title),
                        subtitle: i.subtitle == null || i.subtitle!.isEmpty
                            ? null
                            : Text(
                                i.subtitle!,
                                textDirection: widget.subtitleLtr ? TextDirection.ltr : null,
                                textAlign: TextAlign.start,
                                style: TextStyle(
                                  color: c.muted,
                                  fontFamily: widget.subtitleLtr ? AppTheme.mono : null,
                                  fontFamilyFallback: widget.subtitleLtr ? AppTheme.monoFallback : null,
                                ),
                              ),
                        trailing: i.value == widget.selected ? Icon(Icons.check, color: c.action) : null,
                        onTap: () => Navigator.of(context).pop(i),
                      ),
                    if (action != null)
                      ListTile(
                        key: Key('pick-${action.value}'),
                        minTileHeight: 52,
                        leading: Icon(Icons.add, color: c.action),
                        title: Text(action.title, style: TextStyle(color: c.action, fontWeight: FontWeight.w600)),
                        onTap: () => Navigator.of(context).pop(action),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
