/// Single wiring point. Each implementer replaces the body of ITS provider
/// only (one line), and touches nothing else in this file.
library;

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/session_controller.dart';
import '../models/people.dart';
import 'account_service.dart';
import 'admin_delete.dart';
import 'admin_edit.dart';
import 'contracts.dart';
import 'customer_edit.dart';
import 'handover_contracts.dart';
import 'handover_service_impl.dart';
import 'offline_write.dart';
import 'photo_store_impl.dart';
import 'reception_service_impl.dart';
import 'return_service_impl.dart';
import 'shipment_service_impl.dart';
import 'ticket_workflow_impl.dart';
import 'user_admin_impl.dart';

final firestoreProvider = Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);
final firebaseAuthProvider = Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);

/// The signed-in, active user, or null. Implemented in features/auth (overridden there).
final currentUserProvider = Provider<AppUser?>((ref) => ref.watch(sessionProvider).value?.user);

/// Actor for writes. Throws if nobody is signed in.
final actorProvider = Provider<Actor>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) throw StateError('No signed-in user');
  return Actor.of(user);
});

final receptionServiceProvider =
    Provider<ReceptionService>((ref) => FirestoreReceptionService(ref.watch(firestoreProvider)));

/// How long the connection must stay down before the app says "offline":
/// the first snapshot after a start always comes from the cache.
const Duration offlineGrace = Duration(seconds: 3);

/// Whether Firestore is in touch with the server. There is no connectivity
/// plugin: the signed-in user's own document is listened to, and Firestore
/// flags its snapshots `isFromCache` while the server cannot be reached.
/// "Offline" is reported only after [offlineGrace]; "online" at once.
final onlineProvider = StreamProvider<bool>((ref) {
  final uid = ref.watch(currentUserProvider.select((u) => u?.uid));
  if (uid == null) return Stream.value(true);
  final out = StreamController<bool>();
  Timer? grace;
  bool? last;
  void emit(bool v) {
    if (last == v) return;
    last = v;
    out.add(v);
  }

  final sub = ref
      .watch(firestoreProvider)
      .collection(Col.users)
      .doc(uid)
      .snapshots(includeMetadataChanges: true)
      .listen((s) {
    grace?.cancel();
    if (s.metadata.isFromCache) {
      grace = Timer(offlineGrace, () => emit(false));
    } else {
      emit(true);
    }
  }, onError: (Object e) => debugPrint('islah: onlineProvider: $e'));
  ref.onDispose(() {
    grace?.cancel();
    sub.cancel();
    out.close();
  });
  return out.stream;
});

/// Writes queued while offline, and the ones the server refused afterwards.
final syncMonitorProvider = Provider<SyncMonitor>((ref) {
  final m = SyncMonitor();
  ref.onDispose(m.dispose);
  return m;
});

/// Number of writes waiting for the connection.
final pendingWritesProvider = StreamProvider<int>((ref) {
  final pending = ref.watch(syncMonitorProvider).pending;
  final out = StreamController<int>();
  void push() => out.add(pending.value);
  pending.addListener(push);
  push();
  ref.onDispose(() {
    pending.removeListener(push);
    out.close();
  });
  return out.stream;
});

/// Transaction when online, queued batch when offline (see offline_write.dart).
final writeRunnerProvider = Provider<WriteRunner>((ref) {
  // Keeps the connection state warm so the first write already knows it.
  ref.listen(onlineProvider, (_, _) {});
  return WriteRunner(
    ref.watch(firestoreProvider),
    isOnline: () => ref.read(onlineProvider).value ?? true,
    monitor: ref.watch(syncMonitorProvider),
  );
});

final ticketWorkflowProvider = Provider<TicketWorkflow>(
    (ref) => FirestoreTicketWorkflow(ref.watch(firestoreProvider), runner: ref.watch(writeRunnerProvider)));

final handoverServiceProvider = Provider<HandoverService>(
    (ref) => FirestoreHandoverService(ref.watch(firestoreProvider), runner: ref.watch(writeRunnerProvider)));

final shipmentServiceProvider =
    Provider<ShipmentService>((ref) => FirestoreShipmentService(ref.watch(firestoreProvider)));

final returnServiceProvider = Provider<ReturnService>((ref) => FirestoreReturnService(ref.watch(firestoreProvider)));

final photoStoreProvider = Provider<PhotoStore>((ref) => FirestorePhotoStore(ref.watch(firestoreProvider)));

/// Admin-only permanent deletion.
final adminDeleteProvider = Provider<AdminDelete>((ref) => FirestoreAdminDelete(ref.watch(firestoreProvider)));

/// Admin-only corrections of devices, bons and return documents.
final adminEditProvider = Provider<AdminEdit>((ref) => FirestoreAdminEdit(ref.watch(firestoreProvider)));

/// Self-service username / password changes of the signed-in user.
final accountServiceProvider = Provider<AccountService>(
    (ref) => AccountService(ref.watch(firebaseAuthProvider), ref.watch(firestoreProvider)));

/// Corrects a customer and the copies kept in their orders and devices.
final customerEditorProvider =
    Provider<CustomerEditor>((ref) => FirestoreCustomerEditor(ref.watch(firestoreProvider)));

final userAdminProvider = Provider<UserAdmin>((ref) => FirestoreUserAdmin(ref.watch(firestoreProvider)));
