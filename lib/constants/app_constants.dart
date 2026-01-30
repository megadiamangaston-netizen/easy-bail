// lib/constants/app_constants.dart

/// Constantes globales de l'application eBail Intelligent
class AppConstants {
  // Statuts des propriétés
  static const String statusAvailable = 'disponible';
  static const String statusOccupied = 'occupe';
  static const String statusPending = 'en_attente';

  // Statuts des demandes
  static const String requestStatusPending = 'en_attente';
  static const String requestStatusAccepted = 'acceptee';
  static const String requestStatusRejected = 'refusee';

  // Rôles utilisateurs
  static const String roleLandlord = 'bailleur';
  static const String roleTenant = 'locataire';

  // Collections Firestore
  static const String collectionProperties = 'biens_immobiliers';
  static const String collectionUsers = 'utilisateurs';
  static const String collectionTenantRequests = 'demandes_ajout_locataire';
  static const String collectionNotifications = 'notifications';
  static const String collectionConversations = 'conversations';
  static const String collectionMessages = 'messages';

  // Limites de sécurité
  static const int maxSearchResults = 20;
  static const int maxConversationLength = 100;
  static const int maxNotifications = 50;

  // Configuration IA
  static const String conversationType = 'ai_chat';
  static const String currency = 'FCFA';
  static const String currencySymbol = 'FCFA';

  // Mots-clés sensibles pour la sécurité
  static const List<String> sensitiveKeywords = [
    'password',
    'mot de passe',
    'secret',
    'admin',
    'root',
    'delete',
    'supprimer',
    'drop',
    'truncate',
    'update',
    'modifier',
    'insert',
    'ajouter',
    'create',
    'creer',
  ];

  // Types de notifications
  static const String notificationTypeInvitation = 'invitation_logement';
  static const String notificationTypePayment = 'paiement';
  static const String notificationTypeContract = 'contrat';
  static const String notificationTypeTenantAssignment =
      'ajout_locataire_direct';
  static const String notificationTypeReport = 'signalement';
  static const String notificationTypeReportStatus = 'signalement_status';

  // Messages d'erreur standardisés
  static const String errorUserNotConnected = 'Utilisateur non connecté';
  static const String errorPropertyNotFound = 'Logement introuvable';
  static const String errorRequestNotFound = 'Demande introuvable';
  static const String errorPropertyNotAvailable =
      'Ce logement n\'est plus disponible';
  static const String errorRequestAlreadyExists =
      'Une demande est déjà en cours pour ce locataire';

  // Validation
  static const int minPasswordLength = 6;
  static const int maxDescriptionLength = 1000;
  static const int maxTitleLength = 100;
}

/// Énumérations pour une meilleure sécurité de type
enum PropertyStatus {
  available('disponible'),
  occupied('occupe'),
  pending('en_attente');

  const PropertyStatus(this.value);
  final String value;
}

enum RequestStatus {
  pending('en_attente'),
  accepted('acceptee'),
  rejected('refusee');

  const RequestStatus(this.value);
  final String value;
}

enum UserRole {
  landlord('bailleur'),
  tenant('locataire');

  const UserRole(this.value);
  final String value;
}
