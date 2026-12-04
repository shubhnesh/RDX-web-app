import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/customer_notification_model.dart';

class NotificationInboxService {
  NotificationInboxService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<List<CustomerNotification>> watchCustomerNotifications() {
    return _firestore
        .collection('notifications')
        .where('source', isEqualTo: 'admin')
        .where('audience', isEqualTo: 'allApp')
        .where('category', isEqualTo: 'broadcast')
        .where('delivery_status', isEqualTo: 'sent')
        .orderBy('created_at', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(CustomerNotification.fromFirestore)
              .toList(growable: false),
        );
  }
}
