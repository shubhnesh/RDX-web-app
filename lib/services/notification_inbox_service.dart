// import 'dart:async';

// import 'package:cloud_firestore/cloud_firestore.dart';

// import '../models/customer_notification_model.dart';

// class NotificationInboxService {
//   NotificationInboxService({FirebaseFirestore? firestore})
//       : _firestore = firestore ?? FirebaseFirestore.instance;

//   final FirebaseFirestore _firestore;

//   Stream<List<CustomerNotification>> watchCustomerNotifications() {
//     final notifications = _firestore.collection('notifications');
//     final adminBroadcasts = notifications
//         .where('source', isEqualTo: 'admin')
//         .where('audience', isEqualTo: 'allApp')
//         .where('category', isEqualTo: 'broadcast')
//         .where('delivery_status', isEqualTo: 'sent')
//         .orderBy('created_at', descending: true)
//         .limit(100)
//         .snapshots();
//     final automaticMessages = notifications
//         .where('source', isEqualTo: 'automatic')
//         .where('audience', isEqualTo: 'allApp')
//         .where('delivery_status', isEqualTo: 'sent')
//         .orderBy('created_at', descending: true)
//         .limit(100)
//         .snapshots();

//     late final StreamController<List<CustomerNotification>> controller;
//     StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? adminSubscription;
//     StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
//         automaticSubscription;
//     QuerySnapshot<Map<String, dynamic>>? adminSnapshot;
//     QuerySnapshot<Map<String, dynamic>>? automaticSnapshot;

//     void emitNotifications() {
//       if (adminSnapshot == null || automaticSnapshot == null) return;

//       final result = [
//         ...adminSnapshot!.docs,
//         ...automaticSnapshot!.docs,
//       ].map(CustomerNotification.fromFirestore).toList()
//         ..sort((a, b) {
//           final aCreatedAt = a.createdAt;
//           final bCreatedAt = b.createdAt;
//           if (aCreatedAt == null) return bCreatedAt == null ? 0 : 1;
//           if (bCreatedAt == null) return -1;
//           return bCreatedAt.compareTo(aCreatedAt);
//         });
//       controller.add(result.take(100).toList(growable: false));
//     }

//     controller = StreamController<List<CustomerNotification>>(
//       onListen: () {
//         adminSubscription = adminBroadcasts.listen(
//           (snapshot) {
//             adminSnapshot = snapshot;
//             emitNotifications();
//           },
//           onError: controller.addError,
//         );
//         automaticSubscription = automaticMessages.listen(
//           (snapshot) {
//             automaticSnapshot = snapshot;
//             emitNotifications();
//           },
//           onError: controller.addError,
//         );
//       },
//       onCancel: () async {
//         await adminSubscription?.cancel();
//         await automaticSubscription?.cancel();
//       },
//     );

//     return controller.stream;
//   }
// }

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/customer_notification_model.dart';

class NotificationInboxService {
  NotificationInboxService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  Stream<List<CustomerNotification>> watchCustomerNotifications() {
    // Wait until auth is ready. Opening the app from a push notification
    // often hits this screen while Firebase Auth is still restoring the user.
    // Starting the Firestore queries before then produces a permission-denied
    // error (rules require request.auth != null) and leaves the UI stuck.
    return _auth.authStateChanges().asyncExpand((user) {
      if (user == null) {
        return Stream<List<CustomerNotification>>.value(const []);
      }
      return _watchWhileSignedIn();
    });
  }

  Stream<List<CustomerNotification>> _watchWhileSignedIn() {
    final notifications = _firestore.collection('notifications');

    final adminBroadcasts = notifications
        .where('source', isEqualTo: 'admin')
        .where('audience', isEqualTo: 'allApp')
        .where('category', isEqualTo: 'broadcast')
        .where('delivery_status', isEqualTo: 'sent')
        .orderBy('created_at', descending: true)
        .limit(100)
        .snapshots();

    final automaticMessages = notifications
        .where('source', isEqualTo: 'automatic')
        .where('audience', isEqualTo: 'allApp')
        .where('delivery_status', isEqualTo: 'sent')
        .orderBy('created_at', descending: true)
        .limit(100)
        .snapshots();

    late final StreamController<List<CustomerNotification>> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? adminSubscription;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
        automaticSubscription;
    QuerySnapshot<Map<String, dynamic>>? adminSnapshot;
    QuerySnapshot<Map<String, dynamic>>? automaticSnapshot;
    Object? adminError;
    Object? automaticError;

    void emitNotifications() {
      // Prefer showing whatever we already have instead of hard-failing the
      // whole inbox when only one of the two queries fails.
      if (adminSnapshot == null && automaticSnapshot == null) {
        if (adminError != null && automaticError != null) {
          controller.addError(adminError!);
        }
        return;
      }

      final docs = <QueryDocumentSnapshot<Map<String, dynamic>>>[
        if (adminSnapshot != null) ...adminSnapshot!.docs,
        if (automaticSnapshot != null) ...automaticSnapshot!.docs,
      ];

      final result = docs
          .map((doc) {
            try {
              return CustomerNotification.fromFirestore(doc);
            } catch (_) {
              // Skip malformed documents so one bad row cannot break the list.
              return null;
            }
          })
          .whereType<CustomerNotification>()
          .toList()
        ..sort((a, b) {
          final aCreatedAt = a.createdAt;
          final bCreatedAt = b.createdAt;
          if (aCreatedAt == null) return bCreatedAt == null ? 0 : 1;
          if (bCreatedAt == null) return -1;
          return bCreatedAt.compareTo(aCreatedAt);
        });

      controller.add(result.take(100).toList(growable: false));
    }

    controller = StreamController<List<CustomerNotification>>(
      onListen: () {
        adminSubscription = adminBroadcasts.listen(
          (snapshot) {
            adminError = null;
            adminSnapshot = snapshot;
            emitNotifications();
          },
          onError: (Object error, StackTrace stackTrace) {
            adminError = error;
            // Keep any data we already have from the other query.
            if (automaticSnapshot != null) {
              emitNotifications();
            } else if (automaticError != null) {
              controller.addError(error, stackTrace);
            }
          },
        );
        automaticSubscription = automaticMessages.listen(
          (snapshot) {
            automaticError = null;
            automaticSnapshot = snapshot;
            emitNotifications();
          },
          onError: (Object error, StackTrace stackTrace) {
            automaticError = error;
            if (adminSnapshot != null) {
              emitNotifications();
            } else if (adminError != null) {
              controller.addError(error, stackTrace);
            }
          },
        );
      },
      onCancel: () async {
        await adminSubscription?.cancel();
        await automaticSubscription?.cancel();
      },
    );

    return controller.stream;
  }
}
