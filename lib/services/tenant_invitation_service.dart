import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:e_bail_intelligent/models/demande_ajout_locataire.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/models/result_wrapper.dart';
import 'package:e_bail_intelligent/constants/app_constants.dart';
import 'package:e_bail_intelligent/utils/app_logger.dart';
import 'package:e_bail_intelligent/services/firebase_notification_service.dart';

class TenantInvitationService {
  static final TenantInvitationService _instance =
      TenantInvitationService._internal();
  factory TenantInvitationService() => _instance;
  TenantInvitationService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Rechercher un locataire par email ou nom d'utilisateur
  Future<Result<Map<String, dynamic>>> findTenantByEmailOrUsername(
    String searchTerm,
  ) async {
    try {
      AppLogger.firestore('Searching tenant', AppConstants.collectionUsers);

      // Recherche par email
      final emailQuery =
          await _firestore
              .collection(AppConstants.collectionUsers)
              .where('email', isEqualTo: searchTerm.toLowerCase())
              .where('role', isEqualTo: AppConstants.roleTenant)
              .get();

      if (emailQuery.docs.isNotEmpty) {
        final doc = emailQuery.docs.first;
        final result = {'uid': doc.id, 'data': doc.data()};
        AppLogger.firestore(
          'Tenant found by email',
          AppConstants.collectionUsers,
          docId: doc.id,
        );
        return Result.success(result);
      }

      // Recherche par nom d'utilisateur
      final usernameQuery =
          await _firestore
              .collection(AppConstants.collectionUsers)
              .where('displayName', isEqualTo: searchTerm)
              .where('role', isEqualTo: AppConstants.roleTenant)
              .get();

      if (usernameQuery.docs.isNotEmpty) {
        final doc = usernameQuery.docs.first;
        final result = {'uid': doc.id, 'data': doc.data()};
        AppLogger.firestore(
          'Tenant found by username',
          AppConstants.collectionUsers,
          docId: doc.id,
        );
        return Result.success(result);
      }

      AppLogger.warning('Tenant not found', 'TenantInvitationService');
      return Result.error('Aucun locataire trouvé avec ces informations');
    } catch (e, stackTrace) {
      AppLogger.firestore(
        'Tenant search failed',
        AppConstants.collectionUsers,
        error: e,
      );
      return Result.error(
        'Erreur lors de la recherche du locataire',
        e is Exception ? e : Exception(e.toString()),
      );
    }
  }

