// lib/screens/bailleur/requests_and_leases_screen.dart
// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/models/demande_logement.dart';
import 'package:e_bail_intelligent/models/utilisateur.dart';
import 'package:e_bail_intelligent/services/notification_service.dart';

class RequestsAndLeasesScreen extends StatefulWidget {
  const RequestsAndLeasesScreen({super.key});

  @override
  State<RequestsAndLeasesScreen> createState() =>
      _RequestsAndLeasesScreenState();
}

class _RequestsAndLeasesScreenState extends State<RequestsAndLeasesScreen> {
  final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';

  // NOTE: Dans une application réelle, appId serait fourni par l'environnement
  // ou une autre source sécurisée, pas en dur.
  final String appId = 'default-app-id';

  // Fonction pour envoyer une notification FCM (legacy - deprecated)
  Future<void> _sendNotification(
    String targetToken,
    String title,
    String body,
  ) async {
    // Deprecated: use NotificationService().sendNotificationToUser
    print('[Deprecated] _sendNotification called. No action taken.');
  }

  // Ancienne fonction pour ajouter une notification (deprecated). Les notifications sont désormais créées côté Cloud Functions.
  Future<void> _addNotification({
    required String userId,
    required String title,
    required String body,
    required String bailleurUid,
    String type = 'request',
  }) async {
    // Deprecated: notifications are saved by Cloud Functions under utilisateurs/{uid}/notifications
    debugPrint('[Deprecated] _addNotification called. No action taken.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_uid.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off, size: 60, color: theme.hintColor),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30.0),
              child: Text(
                'Veuillez vous connecter pour gérer vos demandes et baux.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: theme.primaryColor,
            child: TabBar(
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white54,
              indicatorColor: Colors.white,
              tabs: const [
                Tab(
                  text: 'Demandes en attente',
                  icon: Icon(Icons.pending_actions),
                ),
                Tab(text: 'Baux actifs', icon: Icon(Icons.assignment)),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [_buildPendingRequests(), _buildActiveLeases()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingRequests() {
    final theme = Theme.of(context);
    return StreamBuilder<QuerySnapshot>(
      stream:
          FirebaseFirestore.instance
              .collection('demandes_logement')
              .where('bailleurUid', isEqualTo: _uid)
              .where('statut', isEqualTo: 'En attente')
              .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(color: theme.primaryColor),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Erreur: ${snapshot.error}',
              style: GoogleFonts.poppins(color: Colors.red),
            ),
          );
        }

        final pendingDemands =
            snapshot.data?.docs
                .map((doc) => DemandeLogement.fromFirestore(doc))
                .toList() ??
            [];

        if (pendingDemands.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inbox_outlined, size: 80, color: theme.hintColor),
                const SizedBox(height: 15),
                Text(
                  'Aucune demande en attente.',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: theme.textTheme.bodyLarge?.color,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(8.0),
          itemCount: pendingDemands.length,
          itemBuilder: (context, index) {
            final demande = pendingDemands[index];

            // CORRIGÉ : Utilisation d'un FutureBuilder pour récupérer les informations de la propriété
            // et de l'utilisateur de manière asynchrone, si elles ne sont pas déjà présentes.
            return FutureBuilder<Map<String, dynamic>>(
              future: _fetchDemandeDetails(demande),
              builder: (context, detailsSnapshot) {
                if (detailsSnapshot.connectionState ==
                    ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.primaryColor,
                    ),
                  );
                }
                if (detailsSnapshot.hasError || !detailsSnapshot.hasData) {
                  return Card(
                    margin: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 8,
                    ),
                    color: theme.cardColor,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Text(
                        'Erreur: Impossible de charger les détails de la demande',
                        style: GoogleFonts.poppins(color: Colors.red),
                      ),
                    ),
                  );
                }

                final details = detailsSnapshot.data!;
                final property = details['property'] as Propriete;
                final requesterName = details['requesterName'] as String;
                final requesterPhotoUrl =
                    details['requesterPhotoUrl'] as String?;

                return Card(
                  color: theme.cardColor,
                  margin: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 8,
                  ),
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          property.titre,
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: theme.textTheme.titleLarge?.color,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Adresse: ${property.adresse}',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            color: theme.textTheme.bodyLarge?.color,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: theme.scaffoldBackgroundColor,
                              backgroundImage:
                                  requesterPhotoUrl != null
                                      ? NetworkImage(requesterPhotoUrl)
                                      : null,
                              child:
                                  requesterPhotoUrl == null
                                      ? Icon(
                                        Icons.person,
                                        size: 25,
                                        color: theme.iconTheme.color,
                                      )
                                      : null,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Demandeur: $requesterName',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: theme.textTheme.bodyMedium?.color,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            ElevatedButton.icon(
                              onPressed:
                                  () => _acceptRequest(demande, property),
                              icon: const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 18,
                              ),
                              label: Text(
                                'Accepter',
                                style: GoogleFonts.poppins(color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green.shade600,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton.icon(
                              onPressed:
                                  () => _rejectRequest(demande, property.titre),
                              icon: const Icon(
                                Icons.close,
                                color: Colors.white,
                                size: 18,
                              ),
                              label: Text(
                                'Refuser',
                                style: GoogleFonts.poppins(color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red.shade600,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  // NOUVEAU : Fonction utilitaire pour récupérer tous les détails d'une demande
  Future<Map<String, dynamic>> _fetchDemandeDetails(
    DemandeLogement demande,
  ) async {
    final propertyDoc =
        await FirebaseFirestore.instance
            .collection('biens_immobiliers')
            .doc(demande.bienImmobilierId)
            .get();

    final property = Propriete.fromFirestore(propertyDoc);

    String requesterName = demande.locataireDisplayName ?? 'Locataire Inconnu';
    String? requesterPhotoUrl = demande.locatairePhotoUrl;

    // Si les champs sont manquants dans la demande, on les récupère du profil utilisateur
    if (requesterName == 'Locataire Inconnu' || requesterPhotoUrl == null) {
      final userDoc =
          await FirebaseFirestore.instance
              .collection('utilisateurs')
              .doc(demande.locataireUid)
              .get();
      if (userDoc.exists) {
        final user = Utilisateur.fromFirestore(userDoc);
        requesterName = user.displayName ?? requesterName;
        requesterPhotoUrl = user.photoUrl;
      }
    }

    return {
      'property': property,
      'requesterName': requesterName,
      'requesterPhotoUrl': requesterPhotoUrl,
    };
  }

  Widget _buildActiveLeases() {
    final theme = Theme.of(context);
    return StreamBuilder<QuerySnapshot>(
      stream:
          FirebaseFirestore.instance
              .collection('biens_immobiliers')
              .where('bailleurUid', isEqualTo: _uid)
              .where('statut', isEqualTo: 'occupé')
              .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(color: theme.primaryColor),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Erreur: ${snapshot.error}',
              style: GoogleFonts.poppins(color: Colors.red),
            ),
          );
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.assignment_turned_in_outlined,
                  size: 80,
                  color: theme.hintColor,
                ),
                const SizedBox(height: 15),
                Text(
                  'Aucun bail actif pour le moment.',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: theme.textTheme.bodyLarge?.color,
                  ),
                ),
              ],
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(8.0),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final property = Propriete.fromFirestore(docs[index]);
            return Card(
              color: theme.cardColor,
              margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                title: Text(
                  property.titre,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.titleLarge?.color,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Adresse: ${property.adresse}',
                      style: GoogleFonts.poppins(
                        color: theme.textTheme.bodyMedium?.color,
                      ),
                    ),
                    Text(
                      'Locataire: ${property.locataireDisplayName ?? 'Locataire Inconnu'}',
                      style: GoogleFonts.poppins(
                        color: theme.textTheme.bodyMedium?.color,
                      ),
                    ),
                    Text(
                      'Loyer: ${property.loyer.toStringAsFixed(0)} FCFA/mois',
                      style: GoogleFonts.poppins(color: Colors.green.shade700),
                    ),
                  ],
                ),
                trailing: IconButton(
                  icon: Icon(Icons.info_outline, color: theme.primaryColor),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Détails du bail pour ${property.titre}'),
                      ),
                    );
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _acceptRequest(
    DemandeLogement acceptedDemande,
    Propriete property,
  ) async {
    final bool confirm =
        await showDialog(
          context: context,
          builder: (BuildContext context) {
            final theme = Theme.of(context);
            return AlertDialog(
              backgroundColor: theme.cardColor,
              title: Text(
                'Accepter la demande ?',
                style: GoogleFonts.poppins(
                  color: theme.textTheme.titleLarge?.color,
                ),
              ),
              content: Text(
                'Voulez-vous accepter la demande de ${acceptedDemande.locataireDisplayName ?? 'ce locataire'} pour "${property.titre}" ? Cela attribuera le logement et rejettera les autres demandes en attente pour ce bien.',
                style: GoogleFonts.poppins(
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(
                    'Annuler',
                    style: GoogleFonts.poppins(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade600,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Accepter'),
                ),
              ],
            );
          },
        ) ??
        false;

    if (!confirm) {
      return;
    }

    try {
      final batch = FirebaseFirestore.instance.batch();
      final demandeRef = FirebaseFirestore.instance
          .collection('demandes_logement')
          .doc(acceptedDemande.id);
      final propertyRef = FirebaseFirestore.instance
          .collection('biens_immobiliers')
          .doc(property.id);

      // Met à jour la demande acceptée
      batch.update(demandeRef, {'statut': 'Acceptée'});
      // Met à jour la propriété pour indiquer qu'elle est occupée par ce locataire
      batch.update(propertyRef, {
        'statut': 'occupé',
        'locataireUid': acceptedDemande.locataireUid,
        'locataireDisplayName': acceptedDemande.locataireDisplayName,
        'locatairePhotoUrl': acceptedDemande.locatairePhotoUrl,
      });

      // Rejette les autres demandes en attente pour cette propriété
      final otherPendingDemandsQuery =
          await FirebaseFirestore.instance
              .collection('demandes_logement')
              .where('bienImmobilierId', isEqualTo: property.id)
              .where('statut', isEqualTo: 'En attente')
              .where('bailleurUid', isEqualTo: _uid)
              .get();

      for (var doc in otherPendingDemandsQuery.docs) {
        if (doc.id != acceptedDemande.id) {
          batch.update(doc.reference, {'statut': 'Refusée'});

          final rejectedDemande = DemandeLogement.fromFirestore(doc);
          await NotificationService().sendNotificationToUser(
            userId: rejectedDemande.locataireUid,
            title: 'Demande de location refusée',
            body:
                'Nous sommes désolés, votre demande pour le bien "${property.titre}" a été refusée.',
            data: {
              'type': 'request_status',
              'status': 'rejected',
              'bienImmobilierId': property.id,
              'propertyTitle': property.titre,
              'bailleurUid': _uid,
              'demandeId': rejectedDemande.id,
            },
          );
        }
      }

      await batch.commit();

      // Envoie la notification au locataire qui a été accepté
      await NotificationService().sendNotificationToUser(
        userId: acceptedDemande.locataireUid,
        title: 'Demande de location acceptée !',
        body:
            'Félicitations ! Votre demande pour le bien "${property.titre}" a été acceptée.',
        data: {
          'type': 'request_status',
          'status': 'accepted',
          'bienImmobilierId': property.id,
          'propertyTitle': property.titre,
          'bailleurUid': _uid,
          'demandeId': acceptedDemande.id,
        },
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Demande acceptée pour ${property.titre} ! Les autres demandes ont été rejetées.',
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur lors de l\'acceptation: $e')),
      );
    }
  }

  Future<void> _rejectRequest(
    DemandeLogement demande,
    String propertyTitle,
  ) async {
    final bool confirm =
        await showDialog(
          context: context,
          builder: (BuildContext context) {
            final theme = Theme.of(context);
            return AlertDialog(
              backgroundColor: theme.cardColor,
              title: Text(
                'Refuser la demande ?',
                style: GoogleFonts.poppins(
                  color: theme.textTheme.titleLarge?.color,
                ),
              ),
              content: Text(
                'Voulez-vous refuser la demande de ${demande.locataireDisplayName ?? 'ce locataire'} pour le logement $propertyTitle ?',
                style: GoogleFonts.poppins(
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(
                    'Annuler',
                    style: GoogleFonts.poppins(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade600,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Refuser'),
                ),
              ],
            );
          },
        ) ??
        false;

    if (!confirm) {
      return;
    }

    try {
      await FirebaseFirestore.instance
          .collection('demandes_logement')
          .doc(demande.id)
          .update({'statut': 'Refusée'});

      await NotificationService().sendNotificationToUser(
        userId: demande.locataireUid,
        title: 'Demande de location refusée',
        body:
            'Nous sommes désolés, votre demande pour le bien "$propertyTitle" a été refusée.',
        data: {
          'type': 'request_status',
          'status': 'rejected',
          'propertyTitle': propertyTitle,
          'bienImmobilierId': demande.bienImmobilierId,
          'bailleurUid': _uid,
          'demandeId': demande.id,
        },
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Demande de ${demande.locataireDisplayName ?? 'ce locataire'} refusée.',
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Erreur lors du refus: $e')));
    }
  }
}
