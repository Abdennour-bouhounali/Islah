import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../app/theme.dart';
import '../../core/data/communes.dart';
import '../../core/data/queries.dart';
import '../../core/widgets/ref_text.dart';
import '../../core/widgets/status_pill.dart';
import '../../l10n/app_localizations.dart';
import '../tickets/widgets/cycle_card.dart' show fmtDate, fmtDateTime;
import 'ready_page.dart';

/// Fonts and logo of the printed list, loaded from the bundled assets.
typedef ReadyPdfAssets = ({pw.Font regular, pw.Font bold, pw.Font mono, Uint8List? logo});

Future<ReadyPdfAssets> loadReadyPdfAssets() async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Bold.ttf'));
  Uint8List? logo;
  try {
    logo = (await rootBundle.load('assets/images/sav_logo.png')).buffer.asUint8List();
  } catch (_) {
    logo = null;
  }
  return (regular: regular, bold: bold, mono: pw.Font.courier(), logo: logo);
}

/// The orders of one commune, in the order they appear on screen.
typedef _CommuneSection = ({String name, List<ReadyGroup> groups});

List<_CommuneSection> _byCommune(List<ReadyGroup> groups, String lang) {
  final map = <String, List<ReadyGroup>>{};
  for (final g in groups) {
    final cust = g.tickets.first.customer;
    map.putIfAbsent(communeName(cust.wilaya, cust.commune, lang), () => []).add(g);
  }
  final names = map.keys.toList()..sort();
  return [for (final n in names) (name: n, groups: map[n]!)];
}

int _units(Iterable<ReadyGroup> gs) => gs.fold<int>(0, (n, g) => n + g.tickets.length);

final _arabic = RegExp(r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]');

PdfColor _pdf(int argb) => PdfColor.fromInt(argb);

