/// Phone notifications: "somebody changed a device's status".
///
/// The free Firebase plan has no Cloud Functions, so the sender is the small
/// Cloudflare Worker in `worker/`: every minute it reads the new `logs` lines
/// and sends one FCM message per status change, in Arabic to the topic
/// [pushTopicAr] and in French to [pushTopicFr], leaving out the phones of the
/// person who made the change (they are subscribed to [pushUserTopic]).
///
/// This file is the receiving side: permission, topics, showing a message
/// that arrives while the app is open, and opening the right screen on a tap.
/// Android shows the messages that arrive while the app is closed by itself.
library;

import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../auth/session_controller.dart';

/// Android channel of the status notifications. The same id is in
/// AndroidManifest.xml (default FCM channel) and in `worker/src/index.js`.
const String pushChannelId = 'status_changes';

const String pushTopicAr = 'islah_ar';
const String pushTopicFr = 'islah_fr';

/// Topic of one account's phones; the Worker excludes it for that account's own actions.
String pushUserTopic(String uid) => 'islah_u_$uid';

/// Where a tap on a notification leads, from the `data` the Worker sends
/// (`entityType`, `entityId`, `ticketIds` joined with commas).
String pushRoute(Map<String, dynamic> data) {
  final ids = '${data['ticketIds'] ?? ''}'.split(',').where((s) => s.isNotEmpty).toList();
  final type = '${data['entityType'] ?? ''}';
  final id = '${data['entityId'] ?? ''}';
  if (ids.length == 1) return Routes.ticket(ids.single);
  if (id.isNotEmpty && type == 'reception') return Routes.reception(id);
  if (id.isNotEmpty && type == 'shipment') return Routes.shipment(id);
  if (id.isNotEmpty && type == 'ticket') return Routes.ticket(id);
  return Routes.journal;
}

typedef _Target = ({String uid, String lang});

class PushNotifications {
  PushNotifications(this._container);

  final ProviderContainer _container;
  final FirebaseMessaging _fm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();

  /// What this phone is subscribed to, as far as this run of the app knows.
  _Target? _current;
  bool _knownSignedOut = false;
  Future<void> _queue = Future<void>.value();

  Future<void> start() async {
    await _local.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_islah')),
      onDidReceiveNotificationResponse: (r) => _open(r.payload),
    );
    await _local
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel(
          pushChannelId,
          'S.A.V',
          importance: Importance.high,
        ));

    FirebaseMessaging.onMessage.listen(_showInForeground);
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(pushRoute(m.data)));
    // The tap that started the app.
    unawaited(_fm.getInitialMessage().then((m) {
      if (m != null) _open(pushRoute(m.data));
    }));

    _container.listen<AsyncValue<Session>>(sessionProvider, (_, next) => _onSession(next.value), fireImmediately: true);
  }

  void _onSession(Session? s) {
    // Still loading, or the account could not be read (offline): nothing is known yet.
    if (s == null || s.loadFailed) return;
    final u = s.user;
    final want = u == null ? null : (uid: u.uid, lang: u.lang == 'fr' ? 'fr' : 'ar');
    _queue = _queue.then((_) => _apply(want)).catchError((Object e) => debugPrint('islah: push topics: $e'));
  }

  Future<void> _apply(_Target? want) async {
    if (want == null) {
      if (_knownSignedOut) return;
      // Signed out: this phone stops receiving.
      await _fm.unsubscribeFromTopic(pushTopicAr);
      await _fm.unsubscribeFromTopic(pushTopicFr);
      final had = _current;
      if (had != null) await _fm.unsubscribeFromTopic(pushUserTopic(had.uid));
      _current = null;
      _knownSignedOut = true;
      return;
    }
    if (want == _current) return;
    _knownSignedOut = false;
    await _fm.requestPermission();
    final had = _current;
    if (had != null && had.uid != want.uid) await _fm.unsubscribeFromTopic(pushUserTopic(had.uid));
    await _fm.subscribeToTopic(want.lang == 'fr' ? pushTopicFr : pushTopicAr);
    await _fm.unsubscribeFromTopic(want.lang == 'fr' ? pushTopicAr : pushTopicFr);
    await _fm.subscribeToTopic(pushUserTopic(want.uid));
    _current = want;
  }

  /// Android does not show a message that arrives while the app is on screen.
  Future<void> _showInForeground(RemoteMessage m) async {
    final n = m.notification;
    if (n == null) return;
    if (m.data['by'] != null && m.data['by'] == _current?.uid) return;
    await _local.show(
      id: (m.messageId ?? '${m.sentTime}').hashCode & 0x7fffffff,
      title: n.title,
      body: n.body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          pushChannelId,
          'S.A.V',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: pushRoute(m.data),
    );
  }

  /// Opens [route] once somebody is signed in (the router shows the login page otherwise).
  Future<void> _open(String? route) async {
    if (route == null || route.isEmpty) return;
    try {
      final session = await _container.read(sessionProvider.future);
      if (!session.isSignedIn) return;
      unawaited(_container.read(routerProvider).push(route));
    } catch (e) {
      debugPrint('islah: push open $route: $e');
    }
  }
}
