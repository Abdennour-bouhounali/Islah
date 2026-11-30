import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/data/communes.dart';
import '../../../core/models/people.dart';
import '../../../core/widgets/phone_actions.dart';
import '../../../core/widgets/ref_text.dart';
import '../../../l10n/app_localizations.dart';

/// "Commune · Wilaya", the commune in the language of the screen.
String placeText(BuildContext context, int wilaya, String commune) {
  final l = AppLocalizations.of(context);
  final lang = Localizations.localeOf(context).languageCode;
  final wil = wilaya == 35 ? l.wilaya35 : l.wilaya16;
  final com = communeName(wilaya, commune, lang);
  return com.isEmpty ? wil : '$com · $wil';
}

/// Customer identity with the call / WhatsApp buttons. Shared by the ticket,
/// reception and customer pages.
class CustomerCard extends StatelessWidget {
  const CustomerCard({
    super.key,
    required this.name,
    required this.phone,
    required this.hasWhatsapp,
    required this.wilaya,
    required this.commune,
    this.nameKey,
    this.onWhatsapp,
  });

  CustomerCard.snap(CustomerSnap c, {Key? key, VoidCallback? onWhatsapp})
      : this(
          key: key ?? const Key('customer-card'),
          name: c.name,
          phone: c.phone,
          hasWhatsapp: c.hasWhatsapp,
          wilaya: c.wilaya,
          commune: c.commune,
          onWhatsapp: onWhatsapp,
        );

  final String name;
  final String phone;
  final bool hasWhatsapp;
  final int wilaya;
  final String commune;
  final Key? nameKey;

  /// See [PhoneActions.onWhatsapp].
  final VoidCallback? onWhatsapp;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsetsDirectional.all(12),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(name, key: nameKey, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 2),
          RefText(formatPhone(phone), style: TextStyle(color: c.muted, fontSize: 13)),
          Text(placeText(context, wilaya, commune), style: TextStyle(fontSize: 12.5, color: c.muted)),
          const SizedBox(height: 10),
          PhoneActions(phone: phone, hasWhatsapp: hasWhatsapp, onWhatsapp: onWhatsapp),
        ],
      ),
    );
  }
}
