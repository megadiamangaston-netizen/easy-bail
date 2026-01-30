// lib/screens/bailleur/payments_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:e_bail_intelligent/services/notification_service.dart';
import 'package:e_bail_intelligent/constants/app_constants.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  // Sélecteurs de date pour le filtrage. Initialement vides pour afficher toutes les données.
  String _selectedMonth = '';
  String _selectedYear = '';
  final List<String> _months = [
    'Tous', // Ajout d'une option "Tous"
    'Janvier',
    'Février',
    'Mars',
    'Avril',
    'Mai',
    'Juin',
    'Juillet',
    'Août',
    'Septembre',
    'Octobre',
    'Novembre',
    'Décembre',
  ];
  List<String> _years = ['Tous'];

  // Données du tableau de bord
  double _totalPaidRevenus = 0;
  double _totalExpectedRevenus = 0;
  double _totalCautions = 0;

  // Cache des noms des locataires
  final Map<String, String> _locataireNamesCache = {};
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    // Initialisation de la liste des années
    _generateYears();

    // Réinitialisation du compteur de notifications de paiement
    _resetPaymentNotificationCount();

    // Récupération des données initiales pour les statistiques
    _fetchAllData();
  }

  // Génère une liste d'années à partir de l'année actuelle jusqu'à 2000
  void _generateYears() {
    final now = DateTime.now();
    for (int i = 0; i <= 25; i++) {
      _years.add((now.year - i).toString());
    }
  }

  // Fonction principale pour récupérer toutes les données en fonction des filtres actuels
  Future<void> _fetchAllData() async {
    if (_currentUser == null) return;

    // Récupérer le revenu total attendu de toutes les propriétés
    final biensSnapshot =
        await FirebaseFirestore.instance
            .collection('biens_immobiliers')
            .where('bailleurUid', isEqualTo: _currentUser!.uid)
            .where('locataireUid', isNull: false)
            .get();

    double totalExpected = 0;
    for (var bienDoc in biensSnapshot.docs) {
      final data = bienDoc.data();
      final loyerValue = data['loyer'];
      double montantLoyer = 0;

      if (loyerValue != null) {
        String cleanedValue;
        if (loyerValue is String) {
          cleanedValue = loyerValue.replaceAll(',', '').replaceAll(' ', '');
          montantLoyer = double.tryParse(cleanedValue) ?? 0;
        } else if (loyerValue is num) {
          montantLoyer = loyerValue.toDouble();
        }
      }

      final locataireUid = data['locataireUid'] as String?;

      if (montantLoyer > 0 && locataireUid != null) {
        totalExpected += montantLoyer;
      }
    }

    // Récupérer les paiements payés en fonction des filtres de mois et d'année
    Query paymentsQuery = FirebaseFirestore.instance
        .collection('paiements')
        .where('bailleurUid', isEqualTo: _currentUser!.uid)
        // Modifié pour inclure à la fois 'Payé' et 'payé'
        .where('statut', whereIn: ['Payé', 'payé']);

    if (_selectedMonth.isNotEmpty && _selectedMonth != 'Tous') {
      paymentsQuery = paymentsQuery.where('mois', isEqualTo: _selectedMonth);
    }
    if (_selectedYear.isNotEmpty && _selectedYear != 'Tous') {
      paymentsQuery = paymentsQuery.where('annee', isEqualTo: _selectedYear);
    }

    final paidPaymentsSnapshot = await paymentsQuery.get();

    double totalPaid = 0;
    for (var doc in paidPaymentsSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>?;
      totalPaid += (data?['montant'] ?? 0).toDouble();
    }

    // Récupérer les cautions totales pour les propriétés occupées
    double totalCautions = 0;
    for (var bienDoc in biensSnapshot.docs) {
      final cautionValue = bienDoc.data()['caution'];
      if (cautionValue is String) {
        String cleanedValue = cautionValue
            .replaceAll(',', '')
            .replaceAll(' ', '');
        totalCautions += double.tryParse(cleanedValue) ?? 0;
      } else if (cautionValue is num) {
        totalCautions += cautionValue.toDouble();
      }
    }

    // Mise à jour de l'état avec les nouvelles données
    setState(() {
      _totalExpectedRevenus = totalExpected;
      _totalPaidRevenus = totalPaid;
      _totalCautions = totalCautions;
    });
  }

  // Réinitialise le compteur de notifications de paiement dans Firestore
  void _resetPaymentNotificationCount() {
    if (_currentUser != null) {
      FirebaseFirestore.instance
          .collection('utilisateurs')
          .doc(_currentUser!.uid)
          .update({'notifications_count.payments': 0});
    }
  }

  // Fonction pour envoyer une notification FCM
  Future<void> _sendNotification(
    String targetToken,
    String title,
    String body,
  ) async {
    // Deprecated: direct FCM HTTP calls removed. Use NotificationService().sendNotificationToUser instead.
    print(
      '[DEPRECATED] _sendNotification is disabled. Use NotificationService().sendNotificationToUser.',
    );
  }

  // Fonction pour mettre à jour le statut d'un paiement
  Future<void> _updatePaymentStatus(
    String paiementId,
    String locataireUid,
    String newStatus,
    String bienAdresse,
  ) async {
    try {
      await FirebaseFirestore.instance
          .collection('paiements')
          .doc(paiementId)
          .update({
            'statut': newStatus,
            'datePaiement':
                newStatus == 'Payé' ? FieldValue.serverTimestamp() : null,
          });

      // Mettre à jour les données après le changement
      _fetchAllData();

      // Envoyer une notification via Cloud Functions (NotificationService)
      final success = await NotificationService().sendNotificationToUser(
        userId: locataireUid,
        title: 'Mise à jour de votre paiement',
        body:
            'Le statut de votre paiement pour le bien "$bienAdresse" a été mis à jour : "$newStatus".',
        data: {
          'type': AppConstants.notificationTypePayment,
          'paiementId': paiementId,
          'statut': newStatus,
          'bienAdresse': bienAdresse,
          'click_action': 'FLUTTER_NOTIFICATION_CLICK',
        },
      );
      if (!success) {
        print('Échec de l\'envoi de la notification via Cloud Function.');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Statut du paiement mis à jour vers "$newStatus" !'),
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

  // Méthode utilitaire pour calculer le taux de recouvrement mensuel
  double _getRecoveryRate() {
    if (_totalExpectedRevenus == 0) return 0;
    return (_totalPaidRevenus / _totalExpectedRevenus) * 100;
  }

  // Widget pour construire la section d'en-tête avec recherche et sélecteurs
  Widget _buildHeaderSection() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).colorScheme.outline.withOpacity(0.2),
                  ),
                ),
                child: TextField(
                  style: GoogleFonts.poppins(),
                  decoration: InputDecoration(
                    hintText: 'Rechercher un paiement...',
                    hintStyle: GoogleFonts.poppins(
                      color: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.color?.withOpacity(0.6),
                    ),
                    border: InputBorder.none,
                    icon: Icon(
                      Icons.search,
                      color: Theme.of(context).iconTheme.color,
                    ),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value.toLowerCase();
                    });
                  },
                ),
              ),
            ),
            const SizedBox(width: 12),
            _buildRefreshButton(),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _buildMonthDropdown()),
            const SizedBox(width: 16),
            Expanded(child: _buildYearDropdown()),
          ],
        ),
      ],
    );
  }

  // Widget d'aide pour le bouton de rafraîchissement
  Widget _buildRefreshButton() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: _fetchAllData,
        borderRadius: BorderRadius.circular(12),
        child: const Icon(Icons.refresh, color: Colors.white, size: 20),
      ),
    );
  }

  // Widget pour le menu déroulant du mois
  Widget _buildMonthDropdown() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outline.withOpacity(0.2)),
      ),
      child: DropdownButtonFormField<String>(
        value: _selectedMonth.isEmpty ? 'Tous' : _selectedMonth,
        items:
            _months.map((String value) {
              return DropdownMenuItem<String>(
                value: value,
                child: Text(value, style: GoogleFonts.poppins()),
              );
            }).toList(),
        onChanged: (String? newValue) {
          if (newValue != null) {
            setState(() {
              _selectedMonth = newValue == 'Tous' ? '' : newValue;
              _fetchAllData();
            });
          }
        },
        decoration: const InputDecoration(border: InputBorder.none),
        dropdownColor: theme.colorScheme.surface,
        style: GoogleFonts.poppins(color: theme.textTheme.bodyLarge?.color),
        icon: Icon(Icons.arrow_drop_down, color: theme.iconTheme.color),
      ),
    );
  }

  // Widget pour le menu déroulant de l'année
  Widget _buildYearDropdown() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outline.withOpacity(0.2)),
      ),
      child: DropdownButtonFormField<String>(
        value: _selectedYear.isEmpty ? 'Tous' : _selectedYear,
        items:
            _years.map((String value) {
              return DropdownMenuItem<String>(
                value: value,
                child: Text(value, style: GoogleFonts.poppins()),
              );
            }).toList(),
        onChanged: (String? newValue) {
          if (newValue != null) {
            setState(() {
              _selectedYear = newValue == 'Tous' ? '' : newValue;
              _fetchAllData();
            });
          }
        },
        decoration: const InputDecoration(border: InputBorder.none),
        dropdownColor: theme.colorScheme.surface,
        style: GoogleFonts.poppins(color: theme.textTheme.bodyLarge?.color),
        icon: Icon(Icons.arrow_drop_down, color: theme.iconTheme.color),
      ),
    );
  }

  // Widget pour construire les cartes de statistiques principales
  Widget _buildMainStatsCards() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 1.2,
      children: [
        _buildStatCard(
          title: 'Revenus Perçus',
          value:
              '${NumberFormat.currency(locale: 'fr_FR', symbol: 'Fcfa', decimalDigits: 0).format(_totalPaidRevenus)}',
          icon: Icons.account_balance_wallet,
          color: Colors.green,
          subtitle: 'Dans la période',
        ),
        _buildStatCard(
          title: 'Loyers Attendus',
          value:
              '${NumberFormat.currency(locale: 'fr_FR', symbol: 'Fcfa', decimalDigits: 0).format(_totalExpectedRevenus - _totalPaidRevenus)}',
          icon: Icons.schedule,
          color: Colors.orange,
          subtitle: 'Total attendu',
        ),
        _buildStatCard(
          title: 'Taux Recouvrement',
          value: '${_getRecoveryRate().toStringAsFixed(1)}%',
          icon: Icons.trending_up,
          color: Colors.blue,
          subtitle: 'Dans la période',
        ),
        _buildStatCard(
          title: 'Cautions',
          value:
              '${NumberFormat.currency(locale: 'fr_FR', symbol: 'Fcfa', decimalDigits: 0).format(_totalCautions)}',
          icon: Icons.security,
          color: Colors.purple,
          subtitle: 'Collectées',
        ),
      ],
    );
  }

  // Widget d'aide pour les cartes de statistiques
  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Utiliser une rangée pour aligner l'icône et le titre
          Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 8),
              // Utiliser Expanded et FittedBox pour le titre afin d'éviter le débordement
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).textTheme.titleLarge?.color,
                    ),
                    overflow: TextOverflow.ellipsis,
                    softWrap: true,
                  ),
                ),
              ),
            ],
          ),
          // Utiliser Spacer pour espacer les éléments
          const Spacer(),
          // FittedBox pour la valeur principale afin de la réduire si nécessaire
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
          // Texte du sous-titre avec une petite taille de police
          Text(
            subtitle,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
            overflow: TextOverflow.ellipsis,
            softWrap: true,
          ),
        ],
      ),
    );
  }

  // Récupère le flux de paiements Firestore en fonction des filtres actuels
  Stream<QuerySnapshot> _getPaymentsStream() {
    // La requête de base récupère tous les paiements du bailleur dont le statut est 'Payé'.
    // NOTE : Assurez-vous que la valeur dans votre base de données est bien 'Payé' (avec un 'P' majuscule et un 'é').
    Query paymentsQuery = FirebaseFirestore.instance
        .collection('paiements')
        .where('bailleurUid', isEqualTo: _currentUser!.uid)
        // Utilisation de `whereIn` pour accepter les deux valeurs
        .where('statut', whereIn: ['Payé', 'payé']);

    // Applique le filtre de mois si un mois spécifique est sélectionné
    if (_selectedMonth.isNotEmpty && _selectedMonth != 'Tous') {
      paymentsQuery = paymentsQuery.where('mois', isEqualTo: _selectedMonth);
    }
    // Applique le filtre d'année si une année spécifique est sélectionnée
    if (_selectedYear.isNotEmpty && _selectedYear != 'Tous') {
      paymentsQuery = paymentsQuery.where('annee', isEqualTo: _selectedYear);
    }

    return paymentsQuery.snapshots();
  }

  // Widget pour construire la liste des paiements récents
  Widget _buildRecentPaymentsList() {
    return StreamBuilder<QuerySnapshot>(
      // Récupère les paiements pour le mois et l'année sélectionnés
      stream: _getPaymentsStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(
              color: Theme.of(context).primaryColor,
            ),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Erreur : ${snapshot.error}',
              style: GoogleFonts.poppins(color: Colors.red),
            ),
          );
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Text(
              'Aucun paiement payé n\'a été trouvé pour cette période.',
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
          );
        }

        // Filtre les paiements localement par requête de recherche
        final paiements =
            snapshot.data!.docs.where((doc) {
              final data = doc.data() as Map<String, dynamic>?;
              if (data == null) {
                return false;
              }
              final locataireName = data['locataireNom'] ?? '';
              final adresse = data['adresseBien'] ?? '';
              final matchesSearchQuery =
                  locataireName.toLowerCase().contains(_searchQuery) ||
                  adresse.toLowerCase().contains(_searchQuery);
              return matchesSearchQuery;
            }).toList();

        if (paiements.isEmpty) {
          return Center(
            child: Text(
              'Aucun paiement ne correspond à votre recherche.',
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
          );
        }

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: paiements.length,
          itemBuilder: (context, index) {
            final data = paiements[index].data() as Map<String, dynamic>?;

            if (data == null) {
              return const SizedBox.shrink();
            }

            final montant = data['montant'] ?? 0;
            final bienAdresse = data['adresseBien'] ?? 'Adresse inconnue';
            final locataireName = data['locataireNom'] ?? 'Locataire Inconnu';
            final datePaiement = data['datePaiement']?.toDate();

            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(
                      context,
                    ).colorScheme.shadow.withOpacity(0.1),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.person_outline,
                            color: Theme.of(context).primaryColor,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            locataireName,
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                              color:
                                  Theme.of(context).textTheme.titleLarge?.color,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.shade600,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          // Le statut est maintenant affiché tel qu'il est dans la base de données
                          // mais le filtre est fait sur les deux cas
                          'Payé',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          bienAdresse,
                          style: GoogleFonts.poppins(
                            color:
                                Theme.of(context).textTheme.bodyMedium?.color,
                            fontSize: 14,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Montant du loyer',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color:
                                  Theme.of(context).textTheme.bodySmall?.color,
                            ),
                          ),
                          Text(
                            '${NumberFormat.currency(locale: 'fr_FR', symbol: 'Fcfa', decimalDigits: 0).format(montant)}',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.green.shade600,
                            ),
                          ),
                        ],
                      ),
                      if (datePaiement != null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Date de paiement',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color:
                                    Theme.of(
                                      context,
                                    ).textTheme.bodySmall?.color,
                              ),
                            ),
                            Text(
                              DateFormat('dd/MM/yyyy').format(datePaiement),
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color:
                                    Theme.of(
                                      context,
                                    ).textTheme.bodyLarge?.color,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_currentUser == null) {
      return Center(
        child: Text(
          'Veuillez vous connecter pour voir les paiements.',
          style: GoogleFonts.poppins(color: theme.textTheme.bodyLarge?.color),
        ),
      );
    }
    return Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeaderSection(),
              const SizedBox(height: 24),
              _buildMainStatsCards(),
              const SizedBox(height: 24),
              _buildRecentPaymentsList(),
            ],
          ),
        ),
      ),
    );
  }
}
