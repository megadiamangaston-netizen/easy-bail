1// lib/main.dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:provider/provider.dart';
import 'package:e_bail_intelligent/services/notification_service.dart';
import 'package:e_bail_intelligent/services/firebase_notification_service.dart';
import 'firebase_options.dart';
import 'screens/auth_checker.dart';
import 'providers/optimized_theme_provider.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart'; // Import de Supabase
import 'package:e_bail_intelligent/services/preferences_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

// Cette fonction doit être une fonction top-level (en dehors de toutes les classes)
// pour être exécutée en arrière-plan par Firebase Messaging.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  print("✅ Gestionnaire de message d'arrière-plan appelé !");
  print('📱 Message reçu en arrière-plan : ${message.notification?.title}');
  print('📊 Données du message : ${message.data}');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Chargement des variables d'environnement
  await dotenv.load(fileName: ".env");

  // Initialisation de Firebase pour votre application.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Configuration App Check pour éliminer les avertissements en développement
  try {
    await FirebaseAppCheck.instance.activate(
      // Pour le développement, utilise le provider debug
      androidProvider: AndroidProvider.debug,
      appleProvider: AppleProvider.debug,
    );
    print('✅ Firebase App Check configuré avec succès');
  } catch (e) {
    print('⚠️ Erreur App Check (non critique): $e');
    // L'erreur App Check n'empêche pas le fonctionnement de l'app
  }

  // Initialisation de Supabase après Firebase.
  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL'] ?? '',
    anonKey: dotenv.env['SUPABASE_ANON_KEY'] ?? '',
  );

  // Initialisation des services locaux
  await PreferencesService().init();

  // Configuration du handler de messages en arrière-plan
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // Initialisation des services de notifications
  await NotificationService().initialize();

  runApp(
    ChangeNotifierProvider(
      create: (_) => OptimizedThemeProvider(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<OptimizedThemeProvider>(context);
    return MaterialApp(
      title: 'eBail Intelligent',
      theme: themeProvider.themeData,
      debugShowCheckedModeBanner: false,
      home: const AuthChecker(),
    );
  }
}