/// The handover list as a printable A4 document, one section per commune.
///
/// [communes] are the display names of the selected communes (empty = all).
Future<Uint8List> buildReadyPdf({
  required List<ReadyGroup> groups,
  required AppLocalizations l,
  required String lang,
  required DateTime now,
  required List<String> communes,
  required ReadyPdfAssets assets,
  AppColors colors = AppColors.light,
}) {
  final rtl = lang == 'ar';
  final dir = rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  final ink = _pdf(colors.ink.toARGB32());
  final muted = _pdf(colors.muted.toARGB32());
  final line = _pdf(colors.line.toARGB32());
  final primary = _pdf(colors.primary.toARGB32());
  final soft = _pdf(colors.surface2.toARGB32());

  final base = pw.TextStyle(font: assets.regular, fontBold: assets.bold, fontSize: 9, color: ink);
  final bold = base.copyWith(font: assets.bold, fontWeight: pw.FontWeight.bold);
  final mono = pw.TextStyle(font: assets.mono, fontSize: 8.5, color: ink, fontFallback: [assets.regular]);

  final sections = _byCommune(groups, lang);

  pw.Widget cell(pw.Widget child) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    alignment: rtl ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
    child: child,
  );
  pw.Widget txt(String s, {pw.TextStyle? style}) => pw.Text(s, style: style ?? base, textDirection: dir);
  // Names typed by users: their own script decides the direction.
  pw.Widget name(String s, {pw.TextStyle? style}) => pw.Text(
        s,
        style: style ?? base,
        textDirection: _arabic.hasMatch(s) ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      );
  pw.Widget ref(String s, {pw.TextStyle? style}) =>
      pw.Text(s, style: style ?? mono, textDirection: pw.TextDirection.ltr);

  // Columns in reading order; reversed for Arabic since pdf tables ignore
  // the text direction.
  const widths = [2.6, 1.7, 1.5, 2.4, 1.6, 1.3];
  List<T> ordered<T>(List<T> cols) => rtl ? cols.reversed.toList() : cols;

  pw.Widget table(List<ReadyGroup> gs) {
    final header = pw.TableRow(
      decoration: pw.BoxDecoration(color: soft),
      children: ordered([
        for (final h in [l.secClient, l.fPhone, l.pdfOrder, l.cRef, l.pdfStatus, l.pdfWait])
          cell(txt(h, style: bold.copyWith(fontSize: 8.5, color: muted))),
      ]),
    );
    final rows = <pw.TableRow>[];
    for (final g in gs) {
      final days = daysBetween(g.since, now);
      for (var i = 0; i < g.tickets.length; i++) {
        final t = g.tickets[i];
        final first = i == 0;
        final st = colors.status(t.display);
        rows.add(
          pw.TableRow(
            verticalAlignment: pw.TableCellVerticalAlignment.middle,
            decoration: first
                ? pw.BoxDecoration(
                    border: pw.Border(top: pw.BorderSide(color: line, width: .6)),
                  )
                : null,
            children: ordered([
              cell(first ? name(t.customer.name, style: bold) : pw.SizedBox()),
              cell(first ? ref(formatPhone(t.customer.phone)) : pw.SizedBox()),
              cell(first ? ref(t.receptionNumber) : pw.SizedBox()),
              cell(ref('${t.productRef} -${t.index}')),
              cell(
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: pw.BoxDecoration(
                    color: _pdf(st.bg.toARGB32()),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                  ),
                  child: txt(
                    statusLabel(l, t.display),
                    style: bold.copyWith(fontSize: 8, color: _pdf(st.fg.toARGB32())),
                  ),
                ),
              ),
              cell(first ? txt(l.durDays(days)) : pw.SizedBox()),
            ]),
          ),
        );
      }
    }
    return pw.Table(
      columnWidths: {for (final (i, w) in ordered(widths).indexed) i: pw.FlexColumnWidth(w)},
      border: pw.TableBorder(bottom: pw.BorderSide(color: line, width: .6)),
      children: [header, ...rows],
    );
  }

  final doc = pw.Document(title: l.pdfReadyTitle, author: 'Islah');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 32),
      textDirection: dir,
      theme: pw.ThemeData.withFont(base: assets.regular, bold: assets.bold),
      header: (ctx) => ctx.pageNumber == 1
          ? pw.SizedBox()
          : pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: txt(l.pdfReadyTitle, style: base.copyWith(color: muted, fontSize: 8)),
            ),
      footer: (ctx) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Row(children: [
            txt(l.pdfPrinted, style: base.copyWith(color: muted, fontSize: 8)),
            pw.SizedBox(width: 4),
            ref(fmtDateTime(now), style: mono.copyWith(color: muted, fontSize: 8)),
          ]),
          ref('${ctx.pageNumber} / ${ctx.pagesCount}', style: mono.copyWith(color: muted, fontSize: 8)),
        ],
      ),
      build: (ctx) => [
        pw.Row(
          children: [
            if (assets.logo != null) ...[pw.Image(pw.MemoryImage(assets.logo!), height: 34), pw.SizedBox(width: 10)],
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  txt(l.pdfReadyTitle, style: bold.copyWith(fontSize: 15, color: primary)),
                  txt(communes.isEmpty ? l.comAll : communes.join(rtl ? '، ' : ', ')),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                ref(fmtDate(now)),
                txt(l.pdfTotal('${_units(groups)}', '${groups.length}'), style: base.copyWith(color: muted)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 12),
        for (final s in sections) ...[
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 8, bottom: 4),
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                left: rtl ? pw.BorderSide.none : pw.BorderSide(color: primary, width: 3),
                right: rtl ? pw.BorderSide(color: primary, width: 3) : pw.BorderSide.none,
              ),
            ),
            child: pw.Row(
              children: [
                txt(s.name, style: bold.copyWith(fontSize: 11)),
                pw.SizedBox(width: 6),
                txt('(${_units(s.groups)})', style: base.copyWith(color: muted)),
              ],
            ),
          ),
          table(s.groups),
        ],
      ],
    ),
  );
  return doc.save();
}
