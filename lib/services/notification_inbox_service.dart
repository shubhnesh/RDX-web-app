import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/customer_notification_model.dart';

class NotificationInboxService {
  NotificationInboxService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<List<CustomerNotification>> watchCustomerNotifications() {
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

    void emitNotifications() {
      if (adminSnapshot == null || automaticSnapshot == null) return;

      final result = [
        ...adminSnapshot!.docs,
        ...automaticSnapshot!.docs,
      ].map(CustomerNotification.fromFirestore).toList()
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
            adminSnapshot = snapshot;
            emitNotifications();
          },
          onError: controller.addError,
        );
        automaticSubscription = automaticMessages.listen(
          (snapshot) {
            automaticSnapshot = snapshot;
            emitNotifications();
          },
          onError: controller.addError,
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
