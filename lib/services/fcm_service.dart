// lib/services/fcm_service.dart
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FcmService {
  final _firebaseMessaging = FirebaseMessaging.instance;
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  Future<void> initNotifications() async {
    await _firebaseMessaging.requestPermission();
    final token = await _firebaseMessaging.getToken();
    print('FCM Token: $token');

    if (token != null && _auth.currentUser != null) {
      await saveTokenToFirestore(token);
    }
  }

  Future<void> saveTokenToFirestore(String token) async {
    final userUid = _auth.currentUser!.uid;
    await _firestore.collection('utilisateurs').doc(userUid).update({
      'fcmToken': token,
    });
  }
}