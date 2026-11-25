// Fake Firebase options for the local emulators (`--dart-define=USE_EMULATOR=true`).
// The `demo-` project id guarantees an emulator run can never touch the real
// project, even if a connection to the emulator is misconfigured.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

const FirebaseOptions demoFirebaseOptions = FirebaseOptions(
  apiKey: 'demo-api-key',
  appId: '1:000000000000:android:0000000000000000000000',
  messagingSenderId: '000000000000',
  projectId: 'demo-islah',
);
