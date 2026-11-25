import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _load(String name) =>
    jsonDecode(File('lib/l10n/$name').readAsStringSync()) as Map<String, dynamic>;

/// The names of the arguments an ICU message uses, including the selector
/// of `plural` / `select` and the arguments inside their branches.
Set<String> _args(String message) {
  final out = <String>{};
  void parse(String s) {
    var i = 0;
    while (i < s.length) {
      if (s[i] != '{') {
        i++;
        continue;
      }
      var depth = 1;
      var j = i + 1;
      while (j < s.length && depth > 0) {
        if (s[j] == '{') depth++;
        if (s[j] == '}') depth--;
        j++;
      }
      final inner = s.substring(i + 1, j - 1);
      final comma = _firstComma(inner);
      if (comma < 0) {
        out.add(inner.trim());
      } else {
        out.add(inner.substring(0, comma).trim());
        // "plural, one{...} other{...}": parse the branch bodies.
        final rest = inner.substring(inner.indexOf(',', comma + 1) + 1);
        var k = 0;
        while (k < rest.length) {
          if (rest[k] != '{') {
            k++;
            continue;
          }
          var d = 1;
          var m = k + 1;
          while (m < rest.length && d > 0) {
            if (rest[m] == '{') d++;
            if (rest[m] == '}') d--;
            m++;
          }
          parse(rest.substring(k + 1, m - 1));
          k = m;
        }
      }
      i = j;
    }
  }

  parse(message);
  return out;
}

int _firstComma(String s) {
  var depth = 0;
  for (var i = 0; i < s.length; i++) {
    if (s[i] == '{') depth++;
    if (s[i] == '}') depth--;
    if (s[i] == ',' && depth == 0) return i;
  }
  return -1;
}

void main() {
  final ar = _load('app_ar.arb');
  final fr = _load('app_fr.arb');
  final keys = ar.keys.where((k) => !k.startsWith('@@')).toList();

  test('both ARB files have exactly the same keys', () {
    expect(fr.keys.toSet(), ar.keys.toSet());
  });

  test('every French placeholder exists in the Arabic message', () {
    for (final k in keys.where((k) => !k.startsWith('@'))) {
      final a = _args(ar[k] as String);
      final f = _args(fr[k] as String);
      expect(a.containsAll(f), isTrue, reason: '$k: fr uses $f, ar has $a');
    }
  });

  test('every placeholder used is declared in the template file', () {
    for (final k in keys.where((k) => !k.startsWith('@'))) {
      final used = {..._args(ar[k] as String), ..._args(fr[k] as String)};
      final declared = ((ar['@$k'] as Map?)?['placeholders'] as Map?)?.keys.toSet() ?? <String>{};
      expect(declared.containsAll(used), isTrue, reason: '$k: used $used, declared $declared');
    }
  });

  test('French text uses the typographic apostrophe only', () {
    for (final k in keys.where((k) => !k.startsWith('@'))) {
      expect((fr[k] as String).contains("'"), isFalse, reason: k);
    }
  });
}
