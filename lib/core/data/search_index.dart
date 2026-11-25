/// Firestore cannot search inside text, so every customer and ticket stores
/// a `search[]` array of tokens and lists are filtered with `array-contains`.
///
/// Writers call [customerTokens] / [ticketTokens]; readers call [queryToken]
/// on what the user typed. Both sides must go through this file.
library;

const int _minPrefix = 2;
const int _maxPrefix = 12;

/// Shortest numeric or number-like fragment that is indexed and searched as
/// typed: phone prefixes, reception / ticket number prefixes. Shorter pure
/// numbers are read as a reception sequence (see [queryToken]).
const int _minNumeric = 3;

const Map<String, String> _fold = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ى': 'ي', 'ة': 'ه',
};

/// Lower-case, strip accents and Arabic diacritics, unify alef/yaa/taa forms.
String normalize(String s) {
  final b = StringBuffer();
  for (final r in s.trim().toLowerCase().runes) {
    if (r >= 0x064B && r <= 0x0652) continue; // tashkeel
    if (r == 0x0640) continue; // tatweel
    final ch = String.fromCharCode(r);
    b.write(_fold[ch] ?? ch);
  }
  return b.toString();
}

/// Digits only, e.g. "0558 47 12 66" -> "0558471266".
String normalizePhone(String s) => s.replaceAll(RegExp(r'\D'), '');

Set<String> _prefixes(String word) {
  final out = <String>{};
  final max = word.length < _maxPrefix ? word.length : _maxPrefix;
  for (var i = _minPrefix; i <= max; i++) {
    out.add(word.substring(0, i));
  }
  return out;
}

Set<String> _nameTokens(String name) {
  final out = <String>{};
  for (final w in normalize(name).split(RegExp(r'\s+'))) {
    if (w.length >= _minPrefix) out.addAll(_prefixes(w));
  }
  return out;
}

/// Prefixes of the full number (3+ digits) and suffixes (4+ digits),
/// so both "0558" and the last digits "1266" find the customer.
Set<String> _phoneTokens(String phone) {
  final p = normalizePhone(phone);
  final out = <String>{};
  for (var i = _minNumeric; i <= p.length; i++) {
    out.add(p.substring(0, i));
  }
  for (var i = 4; i < p.length; i++) {
    out.add(p.substring(p.length - i));
  }
  return out;
}

/// Prefixes of the reference with and without separators: "DCD-771" -> "dc", "dcd", "dcd-7", "dcd7"...
Set<String> _refTokens(String ref) {
  final r = normalize(ref);
  final compact = r.replaceAll(RegExp(r'[^a-z0-9]'), '');
  return {..._prefixes(r), if (compact.length >= _minPrefix) ..._prefixes(compact)};
}

List<String> customerTokens({required String name, required String phone, String? commune}) => {
      ..._nameTokens(name),
      ..._phoneTokens(phone),
      if (commune != null) ..._nameTokens(commune),
    }.toList();

/// Prefixes from [_minNumeric] characters of a reception / ticket number,
/// with and without the dashes: "R26-0052-3" -> "r26", "r26-", "r26-0", …,
/// "r26-0052-3", and "r260", "r2600", …, "r2600523".
Set<String> _numberTokens(String number) {
  final n = normalize(number);
  final compact = n.replaceAll('-', '');
  Set<String> from(String w) => {for (var i = _minNumeric; i <= w.length && i <= _maxPrefix; i++) w.substring(0, i)};
  return {...from(n), ...from(compact)};
}

/// [number] is the ticket number "R26-0052-3"; [receptionNumber] is "R26-0052".
///
/// The ticket number starts with the reception number, so its prefixes cover
/// both: "R26", "R26-005", "R26-0052", "R260052", "R26-0052-3" all match.
/// The sequence "0052" is a token too, so typing "52" (padded by
/// [queryToken]) or "0052" finds the reception.
List<String> ticketTokens({
  required String number,
  required String receptionNumber,
  required String customerName,
  required String customerPhone,
  required String productRef,
}) {
  final seq = receptionNumber.split('-').last; // "0052"
  final seqInt = int.tryParse(seq)?.toString(); // "52"
  return {
    normalize(number),
    normalize(receptionNumber),
    ..._numberTokens(number),
    ..._numberTokens(receptionNumber),
    seq,
    // A 3+ digit sequence is searched as typed ("152"); shorter ones are padded.
    if (seqInt != null && seqInt.length >= _minNumeric) seqInt,
    ..._nameTokens(customerName),
    ..._phoneTokens(customerPhone),
    ..._refTokens(productRef),
  }.toList();
}

/// Token to pass to `array-contains` for what the user typed, or null when
/// the input is too short to search. Uses the first word only.
///
/// Purely numeric input of [_minNumeric]+ digits is a phone fragment or a
/// reception sequence and is used as typed (spaces removed). Two digits can
/// only be a reception sequence: "52" -> "0052". One digit is too short.
String? queryToken(String input) {
  final raw = input.trim();
  if (raw.isEmpty) return null;
  final compact = raw.replaceAll(' ', '');
  if (RegExp(r'^\d+$').hasMatch(compact)) {
    if (compact.length >= _minNumeric) return compact.length > _maxPrefix ? compact.substring(0, _maxPrefix) : compact;
    return compact.length == 2 ? compact.padLeft(4, '0') : null;
  }
  final first = normalize(raw).split(RegExp(r'\s+')).first;
  if (first.length < _minPrefix) return null;
  return first.length > _maxPrefix ? first.substring(0, _maxPrefix) : first;
}
