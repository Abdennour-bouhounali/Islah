/// Single wiring point. Each implementer replaces the body of ITS provider
/// only (one line), and touches nothing else in this file.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/session_controller.dart';
import '../models/people.dart';
import 'contracts.dart';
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

final ticketWorkflowProvider = Provider<TicketWorkflow>((ref) => FirestoreTicketWorkflow(ref.watch(firestoreProvider)));

final shipmentServiceProvider =
    Provider<ShipmentService>((ref) => FirestoreShipmentService(ref.watch(firestoreProvider)));

final returnServiceProvider = Provider<ReturnService>((ref) => FirestoreReturnService(ref.watch(firestoreProvider)));

final photoStoreProvider = Provider<PhotoStore>((ref) => FirestorePhotoStore(ref.watch(firestoreProvider)));

final userAdminProvider = Provider<UserAdmin>((ref) => FirestoreUserAdmin(ref.watch(firestoreProvider)));
