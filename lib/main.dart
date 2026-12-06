import 'app/app.dart';
import 'package:citizentest/core/notifications/push_notifications.dart';
import 'package:citizentest/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android edge-to-edge compatibility path for SDK 35+.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  runApp(const ProviderScope(child: LifeInTheUkFreeApp()));
}