  /// Envoyer une demande d'ajout de locataire
  Future<Result<bool>> sendTenantInvitation({
    required String tenantUid,
    required String propertyId,
    required Propriete property,
    String? personalMessage,
  }) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw Exception('Utilisateur non connecté');
      }

      // Vérifier si une demande existe déjà
      final existingRequest =
          await _firestore
              .collection(AppConstants.collectionTenantRequests)
              .where('bailleurUid', isEqualTo: currentUser.uid)
              .where('locataireUid', isEqualTo: tenantUid)
              .where('bienImmobilierId', isEqualTo: propertyId)
              .where('statut', isEqualTo: AppConstants.requestStatusPending)
              .get();

      if (existingRequest.docs.isNotEmpty) {
        throw Exception('Une demande est déjà en cours pour ce locataire');
      }

      // Créer la demande
      final demande = DemandeAjoutLocataire(
        id: '',
        bailleurUid: currentUser.uid,
        locataireUid: tenantUid,
        bienImmobilierId: propertyId,
        bienAdresse: property.adresse,
        loyer: property.loyer,
        statut: AppConstants.requestStatusPending,
        dateCreation: DateTime.now(),
        messagePersonnalise: personalMessage,
      );

      await _firestore
          .collection(AppConstants.collectionTenantRequests)
          .add(demande.toFirestore());

      // Créer une notification pour le locataire
      await _createNotificationForTenant(
        tenantUid: tenantUid,
        propertyAddress: property.adresse,
        landlordUid: currentUser.uid,
      );

      return Result.success(true);
    } catch (e, stackTrace) {
      AppLogger.firestore(
        'Tenant invitation failed',
        AppConstants.collectionTenantRequests,
        error: e,
      );
      return Result.error(
        'Erreur lors de l\'envoi de l\'invitation',
        e is Exception ? e : Exception(e.toString()),
      );
    }
  }

  /// Créer une notification pour le locataire
  Future<void> _createNotificationForTenant({
    required String tenantUid,
    required String propertyAddress,
    required String landlordUid,
  }) async {
    try {
      // Récupérer les infos du bailleur
      final landlordDoc =
          await _firestore
              .collection(AppConstants.collectionUsers)
              .doc(landlordUid)
              .get();

      final landlordName = landlordDoc.data()?['displayName'] ?? 'Un bailleur';

      // Créer la notification dans la sous-collection de l'utilisateur
      await _firestore
          .collection(AppConstants.collectionUsers)
          .doc(tenantUid)
          .collection(AppConstants.collectionNotifications)
          .add({
            'type': AppConstants.notificationTypeInvitation,
            'title': 'Invitation à rejoindre un logement',
            'message':
                '$landlordName vous invite à rejoindre le logement situé à $propertyAddress',
            'data': {
              'bailleurUid': landlordUid,
              'propertyAddress': propertyAddress,
            },
            'isRead': false,
            'read': false, // Pour compatibilité avec NotificationService
            'createdAt': FieldValue.serverTimestamp(),
          });

      AppLogger.firestore(
        'Notification created for tenant',
        '${AppConstants.collectionUsers}/$tenantUid/${AppConstants.collectionNotifications}',
      );
    } catch (e, stackTrace) {
      AppLogger.firestore(
        'Notification creation failed',
        AppConstants.collectionNotifications,
        error: e,
      );
    }
  }

  /// Obtenir les demandes en attente pour un locataire
  Stream<List<DemandeAjoutLocataire>> getPendingInvitations(String tenantUid) {
    return _firestore
        .collection(AppConstants.collectionTenantRequests)
        .where('locataireUid', isEqualTo: tenantUid)
        .where('statut', isEqualTo: AppConstants.requestStatusPending)
        .orderBy('dateCreation', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map((doc) => DemandeAjoutLocataire.fromFirestore(doc))
                  .toList(),
        );
  }

  /// Accepter une invitation
  Future<Result<bool>> acceptInvitation(String invitationId) async {
    try {
      await _firestore.runTransaction((transaction) async {
        // Récupérer la demande
        final demandeRef = _firestore
            .collection(AppConstants.collectionTenantRequests)
            .doc(invitationId);
        final demandeDoc = await transaction.get(demandeRef);

        if (!demandeDoc.exists) {
          throw Exception('Demande introuvable');
        }

        final demande = DemandeAjoutLocataire.fromFirestore(demandeDoc);

        // Vérifier que le logement est toujours disponible
        final propertyRef = _firestore
            .collection(AppConstants.collectionProperties)
            .doc(demande.bienImmobilierId);
        final propertyDoc = await transaction.get(propertyRef);

        if (!propertyDoc.exists) {
          throw Exception('Logement introuvable');
        }

        final propertyData = propertyDoc.data()!;
        if (propertyData['statut'] != AppConstants.statusAvailable) {
          throw Exception('Ce logement n\'est plus disponible');
        }

        // Mettre à jour la demande
        transaction.update(demandeRef, {
          'statut': AppConstants.requestStatusAccepted,
          'dateReponse': FieldValue.serverTimestamp(),
        });

        // Mettre à jour le logement
        transaction.update(propertyRef, {
          'locataireUid': demande.locataireUid,
          'statut': AppConstants.statusOccupied,
        });

        // Rejeter toutes les autres demandes pour ce logement
        final otherRequests =
            await _firestore
                .collection(AppConstants.collectionTenantRequests)
                .where('bienImmobilierId', isEqualTo: demande.bienImmobilierId)
                .where('statut', isEqualTo: AppConstants.requestStatusPending)
                .get();

        for (final doc in otherRequests.docs) {
          if (doc.id != invitationId) {
            transaction.update(doc.reference, {
              'statut': AppConstants.requestStatusRejected,
              'dateReponse': FieldValue.serverTimestamp(),
            });
          }
        }
      });

      return Result.success(true);
    } catch (e, stackTrace) {
      AppLogger.firestore(
        'Invitation acceptance failed',
        AppConstants.collectionTenantRequests,
        error: e,
      );
      return Result.error(
        'Erreur lors de l\'acceptation de l\'invitation',
        e is Exception ? e : Exception(e.toString()),
      );
    }
  }

  /// Refuser une invitation
  Future<Result<bool>> rejectInvitation(String invitationId) async {
    try {
      await _firestore
          .collection(AppConstants.collectionTenantRequests)
          .doc(invitationId)
          .update({
            'statut': AppConstants.requestStatusRejected,
            'dateReponse': FieldValue.serverTimestamp(),
          });

      return Result.success(true);
    } catch (e, stackTrace) {
      AppLogger.firestore(
        'Invitation rejection failed',
        AppConstants.collectionTenantRequests,
        error: e,
      );
      return Result.error(
        'Erreur lors du refus de l\'invitation',
        e is Exception ? e : Exception(e.toString()),
      );
    }
  }

  /// Obtenir les notifications d'un utilisateur
  Stream<List<Map<String, dynamic>>> getUserNotifications(String userId) {
    return _firestore
        .collection(AppConstants.collectionUsers)
        .doc(userId)
        .collection(AppConstants.collectionNotifications)
        .orderBy('createdAt', descending: true)
        .limit(AppConstants.maxNotifications)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map((doc) => {'id': doc.id, ...doc.data()})
                  .toList(),
        );
  }

  /// Marquer une notification comme lue
  Future<void> markNotificationAsRead(
    String notificationId,
    String userId,
  ) async {
    try {
      await _firestore
          .collection(AppConstants.collectionUsers)
          .doc(userId)
          .collection(AppConstants.collectionNotifications)
          .doc(notificationId)
          .update({'isRead': true});
    } catch (e, stackTrace) {
      AppLogger.firestore(
        'Notification mark as read failed',
        AppConstants.collectionNotifications,
        error: e,
      );
    }
  }

  /// Répondre à une invitation (accepter ou refuser)
  Future<Result<bool>> respondToInvitation(
    String invitationId,
    bool accept,
  ) async {
    try {
      if (accept) {
        return await acceptInvitation(invitationId);
      } else {
        return await rejectInvitation(invitationId);
      }
    } catch (e, stackTrace) {
      AppLogger.firestore(
        'Invitation response failed',
        AppConstants.collectionTenantRequests,
        error: e,
      );
      return Result.error(
        'Erreur lors de la réponse à l\'invitation',
        e is Exception ? e : Exception(e.toString()),
      );
    }
  }

  /// Ajoute directement un locataire à un bien sans invitation
  Future<Result<bool>> addTenantDirectly({
    required String tenantUid,
    required String propertyId,
    required Propriete property,
    String? personalMessage,
  }) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        return Result.error(
          'Utilisateur non connecté',
          Exception('User not authenticated'),
        );
      }

      // Vérifier que le bien appartient au bailleur
      final propertyDoc =
          await _firestore
              .collection(AppConstants.collectionProperties)
              .doc(propertyId)
              .get();

      if (!propertyDoc.exists) {
        return Result.error(
          'Bien immobilier introuvable',
          Exception('Property not found'),
        );
      }

      final propertyData = propertyDoc.data()!;
      if (propertyData['bailleurUid'] != currentUser.uid) {
        return Result.error(
          'Vous n\'êtes pas autorisé à modifier ce bien',
          Exception('Unauthorized access'),
        );
      }

      // Vérifier que le bien est disponible
      final currentStatus = propertyData['statut'] as String?;
      if (currentStatus != AppConstants.statusAvailable &&
          currentStatus != 'disponible') {
        return Result.error(
          'Ce bien n\'est pas disponible',
          Exception('Property not available'),
        );
      }

      // Transaction pour mettre à jour le bien et créer la notification
      await _firestore.runTransaction((transaction) async {
        // Mettre à jour le statut du bien et assigner le locataire
        transaction.update(
          _firestore
              .collection(AppConstants.collectionProperties)
              .doc(propertyId),
          {
            'locataireUid': tenantUid,
            'statut': 'occupé',
            'dateOccupation': FieldValue.serverTimestamp(),
          },
        );

        // Créer une notification pour le locataire
        final notificationRef =
            _firestore
                .collection(AppConstants.collectionUsers)
                .doc(tenantUid)
                .collection(AppConstants.collectionNotifications)
                .doc();

        transaction.set(notificationRef, {
          'type': AppConstants.notificationTypeTenantAssignment,
          'title': 'Vous avez été ajouté à un logement',
          'message':
              personalMessage ??
              'Vous avez été ajouté comme locataire du logement situé à ${property.adresse}',
          'data': {
            'bailleurUid': currentUser.uid,
            'propertyId': propertyId,
            'propertyAddress': property.adresse,
            'loyer': property.loyer,
          },
          'isRead': false,
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      });

      // Envoyer notification FCM au locataire
      await _sendFCMNotificationToTenant(
        tenantUid: tenantUid,
        title: 'Nouveau logement assigné',
        body: 'Vous avez été ajouté au logement ${property.adresse}',
        data: {
          'type': 'tenant_assignment',
          'propertyId': propertyId,
          'propertyAddress': property.adresse,
        },
      );

      AppLogger.firestore(
        'Tenant added directly to property',
        AppConstants.collectionProperties,
        docId: propertyId,
      );

      return Result.success(true);
    } catch (e, stackTrace) {
      AppLogger.firestore(
        'Direct tenant addition failed',
        AppConstants.collectionProperties,
        error: e,
      );
      return Result.error(
        'Erreur lors de l\'ajout du locataire',
        e is Exception ? e : Exception(e.toString()),
      );
    }
  }

  Future<void> _sendFCMNotificationToTenant({
    required String tenantUid,
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async {
    try {
      final firebaseNotificationService = FirebaseNotificationService();
      final success = await firebaseNotificationService.sendNotificationToUser(
        userUid: tenantUid,
        title: title,
        body: body,
        data: data,
      );

      if (success) {
        print('✅ Notification FCM envoyée au locataire: $tenantUid');
      } else {
        print('❌ Échec envoi notification FCM au locataire: $tenantUid');
      }
    } catch (e) {
      print('❌ Erreur envoi notification FCM: $e');
    }
  }
}
