// lib/screens/bailleur/reports_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:e_bail_intelligent/services/notification_service.dart';
import 'package:e_bail_intelligent/constants/app_constants.dart';

// Modèle simple pour un signalement
class Signalement {
  final String id;
  final String bienImmobilierId;
  final String locataireUid;
  final String bailleurUid;
  final String description;
  final Timestamp dateSignalement;
  final String statut;

  Signalement({
    required this.id,
    required this.bienImmobilierId,
    required this.locataireUid,
    required this.bailleurUid,
    required this.description,
    required this.dateSignalement,
    required this.statut,
  });

  factory Signalement.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Signalement(
      id: doc.id,
      bienImmobilierId: data['bienImmobilierId'] ?? '',
      locataireUid: data['locataireUid'] ?? '',
      bailleurUid: data['bailleurUid'] ?? '',
      description: data['description'] ?? '',
      dateSignalement: data['dateSignalement'] ?? Timestamp.now(),
      statut: data['statut'] ?? 'En attente',
    );
  }
}

// Modèle pour combiner les données du signalement, de la propriété et du locataire
class SignalementDetail {
  final Signalement signalement;
  final String propertyTitle;
  final String locataireName;

  SignalementDetail({
    required this.signalement,
    required this.propertyTitle,
    required this.locataireName,
  });
}

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final String? _currentBailleurUid = FirebaseAuth.instance.currentUser?.uid;

  // Fonction pour envoyer une notification FCM (legacy - deprecated)
  Future<void> _sendNotification(
    String targetToken,
    String title,
    String body,
  ) async {
    // Deprecated: direct FCM HTTP sending removed. Use NotificationService().sendNotificationToUser instead.
    print('[Deprecated] _sendNotification called. No action taken.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_currentBailleurUid == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off, size: 60, color: theme.hintColor),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30.0),
              child: Text(
                'Veuillez vous connecter en tant que bailleur pour voir les signalements.',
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

    return _buildReportsList();
  }

  Widget _buildReportsList() {
    final theme = Theme.of(context);

    return StreamBuilder<QuerySnapshot>(
      stream:
          FirebaseFirestore.instance
              .collection('signalements')
              .where('bailleurUid', isEqualTo: _currentBailleurUid)
              .orderBy('dateSignalement', descending: true)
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
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.check_circle_outline,
                  size: 80,
                  color: theme.hintColor,
                ),
                const SizedBox(height: 15),
                Text(
                  'Aucun signalement pour le moment.',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: theme.textTheme.bodyLarge?.color,
                  ),
                ),
              ],
            ),
          );
        }

        return FutureBuilder<List<SignalementDetail>>(
          future: Future.wait(
            snapshot.data!.docs.map((doc) async {
              final signalement = Signalement.fromFirestore(doc);
              final propertyDoc =
                  await FirebaseFirestore.instance
                      .collection('biens_immobiliers')
                      .doc(signalement.bienImmobilierId)
                      .get();
              final userDoc =
                  await FirebaseFirestore.instance
                      .collection('utilisateurs')
                      .doc(signalement.locataireUid)
                      .get();

              String propertyTitle = 'Bien inconnu';
              if (propertyDoc.exists) {
                propertyTitle =
                    propertyDoc.data()?['titre'] ?? 'Bien sans titre';
              }

              String locataireName = 'Locataire inconnu';
              if (userDoc.exists) {
                locataireName =
                    userDoc.data()?['displayName'] ?? 'Locataire inconnu';
              }

              return SignalementDetail(
                signalement: signalement,
                propertyTitle: propertyTitle,
                locataireName: locataireName,
              );
            }),
          ),
          builder: (context, detailsSnapshot) {
            if (detailsSnapshot.connectionState == ConnectionState.waiting) {
              return Center(
                child: CircularProgressIndicator(color: theme.primaryColor),
              );
            }
            if (detailsSnapshot.hasError) {
              return Center(
                child: Text(
                  'Erreur lors du chargement des détails: ${detailsSnapshot.error}',
                  style: GoogleFonts.poppins(color: Colors.red),
                ),
              );
            }

            final signalementsDetails = detailsSnapshot.data ?? [];
            return ListView.builder(
              padding: const EdgeInsets.all(12.0),
              itemCount: signalementsDetails.length,
              itemBuilder: (context, index) {
                final detail = signalementsDetails[index];
                return _buildDismissibleSignalementCard(
                  detail.signalement,
                  detail.propertyTitle,
                  detail.locataireName,
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildDismissibleSignalementCard(
    Signalement signalement,
    String propertyTitle,
    String locataireName,
  ) {
    return Dismissible(
      key: Key(signalement.id),
      direction: DismissDirection.endToStart,
      onDismissed: (direction) {
        _deleteSignalement(signalement.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Le signalement de "${signalement.description}" a été supprimé.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        color: Colors.red.shade600,
        child: const Icon(Icons.delete, color: Colors.white, size: 30),
      ),
      child: _buildSignalementCard(signalement, propertyTitle, locataireName),
    );
  }

  Widget _buildSignalementCard(
    Signalement signalement,
    String propertyTitle,
    String locataireName,
  ) {
    final theme = Theme.of(context);
    final bool isResolved = signalement.statut == 'Résolu';

    return Card(
      color: theme.cardColor,
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              propertyTitle,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: theme.textTheme.titleLarge?.color,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'De : $locataireName',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: theme.textTheme.bodyMedium?.color,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Description : ${signalement.description}',
              style: GoogleFonts.poppins(
                fontSize: 15,
                color: theme.textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Date : ${DateFormat('dd/MM/yyyy HH:mm').format(signalement.dateSignalement.toDate())}',
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: theme.textTheme.bodySmall?.color,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      isResolved ? Icons.check_circle : Icons.warning_rounded,
                      color:
                          isResolved
                              ? Colors.green.shade700
                              : Colors.orange.shade700,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Statut : ${signalement.statut}',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color:
                            isResolved
                                ? Colors.green.shade700
                                : Colors.orange.shade700,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    if (!isResolved)
                      ElevatedButton.icon(
                        onPressed:
                            () => _updateSignalementStatus(
                              signalement,
                              'Résolu',
                              propertyTitle,
                            ),
                        icon: const Icon(
                          Icons.check_circle,
                          color: Colors.white,
                          size: 18,
                        ),
                        label: Text(
                          'Résolu',
                          style: GoogleFonts.poppins(color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade600,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    if (isResolved)
                      ElevatedButton.icon(
                        onPressed:
                            () => _updateSignalementStatus(
                              signalement,
                              'En attente',
                              propertyTitle,
                            ),
                        icon: const Icon(
                          Icons.refresh,
                          color: Colors.white,
                          size: 18,
                        ),
                        label: Text(
                          'Réouvrir',
                          style: GoogleFonts.poppins(color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueGrey.shade600,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteSignalement(String signalementId) async {
    try {
      await FirebaseFirestore.instance
          .collection('signalements')
          .doc(signalementId)
          .delete();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la suppression du signalement: $e'),
          ),
        );
      }
    }
  }

  // Fonction pour mettre à jour le statut du signalement et envoyer une notification au locataire
  Future<void> _updateSignalementStatus(
    Signalement signalement,
    String newStatus,
    String propertyTitle,
  ) async {
    try {
      await FirebaseFirestore.instance
          .collection('signalements')
          .doc(signalement.id)
          .update({'statut': newStatus});

      // Envoi via Cloud Functions (NotificationService)
      await NotificationService().sendNotificationToUser(
        userId: signalement.locataireUid,
        title: 'Mise à jour du signalement',
        body:
            'Le statut de votre signalement pour le bien "$propertyTitle" a été mis à jour : "$newStatus".',
        data: {
          'type': AppConstants.notificationTypeReportStatus,
          'signalementId': signalement.id,
          'bienImmobilierId': signalement.bienImmobilierId,
          'nouveauStatut': newStatus,
        },
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Statut du signalement mis à jour vers "$newStatus" !',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la mise à jour du statut: $e'),
          ),
        );
      }
    }
  }
}
