/// Writes that keep working without a connection.
///
/// A Firestore transaction needs the server, so it fails offline. The actions
/// done at the counter (shop test, notify, deliver, reopen, resend, cancel)
/// must not: [WriteRunner.run] runs the same body as a transaction when the
/// phone is online and, when it is not, as a [WriteBatch] built from the local
/// cache. The batch is queued by Firestore and sent when the connection is
/// back; the change and its log line still succeed or fail together.
///
/// What protects a queued write is the security rules: they re-check the
/// status table against the server's ticket when the batch arrives. If someone
/// else moved the ticket meanwhile the batch is refused, Firestore rolls the
/// local change back and [SyncMonitor.refused] fires so the UI can say so.
///
/// Operations that take a shared number (reception counter) or must detect a
/// duplicate (bon number) stay on plain transactions and need a connection.
library;

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Counts the writes queued while offline and reports the ones the server refused.
class SyncMonitor {
  /// Writes queued locally and not yet acknowledged by the server
  /// (since the app started: the count does not survive a restart).
  final ValueNotifier<int> pending = ValueNotifier<int>(0);

  final StreamController<Object> _refused = StreamController<Object>.broadcast();
  final Set<Future<void>> _inFlight = {};

  /// One event per queued write the server refused (the error).
  Stream<Object> get refused => _refused.stream;

  /// Completes when every write queued so far is acknowledged or refused.
  Future<void> get settled => Future.wait(_inFlight.toList());

  void track(Future<void> commit) {
    pending.value++;
    late final Future<void> done;
    done = commit.then<void>((_) {}, onError: (Object e, StackTrace st) {
      debugPrint('islah: queued write refused: $e\n$st');
      if (!_refused.isClosed) _refused.add(e);
    }).whenComplete(() {
      pending.value--;
      _inFlight.remove(done);
    });
    _inFlight.add(done);
  }

  void dispose() {
    _refused.close();
    pending.dispose();
  }
}

/// Runs a write body online (transaction) or offline (batch from the cache).
class WriteRunner {
  WriteRunner(this._db, {bool Function()? isOnline, SyncMonitor? monitor})
      : _isOnline = isOnline ?? _alwaysOnline,
        monitor = monitor ?? SyncMonitor();

  final FirebaseFirestore _db;
  final bool Function() _isOnline;
  final SyncMonitor monitor;

  static bool _alwaysOnline() => true;

  /// [body] must do all its reads before its first write, like any transaction body.
  Future<T> run<T>(Future<T> Function(Transaction tx) body) async {
    if (_isOnline()) {
      // True once the body returned in the last attempt, i.e. a commit was tried.
      var bodyDone = false;
      try {
        return await _db.runTransaction<T>((tx) async {
          bodyDone = false;
          final r = await body(tx);
          bodyDone = true;
          return r;
        });
      } on FirebaseException catch (e) {
        // Fall back to the queue only when the connection dropped while
        // READING: nothing was sent, so queuing cannot apply the change twice.
        if (e.code != 'unavailable' || bodyDone) rethrow;
      }
    }
    final batch = _db.batch();
    final result = await body(_CacheBatchTransaction(batch));
    // Applied to the local cache now; the future completes when the server answers.
    monitor.track(batch.commit());
    return result;
  }
}

/// A [Transaction] look-alike for the offline path: reads come from the local
/// cache, writes go to a [WriteBatch].
class _CacheBatchTransaction implements Transaction {
  _CacheBatchTransaction(this._batch);

  final WriteBatch _batch;

  /// Throws `unavailable` when the document was never loaded on this phone.
  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(DocumentReference<T> documentReference) =>
      documentReference.get(const GetOptions(source: Source.cache));

  @override
  Transaction set<T>(DocumentReference<T> documentReference, T data, [SetOptions? options]) {
    _batch.set(documentReference, data, options);
    return this;
  }

  @override
  Transaction update(DocumentReference documentReference, Map<Object, Object?> data) {
    _batch.update(documentReference, data);
    return this;
  }

  @override
  Transaction delete(DocumentReference documentReference) {
    _batch.delete(documentReference);
    return this;
  }
}
