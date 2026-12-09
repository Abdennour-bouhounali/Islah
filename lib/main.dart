import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/data/emulator_config.dart';
import 'features/push/push_notifications.dart';
import 'firebase_options.dart';
import 'firebase_options_demo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: useEmulator ? demoFirebaseOptions : DefaultFirebaseOptions.currentPlatform,
  );

  final firestore = FirebaseFirestore.instance;
  firestore.settings = const Settings(persistenceEnabled: true);

  if (useEmulator) {
    final host = emulatorHost();
    await FirebaseAuth.instance.useAuthEmulator(host, authEmulatorPort);
    firestore.useFirestoreEmulator(host, firestoreEmulatorPort);
  }

  // No automatic retry: a failed read shows its error state with a retry button
  // instead of a skeleton that never ends when the phone is offline.
  final container = ProviderContainer(retry: (_, _) => null);
  runApp(UncontrolledProviderScope(container: container, child: const IslahApp()));

  // Phone notifications of status changes (not with the emulators: no FCM there).
  if (!useEmulator) {
    unawaited(
      PushNotifications(container).start().catchError((Object e) => debugPrint('islah: push start: $e')),
    );
  }
}
