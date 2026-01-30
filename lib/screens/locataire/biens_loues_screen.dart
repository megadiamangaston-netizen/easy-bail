// lib/screens/locataire/biens_loues_screen.dart

import 'package:cinetpay/cinetpay.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:e_bail_intelligent/screens/bailleur/profile_edit_screen.dart';
import 'package:e_bail_intelligent/constants/app_constants.dart';
import 'package:e_bail_intelligent/services/notification_service.dart';

import 'package:flutter_dotenv/flutter_dotenv.dart';

class BiensLouesScreen extends StatelessWidget {
  const BiensLouesScreen({super.key});

  static const LinearGradient locataireGradient = LinearGradient(
    colors: [Color(0xFF0078FD), Color(0xFF00C6FF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Gradient de paiement - ajusté pour un meilleur contraste en mode sombre si nécessaire
  static const LinearGradient paymentGradient = LinearGradient(
    colors: [Color(0xFFCCCCCC), Color(0xFFFFFFFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Gradient de résiliation - ajusté pour un meilleur contraste en mode sombre si nécessaire
  static const LinearGradient terminationGradient = LinearGradient(
    colors: [Color(0xFFE3E3E3), Color(0xFFFFFFFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient reportGradient = LinearGradient(
    colors: [Color(0xFF000000), Color(0xFF231602)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Nouveau gradient pour le bouton "Voir le contrat"
  static const LinearGradient contractGradient = LinearGradient(
    colors: [Color(0xFF00C6FF), Color(0xFF0078FD)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Utilisation des variables d'environnement
  static String get CINETPAY_API_KEY => dotenv.env['CINETPAY_API_KEY'] ?? '';
  static int get CINETPAY_SITE_ID => int.tryParse(dotenv.env['CINETPAY_SITE_ID'] ?? '') ?? 0;
  static String get CINETPAY_NOTIFY_URL => dotenv.env['CINETPAY_NOTIFY_URL'] ?? '';

  Stream<List<Propriete>> _getBiensLoues() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return Stream.value([]);
    }
    return FirebaseFirestore.instance
        .collection(AppConstants.collectionProperties)
        .where('locataireUid', isEqualTo: user.uid)
        .where('statut', whereIn: ['occupé', 'occupe'])
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => Propriete.fromFirestore(doc)).toList(),
        );
  }

  // Nouvelle méthode pour vérifier si le profil est complet
  Future<bool> _checkIfProfileIsComplete(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return false;
    }

    try {
      final userDoc =
          await FirebaseFirestore.instance
              .collection('utilisateurs')
              .doc(user.uid)
              .get();
      if (!userDoc.exists) {
        return false;
      }

      final data = userDoc.data();
      if (data == null) {
        return false;
      }

      // Liste des champs obligatoires
      final requiredFields = [
        'nom',
        'prenom',
        'cni',
        'dateNaissance',
        'lieuNaissance',
        'nationalite',
        'statutMatrimonial',
        'adresseDomicile',
        'telephone',
      ];

      for (var field in requiredFields) {
        if (data[field] == null || (data[field] as String).isEmpty) {
          return false;
        }
      }

      return true;
    } catch (e) {
      print('Erreur lors de la vérification du profil: $e');
      return false;
    }
  }

  Future<void> _reportProblem(BuildContext context, Propriete propriete) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez vous connecter pour signaler un problème.'),
        ),
      );
      return;
    }

    final TextEditingController problemController = TextEditingController();
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            // FIX: Utilisation de couleurs de thème pour l'arrière-plan et le texte
            backgroundColor: Theme.of(context).colorScheme.surface,
            title: Text(
              'Signaler un problème',
              style: GoogleFonts.poppins(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Décrivez le problème pour le bien au ${propriete.adresse} :',
                    style: GoogleFonts.poppins(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 15),
                  TextField(
                    controller: problemController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: 'Ex: Fuite d\'eau, problème électrique...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      // FIX: Utilisation d'une couleur de thème pour le fond du champ de texte
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surfaceVariant,
                    ),
                    // FIX: Couleur du texte de saisie
                    style: GoogleFonts.poppins(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (problemController.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Veuillez décrire le problème.'),
                      ),
                    );
                    return;
                  }
                  Navigator.of(context).pop(true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: reportGradient.colors.first,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Envoyer le signalement'),
              ),
            ],
          ),
    );

    if (confirm == true && problemController.text.trim().isNotEmpty) {
      try {
        final docRef = await FirebaseFirestore.instance
            .collection('signalements')
            .add({
              'bienImmobilierId': propriete.id,
              'locataireUid': user.uid,
              'bailleurUid': propriete.bailleurUid,
              'description': problemController.text.trim(),
              'dateSignalement': Timestamp.now(),
              'statut': 'En attente',
            });

        // Notifier le bailleur via Cloud Function
        await NotificationService().sendNotificationToUser(
          userId: propriete.bailleurUid,
          title: 'Nouveau signalement',
          body:
              'Un problème a été signalé pour ${propriete.titre} (${propriete.adresse}).',
          data: {
            'type': 'signalement',
            'signalementId': docRef.id,
            'bienImmobilierId': propriete.id,
            'locataireUid': user.uid,
            'bailleurUid': propriete.bailleurUid,
            'description': problemController.text.trim(),
            'click_action': 'FLUTTER_NOTIFICATION_CLICK',
          },
        );

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Problème signalé avec succès ! Le bailleur sera informé.',
            ),
          ),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors de l\'envoi du signalement: $e')),
        );
      }
    }
  }

  Future<void> _showPaymentOptions(
    BuildContext context,
    Propriete propriete,
  ) async {
    // Vérifier si le profil est complet
    final isProfileComplete = await _checkIfProfileIsComplete(context);

    if (!isProfileComplete) {
      await showDialog(
        context: context,
        builder:
            (context) => AlertDialog(
              backgroundColor: Theme.of(context).colorScheme.surface,
              title: Text(
                'Profil incomplet',
                style: GoogleFonts.poppins(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              content: Text(
                'Veuillez compléter votre profil pour pouvoir effectuer des paiements. Ces informations sont nécessaires pour la génération de vos contrats de bail.',
                style: GoogleFonts.poppins(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Annuler',
                    style: GoogleFonts.poppins(
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop(); // Fermer le dialogue
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const ProfileEditScreen(),
                      ),
                    );
                  },
                  child: const Text('Compléter mon profil'),
                ),
              ],
            ),
      );
      return; // Arrêter le processus de paiement ici
    }

    // Continuer avec les options de paiement
    final String? paymentMethod = await showModalBottomSheet<String>(
      context: context,
      builder: (BuildContext context) {
        final ColorScheme colorScheme = Theme.of(context).colorScheme;
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Choisir la méthode de paiement pour le loyer de ${propriete.titre}',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurface,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              _paymentMethodButton(
                context,
                'Payer via CinetPay',
                Icons.phone_android,
                () {
                  Navigator.of(context).pop('CinetPay');
                },
              ),
              const SizedBox(height: 15),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Annuler',
                  style: GoogleFonts.poppins(color: colorScheme.secondary),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (paymentMethod == 'CinetPay') {
      _promptForPhoneNumberAndProcessCinetPay(context, propriete);
    }
  }

  Future<void> _promptForPhoneNumberAndProcessCinetPay(
    BuildContext context,
    Propriete propriete,
  ) async {
    final TextEditingController phoneController = TextEditingController();
    final String? phoneNumber = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            // FIX: Utilisation de couleurs de thème
            backgroundColor: Theme.of(context).colorScheme.surface,
            title: Text(
              'Entrer votre numéro Mobile Money',
              style: GoogleFonts.poppins(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            content: TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                hintText: 'Ex: 67XXXXXXXX (format 67/68/69)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                // FIX: Utilisation d'une couleur de thème pour le fond du champ de texte
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceVariant,
              ),
              // FIX: Couleur du texte de saisie
              style: GoogleFonts.poppins(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (phoneController.text.trim().isEmpty ||
                      !RegExp(
                        r'^(6[789])\d{7}$',
                      ).hasMatch(phoneController.text.trim())) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Veuillez entrer un numéro de téléphone camerounais valide (67/68/69...).',
                        ),
                      ),
                    );
                    return;
                  }
                  Navigator.of(context).pop(phoneController.text.trim());
                },
                child: const Text('Confirmer'),
              ),
            ],
          ),
    );

    if (phoneNumber != null && phoneNumber.isNotEmpty) {
      _processCinetPayPaymentDirectly(context, propriete, phoneNumber);
    }
  }

  Widget _paymentMethodButton(
    BuildContext context,
    String label,
    IconData icon,
    VoidCallback onPressed,
  ) {
    // FIX: Utilisation de couleurs de thème
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        // FIX: Utilisation d'une couleur de fond de carte adaptative au thème
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          // FIX: Utilisation d'une couleur d'ombre adaptative
          BoxShadow(
            color: colorScheme.onSurface.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: onPressed,
        // FIX: Utilisation de couleurs de thème pour l'icône et le texte
        icon: Icon(Icons.phone_android, color: colorScheme.primary, size: 24),
        label: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 16,
            color: colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: colorScheme.primary,
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
        ),
      ),
    );
  }

  Future<void> _processCinetPayPaymentDirectly(
    BuildContext context,
    Propriete propriete,
    String phoneNumber,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erreur: Utilisateur non connecté.')),
      );
      return;
    }

    final transactionId =
        'EBail-${DateTime.now().millisecondsSinceEpoch}-${user.uid.substring(0, 5)}';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => const AlertDialog(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 10),
                Text('Initialisation du paiement via CinetPay...'),
              ],
            ),
          ),
    );

    try {
      final Map<String, dynamic> configData = {
        'apikey': CINETPAY_API_KEY,
        'site_id': CINETPAY_SITE_ID,
        'notify_url': CINETPAY_NOTIFY_URL,
      };

      final Map<String, dynamic> paymentData = {
        'transaction_id': transactionId,
        'amount': propriete.loyer.toInt(),
        'currency': 'XAF',
        'channels': 'MOBILE_MONEY',
        'description': 'Paiement loyer ${propriete.titre}',
        'customer_phone_number': phoneNumber,
        'customer_name': user.displayName ?? 'Locataire',
        'customer_surname': '',
        'customer_email': user.email ?? '',
      };

      final initialPaiementRef = await FirebaseFirestore.instance
          .collection('paiements')
          .add({
            'bailId': 'bail_${propriete.id}',
            'bailleurUid': propriete.bailleurUid,
            'locataireUid': user.uid,
            'montant': propriete.loyer,
            'datePaiement': Timestamp.now(),
            'methodePaiement': 'CinetPay',
            'statut': 'En attente CinetPay (Flutter)',
            'referenceTransaction': transactionId,
            'createdAt': Timestamp.now(),
          });

      Navigator.of(context).pop();

      Navigator.of(context).push(
        MaterialPageRoute(
          builder:
              (context) => CinetPayCheckout(
                title: 'Paiement du Loyer',
                titleStyle: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                titleBackgroundColor: locataireGradient.colors.first,
                configData: configData,
                paymentData: paymentData,
                waitResponse: (response) async {
                  print('CinetPay Response: $response');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Paiement CinetPay terminé. Statut: ${response['status']}',
                      ),
                    ),
                  );

                  String newStatus = 'Échec CinetPay (Flutter)';
                  if (response['status'] == 'ACCEPTED') {
                    newStatus = 'Payé (CinetPay Flutter)';
                  } else if (response['status'] == 'PENDING') {
                    newStatus = 'En attente CinetPay (Flutter)';
                  }

                  await initialPaiementRef.update({
                    'statut': newStatus,
                    'datePaiement': Timestamp.now(),
                    'cinetpayResponseData': response,
                  });
                },
                onError: (error) {
                  print('CinetPay Error: $error');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Erreur CinetPay: ${error['message'] ?? 'Une erreur est survenue.'}',
                      ),
                    ),
                  );

                  initialPaiementRef.update({
                    'statut': 'Erreur CinetPay (Flutter)',
                    'cinetpayErrorData': error,
                  });
                },
              ),
        ),
      );
    } catch (e) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de l\'initialisation CinetPay: $e'),
        ),
      );
      print('Erreur détaillée CinetPay: $e');
    }
  }

  // Nouvelle méthode pour voir le contrat
  // MODIFIÉ : Récupère l'URL directement depuis l'objet Propriete
  Future<void> _viewContract(BuildContext context, Propriete propriete) async {
    try {
      final contractUrl = propriete.contractUrl;

      if (contractUrl != null && contractUrl.isNotEmpty) {
        final uri = Uri.parse(contractUrl);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Impossible d\'ouvrir l\'URL du contrat.'),
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Aucun contrat trouvé pour ce bien.')),
        );
      }
    } catch (e) {
      print('Erreur lors de la récupération du contrat: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la récupération du contrat: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    // Accès facile au thème
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    if (user == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.person_off,
              size: 60,
              color: colorScheme.onSurface.withOpacity(0.4),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30.0),
              child: Text(
                'Veuillez vous connecter pour voir vos biens loués.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return StreamBuilder<List<Propriete>>(
      stream: _getBiensLoues(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF0078FD)),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Erreur: ${snapshot.error}',
              style: GoogleFonts.poppins(color: colorScheme.error),
            ),
          );
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.house_siding,
                  size: 80,
                  color: colorScheme.onSurface.withOpacity(0.4),
                ),
                const SizedBox(height: 15),
                Text(
                  'Aucun bien loué actuellement.',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
              ],
            ),
          );
        }

        final biens = snapshot.data!;
        return ListView.builder(
          padding: const EdgeInsets.all(12.0),
          itemCount: biens.length,
          itemBuilder: (context, index) {
            final propriete = biens[index];
            return _buildBienCard(propriete, context);
          },
        );
      },
    );
  }

  Widget _buildBienCard(Propriete propriete, BuildContext context) {
    // Obtenir le thème actuel pour un accès facile
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    final String displayImageUrl =
        propriete.imageUrls.isNotEmpty
            ? propriete.imageUrls.first
            : 'https://via.placeholder.com/150';

    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final endOfMonth = DateTime(now.year, now.month + 1, 0, 23, 59, 59);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 10),
      elevation: 8,
      // FIX: Remplacer le shadowColor statique par une couleur adaptative
      shadowColor: colorScheme.onSurface.withOpacity(0.1),
      // FIX: Remplacer le fond de la carte par une couleur adaptative
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(18.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              propriete.titre,
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                // FIX: Remplacer le texte statique par une couleur adaptative
                color: colorScheme.primary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child:
                  displayImageUrl.isNotEmpty
                      ? Image.network(
                        displayImageUrl,
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          if (loadingProgress.expectedTotalBytes == null) {
                            return SizedBox(
                              height: 200,
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: locataireGradient.colors.first,
                                ),
                              ),
                            );
                          }
                          return SizedBox(
                            height: 200,
                            child: Center(
                              child: CircularProgressIndicator(
                                value:
                                    loadingProgress.cumulativeBytesLoaded /
                                    loadingProgress.expectedTotalBytes!,
                                color: locataireGradient.colors.first,
                              ),
                            ),
                          );
                        },
                        errorBuilder:
                            (context, error, stackTrace) =>
                                _placeholderImage(context),
                      )
                      : _placeholderImage(context),
            ),
            const SizedBox(height: 15),
            _buildInfoRow(
              context,
              Icons.payments,
              'Loyer',
              '${propriete.loyer.toInt()} FCFA/mois',
              colorScheme.primary,
            ),
            _buildInfoRow(
              context,
              Icons.bed,
              'Chambres',
              '${propriete.nombreChambres}',
              colorScheme.onSurface,
            ),
            _buildInfoRow(
              context,
              Icons.chair,
              'Meublé',
              propriete.meuble ? 'Oui' : 'Non',
              colorScheme.onSurface,
            ),
            _buildInfoRow(
              context,
              Icons.location_on,
              'Adresse',
              propriete.adresse,
              colorScheme.onSurface,
            ),
            const SizedBox(height: 15),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Début bail: 01/07/2025',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Aujourd\'hui: ${DateFormat('dd/MM/yyyy').format(now)}',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 10),
                StreamBuilder<QuerySnapshot>(
                  stream:
                      FirebaseFirestore.instance
                          .collection('paiements')
                          .where('bailId', isEqualTo: 'bail_${propriete.id}')
                          .where(
                            'locataireUid',
                            isEqualTo: FirebaseAuth.instance.currentUser!.uid,
                          )
                          .where('statut', isEqualTo: 'Payé')
                          .where(
                            'datePaiement',
                            isGreaterThanOrEqualTo: startOfMonth,
                          )
                          .where(
                            'datePaiement',
                            isLessThanOrEqualTo: endOfMonth,
                          )
                          .snapshots(),
                  builder: (context, paymentSnapshot) {
                    if (paymentSnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return _buildInfoRow(
                        context,
                        Icons.calendar_today,
                        'Statut du mois en cours',
                        'Vérification...',
                        colorScheme.onSurface.withOpacity(0.6),
                      );
                    }
                    if (paymentSnapshot.hasError) {
                      return _buildInfoRow(
                        context,
                        Icons.error,
                        'Statut du mois en cours',
                        'Erreur',
                        colorScheme.error,
                      );
                    }

                    final hasPaid =
                        paymentSnapshot.data?.docs.isNotEmpty ?? false;
                    final paymentDate =
                        hasPaid
                            ? DateFormat('dd/MM/yyyy').format(
                              (paymentSnapshot.data!.docs.first.data()
                                      as Map<String, dynamic>)['datePaiement']
                                  .toDate(),
                            )
                            : '';

                    return _buildInfoRow(
                      context,
                      Icons.calendar_today,
                      'Statut du mois en cours',
                      hasPaid ? 'Payé le $paymentDate' : 'Non payé',
                      hasPaid ? colorScheme.primary : colorScheme.error,
                    );
                  },
                ),
              ],
            ),
            // FIX: Remplacer le diviseur statique par une couleur adaptative
            Divider(
              height: 30,
              thickness: 0.8,
              color: colorScheme.onSurface.withOpacity(0.2),
            ),
            Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _actionButton(
                        context,
                        Icons.payment,
                        'Payer le loyer',
                        paymentGradient,
                        () => _showPaymentOptions(context, propriete),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _actionButton(
                        context,
                        Icons.cancel,
                        'Demande résiliation',
                        terminationGradient,
                        () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Demande de résiliation pour ${propriete.titre}',
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _actionButton(
                        context,
                        Icons.description,
                        'Voir le contrat',
                        contractGradient,
                        () => _viewContract(context, propriete),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _actionButton(
                        context,
                        Icons.report_problem,
                        'Signaler un problème',
                        reportGradient,
                        () => _reportProblem(context, propriete),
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

  Widget _placeholderImage(BuildContext context) {
    // Obtenir le thème actuel pour un accès facile
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Container(
      height: 200,
      width: double.infinity,
      decoration: BoxDecoration(
        // FIX: Remplacer le fond statique par une couleur adaptative
        color: colorScheme.surfaceVariant,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // FIX: Remplacer la couleur statique de l'icône par une couleur adaptative
            Icon(
              Icons.house_siding,
              size: 70,
              color: colorScheme.onSurface.withOpacity(0.4),
            ),
            const SizedBox(height: 10),
            Text(
              'Image non disponible',
              style: GoogleFonts.poppins(
                // FIX: Remplacer la couleur statique du texte par une couleur adaptative
                color: colorScheme.onSurface.withOpacity(0.5),
                fontSize: 14,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
    Color valueColor,
  ) {
    // Obtenir le thème actuel pour un accès facile
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colorScheme.secondary),
          const SizedBox(width: 10),
          Text(
            '$label: ',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              // FIX: Remplacer la couleur statique par une couleur adaptative
              color: colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                // La couleur de la valeur est déjà passée en paramètre, ce qui est bien.
                color: valueColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(
    BuildContext context,
    IconData icon,
    String label,
    LinearGradient gradient,
    VoidCallback onPressed, {
    bool fullWidth = false,
  }) {
    final isPaymentButton = label == 'Payer le loyer';
    final isTerminationButton = label == 'Demande résiliation';
    final isContractButton = label == 'Voir le contrat';

    Color iconColor;
    Color textColor;

    if (isPaymentButton) {
      iconColor = const Color(0xFF0078FD); // Use main gradient color
      textColor = const Color(0xFF0078FD);
    } else if (isTerminationButton) {
      iconColor = Colors.red.shade800;
      textColor = Colors.red.shade800;
    } else if (isContractButton) {
      iconColor = Colors.white;
      textColor = Colors.white;
    } else {
      iconColor = Colors.white;
      textColor = Colors.white;
    }

    // FIX: Remplacer le BoxShadow statique par une couleur adaptative
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: fullWidth ? double.infinity : null,
      decoration: BoxDecoration(
        color:
            Theme.of(
              context,
            ).cardColor, // Use a themed color for the background
        gradient: gradient,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          // FIX: Utilisation d'une couleur d'ombre adaptative
          BoxShadow(
            color: colorScheme.onSurface.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: onPressed,
        // FIX: Utilisation d'une couleur d'icône plus visible en mode sombre
        icon: Icon(icon, color: textColor, size: 20),
        label: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: textColor,
            fontWeight: FontWeight.w500,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: textColor,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
          minimumSize:
              fullWidth ? const Size(double.infinity, 45) : const Size(140, 40),
        ),
      ),
    );
  }
}
