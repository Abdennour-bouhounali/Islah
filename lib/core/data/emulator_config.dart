/// Where the app talks to the local Firebase emulators.
///
/// Compile-time switch: `flutter run --dart-define=USE_EMULATOR=true`. With
/// it, the default app is initialised with `demoFirebaseOptions`
/// (lib/firebase_options_demo.dart, project `demo-islah`), and every
/// `FirebaseAuth` / `FirebaseFirestore` instance — including the throw-away
/// secondary app of user_admin_impl.dart — must be pointed at the emulators.
library;

import 'package:flutter/foundation.dart';

/// True when built with `--dart-define=USE_EMULATOR=true`.
const bool useEmulator = bool.fromEnvironment('USE_EMULATOR');

const int authEmulatorPort = 9099;
const int firestoreEmulatorPort = 8080;

/// Host of the emulators: the development machine. From an Android emulator
/// that is 10.0.2.2; elsewhere localhost.
String emulatorHost() => !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? '10.0.2.2' : 'localhost';
