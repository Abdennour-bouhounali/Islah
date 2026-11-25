import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islah/l10n/app_localizations.dart';

void main() {
  late AppLocalizations ar;
  late AppLocalizations fr;

  setUpAll(() async {
    ar = await AppLocalizations.delegate.load(const Locale('ar'));
    fr = await AppLocalizations.delegate.load(const Locale('fr'));
  });

  test('Arabic "ago" uses every plural form, digits 0-9', () {
    expect(ar.agoDays(0), 'اليوم');
    expect(ar.agoDays(1), 'منذ يوم');
    expect(ar.agoDays(2), 'منذ يومين');
    expect(ar.agoDays(5), 'منذ 5 أيام');
    expect(ar.agoDays(11), 'منذ 11 يومًا');
    expect(ar.agoDays(100), 'منذ 100 يوم');
  });

  test('French "ago"', () {
    expect(fr.agoDays(0), 'aujourd’hui');
    expect(fr.agoDays(1), 'il y a 1 j');
    expect(fr.agoDays(5), 'il y a 5 j');
  });

  test('Arabic device count uses every plural form', () {
    expect(ar.nUnits(0), 'لا أجهزة');
    expect(ar.nUnits(1), 'جهاز واحد');
    expect(ar.nUnits(2), 'جهازان');
    expect(ar.nUnits(5), '5 أجهزة');
    expect(ar.nUnits(11), '11 جهازًا');
    expect(ar.nUnits(100), '100 جهاز');
  });

  test('French device count', () {
    expect(fr.nUnits(0), 'aucun appareil');
    expect(fr.nUnits(1), '1 appareil');
    expect(fr.nUnits(2), '2 appareils');
  });

  test('Arabic device count inside a sentence keeps the case', () {
    expect(ar.confirmDel(2), 'تأكيد تسليم جهازين');
    expect(ar.delOk(2), 'سُلِّم جهازان');
    expect(ar.lCreate(5, 'Kamel', 'R-1'), 'استلم 5 أجهزة من Kamel · R-1');
  });
}
