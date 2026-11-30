import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// One chip of a [FilterChipsBar]: its value, label and optional count.
typedef FilterChipItem<T> = ({T value, String label, int? count});

/// A horizontally scrolling row of single-choice chips (`.chips`), the
/// selected one filled with the primary colour. Chip keys are `chip-<keyOf(value)>`.
class FilterChipsBar<T> extends StatelessWidget {
  const FilterChipsBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    required this.keyOf,
    this.padding = const EdgeInsetsDirectional.symmetric(horizontal: 16, vertical: 10),
  });

  final List<FilterChipItem<T>> items;
  final T selected;
  final ValueChanged<T> onSelected;
  final String Function(T value) keyOf;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final item = items[i];
          final on = item.value == selected;
          return ChoiceChip(
            key: Key('chip-${keyOf(item.value)}'),
            selected: on,
            showCheckmark: false,
            onSelected: (_) => onSelected(item.value),
            label: Text(item.count == null ? item.label : '${item.label} ${item.count}'),
            labelStyle: TextStyle(color: on ? Colors.white : c.ink, fontSize: 12.5, fontWeight: FontWeight.w500),
            selectedColor: c.primary,
            backgroundColor: c.surface,
            side: BorderSide(color: on ? c.primary : c.line),
            shape: const StadiumBorder(),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          );
        },
      ),
    );
  }
}
