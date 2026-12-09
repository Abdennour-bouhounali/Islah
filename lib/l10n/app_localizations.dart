import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('fr'),
  ];

  /// No description provided for @stReceived.
  ///
  /// In ar, this message translates to:
  /// **'مستلم'**
  String get stReceived;

  /// No description provided for @stAtSoficlef.
  ///
  /// In ar, this message translates to:
  /// **'عند SOFICLEF'**
  String get stAtSoficlef;

  /// No description provided for @stMissing.
  ///
  /// In ar, this message translates to:
  /// **'لم يصل'**
  String get stMissing;

  /// No description provided for @stReady.
  ///
  /// In ar, this message translates to:
  /// **'جاهز'**
  String get stReady;

  /// No description provided for @stExchange.
  ///
  /// In ar, this message translates to:
  /// **'جهاز بديل'**
  String get stExchange;

  /// No description provided for @stNotRepaired.
  ///
  /// In ar, this message translates to:
  /// **'لم يُصلَّح'**
  String get stNotRepaired;

  /// No description provided for @stHg.
  ///
  /// In ar, this message translates to:
  /// **'خارج الضمان'**
  String get stHg;

  /// No description provided for @stAvoir.
  ///
  /// In ar, this message translates to:
  /// **'أفوار'**
  String get stAvoir;

  /// No description provided for @stToResend.
  ///
  /// In ar, this message translates to:
  /// **'يُعاد إرساله'**
  String get stToResend;

  /// No description provided for @stDelivered.
  ///
  /// In ar, this message translates to:
  /// **'سُلِّم'**
  String get stDelivered;

  /// No description provided for @fAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get fAll;

  /// No description provided for @navHome.
  ///
  /// In ar, this message translates to:
  /// **'الرئيسية'**
  String get navHome;

  /// No description provided for @navTickets.
  ///
  /// In ar, this message translates to:
  /// **'الأجهزة'**
  String get navTickets;

  /// No description provided for @navReady.
  ///
  /// In ar, this message translates to:
  /// **'للتسليم'**
  String get navReady;

  /// No description provided for @navMore.
  ///
  /// In ar, this message translates to:
  /// **'المزيد'**
  String get navMore;

  /// No description provided for @hello.
  ///
  /// In ar, this message translates to:
  /// **'مرحبًا،'**
  String get hello;

  /// No description provided for @qaNew.
  ///
  /// In ar, this message translates to:
  /// **'استلام أجهزة'**
  String get qaNew;

  /// No description provided for @qaNewS.
  ///
  /// In ar, this message translates to:
  /// **'من زبون'**
  String get qaNewS;

  /// No description provided for @qaPick.
  ///
  /// In ar, this message translates to:
  /// **'إرسال إلى SOFICLEF'**
  String get qaPick;

  /// No description provided for @qaPickS.
  ///
  /// In ar, this message translates to:
  /// **'{p0} جاهز للإرسال'**
  String qaPickS(String p0);

  /// No description provided for @qaRet.
  ///
  /// In ar, this message translates to:
  /// **'استرجاع من SOFICLEF'**
  String get qaRet;

  /// No description provided for @qaRetS.
  ///
  /// In ar, this message translates to:
  /// **'{p0} عند SOFICLEF'**
  String qaRetS(String p0);

  /// No description provided for @qaReady.
  ///
  /// In ar, this message translates to:
  /// **'تسليم للزبون'**
  String get qaReady;

  /// No description provided for @qaReadyS.
  ///
  /// In ar, this message translates to:
  /// **'{p0} في الانتظار'**
  String qaReadyS(String p0);

  /// No description provided for @where.
  ///
  /// In ar, this message translates to:
  /// **'أين الأجهزة الآن'**
  String get where;

  /// No description provided for @ppReceived.
  ///
  /// In ar, this message translates to:
  /// **'ينتظر الإرسال'**
  String get ppReceived;

  /// No description provided for @ppAt.
  ///
  /// In ar, this message translates to:
  /// **'عند SOFICLEF'**
  String get ppAt;

  /// No description provided for @ppHand.
  ///
  /// In ar, this message translates to:
  /// **'للتسليم'**
  String get ppHand;

  /// No description provided for @ppDeliv.
  ///
  /// In ar, this message translates to:
  /// **'سُلِّم'**
  String get ppDeliv;

  /// No description provided for @attn.
  ///
  /// In ar, this message translates to:
  /// **'يتطلب متابعة'**
  String get attn;

  /// No description provided for @attnS.
  ///
  /// In ar, this message translates to:
  /// **'لم تصل · خارج الضمان · إعادة إرسال · تأخر'**
  String get attnS;

  /// No description provided for @recent.
  ///
  /// In ar, this message translates to:
  /// **'آخر النشاطات'**
  String get recent;

  /// No description provided for @seeAll.
  ///
  /// In ar, this message translates to:
  /// **'عرض الكل'**
  String get seeAll;

  /// No description provided for @search.
  ///
  /// In ar, this message translates to:
  /// **'ابحث: رقم، اسم، هاتف، مرجع'**
  String get search;

  /// No description provided for @none.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نتائج'**
  String get none;

  /// No description provided for @cycleN.
  ///
  /// In ar, this message translates to:
  /// **'الدورة {p0}'**
  String cycleN(String p0);

  /// No description provided for @vUnits.
  ///
  /// In ar, this message translates to:
  /// **'حسب الجهاز'**
  String get vUnits;

  /// No description provided for @vRcps.
  ///
  /// In ar, this message translates to:
  /// **'حسب الطلبية'**
  String get vRcps;

  /// No description provided for @nUnits.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لا أجهزة} one{جهاز واحد} two{جهازان} few{{count} أجهزة} many{{count} جهازًا} other{{count} جهاز}}'**
  String nUnits(int count);

  /// No description provided for @bReceived.
  ///
  /// In ar, this message translates to:
  /// **'في المحل، استُلم {p0}. سيخرج مع زيارة عون SOFICLEF القادمة.'**
  String bReceived(String p0);

  /// No description provided for @bAt.
  ///
  /// In ar, this message translates to:
  /// **'خرج بالوصل {p0} يوم {p1} مع {p2}.'**
  String bAt(String p0, String p1, String p2);

  /// No description provided for @bMissing.
  ///
  /// In ar, this message translates to:
  /// **'مذكور في وثيقة الإرجاع {p0} بـ NO LIVRE: لم يصل. طالب به عون SOFICLEF.'**
  String bMissing(String p0);

  /// No description provided for @bReady.
  ///
  /// In ar, this message translates to:
  /// **'عاد مُصلَّحًا (REPAR) يوم {p0}. جرّبه قبل إبلاغ الزبون.'**
  String bReady(String p0);

  /// No description provided for @bReadyOk.
  ///
  /// In ar, this message translates to:
  /// **'جُرِّب ويشتغل. أبلغ الزبون ثم سلّمه.'**
  String get bReadyOk;

  /// No description provided for @bExchange.
  ///
  /// In ar, this message translates to:
  /// **'استبدلته SOFICLEF بجهاز جديد (ÉCHANGE) يوم {p0}. أبلغ الزبون وسلّمه الجهاز البديل.'**
  String bExchange(String p0);

  /// No description provided for @bNotRepaired.
  ///
  /// In ar, this message translates to:
  /// **'عاد دون تصليح (NO REPAR) يوم {p0}. يُرجع للزبون على حاله، أو يُعاد إرساله.'**
  String bNotRepaired(String p0);

  /// No description provided for @bHg.
  ///
  /// In ar, this message translates to:
  /// **'رفضت SOFICLEF تصليحه في الضمان (H.G) يوم {p0}. اتصل بالزبون: يسترجعه على حاله أو يوافق على تصليح بمقابل.'**
  String bHg(String p0);

  /// No description provided for @bAvoir.
  ///
  /// In ar, this message translates to:
  /// **'عاد بحالة AVOIR يوم {p0}. يُرجع الجهاز للزبون.'**
  String bAvoir(String p0);

  /// No description provided for @bToResend.
  ///
  /// In ar, this message translates to:
  /// **'سيكون محددًا تلقائيًا في الإرسال القادم (الدورة {p0}).'**
  String bToResend(String p0);

  /// No description provided for @bDelivered.
  ///
  /// In ar, this message translates to:
  /// **'سُلِّم يوم {p0} لـ {p1}. الملف مغلق.'**
  String bDelivered(String p0, String p1);

  /// No description provided for @secClient.
  ///
  /// In ar, this message translates to:
  /// **'الزبون'**
  String get secClient;

  /// No description provided for @secCycles.
  ///
  /// In ar, this message translates to:
  /// **'الدورات عند SOFICLEF'**
  String get secCycles;

  /// No description provided for @secHist.
  ///
  /// In ar, this message translates to:
  /// **'سجل الجهاز'**
  String get secHist;

  /// No description provided for @secProducts.
  ///
  /// In ar, this message translates to:
  /// **'المنتجات'**
  String get secProducts;

  /// No description provided for @recvBy.
  ///
  /// In ar, this message translates to:
  /// **'استُلم {p0} · {p1}'**
  String recvBy(String p0, String p1);

  /// No description provided for @recvOn.
  ///
  /// In ar, this message translates to:
  /// **'استُلم {p0}'**
  String recvOn(String p0);

  /// No description provided for @sent.
  ///
  /// In ar, this message translates to:
  /// **'خرج'**
  String get sent;

  /// No description provided for @came.
  ///
  /// In ar, this message translates to:
  /// **'عاد'**
  String get came;

  /// No description provided for @rcpOf.
  ///
  /// In ar, this message translates to:
  /// **'الطلبية {p0}'**
  String rcpOf(String p0);

  /// No description provided for @unitOf.
  ///
  /// In ar, this message translates to:
  /// **'الجهاز {p0} من {p1} في هذه الطلبية'**
  String unitOf(String p0, String p1);

  /// No description provided for @chkOk.
  ///
  /// In ar, this message translates to:
  /// **'جُرِّب: يشتغل'**
  String get chkOk;

  /// No description provided for @chkKo.
  ///
  /// In ar, this message translates to:
  /// **'ما زال معطلًا'**
  String get chkKo;

  /// No description provided for @shopOk.
  ///
  /// In ar, this message translates to:
  /// **'الفحص: يشتغل'**
  String get shopOk;

  /// No description provided for @shopKo.
  ///
  /// In ar, this message translates to:
  /// **'الفحص: معطل'**
  String get shopKo;

  /// No description provided for @noCycles.
  ///
  /// In ar, this message translates to:
  /// **'لم يُرسل بعد'**
  String get noCycles;

  /// No description provided for @untested.
  ///
  /// In ar, this message translates to:
  /// **'لم يُجرَّب'**
  String get untested;

  /// No description provided for @aPickup.
  ///
  /// In ar, this message translates to:
  /// **'إرسال الآن'**
  String get aPickup;

  /// No description provided for @aRet.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الاسترجاع'**
  String get aRet;

  /// No description provided for @aNotify.
  ///
  /// In ar, this message translates to:
  /// **'إبلاغ'**
  String get aNotify;

  /// No description provided for @aDeliver.
  ///
  /// In ar, this message translates to:
  /// **'تسليم'**
  String get aDeliver;

  /// No description provided for @aDeliverN.
  ///
  /// In ar, this message translates to:
  /// **'تسليم ({p0})'**
  String aDeliverN(String p0);

  /// No description provided for @aResend.
  ///
  /// In ar, this message translates to:
  /// **'إعادة إرسال'**
  String get aResend;

  /// No description provided for @aResendPaid.
  ///
  /// In ar, this message translates to:
  /// **'تصليح بمقابل'**
  String get aResendPaid;

  /// No description provided for @aGiveback.
  ///
  /// In ar, this message translates to:
  /// **'إرجاع للزبون'**
  String get aGiveback;

  /// No description provided for @aReopen.
  ///
  /// In ar, this message translates to:
  /// **'الزبون أعاده'**
  String get aReopen;

  /// No description provided for @aCall.
  ///
  /// In ar, this message translates to:
  /// **'اتصال'**
  String get aCall;

  /// No description provided for @notified.
  ///
  /// In ar, this message translates to:
  /// **'أُبلغ'**
  String get notified;

  /// No description provided for @eRecv.
  ///
  /// In ar, this message translates to:
  /// **'استُلم من الزبون · الطلبية {p0}'**
  String eRecv(String p0);

  /// No description provided for @eSent.
  ///
  /// In ar, this message translates to:
  /// **'خرج إلى SOFICLEF · وصل {p0} · الدورة {p1}'**
  String eSent(String p0, String p1);

  /// No description provided for @eRet.
  ///
  /// In ar, this message translates to:
  /// **'عاد من SOFICLEF: {p0} · {p1}'**
  String eRet(String p0, String p1);

  /// No description provided for @eMissing.
  ///
  /// In ar, this message translates to:
  /// **'NO LIVRE في الإرجاع {p0}: لم يصل'**
  String eMissing(String p0);

  /// No description provided for @eCheckOk.
  ///
  /// In ar, this message translates to:
  /// **'جُرِّب في المحل: يشتغل'**
  String get eCheckOk;

  /// No description provided for @eCheckKo.
  ///
  /// In ar, this message translates to:
  /// **'جُرِّب في المحل: ما زال معطلًا'**
  String get eCheckKo;

  /// No description provided for @eNotify.
  ///
  /// In ar, this message translates to:
  /// **'أُبلغ الزبون عبر {p0}'**
  String eNotify(String p0);

  /// No description provided for @eDeliver.
  ///
  /// In ar, this message translates to:
  /// **'سُلِّم لـ {p0} · {p1}'**
  String eDeliver(String p0, String p1);

  /// No description provided for @eReopen.
  ///
  /// In ar, this message translates to:
  /// **'أعاده الزبون: أُعيد فتح الملف'**
  String get eReopen;

  /// No description provided for @eResend.
  ///
  /// In ar, this message translates to:
  /// **'تقرر إعادة إرساله'**
  String get eResend;

  /// No description provided for @viaWa.
  ///
  /// In ar, this message translates to:
  /// **'واتساب'**
  String get viaWa;

  /// No description provided for @viaPhone.
  ///
  /// In ar, this message translates to:
  /// **'الهاتف'**
  String get viaPhone;

  /// No description provided for @modePickup.
  ///
  /// In ar, this message translates to:
  /// **'في المحل'**
  String get modePickup;

  /// No description provided for @modeShipped.
  ///
  /// In ar, this message translates to:
  /// **'بالإرسال'**
  String get modeShipped;

  /// No description provided for @lCreate.
  ///
  /// In ar, this message translates to:
  /// **'{units, plural, zero{استلم لا أجهزة من {customer} · {number}} one{استلم جهاز واحد من {customer} · {number}} two{استلم جهازين من {customer} · {number}} few{استلم {units} أجهزة من {customer} · {number}} many{استلم {units} جهازًا من {customer} · {number}} other{استلم {units} جهاز من {customer} · {number}}}'**
  String lCreate(int units, String customer, String number);

  /// No description provided for @lShip.
  ///
  /// In ar, this message translates to:
  /// **'{units, plural, zero{سلّم الوصل {bon} (لا أجهزة) لـ {agent}} one{سلّم الوصل {bon} (جهاز واحد) لـ {agent}} two{سلّم الوصل {bon} (جهازان) لـ {agent}} few{سلّم الوصل {bon} ({units} أجهزة) لـ {agent}} many{سلّم الوصل {bon} ({units} جهازًا) لـ {agent}} other{سلّم الوصل {bon} ({units} جهاز) لـ {agent}}}'**
  String lShip(String bon, int units, String agent);

  /// No description provided for @lRet.
  ///
  /// In ar, this message translates to:
  /// **'سجّل الإرجاع {p0}: {p1} وصل، {p2} لم يصل'**
  String lRet(String p0, String p1, String p2);

  /// No description provided for @lOk.
  ///
  /// In ar, this message translates to:
  /// **'جرّب {p0}: يشتغل'**
  String lOk(String p0);

  /// No description provided for @lKo.
  ///
  /// In ar, this message translates to:
  /// **'جرّب {p0}: ما زال معطلًا'**
  String lKo(String p0);

  /// No description provided for @lNotify.
  ///
  /// In ar, this message translates to:
  /// **'أبلغ زبون {p0} عبر {p1}'**
  String lNotify(String p0, String p1);

  /// No description provided for @lDeliver.
  ///
  /// In ar, this message translates to:
  /// **'سلّم {p0} لـ {p1}'**
  String lDeliver(String p0, String p1);

  /// No description provided for @lReopen.
  ///
  /// In ar, this message translates to:
  /// **'أعاد فتح {p0}'**
  String lReopen(String p0);

  /// No description provided for @lResend.
  ///
  /// In ar, this message translates to:
  /// **'حدّد {p0} لإعادة الإرسال'**
  String lResend(String p0);

  /// No description provided for @lUcreate.
  ///
  /// In ar, this message translates to:
  /// **'أنشأ حساب {p0}'**
  String lUcreate(String p0);

  /// No description provided for @lUupdate.
  ///
  /// In ar, this message translates to:
  /// **'عدّل حساب {p0}'**
  String lUupdate(String p0);

  /// No description provided for @lUdisable.
  ///
  /// In ar, this message translates to:
  /// **'عطّل حساب {p0}'**
  String lUdisable(String p0);

  /// No description provided for @lUenable.
  ///
  /// In ar, this message translates to:
  /// **'أعاد تفعيل {p0}'**
  String lUenable(String p0);

  /// No description provided for @lUdelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف حساب {p0}'**
  String lUdelete(String p0);

  /// No description provided for @lLogin.
  ///
  /// In ar, this message translates to:
  /// **'سجّل الدخول'**
  String get lLogin;

  /// No description provided for @lCcreate.
  ///
  /// In ar, this message translates to:
  /// **'أضاف الزبون {p0}'**
  String lCcreate(String p0);

  /// No description provided for @lCupdate.
  ///
  /// In ar, this message translates to:
  /// **'عدّل الزبون {p0}'**
  String lCupdate(String p0);

  /// No description provided for @tCedit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الزبون'**
  String get tCedit;

  /// No description provided for @tNew.
  ///
  /// In ar, this message translates to:
  /// **'استلام أجهزة'**
  String get tNew;

  /// No description provided for @cSearch.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن الزبون بالاسم أو رقم الهاتف'**
  String get cSearch;

  /// No description provided for @newClient.
  ///
  /// In ar, this message translates to:
  /// **'زبون جديد'**
  String get newClient;

  /// No description provided for @change.
  ///
  /// In ar, this message translates to:
  /// **'تغيير'**
  String get change;

  /// No description provided for @backSearch.
  ///
  /// In ar, this message translates to:
  /// **'بحث عن زبون موجود'**
  String get backSearch;

  /// No description provided for @prevDev.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لا أجهزة سابقة} one{جهاز سابق واحد} two{جهازان سابقان} few{{count} أجهزة سابقة} many{{count} جهازًا سابقًا} other{{count} جهاز سابق}}'**
  String prevDev(int count);

  /// No description provided for @fName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الكامل'**
  String get fName;

  /// No description provided for @fPhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف'**
  String get fPhone;

  /// No description provided for @fWa.
  ///
  /// In ar, this message translates to:
  /// **'هذا الرقم لديه واتساب'**
  String get fWa;

  /// No description provided for @fWil.
  ///
  /// In ar, this message translates to:
  /// **'الولاية'**
  String get fWil;

  /// No description provided for @fCom.
  ///
  /// In ar, this message translates to:
  /// **'البلدية'**
  String get fCom;

  /// No description provided for @pickCom.
  ///
  /// In ar, this message translates to:
  /// **'— اختر البلدية —'**
  String get pickCom;

  /// No description provided for @dupPh.
  ///
  /// In ar, this message translates to:
  /// **'هذا الرقم لزبون موجود: {p0}'**
  String dupPh(String p0);

  /// No description provided for @useIt.
  ///
  /// In ar, this message translates to:
  /// **'اختره'**
  String get useIt;

  /// No description provided for @lineN.
  ///
  /// In ar, this message translates to:
  /// **'منتج {p0}'**
  String lineN(String p0);

  /// No description provided for @remove.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get remove;

  /// No description provided for @fRef.
  ///
  /// In ar, this message translates to:
  /// **'مرجع المنتج'**
  String get fRef;

  /// No description provided for @fQty.
  ///
  /// In ar, this message translates to:
  /// **'الكمية'**
  String get fQty;

  /// No description provided for @fPhoto.
  ///
  /// In ar, this message translates to:
  /// **'صورة'**
  String get fPhoto;

  /// No description provided for @fFault.
  ///
  /// In ar, this message translates to:
  /// **'وصف العطب'**
  String get fFault;

  /// No description provided for @optional.
  ///
  /// In ar, this message translates to:
  /// **'اختياري'**
  String get optional;

  /// No description provided for @addLine.
  ///
  /// In ar, this message translates to:
  /// **'إضافة منتج آخر'**
  String get addLine;

  /// No description provided for @sumLines.
  ///
  /// In ar, this message translates to:
  /// **'{units} · {refs}'**
  String sumLines(String units, String refs);

  /// No description provided for @auto.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ {p0} · رقم الطلبية تلقائي'**
  String auto(String p0);

  /// No description provided for @recvBy2.
  ///
  /// In ar, this message translates to:
  /// **'يستلمها: {p0}'**
  String recvBy2(String p0);

  /// No description provided for @saveRecv.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الاستلام'**
  String get saveRecv;

  /// No description provided for @errReq.
  ///
  /// In ar, this message translates to:
  /// **'أكمل الحقول المطلوبة'**
  String get errReq;

  /// No description provided for @errClient.
  ///
  /// In ar, this message translates to:
  /// **'اختر الزبون أو أضف زبونًا جديدًا'**
  String get errClient;

  /// No description provided for @tDone.
  ///
  /// In ar, this message translates to:
  /// **'تم التسجيل'**
  String get tDone;

  /// No description provided for @doneH.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل الطلبية'**
  String get doneH;

  /// No description provided for @doneTag.
  ///
  /// In ar, this message translates to:
  /// **'ملصق لكل جهاز بالرقم الخاص به:'**
  String get doneTag;

  /// No description provided for @waReceipt.
  ///
  /// In ar, this message translates to:
  /// **'إرسال الوصل عبر واتساب'**
  String get waReceipt;

  /// No description provided for @newRcp.
  ///
  /// In ar, this message translates to:
  /// **'طلبية جديدة'**
  String get newRcp;

  /// No description provided for @openRcp.
  ///
  /// In ar, this message translates to:
  /// **'فتح الطلبية'**
  String get openRcp;

  /// No description provided for @receiptMsg.
  ///
  /// In ar, this message translates to:
  /// **'السلام عليكم {p0}، استلمنا أجهزتكم للتصليح يوم {p1}. رقم الطلبية: {p2}\n{p3}\nسنتصل بكم عند جاهزيتها.'**
  String receiptMsg(String p0, String p1, String p2, String p3);

  /// No description provided for @sentOk.
  ///
  /// In ar, this message translates to:
  /// **'أُرسلت الرسالة'**
  String get sentOk;

  /// No description provided for @tPick.
  ///
  /// In ar, this message translates to:
  /// **'إرسال إلى SOFICLEF'**
  String get tPick;

  /// No description provided for @st1.
  ///
  /// In ar, this message translates to:
  /// **'الأجهزة'**
  String get st1;

  /// No description provided for @st2.
  ///
  /// In ar, this message translates to:
  /// **'الوصل'**
  String get st2;

  /// No description provided for @st3.
  ///
  /// In ar, this message translates to:
  /// **'المراجعة'**
  String get st3;

  /// No description provided for @pkHelp.
  ///
  /// In ar, this message translates to:
  /// **'حدِّد الأجهزة التي سيأخذها عون SOFICLEF الآن. الضغط على الطلبية يحدد كل أجهزتها.'**
  String get pkHelp;

  /// No description provided for @selAll.
  ///
  /// In ar, this message translates to:
  /// **'تحديد الكل'**
  String get selAll;

  /// No description provided for @selNone.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الكل'**
  String get selNone;

  /// No description provided for @nSel.
  ///
  /// In ar, this message translates to:
  /// **'{p0} محدد'**
  String nSel(String p0);

  /// No description provided for @next.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get next;

  /// No description provided for @prev.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get prev;

  /// No description provided for @fBon.
  ///
  /// In ar, this message translates to:
  /// **'رقم الوصل (N°)'**
  String get fBon;

  /// No description provided for @fDate.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ'**
  String get fDate;

  /// No description provided for @fAgent.
  ///
  /// In ar, this message translates to:
  /// **'عون SOFICLEF'**
  String get fAgent;

  /// No description provided for @newAgent.
  ///
  /// In ar, this message translates to:
  /// **'+ عون جديد'**
  String get newAgent;

  /// No description provided for @fFn.
  ///
  /// In ar, this message translates to:
  /// **'الاسم'**
  String get fFn;

  /// No description provided for @fLn.
  ///
  /// In ar, this message translates to:
  /// **'اللقب'**
  String get fLn;

  /// No description provided for @fAphone.
  ///
  /// In ar, this message translates to:
  /// **'هاتف العون'**
  String get fAphone;

  /// No description provided for @scan.
  ///
  /// In ar, this message translates to:
  /// **'صوّر الوثيقة الورقية'**
  String get scan;

  /// No description provided for @scanOk.
  ///
  /// In ar, this message translates to:
  /// **'أُرفقت صورة الوثيقة'**
  String get scanOk;

  /// No description provided for @errBon.
  ///
  /// In ar, this message translates to:
  /// **'أدخل رقم الوصل'**
  String get errBon;

  /// No description provided for @errDup.
  ///
  /// In ar, this message translates to:
  /// **'هذا الوصل مسجّل من قبل'**
  String get errDup;

  /// No description provided for @errAgent.
  ///
  /// In ar, this message translates to:
  /// **'أكمل بيانات العون'**
  String get errAgent;

  /// No description provided for @errSel.
  ///
  /// In ar, this message translates to:
  /// **'حدِّد جهازًا واحدًا على الأقل'**
  String get errSel;

  /// No description provided for @pkCmp.
  ///
  /// In ar, this message translates to:
  /// **'قارن مع الوصل الورقي قبل التأكيد.'**
  String get pkCmp;

  /// No description provided for @cRef.
  ///
  /// In ar, this message translates to:
  /// **'المرجع'**
  String get cRef;

  /// No description provided for @cQty.
  ///
  /// In ar, this message translates to:
  /// **'الكمية'**
  String get cQty;

  /// No description provided for @total.
  ///
  /// In ar, this message translates to:
  /// **'المجموع'**
  String get total;

  /// No description provided for @confirmShip.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الإرسال'**
  String get confirmShip;

  /// No description provided for @shipOk.
  ///
  /// In ar, this message translates to:
  /// **'سُجِّل الوصل {p0}'**
  String shipOk(String p0);

  /// No description provided for @tShips.
  ///
  /// In ar, this message translates to:
  /// **'وصولات SOFICLEF'**
  String get tShips;

  /// No description provided for @retOf.
  ///
  /// In ar, this message translates to:
  /// **'عاد {p0} من {p1}'**
  String retOf(String p0, String p1);

  /// No description provided for @closed.
  ///
  /// In ar, this message translates to:
  /// **'مكتمل'**
  String get closed;

  /// No description provided for @tShip.
  ///
  /// In ar, this message translates to:
  /// **'الوصل {p0}'**
  String tShip(String p0);

  /// No description provided for @secUnits.
  ///
  /// In ar, this message translates to:
  /// **'الأجهزة في هذا الوصل'**
  String get secUnits;

  /// No description provided for @tRet.
  ///
  /// In ar, this message translates to:
  /// **'استرجاع من SOFICLEF'**
  String get tRet;

  /// No description provided for @rs1.
  ///
  /// In ar, this message translates to:
  /// **'الوثيقة'**
  String get rs1;

  /// No description provided for @rs2.
  ///
  /// In ar, this message translates to:
  /// **'الأجهزة'**
  String get rs2;

  /// No description provided for @rs3.
  ///
  /// In ar, this message translates to:
  /// **'الملخص'**
  String get rs3;

  /// No description provided for @fDoc.
  ///
  /// In ar, this message translates to:
  /// **'رقم الوثيقة (إن وُجد)'**
  String get fDoc;

  /// No description provided for @fBons.
  ///
  /// In ar, this message translates to:
  /// **'الوصولات المعنية'**
  String get fBons;

  /// No description provided for @rtHelp.
  ///
  /// In ar, this message translates to:
  /// **'اختر لكل جهاز الحالة المكتوبة في وثيقة SOFICLEF. الحالة في رأس المجموعة تُطبَّق على كل أجهزة نفس المرجع.'**
  String get rtHelp;

  /// No description provided for @vleg.
  ///
  /// In ar, this message translates to:
  /// **'REPAR مُصلَّح · NO REPAR غير مُصلَّح · H.G خارج الضمان · AVOIR يُرجع للزبون · ÉCHANGE جهاز بديل · NO LIVRE لم يصل'**
  String get vleg;

  /// No description provided for @allOk.
  ///
  /// In ar, this message translates to:
  /// **'الكل REPAR'**
  String get allOk;

  /// No description provided for @iv.
  ///
  /// In ar, this message translates to:
  /// **'التدخل'**
  String get iv;

  /// No description provided for @errBons.
  ///
  /// In ar, this message translates to:
  /// **'اختر وصلًا واحدًا على الأقل'**
  String get errBons;

  /// No description provided for @errUnits.
  ///
  /// In ar, this message translates to:
  /// **'حدِّد حالة جهاز واحد على الأقل'**
  String get errUnits;

  /// No description provided for @sumRest.
  ///
  /// In ar, this message translates to:
  /// **'يبقى عند SOFICLEF (غير مذكور)'**
  String get sumRest;

  /// No description provided for @confirmRet.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الاسترجاع'**
  String get confirmRet;

  /// No description provided for @retOk.
  ///
  /// In ar, this message translates to:
  /// **'سُجِّل الإرجاع {p0}'**
  String retOk(String p0);

  /// No description provided for @tReady.
  ///
  /// In ar, this message translates to:
  /// **'أجهزة للتسليم'**
  String get tReady;

  /// No description provided for @fRep.
  ///
  /// In ar, this message translates to:
  /// **'مُصلَّحة/بديلة'**
  String get fRep;

  /// No description provided for @fNrep.
  ///
  /// In ar, this message translates to:
  /// **'غير مُصلَّحة/H.G'**
  String get fNrep;

  /// No description provided for @fAvoir.
  ///
  /// In ar, this message translates to:
  /// **'أفوار'**
  String get fAvoir;

  /// No description provided for @waiting.
  ///
  /// In ar, this message translates to:
  /// **'ينتظر منذ {p0}'**
  String waiting(String p0);

  /// No description provided for @tNotify.
  ///
  /// In ar, this message translates to:
  /// **'إبلاغ الزبون'**
  String get tNotify;

  /// No description provided for @msgHead.
  ///
  /// In ar, this message translates to:
  /// **'السلام عليكم {p0}، بخصوص الطلبية {p1}:'**
  String msgHead(String p0, String p1);

  /// No description provided for @msgTail.
  ///
  /// In ar, this message translates to:
  /// **'يمكنكم المرور إلى المحل. شكرًا.'**
  String get msgTail;

  /// No description provided for @mwReady.
  ///
  /// In ar, this message translates to:
  /// **'تم تصليحه'**
  String get mwReady;

  /// No description provided for @mwExchange.
  ///
  /// In ar, this message translates to:
  /// **'استُبدل بجهاز جديد'**
  String get mwExchange;

  /// No description provided for @mwNotRepaired.
  ///
  /// In ar, this message translates to:
  /// **'لم يمكن إصلاحه'**
  String get mwNotRepaired;

  /// No description provided for @mwHg.
  ///
  /// In ar, this message translates to:
  /// **'خارج الضمان، نحتاج موافقتكم'**
  String get mwHg;

  /// No description provided for @mwAvoir.
  ///
  /// In ar, this message translates to:
  /// **'عاد من مركز التصليح (AVOIR)، يمكنكم استرجاعه'**
  String get mwAvoir;

  /// No description provided for @openWa.
  ///
  /// In ar, this message translates to:
  /// **'فتح واتساب وإرسال'**
  String get openWa;

  /// No description provided for @byPhone.
  ///
  /// In ar, this message translates to:
  /// **'أُبلغ هاتفيًا'**
  String get byPhone;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @tDeliver.
  ///
  /// In ar, this message translates to:
  /// **'تسليم للزبون'**
  String get tDeliver;

  /// No description provided for @fMode.
  ///
  /// In ar, this message translates to:
  /// **'طريقة التسليم'**
  String get fMode;

  /// No description provided for @fTo.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستلم'**
  String get fTo;

  /// No description provided for @fNote.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة (اختياري)'**
  String get fNote;

  /// No description provided for @confirmDel.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{تأكيد تسليم لا أجهزة} one{تأكيد تسليم جهاز واحد} two{تأكيد تسليم جهازين} few{تأكيد تسليم {count} أجهزة} many{تأكيد تسليم {count} جهازًا} other{تأكيد تسليم {count} جهاز}}'**
  String confirmDel(int count);

  /// No description provided for @delOk.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لم يُسلَّم أي جهاز} one{سُلِّم جهاز واحد} two{سُلِّم جهازان} few{سُلِّم {count} أجهزة} many{سُلِّم {count} جهازًا} other{سُلِّم {count} جهاز}}'**
  String delOk(int count);

  /// No description provided for @tKo.
  ///
  /// In ar, this message translates to:
  /// **'ما زال معطلًا'**
  String get tKo;

  /// No description provided for @koS.
  ///
  /// In ar, this message translates to:
  /// **'سيُحدَّد الجهاز لإعادة الإرسال مع الزيارة القادمة، وتُحفظ الملاحظة في دورته.'**
  String get koS;

  /// No description provided for @fWhat.
  ///
  /// In ar, this message translates to:
  /// **'ما المشكلة؟'**
  String get fWhat;

  /// No description provided for @confirm.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get confirm;

  /// No description provided for @tReopen.
  ///
  /// In ar, this message translates to:
  /// **'الزبون أعاد الجهاز'**
  String get tReopen;

  /// No description provided for @reopenS.
  ///
  /// In ar, this message translates to:
  /// **'يُعاد فتح نفس الملف ويُحدَّد لإعادة الإرسال. يبقى كل ما سبق محفوظًا.'**
  String get reopenS;

  /// No description provided for @fReason.
  ///
  /// In ar, this message translates to:
  /// **'السبب'**
  String get fReason;

  /// No description provided for @okSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم الحفظ'**
  String get okSaved;

  /// No description provided for @tAlerts.
  ///
  /// In ar, this message translates to:
  /// **'يتطلب متابعة'**
  String get tAlerts;

  /// No description provided for @alMissing.
  ///
  /// In ar, this message translates to:
  /// **'NO LIVRE — طالب بها'**
  String get alMissing;

  /// No description provided for @alResend.
  ///
  /// In ar, this message translates to:
  /// **'تُعاد مع الزيارة القادمة'**
  String get alResend;

  /// No description provided for @alHg.
  ///
  /// In ar, this message translates to:
  /// **'خارج الضمان — في انتظار قرار الزبون'**
  String get alHg;

  /// No description provided for @alLate.
  ///
  /// In ar, this message translates to:
  /// **'عند SOFICLEF منذ أكثر من 14 يومًا'**
  String get alLate;

  /// No description provided for @alUnc.
  ///
  /// In ar, this message translates to:
  /// **'للتسليم منذ أكثر من 7 أيام'**
  String get alUnc;

  /// No description provided for @alNone.
  ///
  /// In ar, this message translates to:
  /// **'لا شيء يتطلب المتابعة'**
  String get alNone;

  /// No description provided for @tJournal.
  ///
  /// In ar, this message translates to:
  /// **'سجل النشاطات'**
  String get tJournal;

  /// No description provided for @allUsers.
  ///
  /// In ar, this message translates to:
  /// **'الجميع'**
  String get allUsers;

  /// No description provided for @tUsers.
  ///
  /// In ar, this message translates to:
  /// **'حسابات المستخدمين'**
  String get tUsers;

  /// No description provided for @rAdmin.
  ///
  /// In ar, this message translates to:
  /// **'مدير'**
  String get rAdmin;

  /// No description provided for @rAgent.
  ///
  /// In ar, this message translates to:
  /// **'عون تجاري'**
  String get rAgent;

  /// No description provided for @active.
  ///
  /// In ar, this message translates to:
  /// **'نشط'**
  String get active;

  /// No description provided for @disabled.
  ///
  /// In ar, this message translates to:
  /// **'معطّل'**
  String get disabled;

  /// No description provided for @you.
  ///
  /// In ar, this message translates to:
  /// **'أنت'**
  String get you;

  /// No description provided for @adminOnly.
  ///
  /// In ar, this message translates to:
  /// **'هذه الشاشة للمدير فقط'**
  String get adminOnly;

  /// No description provided for @tUnew.
  ///
  /// In ar, this message translates to:
  /// **'حساب جديد'**
  String get tUnew;

  /// No description provided for @tUedit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الحساب'**
  String get tUedit;

  /// No description provided for @fUser.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم'**
  String get fUser;

  /// No description provided for @fRole.
  ///
  /// In ar, this message translates to:
  /// **'الدور'**
  String get fRole;

  /// No description provided for @fPw.
  ///
  /// In ar, this message translates to:
  /// **'كلمة سر مؤقتة'**
  String get fPw;

  /// No description provided for @save.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get save;

  /// No description provided for @uDisable.
  ///
  /// In ar, this message translates to:
  /// **'تعطيل الحساب'**
  String get uDisable;

  /// No description provided for @uEnable.
  ///
  /// In ar, this message translates to:
  /// **'إعادة التفعيل'**
  String get uEnable;

  /// No description provided for @uDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف الحساب'**
  String get uDelete;

  /// No description provided for @delS.
  ///
  /// In ar, this message translates to:
  /// **'لن يستطيع {p0} الدخول، وسيختفي من القائمة. عملياته السابقة تبقى في السجل باسمه.'**
  String delS(String p0);

  /// No description provided for @errUn.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم مستعمل'**
  String get errUn;

  /// No description provided for @mShips.
  ///
  /// In ar, this message translates to:
  /// **'وصولات SOFICLEF'**
  String get mShips;

  /// No description provided for @mClients.
  ///
  /// In ar, this message translates to:
  /// **'الزبائن'**
  String get mClients;

  /// No description provided for @mLang.
  ///
  /// In ar, this message translates to:
  /// **'اللغة · Langue'**
  String get mLang;

  /// No description provided for @mLogout.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get mLogout;

  /// No description provided for @cSearch2.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالاسم أو الهاتف أو البلدية'**
  String get cSearch2;

  /// No description provided for @loginS.
  ///
  /// In ar, this message translates to:
  /// **'متابعة تصليح الأجهزة'**
  String get loginS;

  /// No description provided for @fPass.
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر'**
  String get fPass;

  /// No description provided for @login.
  ///
  /// In ar, this message translates to:
  /// **'دخول'**
  String get login;

  /// No description provided for @quick.
  ///
  /// In ar, this message translates to:
  /// **'دخول تجريبي سريع'**
  String get quick;

  /// No description provided for @toastCall.
  ///
  /// In ar, this message translates to:
  /// **'سيفتح تطبيق الهاتف: {p0}'**
  String toastCall(String p0);

  /// No description provided for @app.
  ///
  /// In ar, this message translates to:
  /// **'S.A.V'**
  String get app;

  /// No description provided for @wilaya16.
  ///
  /// In ar, this message translates to:
  /// **'الجزائر'**
  String get wilaya16;

  /// No description provided for @wilaya35.
  ///
  /// In ar, this message translates to:
  /// **'بومرداس'**
  String get wilaya35;

  /// No description provided for @accountDisabled.
  ///
  /// In ar, this message translates to:
  /// **'هذا الحساب معطَّل'**
  String get accountDisabled;

  /// No description provided for @errNetwork.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اتصال بالإنترنت'**
  String get errNetwork;

  /// No description provided for @errStale.
  ///
  /// In ar, this message translates to:
  /// **'تغيّرت الحالة، حدِّث الصفحة'**
  String get errStale;

  /// No description provided for @errGeneric.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ، حاول مجددًا'**
  String get errGeneric;

  /// No description provided for @stCancelled.
  ///
  /// In ar, this message translates to:
  /// **'ملغى'**
  String get stCancelled;

  /// No description provided for @nRefs.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لا مراجع} one{مرجع واحد} two{مرجعان} few{{count} مراجع} many{{count} مرجعًا} other{{count} مرجع}}'**
  String nRefs(int count);

  /// No description provided for @agoDays.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{اليوم} one{منذ يوم} two{منذ يومين} few{منذ {count} أيام} many{منذ {count} يومًا} other{منذ {count} يوم}}'**
  String agoDays(int count);

  /// No description provided for @retry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get retry;

  /// No description provided for @photoCamera.
  ///
  /// In ar, this message translates to:
  /// **'الكاميرا'**
  String get photoCamera;

  /// No description provided for @photoGallery.
  ///
  /// In ar, this message translates to:
  /// **'المعرض'**
  String get photoGallery;

  /// No description provided for @photoRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة الصورة'**
  String get photoRemove;

  /// No description provided for @doneBtn.
  ///
  /// In ar, this message translates to:
  /// **'تم'**
  String get doneBtn;

  /// No description provided for @leaveSend.
  ///
  /// In ar, this message translates to:
  /// **'مغادرة الإرسال؟'**
  String get leaveSend;

  /// No description provided for @leaveRet.
  ///
  /// In ar, this message translates to:
  /// **'مغادرة الاسترجاع؟'**
  String get leaveRet;

  /// No description provided for @leaveLost.
  ///
  /// In ar, this message translates to:
  /// **'ستُفقد البيانات التي أدخلتها.'**
  String get leaveLost;

  /// No description provided for @leaveQuit.
  ///
  /// In ar, this message translates to:
  /// **'مغادرة'**
  String get leaveQuit;

  /// No description provided for @leaveStay.
  ///
  /// In ar, this message translates to:
  /// **'متابعة التعبئة'**
  String get leaveStay;

  /// No description provided for @errStaleList.
  ///
  /// In ar, this message translates to:
  /// **'تغيّرت حالة بعض الأجهزة، حُدّثت القائمة. راجعها قبل التأكيد.'**
  String get errStaleList;

  /// No description provided for @pkSel.
  ///
  /// In ar, this message translates to:
  /// **'{selected} من {total} محدد'**
  String pkSel(int selected, int total);

  /// No description provided for @errFuture.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ لا يمكن أن يكون في المستقبل'**
  String get errFuture;

  /// No description provided for @pkEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أجهزة تنتظر الإرسال.'**
  String get pkEmpty;

  /// No description provided for @shipNotFound.
  ///
  /// In ar, this message translates to:
  /// **'الوصل غير موجود'**
  String get shipNotFound;

  /// No description provided for @sumReceived.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لم يصل أي جهاز} one{وصل جهاز واحد} two{وصل جهازان} few{وصل {count} أجهزة} many{وصل {count} جهازًا} other{وصل {count} جهاز}}'**
  String sumReceived(int count);

  /// No description provided for @sumMissing.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لا جهاز ناقص} one{لم يصل جهاز واحد} two{لم يصل جهازان} few{لم يصل {count} أجهزة} many{لم يصل {count} جهازًا} other{لم يصل {count} جهاز}}'**
  String sumMissing(int count);

  /// No description provided for @retSum.
  ///
  /// In ar, this message translates to:
  /// **'{received}، {missing}'**
  String retSum(String received, String missing);

  /// No description provided for @untouchedN.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{كل الأجهزة لها حالة} one{جهاز واحد بلا حالة: يبقى عند SOFICLEF دون تغيير} two{جهازان بلا حالة: يبقيان عند SOFICLEF دون تغيير} few{{count} أجهزة بلا حالة: تبقى عند SOFICLEF دون تغيير} many{{count} جهازًا بلا حالة: تبقى عند SOFICLEF دون تغيير} other{{count} جهاز بلا حالة: تبقى عند SOFICLEF دون تغيير}}'**
  String untouchedN(int count);

  /// No description provided for @unmatchedTitle.
  ///
  /// In ar, this message translates to:
  /// **'مكتوب في الوثيقة ولا يقابله أي ملف'**
  String get unmatchedTitle;

  /// No description provided for @unmatchedAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة سطر'**
  String get unmatchedAdd;

  /// No description provided for @unmatchedWarn.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لا توجد أسطر دون ملف} one{سطر واحد في الوثيقة لا يقابله أي ملف، سيُحفظ مع تحذير.} two{سطران في الوثيقة لا يقابلهما أي ملف، سيُحفظان مع تحذير.} few{{count} أسطر في الوثيقة لا يقابلها أي ملف، ستُحفظ مع تحذير.} many{{count} سطرًا في الوثيقة لا يقابلها أي ملف، ستُحفظ مع تحذير.} other{{count} سطر في الوثيقة لا يقابلها أي ملف، ستُحفظ مع تحذير.}}'**
  String unmatchedWarn(int count);

  /// No description provided for @pwMin.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لا خانات على الأقل} one{خانة واحدة على الأقل} two{خانتان على الأقل} few{{count} خانات على الأقل} many{{count} خانة على الأقل} other{{count} خانة على الأقل}}'**
  String pwMin(int count);

  /// No description provided for @errUserFormat.
  ///
  /// In ar, this message translates to:
  /// **'من 3 إلى 20 حرفًا: a-z و 0-9 و . _ -'**
  String get errUserFormat;

  /// No description provided for @errUserBad.
  ///
  /// In ar, this message translates to:
  /// **'اسم مستخدم غير صالح'**
  String get errUserBad;

  /// No description provided for @errSelfAction.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكنك تعديل حسابك بهذه الطريقة'**
  String get errSelfAction;

  /// No description provided for @ufSelfNote.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكنك تغيير دورك أو تعطيل حسابك أو حذفه.'**
  String get ufSelfNote;

  /// No description provided for @ufHandoverNote.
  ///
  /// In ar, this message translates to:
  /// **'سلّم كلمة السر هذه للعون. يمكنه تغييرها بعد الدخول.'**
  String get ufHandoverNote;

  /// No description provided for @ufNoResetNote.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن للمدير إعادة تعيين كلمة السر. إذا نُسيت، عطّل الحساب وأنشئ حسابًا جديدًا، أو يغيّرها صاحبها بنفسه بعد الدخول.'**
  String get ufNoResetNote;

  /// No description provided for @custReceptions.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لا طلبيات} one{طلبية واحدة} two{طلبيتان} few{{count} طلبيات} many{{count} طلبية} other{{count} طلبية}}'**
  String custReceptions(int count);

  /// No description provided for @rcpWord.
  ///
  /// In ar, this message translates to:
  /// **'الطلبية'**
  String get rcpWord;

  /// No description provided for @listCapped.
  ///
  /// In ar, this message translates to:
  /// **'عرضنا أحدث {limit} نتيجة. دقّق البحث لتجد الباقي.'**
  String listCapped(int limit);

  /// No description provided for @aCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء: الزبون استرجع جهازه'**
  String get aCancel;

  /// No description provided for @tCancelFile.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الملف'**
  String get tCancelFile;

  /// No description provided for @cancelS.
  ///
  /// In ar, this message translates to:
  /// **'الزبون استرجع جهازه قبل إرساله. يبقى الملف في الأرشيف ولا يُحذف.'**
  String get cancelS;

  /// No description provided for @bCancelled.
  ///
  /// In ar, this message translates to:
  /// **'أُلغي الملف: استرجعه الزبون قبل الإرسال.'**
  String get bCancelled;

  /// No description provided for @resendS.
  ///
  /// In ar, this message translates to:
  /// **'يوافق الزبون على إعادة إرسال الجهاز. سيُحدَّد تلقائيًا في الإرسال القادم.'**
  String get resendS;

  /// No description provided for @rcpTagHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب كل رقم على ملصق الجهاز المطابق له.'**
  String get rcpTagHint;

  /// No description provided for @faultNoStart.
  ///
  /// In ar, this message translates to:
  /// **'لا يشتغل'**
  String get faultNoStart;

  /// No description provided for @faultBattery.
  ///
  /// In ar, this message translates to:
  /// **'البطارية'**
  String get faultBattery;

  /// No description provided for @faultMechanism.
  ///
  /// In ar, this message translates to:
  /// **'الميكانيزم'**
  String get faultMechanism;

  /// No description provided for @faultBoard.
  ///
  /// In ar, this message translates to:
  /// **'بطاقة إلكترونية'**
  String get faultBoard;

  /// No description provided for @faultCharger.
  ///
  /// In ar, this message translates to:
  /// **'الشاحن'**
  String get faultCharger;

  /// No description provided for @lNeutral.
  ///
  /// In ar, this message translates to:
  /// **'عملية على {label}'**
  String lNeutral(String label);

  /// No description provided for @lCancel.
  ///
  /// In ar, this message translates to:
  /// **'ألغى {label}'**
  String lCancel(String label);

  /// No description provided for @eCancel.
  ///
  /// In ar, this message translates to:
  /// **'ألغى الملف'**
  String get eCancel;

  /// No description provided for @lUpdate.
  ///
  /// In ar, this message translates to:
  /// **'عدّل {label}'**
  String lUpdate(String label);

  /// No description provided for @errLogin.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم أو كلمة السر غير صحيحة'**
  String get errLogin;

  /// No description provided for @logoutAsk.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد تسجيل الخروج؟'**
  String get logoutAsk;

  /// No description provided for @rsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعادة الإرسال إلى SOFICLEF؟'**
  String get rsTitle;

  /// No description provided for @rsSub.
  ///
  /// In ar, this message translates to:
  /// **'الجهاز لم يُصلَح. أعد إرساله الآن بوصل جديد، أو لاحقًا من بطاقته.'**
  String get rsSub;

  /// No description provided for @rsNewBon.
  ///
  /// In ar, this message translates to:
  /// **'رقم الوصل الجديد (N°)'**
  String get rsNewBon;

  /// No description provided for @rsLater.
  ///
  /// In ar, this message translates to:
  /// **'لاحقًا'**
  String get rsLater;

  /// No description provided for @rsTag.
  ///
  /// In ar, this message translates to:
  /// **'يُعاد إلى SOFICLEF'**
  String get rsTag;

  /// No description provided for @rsMixed.
  ///
  /// In ar, this message translates to:
  /// **'وصولات مختلفة'**
  String get rsMixed;

  /// No description provided for @rsRemove.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء إعادة الإرسال'**
  String get rsRemove;

  /// No description provided for @errBonSame.
  ///
  /// In ar, this message translates to:
  /// **'هذا الوصل ضمن هذا الإرجاع: أدخل رقمًا جديدًا'**
  String get errBonSame;

  /// No description provided for @errDupBon.
  ///
  /// In ar, this message translates to:
  /// **'الوصل {bon} مسجّل من قبل: غيّر رقم إعادة الإرسال'**
  String errDupBon(String bon);

  /// No description provided for @rsFail.
  ///
  /// In ar, this message translates to:
  /// **'سُجِّل الإرجاع، لكن فشلت إعادة الإرسال (وصل {bon}). أعد الإرسال من «إرسال إلى SOFICLEF».'**
  String rsFail(String bon);

  /// No description provided for @sumResent.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لا جهاز أُعيد إرساله} one{أُعيد إرسال جهاز واحد} two{أُعيد إرسال جهازين} few{أُعيد إرسال {count} أجهزة} many{أُعيد إرسال {count} جهازًا} other{أُعيد إرسال {count} جهاز}}'**
  String sumResent(int count);

  /// No description provided for @showCopies.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, other{عرض الأجهزة ({count})}}'**
  String showCopies(int count);

  /// No description provided for @hideCopies.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء الأجهزة'**
  String get hideCopies;

  /// No description provided for @rtSearch.
  ///
  /// In ar, this message translates to:
  /// **'ابحث: رقم، اسم، هاتف، مرجع، وصل، عطل'**
  String get rtSearch;

  /// No description provided for @durDays.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{أقل من يوم} one{يوم} two{يومين} few{{count} أيام} many{{count} يومًا} other{{count} يوم}}'**
  String durDays(int count);

  /// No description provided for @jrAllActions.
  ///
  /// In ar, this message translates to:
  /// **'كل العمليات'**
  String get jrAllActions;

  /// No description provided for @jrgReception.
  ///
  /// In ar, this message translates to:
  /// **'الاستلام'**
  String get jrgReception;

  /// No description provided for @jrgSoficlef.
  ///
  /// In ar, this message translates to:
  /// **'SOFICLEF'**
  String get jrgSoficlef;

  /// No description provided for @jrgShop.
  ///
  /// In ar, this message translates to:
  /// **'الفحص وإعادة الإرسال'**
  String get jrgShop;

  /// No description provided for @jrgHandover.
  ///
  /// In ar, this message translates to:
  /// **'الإبلاغ والتسليم'**
  String get jrgHandover;

  /// No description provided for @jrgAccounts.
  ///
  /// In ar, this message translates to:
  /// **'الحسابات'**
  String get jrgAccounts;

  /// No description provided for @jrAllDates.
  ///
  /// In ar, this message translates to:
  /// **'كل التواريخ'**
  String get jrAllDates;

  /// No description provided for @jrToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get jrToday;

  /// No description provided for @jr7.
  ///
  /// In ar, this message translates to:
  /// **'آخر 7 أيام'**
  String get jr7;

  /// No description provided for @jr30.
  ///
  /// In ar, this message translates to:
  /// **'آخر 30 يومًا'**
  String get jr30;

  /// No description provided for @jrPick.
  ///
  /// In ar, this message translates to:
  /// **'اختيار فترة'**
  String get jrPick;

  /// No description provided for @jrMore.
  ///
  /// In ar, this message translates to:
  /// **'عرض المزيد'**
  String get jrMore;

  /// No description provided for @offBanner.
  ///
  /// In ar, this message translates to:
  /// **'بدون اتصال. تُحفظ عملياتك على الهاتف وتُرسل عند عودة الاتصال.'**
  String get offBanner;

  /// No description provided for @offPending.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لا عملية في انتظار الإرسال} one{عملية واحدة في انتظار الإرسال} two{عمليتان في انتظار الإرسال} few{{count} عمليات في انتظار الإرسال} many{{count} عملية في انتظار الإرسال} other{{count} عملية في انتظار الإرسال}}'**
  String offPending(int count);

  /// No description provided for @offSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظ على الهاتف، يُرسل عند عودة الاتصال'**
  String get offSaved;

  /// No description provided for @offRefused.
  ///
  /// In ar, this message translates to:
  /// **'رُفضت عملية سُجِّلت بدون اتصال: تغيّرت حالة الجهاز في الأثناء. راجِع الملف.'**
  String get offRefused;

  /// No description provided for @hdDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف نهائي'**
  String get hdDelete;

  /// No description provided for @hdWarnTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف نهائي؟'**
  String get hdWarnTitle;

  /// No description provided for @hdWarn.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن التراجع عن هذا الحذف. يبقى في السجل سطر يذكر من حذف ماذا ومتى.'**
  String get hdWarn;

  /// No description provided for @hdTicket.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف ملف الجهاز {name} وصوره، ويُزال من طلبيته ومن وصولاته.'**
  String hdTicket(String name);

  /// No description provided for @hdReception.
  ///
  /// In ar, this message translates to:
  /// **'ستُحذف الطلبية {name} وكل أجهزتها وصورها، وتُزال من وصولاتها.'**
  String hdReception(String name);

  /// No description provided for @hdCustomer.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف الزبون {name} وكل طلبياته وأجهزتها وصورها.'**
  String hdCustomer(String name);

  /// No description provided for @hdPhoto.
  ///
  /// In ar, this message translates to:
  /// **'ستُحذف هذه الصورة من الملف {name}.'**
  String hdPhoto(String name);

  /// No description provided for @hdUser.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف حساب {name}. تبقى عملياته في السجل باسمه، ولا يمكن إعادة استعمال اسم المستخدم نفسه.'**
  String hdUser(String name);

  /// No description provided for @hdAgent.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف العون {name} من القائمة. الوصولات القديمة تحتفظ باسمه.'**
  String hdAgent(String name);

  /// No description provided for @hdRef.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف المرجع {name} من الاقتراحات. الأجهزة المسجلة تحتفظ به.'**
  String hdRef(String name);

  /// No description provided for @hdShipment.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف الوصل {name} وصورته. تحتفظ الأجهزة بدوراتها.'**
  String hdShipment(String name);

  /// No description provided for @hdReturn.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف مستند الإرجاع {name} وصوره. حالات الأجهزة لا تتغير.'**
  String hdReturn(String name);

  /// No description provided for @hdBonBusy.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن حذف وصل ما زالت أجهزته عند SOFICLEF. سجّل استرجاعها أولًا.'**
  String get hdBonBusy;

  /// No description provided for @hdDone.
  ///
  /// In ar, this message translates to:
  /// **'حُذف نهائيًا'**
  String get hdDone;

  /// No description provided for @hdLog.
  ///
  /// In ar, this message translates to:
  /// **'حذف نهائيًا {name}'**
  String hdLog(String name);

  /// No description provided for @tAgents.
  ///
  /// In ar, this message translates to:
  /// **'أعوان SOFICLEF'**
  String get tAgents;

  /// No description provided for @tRefs.
  ///
  /// In ar, this message translates to:
  /// **'مراجع المنتجات'**
  String get tRefs;

  /// No description provided for @secReturns.
  ///
  /// In ar, this message translates to:
  /// **'مستندات الإرجاع'**
  String get secReturns;

  /// No description provided for @refUses.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لم يُستعمل} one{استُعمل مرة} two{استُعمل مرتين} few{استُعمل {count} مرات} many{استُعمل {count} مرة} other{استُعمل {count} مرة}}'**
  String refUses(int count);

  /// No description provided for @searchHint.
  ///
  /// In ar, this message translates to:
  /// **'بحث'**
  String get searchHint;

  /// No description provided for @searchAgent.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالاسم أو الهاتف'**
  String get searchAgent;

  /// No description provided for @searchRef.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن مرجع'**
  String get searchRef;

  /// No description provided for @searchCommune.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن البلدية بالعربية أو الفرنسية'**
  String get searchCommune;

  /// No description provided for @searchBon.
  ///
  /// In ar, this message translates to:
  /// **'ابحث برقم الوصل أو اسم العون'**
  String get searchBon;

  /// No description provided for @searchUser.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالاسم أو اسم المستخدم أو الهاتف'**
  String get searchUser;

  /// No description provided for @searchJournal.
  ///
  /// In ar, this message translates to:
  /// **'ابحث: اسم، رقم، زبون'**
  String get searchJournal;

  /// No description provided for @openFile.
  ///
  /// In ar, this message translates to:
  /// **'فتح الملف كاملًا'**
  String get openFile;

  /// No description provided for @seeDetails.
  ///
  /// In ar, this message translates to:
  /// **'عرض التفاصيل'**
  String get seeDetails;

  /// No description provided for @noPhotos.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد صور'**
  String get noPhotos;

  /// No description provided for @comAll.
  ///
  /// In ar, this message translates to:
  /// **'كل البلديات'**
  String get comAll;

  /// No description provided for @comsN.
  ///
  /// In ar, this message translates to:
  /// **'{p0} بلديات'**
  String comsN(String p0);

  /// No description provided for @comApply.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق'**
  String get comApply;

  /// No description provided for @comClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get comClear;

  /// No description provided for @printList.
  ///
  /// In ar, this message translates to:
  /// **'طباعة PDF'**
  String get printList;

  /// No description provided for @pdfReadyTitle.
  ///
  /// In ar, this message translates to:
  /// **'قائمة الأجهزة للتسليم'**
  String get pdfReadyTitle;

  /// No description provided for @pdfOrder.
  ///
  /// In ar, this message translates to:
  /// **'الطلبية'**
  String get pdfOrder;

  /// No description provided for @pdfStatus.
  ///
  /// In ar, this message translates to:
  /// **'الحالة'**
  String get pdfStatus;

  /// No description provided for @pdfWait.
  ///
  /// In ar, this message translates to:
  /// **'الانتظار'**
  String get pdfWait;

  /// No description provided for @pdfTotal.
  ///
  /// In ar, this message translates to:
  /// **'الأجهزة: {p0} · الزبائن: {p1}'**
  String pdfTotal(String p0, String p1);

  /// No description provided for @pdfPrinted.
  ///
  /// In ar, this message translates to:
  /// **'طُبعت في'**
  String get pdfPrinted;

  /// No description provided for @mAccount.
  ///
  /// In ar, this message translates to:
  /// **'حسابي'**
  String get mAccount;

  /// No description provided for @accUsername.
  ///
  /// In ar, this message translates to:
  /// **'تغيير اسم المستخدم'**
  String get accUsername;

  /// No description provided for @accPassword.
  ///
  /// In ar, this message translates to:
  /// **'تغيير كلمة السر'**
  String get accPassword;

  /// No description provided for @fNewUser.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم الجديد'**
  String get fNewUser;

  /// No description provided for @fCurPw.
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر الحالية'**
  String get fCurPw;

  /// No description provided for @fNewPw.
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر الجديدة'**
  String get fNewPw;

  /// No description provided for @fNewPw2.
  ///
  /// In ar, this message translates to:
  /// **'أعد كتابة كلمة السر الجديدة'**
  String get fNewPw2;

  /// No description provided for @errCurPw.
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر الحالية غير صحيحة'**
  String get errCurPw;

  /// No description provided for @errPwMatch.
  ///
  /// In ar, this message translates to:
  /// **'كلمتا السر غير متطابقتين'**
  String get errPwMatch;

  /// No description provided for @errNoChange.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد أي تغيير'**
  String get errNoChange;

  /// No description provided for @accUserNote.
  ///
  /// In ar, this message translates to:
  /// **'ستستعمل اسم المستخدم الجديد عند الدخول القادم. الاسم القديم لن يعمل بعد الآن.'**
  String get accUserNote;

  /// No description provided for @accUserDone.
  ///
  /// In ar, this message translates to:
  /// **'تم تغيير اسم المستخدم'**
  String get accUserDone;

  /// No description provided for @accPwDone.
  ///
  /// In ar, this message translates to:
  /// **'تم تغيير كلمة السر'**
  String get accPwDone;

  /// No description provided for @aeMenu.
  ///
  /// In ar, this message translates to:
  /// **'تصحيح (المدير)'**
  String get aeMenu;

  /// No description provided for @aeDevice.
  ///
  /// In ar, this message translates to:
  /// **'تعديل معلومات الجهاز'**
  String get aeDevice;

  /// No description provided for @aeStatus.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الحالة'**
  String get aeStatus;

  /// No description provided for @aeBon.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الوصل'**
  String get aeBon;

  /// No description provided for @aeBonAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة أجهزة إلى الوصل'**
  String get aeBonAdd;

  /// No description provided for @aeBonAddN.
  ///
  /// In ar, this message translates to:
  /// **'إضافة ({n})'**
  String aeBonAddN(String n);

  /// No description provided for @aeBonAddNone.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أجهزة تنتظر الإرسال'**
  String get aeBonAddNone;

  /// No description provided for @aeBonRemove.
  ///
  /// In ar, this message translates to:
  /// **'إخراج من الوصل'**
  String get aeBonRemove;

  /// No description provided for @aeBonRemoveAsk.
  ///
  /// In ar, this message translates to:
  /// **'إخراج {number} من هذا الوصل؟ يعود الجهاز كأنه لم يُرسَل معه.'**
  String aeBonRemoveAsk(String number);

  /// No description provided for @aeReturn.
  ///
  /// In ar, this message translates to:
  /// **'تعديل وثيقة الإرجاع'**
  String get aeReturn;

  /// No description provided for @aeVerdict.
  ///
  /// In ar, this message translates to:
  /// **'تصحيح القرار'**
  String get aeVerdict;

  /// No description provided for @aeAddPhoto.
  ///
  /// In ar, this message translates to:
  /// **'إضافة صورة'**
  String get aeAddPhoto;

  /// No description provided for @aeStatusWarn.
  ///
  /// In ar, this message translates to:
  /// **'هذا التغيير يتجاوز المسار العادي للجهاز. يُسجَّل في السجل مع السبب.'**
  String get aeStatusWarn;

  /// No description provided for @aeVerdictNote.
  ///
  /// In ar, this message translates to:
  /// **'ما دام الجهاز في مكانه، حالته تتبع القرار الجديد.'**
  String get aeVerdictNote;

  /// No description provided for @aeReasonReq.
  ///
  /// In ar, this message translates to:
  /// **'اكتب السبب'**
  String get aeReasonReq;

  /// No description provided for @aeRefReq.
  ///
  /// In ar, this message translates to:
  /// **'اكتب المرجع'**
  String get aeRefReq;

  /// No description provided for @aeDone.
  ///
  /// In ar, this message translates to:
  /// **'تم التصحيح'**
  String get aeDone;

  /// No description provided for @aeErrNoBon.
  ///
  /// In ar, this message translates to:
  /// **'هذا الجهاز لم يخرج في أي وصل: أضفه إلى وصل'**
  String get aeErrNoBon;

  /// No description provided for @aeErrReturned.
  ///
  /// In ar, this message translates to:
  /// **'لهذا الجهاز قرار في هذا الوصل: صحّح الإرجاع أولًا'**
  String get aeErrReturned;

  /// No description provided for @aeErrLastUnit.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن ترك الوصل فارغًا: احذف الوصل'**
  String get aeErrLastUnit;

  /// No description provided for @aeErrSuperseded.
  ///
  /// In ar, this message translates to:
  /// **'وثيقة إرجاع أحدث تخص هذا الجهاز: صحّحها هي'**
  String get aeErrSuperseded;

  /// No description provided for @aeErrMovedOn.
  ///
  /// In ar, this message translates to:
  /// **'الجهاز تجاوز هذه المرحلة: لا يمكن تغيير NO LIVRE'**
  String get aeErrMovedOn;

  /// No description provided for @jrgEdits.
  ///
  /// In ar, this message translates to:
  /// **'تصحيحات المدير'**
  String get jrgEdits;

  /// No description provided for @lEditDevice.
  ///
  /// In ar, this message translates to:
  /// **'صحّح معلومات {label}'**
  String lEditDevice(String label);

  /// No description provided for @lEditStatus.
  ///
  /// In ar, this message translates to:
  /// **'غيّر حالة {label}: {from} ← {to}'**
  String lEditStatus(String label, String from, String to);

  /// No description provided for @lEditBon.
  ///
  /// In ar, this message translates to:
  /// **'صحّح الوصل {label}'**
  String lEditBon(String label);

  /// No description provided for @lEditBonAdd.
  ///
  /// In ar, this message translates to:
  /// **'أضاف أجهزة ({n}) إلى الوصل {label}'**
  String lEditBonAdd(String n, String label);

  /// No description provided for @lEditBonRemove.
  ///
  /// In ar, this message translates to:
  /// **'أخرج أجهزة ({n}) من الوصل {label}'**
  String lEditBonRemove(String n, String label);

  /// No description provided for @lEditReturn.
  ///
  /// In ar, this message translates to:
  /// **'صحّح الإرجاع {label}'**
  String lEditReturn(String label);

  /// No description provided for @lEditVerdict.
  ///
  /// In ar, this message translates to:
  /// **'صحّح قرار {label}: {from} ← {to}'**
  String lEditVerdict(String label, String from, String to);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
