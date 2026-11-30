import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../l10n/app_localizations.dart';

/// `https://wa.me/213…` for a national number written with its leading 0,
/// with an optional prefilled message.
Uri whatsappUri(String phone, {String? text}) {
  final digits = latinDigits(phone).replaceAll(RegExp(r'\D'), '');
  final national = digits.startsWith('0') ? digits.substring(1) : digits;
  final suffix = text == null || text.isEmpty ? '' : '?text=${Uri.encodeComponent(text)}';
  return Uri.parse('https://wa.me/213$national$suffix');
}

/// Arabic-Indic (٠-٩) and Persian (۰-۹) digits written as 0-9.
String latinDigits(String s) {
  final out = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      out.writeCharCode(0x30 + r - 0x0660);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      out.writeCharCode(0x30 + r - 0x06F0);
    } else {
      out.writeCharCode(r);
    }
  }
  return out.toString();
}

/// Input formatter: whatever digit system the keyboard types, the field gets 0-9.
class LatinDigitsFormatter extends TextInputFormatter {
  const LatinDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = latinDigits(newValue.text);
    return text == newValue.text ? newValue : newValue.copyWith(text: text);
  }
}

/// Opens [uri] outside the app. Returns false (after logging) when it fails or no app can handle it.
Future<bool> launchExternal(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (e, st) {
    debugPrint('$e\n$st');
    return false;
  }
}

/// Call button, and a WhatsApp button when the customer has WhatsApp.
class PhoneActions extends StatelessWidget {
  const PhoneActions({
    super.key,
    required this.phone,
    required this.hasWhatsapp,
    this.onWhatsapp,
  });

  final String phone;
  final bool hasWhatsapp;

  /// Replaces the default "open an empty chat" of the WhatsApp button, e.g.
  /// with the notify sheet when devices are waiting for this customer.
  final VoidCallback? onWhatsapp;

  Future<void> _open(BuildContext context, Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).errGeneric;
    final ok = await launchExternal(uri);
    if (!ok) messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final digits = latinDigits(phone).replaceAll(RegExp(r'\D'), '');
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _open(context, Uri(scheme: 'tel', path: digits)),
            icon: const Icon(Icons.call_outlined, size: 18),
            label: Text(l.aCall),
          ),
        ),
        if (hasWhatsapp) ...[
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: c.whatsapp,
                foregroundColor: Colors.white,
                minimumSize: const Size(64, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              key: const Key('customer-wa'),
              onPressed: onWhatsapp ?? () => _open(context, whatsappUri(phone)),
              icon: const Icon(Icons.chat_outlined, size: 18),
              label: Text(l.viaWa),
            ),
          ),
        ],
      ],
    );
  }
}
