// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get stReceived => 'مستلم';

  @override
  String get stAtSoficlef => 'عند SOFICLEF';

  @override
  String get stMissing => 'لم يصل';

  @override
  String get stReady => 'جاهز';

  @override
  String get stExchange => 'جهاز بديل';

  @override
  String get stNotRepaired => 'لم يُصلَّح';

  @override
  String get stHg => 'خارج الضمان';

  @override
  String get stAvoir => 'أفوار';

  @override
  String get stToResend => 'يُعاد إرساله';

  @override
  String get stDelivered => 'سُلِّم';

  @override
  String get fAll => 'الكل';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navTickets => 'الأجهزة';

  @override
  String get navReady => 'للتسليم';

  @override
  String get navMore => 'المزيد';

  @override
  String get hello => 'مرحبًا،';

  @override
  String get qaNew => 'استلام أجهزة';

  @override
  String get qaNewS => 'من زبون';

  @override
  String get qaPick => 'إرسال إلى SOFICLEF';

  @override
  String qaPickS(String p0) {
    return '$p0 جاهز للإرسال';
  }

  @override
  String get qaRet => 'استرجاع من SOFICLEF';

  @override
  String qaRetS(String p0) {
    return '$p0 عند SOFICLEF';
  }

  @override
  String get qaReady => 'تسليم للزبون';

  @override
  String qaReadyS(String p0) {
    return '$p0 في الانتظار';
  }

  @override
  String get where => 'أين الأجهزة الآن';

  @override
  String get ppReceived => 'ينتظر الإرسال';

  @override
  String get ppAt => 'عند SOFICLEF';

  @override
  String get ppHand => 'للتسليم';

  @override
  String get ppDeliv => 'سُلِّم';

  @override
  String get attn => 'يتطلب متابعة';

  @override
  String get attnS => 'لم تصل · خارج الضمان · إعادة إرسال · تأخر';

  @override
  String get recent => 'آخر النشاطات';

  @override
  String get seeAll => 'عرض الكل';

  @override
  String get search => 'ابحث: رقم، اسم، هاتف، مرجع';

  @override
  String get none => 'لا توجد نتائج';

  @override
  String cycleN(String p0) {
    return 'الدورة $p0';
  }

  @override
  String get vUnits => 'حسب الجهاز';

  @override
  String get vRcps => 'حسب الطلبية';

  @override
  String nUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count جهاز',
      many: '$count جهازًا',
      few: '$count أجهزة',
      two: 'جهازان',
      one: 'جهاز واحد',
      zero: 'لا أجهزة',
    );
    return '$_temp0';
  }

  @override
  String bReceived(String p0) {
    return 'في المحل، استُلم $p0. سيخرج مع زيارة عون SOFICLEF القادمة.';
  }

  @override
  String bAt(String p0, String p1, String p2) {
    return 'خرج بالوصل $p0 يوم $p1 مع $p2.';
  }

  @override
  String bMissing(String p0) {
    return 'مذكور في وثيقة الإرجاع $p0 بـ NO LIVRE: لم يصل. طالب به عون SOFICLEF.';
  }

  @override
  String bReady(String p0) {
    return 'عاد مُصلَّحًا (REPAR) يوم $p0. جرّبه قبل إبلاغ الزبون.';
  }

  @override
  String get bReadyOk => 'جُرِّب ويشتغل. أبلغ الزبون ثم سلّمه.';

  @override
  String bExchange(String p0) {
    return 'استبدلته SOFICLEF بجهاز جديد (ÉCHANGE) يوم $p0. أبلغ الزبون وسلّمه الجهاز البديل.';
  }

  @override
  String bNotRepaired(String p0) {
    return 'عاد دون تصليح (NO REPAR) يوم $p0. يُرجع للزبون على حاله، أو يُعاد إرساله.';
  }

  @override
  String bHg(String p0) {
    return 'رفضت SOFICLEF تصليحه في الضمان (H.G) يوم $p0. اتصل بالزبون: يسترجعه على حاله أو يوافق على تصليح بمقابل.';
  }

  @override
  String bAvoir(String p0) {
    return 'عاد بحالة AVOIR يوم $p0. يُرجع الجهاز للزبون.';
  }

  @override
  String bToResend(String p0) {
    return 'سيكون محددًا تلقائيًا في الإرسال القادم (الدورة $p0).';
  }

  @override
  String bDelivered(String p0, String p1) {
    return 'سُلِّم يوم $p0 لـ $p1. الملف مغلق.';
  }

  @override
  String get secClient => 'الزبون';

  @override
  String get secCycles => 'الدورات عند SOFICLEF';

  @override
  String get secHist => 'سجل الجهاز';

  @override
  String get secProducts => 'المنتجات';

  @override
  String recvBy(String p0, String p1) {
    return 'استُلم $p0 · $p1';
  }

  @override
  String recvOn(String p0) {
    return 'استُلم $p0';
  }

  @override
  String get sent => 'خرج';

  @override
  String get came => 'عاد';

  @override
  String rcpOf(String p0) {
    return 'الطلبية $p0';
  }

  @override
  String unitOf(String p0, String p1) {
    return 'الجهاز $p0 من $p1 في هذه الطلبية';
  }

  @override
  String get chkOk => 'جُرِّب: يشتغل';

  @override
  String get chkKo => 'ما زال معطلًا';

  @override
  String get shopOk => 'الفحص: يشتغل';

  @override
  String get shopKo => 'الفحص: معطل';

  @override
  String get noCycles => 'لم يُرسل بعد';

  @override
  String get untested => 'لم يُجرَّب';

  @override
  String get aPickup => 'إرسال الآن';

  @override
  String get aRet => 'تسجيل الاسترجاع';

  @override
  String get aNotify => 'إبلاغ';

  @override
  String get aDeliver => 'تسليم';

  @override
  String aDeliverN(String p0) {
    return 'تسليم ($p0)';
  }

  @override
  String get aResend => 'إعادة إرسال';

  @override
  String get aResendPaid => 'تصليح بمقابل';

  @override
  String get aGiveback => 'إرجاع للزبون';

  @override
  String get aReopen => 'الزبون أعاده';

  @override
  String get aCall => 'اتصال';

  @override
  String get notified => 'أُبلغ';

  @override
  String eRecv(String p0) {
    return 'استُلم من الزبون · الطلبية $p0';
  }

  @override
  String eSent(String p0, String p1) {
    return 'خرج إلى SOFICLEF · وصل $p0 · الدورة $p1';
  }

  @override
  String eRet(String p0, String p1) {
    return 'عاد من SOFICLEF: $p0 · $p1';
  }

  @override
  String eMissing(String p0) {
    return 'NO LIVRE في الإرجاع $p0: لم يصل';
  }

  @override
  String get eCheckOk => 'جُرِّب في المحل: يشتغل';

  @override
  String get eCheckKo => 'جُرِّب في المحل: ما زال معطلًا';

  @override
  String eNotify(String p0) {
    return 'أُبلغ الزبون عبر $p0';
  }

  @override
  String eDeliver(String p0, String p1) {
    return 'سُلِّم لـ $p0 · $p1';
  }

  @override
  String get eReopen => 'أعاده الزبون: أُعيد فتح الملف';

  @override
  String get eResend => 'تقرر إعادة إرساله';

  @override
  String get viaWa => 'واتساب';

  @override
  String get viaPhone => 'الهاتف';

  @override
  String get modePickup => 'في المحل';

  @override
  String get modeShipped => 'بالإرسال';

  @override
  String lCreate(int units, String customer, String number) {
    String _temp0 = intl.Intl.pluralLogic(
      units,
      locale: localeName,
      other: 'استلم $units جهاز من $customer · $number',
      many: 'استلم $units جهازًا من $customer · $number',
      few: 'استلم $units أجهزة من $customer · $number',
      two: 'استلم جهازين من $customer · $number',
      one: 'استلم جهاز واحد من $customer · $number',
      zero: 'استلم لا أجهزة من $customer · $number',
    );
    return '$_temp0';
  }

  @override
  String lShip(String bon, int units, String agent) {
    String _temp0 = intl.Intl.pluralLogic(
      units,
      locale: localeName,
      other: 'سلّم الوصل $bon ($units جهاز) لـ $agent',
      many: 'سلّم الوصل $bon ($units جهازًا) لـ $agent',
      few: 'سلّم الوصل $bon ($units أجهزة) لـ $agent',
      two: 'سلّم الوصل $bon (جهازان) لـ $agent',
      one: 'سلّم الوصل $bon (جهاز واحد) لـ $agent',
      zero: 'سلّم الوصل $bon (لا أجهزة) لـ $agent',
    );
    return '$_temp0';
  }

  @override
  String lRet(String p0, String p1, String p2) {
    return 'سجّل الإرجاع $p0: $p1 وصل، $p2 لم يصل';
  }

  @override
  String lOk(String p0) {
    return 'جرّب $p0: يشتغل';
  }

  @override
  String lKo(String p0) {
    return 'جرّب $p0: ما زال معطلًا';
  }

  @override
  String lNotify(String p0, String p1) {
    return 'أبلغ زبون $p0 عبر $p1';
  }

  @override
  String lDeliver(String p0, String p1) {
    return 'سلّم $p0 لـ $p1';
  }

  @override
  String lReopen(String p0) {
    return 'أعاد فتح $p0';
  }

  @override
  String lResend(String p0) {
    return 'حدّد $p0 لإعادة الإرسال';
  }

  @override
  String lUcreate(String p0) {
    return 'أنشأ حساب $p0';
  }

  @override
  String lUupdate(String p0) {
    return 'عدّل حساب $p0';
  }

  @override
  String lUdisable(String p0) {
    return 'عطّل حساب $p0';
  }

  @override
  String lUenable(String p0) {
    return 'أعاد تفعيل $p0';
  }

  @override
  String lUdelete(String p0) {
    return 'حذف حساب $p0';
  }

  @override
  String get lLogin => 'سجّل الدخول';

  @override
  String lCcreate(String p0) {
    return 'أضاف الزبون $p0';
  }

  @override
  String lCupdate(String p0) {
    return 'عدّل الزبون $p0';
  }

  @override
  String get tCedit => 'تعديل الزبون';

  @override
  String get tNew => 'استلام أجهزة';

  @override
  String get cSearch => 'ابحث عن الزبون بالاسم أو رقم الهاتف';

  @override
  String get newClient => 'زبون جديد';

  @override
  String get change => 'تغيير';

  @override
  String get backSearch => 'بحث عن زبون موجود';

  @override
  String prevDev(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count جهاز سابق',
      many: '$count جهازًا سابقًا',
      few: '$count أجهزة سابقة',
      two: 'جهازان سابقان',
      one: 'جهاز سابق واحد',
      zero: 'لا أجهزة سابقة',
    );
    return '$_temp0';
  }

  @override
  String get fName => 'الاسم الكامل';

  @override
  String get fPhone => 'رقم الهاتف';

  @override
  String get fWa => 'هذا الرقم لديه واتساب';

  @override
  String get fWil => 'الولاية';

  @override
  String get fCom => 'البلدية';

  @override
  String get pickCom => '— اختر البلدية —';

  @override
  String dupPh(String p0) {
    return 'هذا الرقم لزبون موجود: $p0';
  }

  @override
  String get useIt => 'اختره';

  @override
  String lineN(String p0) {
    return 'منتج $p0';
  }

  @override
  String get remove => 'حذف';

  @override
  String get fRef => 'مرجع المنتج';

  @override
  String get fQty => 'الكمية';

  @override
  String get fPhoto => 'صورة';

  @override
  String get fFault => 'وصف العطب';

  @override
  String get optional => 'اختياري';

  @override
  String get addLine => 'إضافة منتج آخر';

  @override
  String sumLines(String units, String refs) {
    return '$units · $refs';
  }

  @override
  String auto(String p0) {
    return 'التاريخ $p0 · رقم الطلبية تلقائي';
  }

  @override
  String recvBy2(String p0) {
    return 'يستلمها: $p0';
  }

  @override
  String get saveRecv => 'حفظ الاستلام';

  @override
  String get errReq => 'أكمل الحقول المطلوبة';

  @override
  String get errClient => 'اختر الزبون أو أضف زبونًا جديدًا';

  @override
  String get tDone => 'تم التسجيل';

  @override
  String get doneH => 'تم تسجيل الطلبية';

  @override
  String get doneTag => 'ملصق لكل جهاز بالرقم الخاص به:';

  @override
  String get waReceipt => 'إرسال الوصل عبر واتساب';

  @override
  String get newRcp => 'طلبية جديدة';

  @override
  String get openRcp => 'فتح الطلبية';

  @override
  String receiptMsg(String p0, String p1, String p2, String p3) {
    return 'السلام عليكم $p0، استلمنا أجهزتكم للتصليح يوم $p1. رقم الطلبية: $p2\n$p3\nسنتصل بكم عند جاهزيتها.';
  }

  @override
  String get sentOk => 'أُرسلت الرسالة';

  @override
  String get tPick => 'إرسال إلى SOFICLEF';

  @override
  String get st1 => 'الأجهزة';

  @override
  String get st2 => 'الوصل';

  @override
  String get st3 => 'المراجعة';

  @override
  String get pkHelp =>
      'حدِّد الأجهزة التي سيأخذها عون SOFICLEF الآن. الضغط على الطلبية يحدد كل أجهزتها.';

  @override
  String get selAll => 'تحديد الكل';

  @override
  String get selNone => 'إلغاء الكل';

  @override
  String nSel(String p0) {
    return '$p0 محدد';
  }

  @override
  String get next => 'التالي';

  @override
  String get prev => 'رجوع';

  @override
  String get fBon => 'رقم الوصل (N°)';

  @override
  String get fDate => 'التاريخ';

  @override
  String get fAgent => 'عون SOFICLEF';

  @override
  String get newAgent => '+ عون جديد';

  @override
  String get fFn => 'الاسم';

  @override
  String get fLn => 'اللقب';

  @override
  String get fAphone => 'هاتف العون';

  @override
  String get scan => 'صوّر الوثيقة الورقية';

  @override
  String get scanOk => 'أُرفقت صورة الوثيقة';

  @override
  String get errBon => 'أدخل رقم الوصل';

  @override
  String get errDup => 'هذا الوصل مسجّل من قبل';

  @override
  String get errAgent => 'أكمل بيانات العون';

  @override
  String get errSel => 'حدِّد جهازًا واحدًا على الأقل';

  @override
  String get pkCmp => 'قارن مع الوصل الورقي قبل التأكيد.';

  @override
  String get cRef => 'المرجع';

  @override
  String get cQty => 'الكمية';

  @override
  String get total => 'المجموع';

  @override
  String get confirmShip => 'تأكيد الإرسال';

  @override
  String shipOk(String p0) {
    return 'سُجِّل الوصل $p0';
  }

  @override
  String get tShips => 'وصولات SOFICLEF';

  @override
  String retOf(String p0, String p1) {
    return 'عاد $p0 من $p1';
  }

  @override
  String get closed => 'مكتمل';

  @override
  String tShip(String p0) {
    return 'الوصل $p0';
  }

  @override
  String get secUnits => 'الأجهزة في هذا الوصل';

  @override
  String get tRet => 'استرجاع من SOFICLEF';

  @override
  String get rs1 => 'الوثيقة';

  @override
  String get rs2 => 'الأجهزة';

  @override
  String get rs3 => 'الملخص';

  @override
  String get fDoc => 'رقم الوثيقة (إن وُجد)';

  @override
  String get fBons => 'الوصولات المعنية';

  @override
  String get rtHelp =>
      'اختر لكل جهاز الحالة المكتوبة في وثيقة SOFICLEF. الحالة في رأس المجموعة تُطبَّق على كل أجهزة نفس المرجع.';

  @override
  String get vleg =>
      'REPAR مُصلَّح · NO REPAR غير مُصلَّح · H.G خارج الضمان · AVOIR يُرجع للزبون · ÉCHANGE جهاز بديل · NO LIVRE لم يصل';

  @override
  String get allOk => 'الكل REPAR';

  @override
  String get iv => 'التدخل';

  @override
  String get errBons => 'اختر وصلًا واحدًا على الأقل';

  @override
  String get errUnits => 'حدِّد حالة جهاز واحد على الأقل';

  @override
  String get sumRest => 'يبقى عند SOFICLEF (غير مذكور)';

  @override
  String get confirmRet => 'تأكيد الاسترجاع';

  @override
  String retOk(String p0) {
    return 'سُجِّل الإرجاع $p0';
  }

  @override
  String get tReady => 'أجهزة للتسليم';

  @override
  String get fRep => 'مُصلَّحة/بديلة';

  @override
  String get fNrep => 'غير مُصلَّحة/H.G';

  @override
  String get fAvoir => 'أفوار';

  @override
  String waiting(String p0) {
    return 'ينتظر منذ $p0';
  }

  @override
  String get tNotify => 'إبلاغ الزبون';

  @override
  String msgHead(String p0, String p1) {
    return 'السلام عليكم $p0، بخصوص الطلبية $p1:';
  }

  @override
  String get msgTail => 'يمكنكم المرور إلى المحل. شكرًا.';

  @override
  String get mwReady => 'تم تصليحه';

  @override
  String get mwExchange => 'استُبدل بجهاز جديد';

  @override
  String get mwNotRepaired => 'لم يمكن إصلاحه';

  @override
  String get mwHg => 'خارج الضمان، نحتاج موافقتكم';

  @override
  String get mwAvoir => 'عاد من مركز التصليح (AVOIR)، يمكنكم استرجاعه';

  @override
  String get openWa => 'فتح واتساب وإرسال';

  @override
  String get byPhone => 'أُبلغ هاتفيًا';

  @override
  String get cancel => 'إلغاء';

  @override
  String get tDeliver => 'تسليم للزبون';

  @override
  String get fMode => 'طريقة التسليم';

  @override
  String get fTo => 'اسم المستلم';

  @override
  String get fNote => 'ملاحظة (اختياري)';

  @override
  String confirmDel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تأكيد تسليم $count جهاز',
      many: 'تأكيد تسليم $count جهازًا',
      few: 'تأكيد تسليم $count أجهزة',
      two: 'تأكيد تسليم جهازين',
      one: 'تأكيد تسليم جهاز واحد',
      zero: 'تأكيد تسليم لا أجهزة',
    );
    return '$_temp0';
  }

  @override
  String delOk(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'سُلِّم $count جهاز',
      many: 'سُلِّم $count جهازًا',
      few: 'سُلِّم $count أجهزة',
      two: 'سُلِّم جهازان',
      one: 'سُلِّم جهاز واحد',
      zero: 'لم يُسلَّم أي جهاز',
    );
    return '$_temp0';
  }

  @override
  String get tKo => 'ما زال معطلًا';

  @override
  String get koS =>
      'سيُحدَّد الجهاز لإعادة الإرسال مع الزيارة القادمة، وتُحفظ الملاحظة في دورته.';

  @override
  String get fWhat => 'ما المشكلة؟';

  @override
  String get confirm => 'تأكيد';

  @override
  String get tReopen => 'الزبون أعاد الجهاز';

  @override
  String get reopenS =>
      'يُعاد فتح نفس الملف ويُحدَّد لإعادة الإرسال. يبقى كل ما سبق محفوظًا.';

  @override
  String get fReason => 'السبب';

  @override
  String get okSaved => 'تم الحفظ';

  @override
  String get tAlerts => 'يتطلب متابعة';

  @override
  String get alMissing => 'NO LIVRE — طالب بها';

  @override
  String get alResend => 'تُعاد مع الزيارة القادمة';

  @override
  String get alHg => 'خارج الضمان — في انتظار قرار الزبون';

  @override
  String get alLate => 'عند SOFICLEF منذ أكثر من 14 يومًا';

  @override
  String get alUnc => 'للتسليم منذ أكثر من 7 أيام';

  @override
  String get alNone => 'لا شيء يتطلب المتابعة';

  @override
  String get tJournal => 'سجل النشاطات';

  @override
  String get allUsers => 'الجميع';

  @override
  String get tUsers => 'حسابات المستخدمين';

  @override
  String get rAdmin => 'مدير';

  @override
  String get rAgent => 'عون تجاري';

  @override
  String get active => 'نشط';

  @override
  String get disabled => 'معطّل';

  @override
  String get you => 'أنت';

  @override
  String get adminOnly => 'هذه الشاشة للمدير فقط';

  @override
  String get tUnew => 'حساب جديد';

  @override
  String get tUedit => 'تعديل الحساب';

  @override
  String get fUser => 'اسم المستخدم';

  @override
  String get fRole => 'الدور';

  @override
  String get fPw => 'كلمة سر مؤقتة';

  @override
  String get save => 'حفظ';

  @override
  String get uDisable => 'تعطيل الحساب';

  @override
  String get uEnable => 'إعادة التفعيل';

  @override
  String get uDelete => 'حذف الحساب';

  @override
  String delS(String p0) {
    return 'لن يستطيع $p0 الدخول، وسيختفي من القائمة. عملياته السابقة تبقى في السجل باسمه.';
  }

  @override
  String get errUn => 'اسم المستخدم مستعمل';

  @override
  String get mShips => 'وصولات SOFICLEF';

  @override
  String get mClients => 'الزبائن';

  @override
  String get mLang => 'اللغة · Langue';

  @override
  String get mLogout => 'تسجيل الخروج';

  @override
  String get cSearch2 => 'ابحث بالاسم أو الهاتف أو البلدية';

  @override
  String get loginS => 'متابعة تصليح الأجهزة';

  @override
  String get fPass => 'كلمة السر';

  @override
  String get login => 'دخول';

  @override
  String get quick => 'دخول تجريبي سريع';

  @override
  String toastCall(String p0) {
    return 'سيفتح تطبيق الهاتف: $p0';
  }

  @override
  String get app => 'S.A.V';

  @override
  String get wilaya16 => 'الجزائر';

  @override
  String get wilaya35 => 'بومرداس';

  @override
  String get accountDisabled => 'هذا الحساب معطَّل';

  @override
  String get errNetwork => 'لا يوجد اتصال بالإنترنت';

  @override
  String get errStale => 'تغيّرت الحالة، حدِّث الصفحة';

  @override
  String get errGeneric => 'حدث خطأ، حاول مجددًا';

  @override
  String get stCancelled => 'ملغى';

  @override
  String nRefs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مرجع',
      many: '$count مرجعًا',
      few: '$count مراجع',
      two: 'مرجعان',
      one: 'مرجع واحد',
      zero: 'لا مراجع',
    );
    return '$_temp0';
  }

  @override
  String agoDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'منذ $count يوم',
      many: 'منذ $count يومًا',
      few: 'منذ $count أيام',
      two: 'منذ يومين',
      one: 'منذ يوم',
      zero: 'اليوم',
    );
    return '$_temp0';
  }

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get photoCamera => 'الكاميرا';

  @override
  String get photoGallery => 'المعرض';

  @override
  String get photoRemove => 'إزالة الصورة';

  @override
  String get doneBtn => 'تم';

  @override
  String get leaveSend => 'مغادرة الإرسال؟';

  @override
  String get leaveRet => 'مغادرة الاسترجاع؟';

  @override
  String get leaveLost => 'ستُفقد البيانات التي أدخلتها.';

  @override
  String get leaveQuit => 'مغادرة';

  @override
  String get leaveStay => 'متابعة التعبئة';

  @override
  String get errStaleList =>
      'تغيّرت حالة بعض الأجهزة، حُدّثت القائمة. راجعها قبل التأكيد.';

  @override
  String pkSel(int selected, int total) {
    return '$selected من $total محدد';
  }

  @override
  String get errFuture => 'التاريخ لا يمكن أن يكون في المستقبل';

  @override
  String get pkEmpty => 'لا توجد أجهزة تنتظر الإرسال.';

  @override
  String get shipNotFound => 'الوصل غير موجود';

  @override
  String sumReceived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'وصل $count جهاز',
      many: 'وصل $count جهازًا',
      few: 'وصل $count أجهزة',
      two: 'وصل جهازان',
      one: 'وصل جهاز واحد',
      zero: 'لم يصل أي جهاز',
    );
    return '$_temp0';
  }

  @override
  String sumMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'لم يصل $count جهاز',
      many: 'لم يصل $count جهازًا',
      few: 'لم يصل $count أجهزة',
      two: 'لم يصل جهازان',
      one: 'لم يصل جهاز واحد',
      zero: 'لا جهاز ناقص',
    );
    return '$_temp0';
  }

  @override
  String retSum(String received, String missing) {
    return '$received، $missing';
  }

  @override
  String untouchedN(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count جهاز بلا حالة: تبقى عند SOFICLEF دون تغيير',
      many: '$count جهازًا بلا حالة: تبقى عند SOFICLEF دون تغيير',
      few: '$count أجهزة بلا حالة: تبقى عند SOFICLEF دون تغيير',
      two: 'جهازان بلا حالة: يبقيان عند SOFICLEF دون تغيير',
      one: 'جهاز واحد بلا حالة: يبقى عند SOFICLEF دون تغيير',
      zero: 'كل الأجهزة لها حالة',
    );
    return '$_temp0';
  }

  @override
  String get unmatchedTitle => 'مكتوب في الوثيقة ولا يقابله أي ملف';

  @override
  String get unmatchedAdd => 'إضافة سطر';

  @override
  String unmatchedWarn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count سطر في الوثيقة لا يقابلها أي ملف، ستُحفظ مع تحذير.',
      many: '$count سطرًا في الوثيقة لا يقابلها أي ملف، ستُحفظ مع تحذير.',
      few: '$count أسطر في الوثيقة لا يقابلها أي ملف، ستُحفظ مع تحذير.',
      two: 'سطران في الوثيقة لا يقابلهما أي ملف، سيُحفظان مع تحذير.',
      one: 'سطر واحد في الوثيقة لا يقابله أي ملف، سيُحفظ مع تحذير.',
      zero: 'لا توجد أسطر دون ملف',
    );
    return '$_temp0';
  }

  @override
  String pwMin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count خانة على الأقل',
      many: '$count خانة على الأقل',
      few: '$count خانات على الأقل',
      two: 'خانتان على الأقل',
      one: 'خانة واحدة على الأقل',
      zero: 'لا خانات على الأقل',
    );
    return '$_temp0';
  }

  @override
  String get errUserFormat => 'من 3 إلى 20 حرفًا: a-z و 0-9 و . _ -';

  @override
  String get errUserBad => 'اسم مستخدم غير صالح';

  @override
  String get errSelfAction => 'لا يمكنك تعديل حسابك بهذه الطريقة';

  @override
  String get ufSelfNote => 'لا يمكنك تغيير دورك أو تعطيل حسابك أو حذفه.';

  @override
  String get ufHandoverNote =>
      'سلّم كلمة السر هذه للعون. يمكنه تغييرها بعد الدخول.';

  @override
  String get ufNoResetNote =>
      'لا يمكن للمدير إعادة تعيين كلمة السر. إذا نُسيت، عطّل الحساب وأنشئ حسابًا جديدًا، أو يغيّرها صاحبها بنفسه بعد الدخول.';

  @override
  String custReceptions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count طلبية',
      many: '$count طلبية',
      few: '$count طلبيات',
      two: 'طلبيتان',
      one: 'طلبية واحدة',
      zero: 'لا طلبيات',
    );
    return '$_temp0';
  }

  @override
  String get rcpWord => 'الطلبية';

  @override
  String listCapped(int limit) {
    return 'عرضنا أحدث $limit نتيجة. دقّق البحث لتجد الباقي.';
  }

  @override
  String get aCancel => 'إلغاء: الزبون استرجع جهازه';

  @override
  String get tCancelFile => 'إلغاء الملف';

  @override
  String get cancelS =>
      'الزبون استرجع جهازه قبل إرساله. يبقى الملف في الأرشيف ولا يُحذف.';

  @override
  String get bCancelled => 'أُلغي الملف: استرجعه الزبون قبل الإرسال.';

  @override
  String get resendS =>
      'يوافق الزبون على إعادة إرسال الجهاز. سيُحدَّد تلقائيًا في الإرسال القادم.';

  @override
  String get rcpTagHint => 'اكتب كل رقم على ملصق الجهاز المطابق له.';

  @override
  String get faultNoStart => 'لا يشتغل';

  @override
  String get faultBattery => 'البطارية';

  @override
  String get faultMechanism => 'الميكانيزم';

  @override
  String get faultBoard => 'بطاقة إلكترونية';

  @override
  String get faultCharger => 'الشاحن';

  @override
  String lNeutral(String label) {
    return 'عملية على $label';
  }

  @override
  String lCancel(String label) {
    return 'ألغى $label';
  }

  @override
  String get eCancel => 'ألغى الملف';

  @override
  String lUpdate(String label) {
    return 'عدّل $label';
  }

  @override
  String get errLogin => 'اسم المستخدم أو كلمة السر غير صحيحة';

  @override
  String get logoutAsk => 'هل تريد تسجيل الخروج؟';

  @override
  String get rsTitle => 'إعادة الإرسال إلى SOFICLEF؟';

  @override
  String get rsSub =>
      'الجهاز لم يُصلَح. أعد إرساله الآن بوصل جديد، أو لاحقًا من بطاقته.';

  @override
  String get rsNewBon => 'رقم الوصل الجديد (N°)';

  @override
  String get rsLater => 'لاحقًا';

  @override
  String get rsTag => 'يُعاد إلى SOFICLEF';

  @override
  String get rsMixed => 'وصولات مختلفة';

  @override
  String get rsRemove => 'إلغاء إعادة الإرسال';

  @override
  String get errBonSame => 'هذا الوصل ضمن هذا الإرجاع: أدخل رقمًا جديدًا';

  @override
  String errDupBon(String bon) {
    return 'الوصل $bon مسجّل من قبل: غيّر رقم إعادة الإرسال';
  }

  @override
  String rsFail(String bon) {
    return 'سُجِّل الإرجاع، لكن فشلت إعادة الإرسال (وصل $bon). أعد الإرسال من «إرسال إلى SOFICLEF».';
  }

  @override
  String sumResent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'أُعيد إرسال $count جهاز',
      many: 'أُعيد إرسال $count جهازًا',
      few: 'أُعيد إرسال $count أجهزة',
      two: 'أُعيد إرسال جهازين',
      one: 'أُعيد إرسال جهاز واحد',
      zero: 'لا جهاز أُعيد إرساله',
    );
    return '$_temp0';
  }

  @override
  String showCopies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'عرض الأجهزة ($count)',
    );
    return '$_temp0';
  }

  @override
  String get hideCopies => 'إخفاء الأجهزة';

  @override
  String get rtSearch => 'ابحث: رقم، اسم، هاتف، مرجع، وصل، عطل';

  @override
  String durDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count يوم',
      many: '$count يومًا',
      few: '$count أيام',
      two: 'يومين',
      one: 'يوم',
      zero: 'أقل من يوم',
    );
    return '$_temp0';
  }

  @override
  String get jrAllActions => 'كل العمليات';

  @override
  String get jrgReception => 'الاستلام';

  @override
  String get jrgSoficlef => 'SOFICLEF';

  @override
  String get jrgShop => 'الفحص وإعادة الإرسال';

  @override
  String get jrgHandover => 'الإبلاغ والتسليم';

  @override
  String get jrgAccounts => 'الحسابات';

  @override
  String get jrAllDates => 'كل التواريخ';

  @override
  String get jrToday => 'اليوم';

  @override
  String get jr7 => 'آخر 7 أيام';

  @override
  String get jr30 => 'آخر 30 يومًا';

  @override
  String get jrPick => 'اختيار فترة';

  @override
  String get jrMore => 'عرض المزيد';

  @override
  String get offBanner =>
      'بدون اتصال. تُحفظ عملياتك على الهاتف وتُرسل عند عودة الاتصال.';

  @override
  String offPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عملية في انتظار الإرسال',
      many: '$count عملية في انتظار الإرسال',
      few: '$count عمليات في انتظار الإرسال',
      two: 'عمليتان في انتظار الإرسال',
      one: 'عملية واحدة في انتظار الإرسال',
      zero: 'لا عملية في انتظار الإرسال',
    );
    return '$_temp0';
  }

  @override
  String get offSaved => 'حُفظ على الهاتف، يُرسل عند عودة الاتصال';

  @override
  String get offRefused =>
      'رُفضت عملية سُجِّلت بدون اتصال: تغيّرت حالة الجهاز في الأثناء. راجِع الملف.';

  @override
  String get hdDelete => 'حذف نهائي';

  @override
  String get hdWarnTitle => 'حذف نهائي؟';

  @override
  String get hdWarn =>
      'لا يمكن التراجع عن هذا الحذف. يبقى في السجل سطر يذكر من حذف ماذا ومتى.';

  @override
  String hdTicket(String name) {
    return 'سيُحذف ملف الجهاز $name وصوره، ويُزال من طلبيته ومن وصولاته.';
  }

  @override
  String hdReception(String name) {
    return 'ستُحذف الطلبية $name وكل أجهزتها وصورها، وتُزال من وصولاتها.';
  }

  @override
  String hdCustomer(String name) {
    return 'سيُحذف الزبون $name وكل طلبياته وأجهزتها وصورها.';
  }

  @override
  String hdPhoto(String name) {
    return 'ستُحذف هذه الصورة من الملف $name.';
  }

  @override
  String hdUser(String name) {
    return 'سيُحذف حساب $name. تبقى عملياته في السجل باسمه، ولا يمكن إعادة استعمال اسم المستخدم نفسه.';
  }

  @override
  String hdAgent(String name) {
    return 'سيُحذف العون $name من القائمة. الوصولات القديمة تحتفظ باسمه.';
  }

  @override
  String hdRef(String name) {
    return 'سيُحذف المرجع $name من الاقتراحات. الأجهزة المسجلة تحتفظ به.';
  }

  @override
  String hdShipment(String name) {
    return 'سيُحذف الوصل $name وصورته. تحتفظ الأجهزة بدوراتها.';
  }

  @override
  String hdReturn(String name) {
    return 'سيُحذف مستند الإرجاع $name وصوره. حالات الأجهزة لا تتغير.';
  }

  @override
  String get hdBonBusy =>
      'لا يمكن حذف وصل ما زالت أجهزته عند SOFICLEF. سجّل استرجاعها أولًا.';

  @override
  String get hdDone => 'حُذف نهائيًا';

  @override
  String hdLog(String name) {
    return 'حذف نهائيًا $name';
  }

  @override
  String get tAgents => 'أعوان SOFICLEF';

  @override
  String get tRefs => 'مراجع المنتجات';

  @override
  String get secReturns => 'مستندات الإرجاع';

  @override
  String refUses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'استُعمل $count مرة',
      many: 'استُعمل $count مرة',
      few: 'استُعمل $count مرات',
      two: 'استُعمل مرتين',
      one: 'استُعمل مرة',
      zero: 'لم يُستعمل',
    );
    return '$_temp0';
  }

  @override
  String get searchHint => 'بحث';

  @override
  String get searchAgent => 'ابحث بالاسم أو الهاتف';

  @override
  String get searchRef => 'ابحث عن مرجع';

  @override
  String get searchCommune => 'ابحث عن البلدية بالعربية أو الفرنسية';

  @override
  String get searchBon => 'ابحث برقم الوصل أو اسم العون';

  @override
  String get searchUser => 'ابحث بالاسم أو اسم المستخدم أو الهاتف';

  @override
  String get searchJournal => 'ابحث: اسم، رقم، زبون';

  @override
  String get openFile => 'فتح الملف كاملًا';

  @override
  String get seeDetails => 'عرض التفاصيل';

  @override
  String get noPhotos => 'لا توجد صور';

  @override
  String get comAll => 'كل البلديات';

  @override
  String comsN(String p0) {
    return '$p0 بلديات';
  }

  @override
  String get comApply => 'تطبيق';

  @override
  String get comClear => 'مسح';

  @override
  String get printList => 'طباعة PDF';

  @override
  String get pdfReadyTitle => 'قائمة الأجهزة للتسليم';

  @override
  String get pdfOrder => 'الطلبية';

  @override
  String get pdfStatus => 'الحالة';

  @override
  String get pdfWait => 'الانتظار';

  @override
  String pdfTotal(String p0, String p1) {
    return 'الأجهزة: $p0 · الزبائن: $p1';
  }

  @override
  String get pdfPrinted => 'طُبعت في';

  @override
  String get mAccount => 'حسابي';

  @override
  String get accUsername => 'تغيير اسم المستخدم';

  @override
  String get accPassword => 'تغيير كلمة السر';

  @override
  String get fNewUser => 'اسم المستخدم الجديد';

  @override
  String get fCurPw => 'كلمة السر الحالية';

  @override
  String get fNewPw => 'كلمة السر الجديدة';

  @override
  String get fNewPw2 => 'أعد كتابة كلمة السر الجديدة';

  @override
  String get errCurPw => 'كلمة السر الحالية غير صحيحة';

  @override
  String get errPwMatch => 'كلمتا السر غير متطابقتين';

  @override
  String get errNoChange => 'لا يوجد أي تغيير';

  @override
  String get accUserNote =>
      'ستستعمل اسم المستخدم الجديد عند الدخول القادم. الاسم القديم لن يعمل بعد الآن.';

  @override
  String get accUserDone => 'تم تغيير اسم المستخدم';

  @override
  String get accPwDone => 'تم تغيير كلمة السر';

  @override
  String get aeMenu => 'تصحيح (المدير)';

  @override
  String get aeDevice => 'تعديل معلومات الجهاز';

  @override
  String get aeStatus => 'تغيير الحالة';

  @override
  String get aeBon => 'تعديل الوصل';

  @override
  String get aeBonAdd => 'إضافة أجهزة إلى الوصل';

  @override
  String aeBonAddN(String n) {
    return 'إضافة ($n)';
  }

  @override
  String get aeBonAddNone => 'لا توجد أجهزة تنتظر الإرسال';

  @override
  String get aeBonRemove => 'إخراج من الوصل';

  @override
  String aeBonRemoveAsk(String number) {
    return 'إخراج $number من هذا الوصل؟ يعود الجهاز كأنه لم يُرسَل معه.';
  }

  @override
  String get aeReturn => 'تعديل وثيقة الإرجاع';

  @override
  String get aeVerdict => 'تصحيح القرار';

  @override
  String get aeAddPhoto => 'إضافة صورة';

  @override
  String get aeStatusWarn =>
      'هذا التغيير يتجاوز المسار العادي للجهاز. يُسجَّل في السجل مع السبب.';

  @override
  String get aeVerdictNote =>
      'ما دام الجهاز في مكانه، حالته تتبع القرار الجديد.';

  @override
  String get aeReasonReq => 'اكتب السبب';

  @override
  String get aeRefReq => 'اكتب المرجع';

  @override
  String get aeDone => 'تم التصحيح';

  @override
  String get aeErrNoBon => 'هذا الجهاز لم يخرج في أي وصل: أضفه إلى وصل';

  @override
  String get aeErrReturned =>
      'لهذا الجهاز قرار في هذا الوصل: صحّح الإرجاع أولًا';

  @override
  String get aeErrLastUnit => 'لا يمكن ترك الوصل فارغًا: احذف الوصل';

  @override
  String get aeErrSuperseded => 'وثيقة إرجاع أحدث تخص هذا الجهاز: صحّحها هي';

  @override
  String get aeErrMovedOn => 'الجهاز تجاوز هذه المرحلة: لا يمكن تغيير NO LIVRE';

  @override
  String get jrgEdits => 'تصحيحات المدير';

  @override
  String lEditDevice(String label) {
    return 'صحّح معلومات $label';
  }

  @override
  String lEditStatus(String label, String from, String to) {
    return 'غيّر حالة $label: $from ← $to';
  }

  @override
  String lEditBon(String label) {
    return 'صحّح الوصل $label';
  }

  @override
  String lEditBonAdd(String n, String label) {
    return 'أضاف أجهزة ($n) إلى الوصل $label';
  }

  @override
  String lEditBonRemove(String n, String label) {
    return 'أخرج أجهزة ($n) من الوصل $label';
  }

  @override
  String lEditReturn(String label) {
    return 'صحّح الإرجاع $label';
  }

  @override
  String lEditVerdict(String label, String from, String to) {
    return 'صحّح قرار $label: $from ← $to';
  }
}
