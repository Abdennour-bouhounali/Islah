// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get stReceived => 'Reçu';

  @override
  String get stAtSoficlef => 'Chez SOFICLEF';

  @override
  String get stMissing => 'Non livré';

  @override
  String get stReady => 'Prêt';

  @override
  String get stExchange => 'Échangé';

  @override
  String get stNotRepaired => 'Non réparé';

  @override
  String get stHg => 'Hors garantie';

  @override
  String get stAvoir => 'Avoir';

  @override
  String get stToResend => 'À renvoyer';

  @override
  String get stDelivered => 'Remis';

  @override
  String get fAll => 'Tous';

  @override
  String get navHome => 'Accueil';

  @override
  String get navTickets => 'Appareils';

  @override
  String get navReady => 'À remettre';

  @override
  String get navMore => 'Plus';

  @override
  String get hello => 'Bonjour,';

  @override
  String get qaNew => 'Nouvelle réception';

  @override
  String get qaNewS => 'd’un client';

  @override
  String get qaPick => 'Envoi SOFICLEF';

  @override
  String qaPickS(String p0) {
    return '$p0 à envoyer';
  }

  @override
  String get qaRet => 'Retour SOFICLEF';

  @override
  String qaRetS(String p0) {
    return '$p0 chez SOFICLEF';
  }

  @override
  String get qaReady => 'Remise au client';

  @override
  String qaReadyS(String p0) {
    return '$p0 en attente';
  }

  @override
  String get where => 'Où sont les appareils';

  @override
  String get ppReceived => 'À envoyer';

  @override
  String get ppAt => 'Chez SOFICLEF';

  @override
  String get ppHand => 'À remettre';

  @override
  String get ppDeliv => 'Remis';

  @override
  String get attn => 'À traiter';

  @override
  String get attnS => 'Non livrés · H.G · renvois · retards';

  @override
  String get recent => 'Activité récente';

  @override
  String get seeAll => 'Tout voir';

  @override
  String get search => 'N°, nom, tél., référence';

  @override
  String get none => 'Aucun résultat';

  @override
  String cycleN(String p0) {
    return 'Cycle $p0';
  }

  @override
  String get vUnits => 'Par appareil';

  @override
  String get vRcps => 'Par réception';

  @override
  String nUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count appareils',
      one: '$count appareil',
      zero: 'aucun appareil',
    );
    return '$_temp0';
  }

  @override
  String bReceived(String p0) {
    return 'En magasin, reçu $p0. Partira à la prochaine visite SOFICLEF.';
  }

  @override
  String bAt(String p0, String p1, String p2) {
    return 'Parti avec le bon $p0 le $p1, remis à $p2.';
  }

  @override
  String bMissing(String p0) {
    return 'Marqué NO LIVRE dans le retour $p0. À réclamer à SOFICLEF.';
  }

  @override
  String bReady(String p0) {
    return 'Revenu réparé (REPAR) le $p0. À tester avant de prévenir le client.';
  }

  @override
  String get bReadyOk => 'Testé, fonctionne. Prévenir puis remettre.';

  @override
  String bExchange(String p0) {
    return 'Échangé par SOFICLEF (ÉCHANGE) le $p0. Prévenir et remettre l’appareil neuf.';
  }

  @override
  String bNotRepaired(String p0) {
    return 'Revenu non réparé (NO REPAR) le $p0. À rendre en l’état ou à renvoyer.';
  }

  @override
  String bHg(String p0) {
    return 'Refusé hors garantie (H.G) le $p0. Appeler le client : le reprendre ou accepter une réparation payante.';
  }

  @override
  String bAvoir(String p0) {
    return 'Revenu en AVOIR le $p0. À rendre au client.';
  }

  @override
  String bToResend(String p0) {
    return 'Présélectionné au prochain envoi (cycle $p0).';
  }

  @override
  String bDelivered(String p0, String p1) {
    return 'Remis le $p0 à $p1. Dossier clos.';
  }

  @override
  String get secClient => 'Client';

  @override
  String get secCycles => 'Cycles chez SOFICLEF';

  @override
  String get secHist => 'Historique';

  @override
  String get secProducts => 'Produits';

  @override
  String recvBy(String p0, String p1) {
    return 'Reçu le $p0 · $p1';
  }

  @override
  String recvOn(String p0) {
    return 'Reçu le $p0';
  }

  @override
  String get sent => 'Envoyé';

  @override
  String get came => 'Revenu';

  @override
  String rcpOf(String p0) {
    return 'Réception $p0';
  }

  @override
  String unitOf(String p0, String p1) {
    return 'Appareil $p0 sur $p1 de cette réception';
  }

  @override
  String get chkOk => 'Testé : OK';

  @override
  String get chkKo => 'Toujours en panne';

  @override
  String get shopOk => 'Test : OK';

  @override
  String get shopKo => 'Test : en panne';

  @override
  String get noCycles => 'Pas encore envoyé';

  @override
  String get untested => 'Non testé';

  @override
  String get aPickup => 'Envoyer maintenant';

  @override
  String get aRet => 'Saisir le retour';

  @override
  String get aNotify => 'Prévenir';

  @override
  String get aDeliver => 'Remettre';

  @override
  String aDeliverN(String p0) {
    return 'Remettre ($p0)';
  }

  @override
  String get aResend => 'Renvoyer';

  @override
  String get aResendPaid => 'Réparation payante';

  @override
  String get aGiveback => 'Rendre au client';

  @override
  String get aReopen => 'Rapporté par le client';

  @override
  String get aCall => 'Appeler';

  @override
  String get notified => 'Prévenu';

  @override
  String eRecv(String p0) {
    return 'Reçu du client · réception $p0';
  }

  @override
  String eSent(String p0, String p1) {
    return 'Envoyé à SOFICLEF · bon $p0 · cycle $p1';
  }

  @override
  String eRet(String p0, String p1) {
    return 'Retour SOFICLEF : $p0 · $p1';
  }

  @override
  String eMissing(String p0) {
    return 'NO LIVRE dans le retour $p0';
  }

  @override
  String get eCheckOk => 'Testé en magasin : fonctionne';

  @override
  String get eCheckKo => 'Testé : toujours en panne';

  @override
  String eNotify(String p0) {
    return 'Client prévenu par $p0';
  }

  @override
  String eDeliver(String p0, String p1) {
    return 'Remis à $p0 · $p1';
  }

  @override
  String get eReopen => 'Rapporté : dossier rouvert';

  @override
  String get eResend => 'Mis en renvoi';

  @override
  String get viaWa => 'WhatsApp';

  @override
  String get viaPhone => 'téléphone';

  @override
  String get modePickup => 'Au magasin';

  @override
  String get modeShipped => 'Expédié';

  @override
  String lCreate(int units, String customer, String number) {
    String _temp0 = intl.Intl.pluralLogic(
      units,
      locale: localeName,
      other: 'a reçu $units appareils de $customer · $number',
      one: 'a reçu $units appareil de $customer · $number',
      zero: 'n’a reçu aucun appareil de $customer · $number',
    );
    return '$_temp0';
  }

  @override
  String lShip(String bon, int units, String agent) {
    String _temp0 = intl.Intl.pluralLogic(
      units,
      locale: localeName,
      other: 'a remis le bon $bon ($units appareils) à $agent',
      one: 'a remis le bon $bon ($units appareil) à $agent',
      zero: 'a remis le bon $bon (aucun appareil) à $agent',
    );
    return '$_temp0';
  }

  @override
  String lRet(String p0, String p1, String p2) {
    return 'a saisi le retour $p0 : $p1 reçus, $p2 non livrés';
  }

  @override
  String lOk(String p0) {
    return 'a testé $p0 : OK';
  }

  @override
  String lKo(String p0) {
    return 'a testé $p0 : en panne';
  }

  @override
  String lNotify(String p0, String p1) {
    return 'a prévenu le client de $p0 ($p1)';
  }

  @override
  String lDeliver(String p0, String p1) {
    return 'a remis $p0 à $p1';
  }

  @override
  String lReopen(String p0) {
    return 'a rouvert $p0';
  }

  @override
  String lResend(String p0) {
    return 'a mis $p0 en renvoi';
  }

  @override
  String lUcreate(String p0) {
    return 'a créé le compte $p0';
  }

  @override
  String lUupdate(String p0) {
    return 'a modifié le compte $p0';
  }

  @override
  String lUdisable(String p0) {
    return 'a désactivé $p0';
  }

  @override
  String lUenable(String p0) {
    return 'a réactivé $p0';
  }

  @override
  String lUdelete(String p0) {
    return 'a supprimé $p0';
  }

  @override
  String get lLogin => 's’est connecté';

  @override
  String lCcreate(String p0) {
    return 'a ajouté le client $p0';
  }

  @override
  String lCupdate(String p0) {
    return 'a modifié le client $p0';
  }

  @override
  String get tCedit => 'Modifier le client';

  @override
  String get tNew => 'Nouvelle réception';

  @override
  String get cSearch => 'Chercher le client : nom ou téléphone';

  @override
  String get newClient => 'Nouveau client';

  @override
  String get change => 'Changer';

  @override
  String get backSearch => 'Chercher un client existant';

  @override
  String prevDev(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count appareils déjà',
      one: '$count appareil déjà',
      zero: 'aucun appareil déjà',
    );
    return '$_temp0';
  }

  @override
  String get fName => 'Nom complet';

  @override
  String get fPhone => 'Téléphone';

  @override
  String get fWa => 'Ce numéro a WhatsApp';

  @override
  String get fWil => 'Wilaya';

  @override
  String get fCom => 'Commune';

  @override
  String get pickCom => '— Choisir la commune —';

  @override
  String dupPh(String p0) {
    return 'Numéro déjà connu : $p0';
  }

  @override
  String get useIt => 'Le choisir';

  @override
  String lineN(String p0) {
    return 'Produit $p0';
  }

  @override
  String get remove => 'Retirer';

  @override
  String get fRef => 'Référence produit';

  @override
  String get fQty => 'Qté';

  @override
  String get fPhoto => 'Photo';

  @override
  String get fFault => 'Description de la panne';

  @override
  String get optional => 'facultatif';

  @override
  String get addLine => 'Ajouter un autre produit';

  @override
  String sumLines(String units, String refs) {
    return '$units · $refs';
  }

  @override
  String auto(String p0) {
    return 'Date $p0 · N° automatique';
  }

  @override
  String recvBy2(String p0) {
    return 'Reçu par : $p0';
  }

  @override
  String get saveRecv => 'Enregistrer';

  @override
  String get errReq => 'Complétez les champs requis';

  @override
  String get errClient => 'Choisissez ou ajoutez un client';

  @override
  String get tDone => 'Enregistré';

  @override
  String get doneH => 'Réception enregistrée';

  @override
  String get doneTag => 'Une étiquette par appareil :';

  @override
  String get waReceipt => 'Envoyer le reçu par WhatsApp';

  @override
  String get newRcp => 'Nouvelle réception';

  @override
  String get openRcp => 'Ouvrir la réception';

  @override
  String receiptMsg(String p0, String p1, String p2, String p3) {
    return 'Bonjour $p0, nous avons reçu vos appareils le $p1. Réception n° $p2\n$p3\nNous vous contacterons dès qu’ils seront prêts.';
  }

  @override
  String get sentOk => 'Message envoyé';

  @override
  String get tPick => 'Envoi à SOFICLEF';

  @override
  String get st1 => 'Appareils';

  @override
  String get st2 => 'Bon';

  @override
  String get st3 => 'Vérification';

  @override
  String get pkHelp =>
      'Cochez ce que l’agent emporte. Cocher une réception coche tous ses appareils.';

  @override
  String get selAll => 'Tout cocher';

  @override
  String get selNone => 'Tout décocher';

  @override
  String nSel(String p0) {
    return '$p0 sélectionné(s)';
  }

  @override
  String get next => 'Suivant';

  @override
  String get prev => 'Retour';

  @override
  String get fBon => 'N° du bon';

  @override
  String get fDate => 'Date';

  @override
  String get fAgent => 'Agent SOFICLEF';

  @override
  String get newAgent => '+ Nouvel agent';

  @override
  String get fFn => 'Prénom';

  @override
  String get fLn => 'Nom';

  @override
  String get fAphone => 'Tél. de l’agent';

  @override
  String get scan => 'Photographier le document';

  @override
  String get scanOk => 'Photo du document jointe';

  @override
  String get errBon => 'Saisissez le n° du bon';

  @override
  String get errDup => 'Ce bon existe déjà';

  @override
  String get errAgent => 'Complétez l’agent';

  @override
  String get errSel => 'Cochez au moins un appareil';

  @override
  String get pkCmp => 'Comparez avec le bon papier avant de confirmer.';

  @override
  String get cRef => 'Réf.';

  @override
  String get cQty => 'Qté';

  @override
  String get total => 'Total';

  @override
  String get confirmShip => 'Confirmer l’envoi';

  @override
  String shipOk(String p0) {
    return 'Bon $p0 enregistré';
  }

  @override
  String get tShips => 'Bons SOFICLEF';

  @override
  String retOf(String p0, String p1) {
    return '$p0/$p1 revenus';
  }

  @override
  String get closed => 'Soldé';

  @override
  String tShip(String p0) {
    return 'Bon $p0';
  }

  @override
  String get secUnits => 'Appareils de ce bon';

  @override
  String get tRet => 'Retour SOFICLEF';

  @override
  String get rs1 => 'Document';

  @override
  String get rs2 => 'Appareils';

  @override
  String get rs3 => 'Résumé';

  @override
  String get fDoc => 'N° du document (si présent)';

  @override
  String get fBons => 'Bons concernés';

  @override
  String get rtHelp =>
      'Choisissez pour chaque appareil le statut du document. Le statut du groupe s’applique à toute la référence.';

  @override
  String get vleg =>
      'REPAR réparé · NO REPAR non réparé · H.G hors garantie · AVOIR rendu au client · ÉCHANGE échange · NO LIVRE non livré';

  @override
  String get allOk => 'Tout REPAR';

  @override
  String get iv => 'Intervention';

  @override
  String get errBons => 'Choisissez au moins un bon';

  @override
  String get errUnits => 'Renseignez au moins un appareil';

  @override
  String get sumRest => 'Restent chez SOFICLEF (non listés)';

  @override
  String get confirmRet => 'Confirmer le retour';

  @override
  String retOk(String p0) {
    return 'Retour $p0 enregistré';
  }

  @override
  String get tReady => 'À remettre';

  @override
  String get fRep => 'Réparés/échangés';

  @override
  String get fNrep => 'Non réparés/H.G';

  @override
  String get fAvoir => 'Avoirs';

  @override
  String waiting(String p0) {
    return 'attend depuis $p0';
  }

  @override
  String get tNotify => 'Prévenir le client';

  @override
  String msgHead(String p0, String p1) {
    return 'Bonjour $p0, concernant la réception $p1 :';
  }

  @override
  String get msgTail => 'Vous pouvez passer au magasin. Merci.';

  @override
  String get mwReady => 'réparé';

  @override
  String get mwExchange => 'échangé contre un neuf';

  @override
  String get mwNotRepaired => 'non réparable';

  @override
  String get mwHg => 'hors garantie, votre accord est nécessaire';

  @override
  String get mwAvoir => 'revenu du centre (AVOIR), à récupérer';

  @override
  String get openWa => 'Ouvrir WhatsApp et envoyer';

  @override
  String get byPhone => 'Prévenu par téléphone';

  @override
  String get cancel => 'Annuler';

  @override
  String get tDeliver => 'Remise au client';

  @override
  String get fMode => 'Mode de remise';

  @override
  String get fTo => 'Nom du destinataire';

  @override
  String get fNote => 'Note (facultatif)';

  @override
  String confirmDel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Confirmer la remise de $count appareils',
      one: 'Confirmer la remise de $count appareil',
      zero: 'Confirmer la remise de aucun appareil',
    );
    return '$_temp0';
  }

  @override
  String delOk(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count appareils remis',
      one: '$count appareil remis',
      zero: 'aucun appareil remis',
    );
    return '$_temp0';
  }

  @override
  String get tKo => 'Toujours en panne';

  @override
  String get koS =>
      'L’appareil sera renvoyé à la prochaine visite. La note est gardée dans son cycle.';

  @override
  String get fWhat => 'Quel problème ?';

  @override
  String get confirm => 'Confirmer';

  @override
  String get tReopen => 'Appareil rapporté';

  @override
  String get reopenS =>
      'Le même dossier est rouvert et mis en renvoi. L’historique est conservé.';

  @override
  String get fReason => 'Motif';

  @override
  String get okSaved => 'Enregistré';

  @override
  String get tAlerts => 'À traiter';

  @override
  String get alMissing => 'NO LIVRE — à réclamer';

  @override
  String get alResend => 'À renvoyer à la prochaine visite';

  @override
  String get alHg => 'Hors garantie — décision du client';

  @override
  String get alLate => 'Chez SOFICLEF depuis +14 jours';

  @override
  String get alUnc => 'À remettre depuis +7 jours';

  @override
  String get alNone => 'Rien à traiter';

  @override
  String get tJournal => 'Journal';

  @override
  String get allUsers => 'Tous';

  @override
  String get tUsers => 'Comptes';

  @override
  String get rAdmin => 'Admin';

  @override
  String get rAgent => 'Agent commercial';

  @override
  String get active => 'Actif';

  @override
  String get disabled => 'Désactivé';

  @override
  String get you => 'Vous';

  @override
  String get adminOnly => 'Écran réservé à l’admin';

  @override
  String get tUnew => 'Nouveau compte';

  @override
  String get tUedit => 'Modifier le compte';

  @override
  String get fUser => 'Identifiant';

  @override
  String get fRole => 'Rôle';

  @override
  String get fPw => 'Mot de passe provisoire';

  @override
  String get save => 'Enregistrer';

  @override
  String get uDisable => 'Désactiver';

  @override
  String get uEnable => 'Réactiver';

  @override
  String get uDelete => 'Supprimer le compte';

  @override
  String delS(String p0) {
    return '$p0 ne pourra plus se connecter et disparaîtra de la liste. Ses opérations restent dans le journal.';
  }

  @override
  String get errUn => 'Identifiant déjà utilisé';

  @override
  String get mShips => 'Bons SOFICLEF';

  @override
  String get mClients => 'Clients';

  @override
  String get mLang => 'Langue · اللغة';

  @override
  String get mLogout => 'Déconnexion';

  @override
  String get cSearch2 => 'Nom, téléphone ou commune';

  @override
  String get loginS => 'Suivi des réparations';

  @override
  String get fPass => 'Mot de passe';

  @override
  String get login => 'Se connecter';

  @override
  String get quick => 'Connexion démo rapide';

  @override
  String toastCall(String p0) {
    return 'Ouverture du téléphone : $p0';
  }

  @override
  String get app => 'S.A.V';

  @override
  String get wilaya16 => 'Alger';

  @override
  String get wilaya35 => 'Boumerdès';

  @override
  String get accountDisabled => 'Ce compte est désactivé';

  @override
  String get errNetwork => 'Pas de connexion Internet';

  @override
  String get errStale => 'Le statut a changé, actualisez';

  @override
  String get errGeneric => 'Une erreur est survenue, réessayez';

  @override
  String get stCancelled => 'Annulé';

  @override
  String nRefs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count réf.',
      one: '$count réf.',
      zero: 'aucune réf.',
    );
    return '$_temp0';
  }

  @override
  String agoDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'il y a $count j',
      zero: 'aujourd’hui',
    );
    return '$_temp0';
  }

  @override
  String get retry => 'Réessayer';

  @override
  String get photoCamera => 'Appareil photo';

  @override
  String get photoGallery => 'Galerie';

  @override
  String get photoRemove => 'Retirer la photo';

  @override
  String get doneBtn => 'Terminé';

  @override
  String get leaveSend => 'Quitter l’envoi ?';

  @override
  String get leaveRet => 'Quitter le retour ?';

  @override
  String get leaveLost => 'Les données saisies seront perdues.';

  @override
  String get leaveQuit => 'Quitter';

  @override
  String get leaveStay => 'Continuer';

  @override
  String get errStaleList =>
      'Certains appareils ont changé, la liste est à jour. Vérifiez avant de confirmer.';

  @override
  String pkSel(int selected, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      selected,
      locale: localeName,
      other: '$selected sur $total sélectionnés',
      one: '$selected sur $total sélectionné',
    );
    return '$_temp0';
  }

  @override
  String get errFuture => 'La date ne peut pas être dans le futur';

  @override
  String get pkEmpty => 'Aucun appareil n’attend l’envoi.';

  @override
  String get shipNotFound => 'Bon introuvable';

  @override
  String sumReceived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reçus',
      one: '$count reçu',
      zero: 'aucun reçu',
    );
    return '$_temp0';
  }

  @override
  String sumMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count manquants',
      one: '$count manquant',
      zero: 'aucun manquant',
    );
    return '$_temp0';
  }

  @override
  String retSum(String received, String missing) {
    return '$received, $missing';
  }

  @override
  String untouchedN(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count appareils sans statut : restent chez SOFICLEF sans changement',
      one: '$count appareil sans statut : reste chez SOFICLEF sans changement',
      zero: 'Tous les appareils ont un statut',
    );
    return '$_temp0';
  }

  @override
  String get unmatchedTitle =>
      'Écrit sur le document sans dossier correspondant';

  @override
  String get unmatchedAdd => 'Ajouter une ligne';

  @override
  String unmatchedWarn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count lignes du document sans dossier, enregistrées avec un avertissement.',
      one:
          '$count ligne du document sans dossier, enregistrée avec un avertissement.',
    );
    return '$_temp0';
  }

  @override
  String pwMin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count caractères minimum',
      one: '$count caractère minimum',
    );
    return '$_temp0';
  }

  @override
  String get errUserFormat => '3 à 20 caractères : a-z, 0-9, . _ -';

  @override
  String get errUserBad => 'Identifiant invalide';

  @override
  String get errSelfAction => 'Action impossible sur votre propre compte';

  @override
  String get ufSelfNote =>
      'Vous ne pouvez ni changer votre rôle, ni désactiver ou supprimer votre propre compte.';

  @override
  String get ufHandoverNote =>
      'Remettez ce mot de passe à l’agent. Il pourra le changer après sa connexion.';

  @override
  String get ufNoResetNote =>
      'L’admin ne peut pas réinitialiser un mot de passe. En cas d’oubli, désactivez le compte et créez-en un nouveau, ou l’utilisateur le change lui-même une fois connecté.';

  @override
  String custReceptions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count réc.',
      one: '$count réc.',
    );
    return '$_temp0';
  }

  @override
  String get rcpWord => 'Réception';

  @override
  String listCapped(int limit) {
    return 'Les $limit plus récents sont affichés. Affinez la recherche pour voir le reste.';
  }

  @override
  String get aCancel => 'Annuler : le client l’a repris';

  @override
  String get tCancelFile => 'Annuler le dossier';

  @override
  String get cancelS =>
      'Le client reprend son appareil avant l’envoi. Le dossier reste archivé, rien n’est supprimé.';

  @override
  String get bCancelled =>
      'Dossier annulé : repris par le client avant l’envoi.';

  @override
  String get resendS =>
      'Le client accepte de renvoyer l’appareil. Il sera présélectionné au prochain envoi.';

  @override
  String get rcpTagHint =>
      'Écrivez chaque numéro sur l’étiquette de l’appareil correspondant.';

  @override
  String get faultNoStart => 'Ne démarre pas';

  @override
  String get faultBattery => 'Batterie';

  @override
  String get faultMechanism => 'Mécanisme';

  @override
  String get faultBoard => 'Carte électronique';

  @override
  String get faultCharger => 'Chargeur';

  @override
  String lNeutral(String label) {
    return 'Action sur $label';
  }

  @override
  String lCancel(String label) {
    return 'a annulé $label';
  }

  @override
  String get eCancel => 'a annulé le dossier';

  @override
  String lUpdate(String label) {
    return 'a modifié $label';
  }

  @override
  String get errLogin => 'Identifiant ou mot de passe incorrect';

  @override
  String get logoutAsk => 'Se déconnecter de l’application ?';

  @override
  String get rsTitle => 'Renvoyer à SOFICLEF ?';

  @override
  String get rsSub =>
      'L’appareil n’est pas réparé. Renvoyez-le maintenant avec un nouveau bon, ou plus tard depuis sa fiche.';

  @override
  String get rsNewBon => 'N° du nouveau bon';

  @override
  String get rsLater => 'Plus tard';

  @override
  String get rsTag => 'Renvoi à SOFICLEF';

  @override
  String get rsMixed => 'Bons différents';

  @override
  String get rsRemove => 'Annuler le renvoi';

  @override
  String get errBonSame =>
      'Ce bon fait partie de ce retour : saisissez un nouveau numéro';

  @override
  String errDupBon(String bon) {
    return 'Le bon $bon existe déjà : changez le n° du renvoi';
  }

  @override
  String rsFail(String bon) {
    return 'Retour enregistré, mais le renvoi (bon $bon) a échoué. Renvoyez depuis « Envoyer à SOFICLEF ».';
  }

  @override
  String sumResent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count renvoyés',
      one: '$count renvoyé',
      zero: 'aucun renvoyé',
    );
    return '$_temp0';
  }

  @override
  String showCopies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Afficher les $count appareils',
      one: 'Afficher l’appareil',
    );
    return '$_temp0';
  }

  @override
  String get hideCopies => 'Masquer les appareils';

  @override
  String get rtSearch => 'N°, nom, tél., référence, bon, panne';

  @override
  String durDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jours',
      one: '$count jour',
      zero: 'moins d’un jour',
    );
    return '$_temp0';
  }

  @override
  String get jrAllActions => 'Toutes les opérations';

  @override
  String get jrgReception => 'Réceptions';

  @override
  String get jrgSoficlef => 'SOFICLEF';

  @override
  String get jrgShop => 'Tests et renvois';

  @override
  String get jrgHandover => 'Prévenir et remettre';

  @override
  String get jrgAccounts => 'Comptes';

  @override
  String get jrAllDates => 'Toutes les dates';

  @override
  String get jrToday => 'Aujourd’hui';

  @override
  String get jr7 => '7 derniers jours';

  @override
  String get jr30 => '30 derniers jours';

  @override
  String get jrPick => 'Choisir une période';

  @override
  String get jrMore => 'Afficher plus';

  @override
  String get offBanner =>
      'Hors ligne. Vos opérations sont gardées sur le téléphone et envoyées au retour de la connexion.';

  @override
  String offPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count opérations en attente d’envoi',
      one: '$count opération en attente d’envoi',
      zero: 'Aucune opération en attente d’envoi',
    );
    return '$_temp0';
  }

  @override
  String get offSaved =>
      'Enregistré sur le téléphone, envoi au retour de la connexion';

  @override
  String get offRefused =>
      'Une opération faite hors ligne a été refusée : l’appareil avait changé entre-temps. Vérifiez le dossier.';

  @override
  String get hdDelete => 'Supprimer définitivement';

  @override
  String get hdWarnTitle => 'Supprimer définitivement ?';

  @override
  String get hdWarn =>
      'Cette suppression est irréversible. Le journal garde une ligne : qui a supprimé quoi, et quand.';

  @override
  String hdTicket(String name) {
    return 'Le dossier $name et ses photos seront supprimés, et retirés de sa réception et de ses bons.';
  }

  @override
  String hdReception(String name) {
    return 'La réception $name, tous ses appareils et leurs photos seront supprimés, et retirés de leurs bons.';
  }

  @override
  String hdCustomer(String name) {
    return 'Le client $name, toutes ses réceptions, ses appareils et leurs photos seront supprimés.';
  }

  @override
  String hdPhoto(String name) {
    return 'Cette photo sera supprimée du dossier $name.';
  }

  @override
  String hdUser(String name) {
    return 'Le compte de $name sera supprimé. Ses opérations restent dans le journal à son nom ; son identifiant ne pourra pas être réutilisé.';
  }

  @override
  String hdAgent(String name) {
    return 'L’agent $name sera retiré de la liste. Les anciens bons gardent son nom.';
  }

  @override
  String hdRef(String name) {
    return 'La référence $name sera retirée des suggestions. Les appareils enregistrés la gardent.';
  }

  @override
  String hdShipment(String name) {
    return 'Le bon $name et son scan seront supprimés. Les appareils gardent leurs cycles.';
  }

  @override
  String hdReturn(String name) {
    return 'Le document de retour $name et ses scans seront supprimés. Le statut des appareils ne change pas.';
  }

  @override
  String get hdBonBusy =>
      'Impossible de supprimer un bon dont des appareils sont encore chez SOFICLEF. Saisissez d’abord leur retour.';

  @override
  String get hdDone => 'Supprimé définitivement';

  @override
  String hdLog(String name) {
    return 'a supprimé définitivement $name';
  }

  @override
  String get tAgents => 'Agents SOFICLEF';

  @override
  String get tRefs => 'Références produits';

  @override
  String get secReturns => 'Documents de retour';

  @override
  String refUses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'utilisée $count fois',
      one: 'utilisée $count fois',
      zero: 'jamais utilisée',
    );
    return '$_temp0';
  }

  @override
  String get searchHint => 'Rechercher';

  @override
  String get searchAgent => 'Nom ou téléphone';

  @override
  String get searchRef => 'Rechercher une référence';

  @override
  String get searchCommune => 'Rechercher une commune (FR ou AR)';

  @override
  String get searchBon => 'N° de bon ou nom de l’agent';

  @override
  String get searchUser => 'Nom, identifiant ou téléphone';

  @override
  String get searchJournal => 'Nom, numéro, client';

  @override
  String get openFile => 'Ouvrir le dossier complet';

  @override
  String get seeDetails => 'Voir le détail';

  @override
  String get noPhotos => 'Aucune photo';

  @override
  String get comAll => 'Toutes les communes';

  @override
  String comsN(String p0) {
    return '$p0 communes';
  }

  @override
  String get comApply => 'Appliquer';

  @override
  String get comClear => 'Effacer';

  @override
  String get printList => 'Imprimer (PDF)';

  @override
  String get pdfReadyTitle => 'Liste des appareils à remettre';

  @override
  String get pdfOrder => 'Réception';

  @override
  String get pdfStatus => 'Statut';

  @override
  String get pdfWait => 'Attente';

  @override
  String pdfTotal(String p0, String p1) {
    return 'Appareils : $p0 · Clients : $p1';
  }

  @override
  String get pdfPrinted => 'Imprimé le';

  @override
  String get mAccount => 'Mon compte';

  @override
  String get accUsername => 'Changer l’identifiant';

  @override
  String get accPassword => 'Changer le mot de passe';

  @override
  String get fNewUser => 'Nouvel identifiant';

  @override
  String get fCurPw => 'Mot de passe actuel';

  @override
  String get fNewPw => 'Nouveau mot de passe';

  @override
  String get fNewPw2 => 'Retapez le nouveau mot de passe';

  @override
  String get errCurPw => 'Mot de passe actuel incorrect';

  @override
  String get errPwMatch => 'Les deux mots de passe sont différents';

  @override
  String get errNoChange => 'Aucun changement';

  @override
  String get accUserNote =>
      'Utilisez le nouvel identifiant à la prochaine connexion. L’ancien ne fonctionnera plus.';

  @override
  String get accUserDone => 'Identifiant modifié';

  @override
  String get accPwDone => 'Mot de passe modifié';

  @override
  String get aeMenu => 'Corriger (admin)';

  @override
  String get aeDevice => 'Modifier l’appareil';

  @override
  String get aeStatus => 'Changer le statut';

  @override
  String get aeBon => 'Modifier le bon';

  @override
  String get aeBonAdd => 'Ajouter des appareils au bon';

  @override
  String aeBonAddN(String n) {
    return 'Ajouter ($n)';
  }

  @override
  String get aeBonAddNone => 'Aucun appareil en attente d’envoi';

  @override
  String get aeBonRemove => 'Retirer du bon';

  @override
  String aeBonRemoveAsk(String number) {
    return 'Retirer $number de ce bon ? L’appareil redevient comme s’il n’était jamais parti avec.';
  }

  @override
  String get aeReturn => 'Modifier le retour';

  @override
  String get aeVerdict => 'Corriger le verdict';

  @override
  String get aeAddPhoto => 'Ajouter une photo';

  @override
  String get aeStatusWarn =>
      'Ce changement contourne le parcours normal de l’appareil. Il est inscrit au journal avec le motif.';

  @override
  String get aeVerdictNote =>
      'Tant que l’appareil n’a pas bougé, son statut suit le nouveau verdict.';

  @override
  String get aeReasonReq => 'Indiquez le motif';

  @override
  String get aeRefReq => 'Indiquez la référence';

  @override
  String get aeDone => 'Correction enregistrée';

  @override
  String get aeErrNoBon =>
      'Cet appareil n’est parti sur aucun bon : ajoutez-le à un bon';

  @override
  String get aeErrReturned =>
      'Cet appareil a déjà un verdict sur ce bon : corrigez d’abord le retour';

  @override
  String get aeErrLastUnit =>
      'Un bon ne peut pas rester vide : supprimez le bon';

  @override
  String get aeErrSuperseded =>
      'Un retour plus récent concerne cet appareil : corrigez celui-là';

  @override
  String get aeErrMovedOn =>
      'L’appareil a continué son parcours : NO LIVRE ne peut plus être modifié';

  @override
  String get jrgEdits => 'Corrections (admin)';

  @override
  String lEditDevice(String label) {
    return 'a corrigé l’appareil $label';
  }

  @override
  String lEditStatus(String label, String from, String to) {
    return 'a changé le statut de $label : $from → $to';
  }

  @override
  String lEditBon(String label) {
    return 'a corrigé le bon $label';
  }

  @override
  String lEditBonAdd(String n, String label) {
    return 'a ajouté des appareils ($n) au bon $label';
  }

  @override
  String lEditBonRemove(String n, String label) {
    return 'a retiré des appareils ($n) du bon $label';
  }

  @override
  String lEditReturn(String label) {
    return 'a corrigé le retour $label';
  }

  @override
  String lEditVerdict(String label, String from, String to) {
    return 'a corrigé le verdict de $label : $from → $to';
  }
}
