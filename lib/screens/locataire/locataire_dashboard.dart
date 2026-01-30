// lib/screens/locataire/locataire_dashboard.dart

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:e_bail_intelligent/screens/welcome_screen.dart';
import 'package:e_bail_intelligent/screens/locataire/available_properties_screen.dart';
import 'package:e_bail_intelligent/screens/locataire/biens_loues_screen.dart';
import 'package:e_bail_intelligent/screens/locataire/locataire_payments_screen.dart';
import 'package:e_bail_intelligent/screens/locataire/settings_screen.dart';
import 'package:e_bail_intelligent/screens/locataire/favorite_properties_screen.dart'; // NOUVEAU: Import de l'écran des favoris
import 'package:e_bail_intelligent/screens/ai_chat/assistance_type_selection.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:e_bail_intelligent/providers/optimized_theme_provider.dart';
import 'package:e_bail_intelligent/models/theme_models.dart';
import 'package:e_bail_intelligent/widgets/harmonized_theme_selector.dart';
import 'package:e_bail_intelligent/widgets/responsive_bottom_navigation.dart';
import 'package:e_bail_intelligent/widgets/notification_bell_widget.dart';
import 'package:e_bail_intelligent/screens/notifications/notifications_screen.dart';
import 'package:e_bail_intelligent/screens/locataire/tenant_invitations_screen.dart';
import 'package:rxdart/rxdart.dart';

// Modèle de données pour une notification unifiée
class NotificationItem {
  final String id;
  final String title;
  final String message;
  final String statut;
  final IconData icon;
  final Color color;
  final DateTime date;
  final String type;

  NotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.statut,
    required this.icon,
    required this.color,
    required this.date,
    required this.type,
  });
}

class LocataireDashboard extends StatefulWidget {
  const LocataireDashboard({super.key});

  @override
  State<LocataireDashboard> createState() => _LocataireDashboardState();
}

class _LocataireDashboardState extends State<LocataireDashboard> {
  int _selectedIndex = 0;
  User? _currentUser;

  final List<String> _titles = [
    'Accueil',
    'Logements',
    'Bien Loué',
    'Paiements',
    'Assistant IA',
  ];

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (!mounted) return;
      setState(() {
        _currentUser = user;
      });
    });
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  Future<void> _deleteNotification(String notificationId, String type) async {
    try {
      if (type == 'demande') {
        await FirebaseFirestore.instance
            .collection('demandes_logement')
            .doc(notificationId)
            .delete();
      } else if (type == 'signalement') {
        await FirebaseFirestore.instance
            .collection('signalements')
            .doc(notificationId)
            .delete();
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Notification supprimée')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors de la suppression: $e')),
        );
      }
    }
  }

  Stream<List<NotificationItem>> _getCombinedNotificationsStream() {
    final user = _currentUser;
    if (user == null) {
      return Stream.value([]);
    }

    final signalementsStream = FirebaseFirestore.instance
        .collection('signalements')
        .where('locataireUid', isEqualTo: user.uid)
        .orderBy('dateSignalement', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final data = doc.data();
            final statut = data['statut'] ?? 'En attente';
            IconData icon;
            Color color;

            switch (statut) {
              case 'En attente':
                icon = Icons.access_time;
                color = Colors.orange.shade700;
                break;
              case 'En cours':
                icon = Icons.settings;
                color = Colors.blue.shade700;
                break;
              case 'Résolu':
                icon = Icons.check_circle;
                color = Colors.green.shade700;
                break;
              default:
                icon = Icons.info_outline;
                color = Colors.grey.shade700;
            }

            return NotificationItem(
              id: doc.id,
              title: 'Signalement : ${data['description']}',
              message: 'Votre signalement est au statut : **$statut**',
              statut: statut,
              icon: icon,
              color: color,
              date: (data['dateSignalement'] as Timestamp).toDate(),
              type: 'signalement',
            );
          }).toList();
        });

    final demandesStream = FirebaseFirestore.instance
        .collection('demandes_logement')
        .where('locataireUid', isEqualTo: user.uid)
        .orderBy('dateDemande', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final data = doc.data();
            final statut = data['statut'] ?? 'En attente';
            IconData icon;
            Color color;

            switch (statut) {
              case 'En attente':
                icon = Icons.hourglass_empty;
                color = Colors.orange.shade700;
                break;
              case 'Acceptée':
                icon = Icons.check_circle_outline;
                color = Colors.green.shade700;
                break;
              case 'Refusée':
                icon = Icons.cancel;
                color = Colors.red.shade700;
                break;
              default:
                icon = Icons.info_outline;
                color = Colors.grey.shade700;
            }

            return NotificationItem(
              id: doc.id,
              title:
                  'Demande de location pour le bien : ${data['bienImmobilierId']}',
              message: 'Votre demande a été mise à jour : **$statut**',
              statut: statut,
              icon: icon,
              color: color,
              date: (data['dateDemande'] as Timestamp).toDate(),
              type: 'demande',
            );
          }).toList();
        });

    return Rx.combineLatest2(signalementsStream, demandesStream, (
      List<NotificationItem> signalements,
      List<NotificationItem> demandes,
    ) {
      final allNotifications = [...signalements, ...demandes];
      allNotifications.sort((a, b) => b.date.compareTo(a.date));
      return allNotifications;
    });
  }

  Widget _buildHomeContent(BuildContext context) {
    final user = _currentUser;
    final colorScheme = Theme.of(context).colorScheme;

    if (user == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.person_off,
              size: 60,
              color: colorScheme.onBackground.withOpacity(0.4),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30.0),
              child: Text(
                'Veuillez vous connecter pour voir votre tableau de bord.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: colorScheme.onBackground.withOpacity(0.6),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final List<Map<String, dynamic>> tutorials = [
      {
        'title': '1. Rechercher votre logement idéal',
        'description':
            'Utilisez la section "Logements" pour parcourir les annonces. Filtrez par prix, localisation et autres critères.',
        'icon': Icons.search,
        'onTap': () => _onItemTapped(1),
      },
      {
        'title': '2. Envoyer une demande de location',
        'description':
            'Quand vous trouvez un bien qui vous plaît, soumettez une demande. Le bailleur vous répondra rapidement.',
        'icon': Icons.send,
        'onTap': () => {},
      },
      {
        'title': '3. Payer votre loyer en toute sécurité',
        'description':
            'Une fois le bail signé, rendez-vous dans "Paiements" pour régler votre loyer mensuel en quelques clics via Mobile Money.',
        'icon': Icons.payments,
        'onTap': () => _onItemTapped(3),
      },
      {
        'title': '4. Signaler un problème facilement',
        'description':
            'Utilisez le menu latéral pour signaler un problème dans votre logement, comme une fuite d\'eau ou un dysfonctionnement électrique.',
        'icon': Icons.report_problem,
        'onTap': () => {},
      },
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bonjour, ${user.displayName ?? user.email ?? 'Locataire'} !',
            style: GoogleFonts.poppins(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: colorScheme.onBackground,
            ),
          ),
          const SizedBox(height: 20),

          Text(
            'Comment utiliser l\'application ?',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: colorScheme.onBackground,
            ),
          ),
          const SizedBox(height: 15),
          SizedBox(
            height: 150,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: tutorials.length,
              itemBuilder: (context, index) {
                final tutorial = tutorials[index];
                return Padding(
                  padding: const EdgeInsets.only(right: 12.0),
                  child: _buildTutorialCard(
                    context: context,
                    title: tutorial['title'],
                    description: tutorial['description'],
                    icon: tutorial['icon'],
                    onTap: tutorial['onTap'],
                    width: 280,
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 30),

          Text(
            'Centre de notifications',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: colorScheme.onBackground,
            ),
          ),
          const SizedBox(height: 15),
          StreamBuilder<List<NotificationItem>>(
            stream: _getCombinedNotificationsStream(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: Text('Erreur : ${snapshot.error}'));
              }
              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return Center(
                  child: Text(
                    'Aucune notification en cours.',
                    style: GoogleFonts.poppins(
                      color: colorScheme.onBackground.withOpacity(0.6),
                    ),
                  ),
                );
              }
              final notifications = snapshot.data!;
              return Column(
                children:
                    notifications.map((notification) {
                      final isDismissible =
                          notification.type == 'demande' &&
                          (notification.statut == 'Acceptée' ||
                              notification.statut == 'Refusée');
                      if (isDismissible) {
                        return Dismissible(
                          key: Key(notification.id),
                          direction: DismissDirection.startToEnd,
                          onDismissed: (direction) {
                            _deleteNotification(
                              notification.id,
                              notification.type,
                            );
                          },
                          background: Container(
                            color: Colors.red,
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20.0,
                            ),
                            child: const Icon(
                              Icons.delete,
                              color: Colors.white,
                            ),
                          ),
                          child: _buildNotificationCard(context, notification),
                        );
                      } else {
                        return _buildNotificationCard(context, notification);
                      }
                    }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialCard({
    required BuildContext context,
    required String title,
    required String description,
    required IconData icon,
    required VoidCallback onTap,
    double? width,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: Card(
        margin: const EdgeInsets.only(bottom: 12.0),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: colorScheme.surface,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        icon,
                        size: 24,
                        color: Theme.of(context).primaryColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  description,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: colorScheme.onSurface.withOpacity(0.7),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationCard(
    BuildContext context,
    NotificationItem notification,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12.0),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(notification.icon, size: 28, color: notification.color),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.title,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 5),
                  RichText(
                    text: TextSpan(
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: colorScheme.onSurface.withOpacity(0.7),
                      ),
                      children: [
                        TextSpan(text: notification.message.split('**')[0]),
                        TextSpan(
                          text: notification.message.split('**')[1],
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: notification.color,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showThemeSelectionDialog(BuildContext context) {
    // Utilise le même système harmonisé que le bailleur
    HarmonizedThemeSelector.show(
      context: context,
      userRole: UserRole.locataire,
      showAdvancedFeatures: false, // Interface simplifiée comme le bailleur
      onThemeChanged: () => setState(() {}), // Même callback que le bailleur
    );
  }

  /// Stream pour compter les invitations en attente
  Stream<int> _getInvitationsCount() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return Stream.value(0);

    return FirebaseFirestore.instance
        .collection('demandes_ajout_locataire')
        .where('locataireUid', isEqualTo: user.uid)
        .where('statut', isEqualTo: 'en_attente')
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final themeProvider = Provider.of<OptimizedThemeProvider>(
      context,
    ); // Accédez au nouveau ThemeProvider

    final List<Widget> screens = [
      _buildHomeContent(context),
      const AvailablePropertiesScreen(),
      const BiensLouesScreen(),
      const LocatairePaymentsScreen(),
      AssistanceTypeSelection(userRole: 'locataire'),
    ];

    return Scaffold(
      backgroundColor: colorScheme.background,
      appBar: AppBar(
        // Rendre l'AppBar transparente pour laisser le dégradé du FlexibleSpace
        backgroundColor: Colors.transparent,
        elevation: 0, // Supprimer l'élévation pour un look plus plat
        title: Text(
          _titles[_selectedIndex],
          style: GoogleFonts.poppins(
            color:
                colorScheme
                    .onPrimary, // Texte blanc sur le dégradé ou couleur primaire
            fontWeight: FontWeight.w600,
          ),
        ),
        flexibleSpace: Container(
          // Appliquer le dégradé ou la couleur primaire ici
          decoration:
              themeProvider
                      .isDarkMode // Conditionnel au mode sombre
                  ? BoxDecoration(
                    gradient:
                        themeProvider
                            .currentGradient, // Dégradé du thème actuel
                  )
                  : BoxDecoration(
                    color:
                        theme
                            .primaryColor, // Couleur primaire du thème pour les autres modes
                  ),
        ),
        actions: [
          // Bouton mode sombre
          IconButton(
            icon: Icon(
              themeProvider.isDarkMode ? Icons.light_mode : Icons.dark_mode,
              color: colorScheme.onPrimary,
            ),
            onPressed: () {
              themeProvider.toggleDarkMode();
            },
            tooltip: themeProvider.isDarkMode ? 'Mode clair' : 'Mode sombre',
          ),
          // Badge d'invitations en attente
          StreamBuilder<int>(
            stream: _getInvitationsCount(),
            builder: (context, snapshot) {
              final count = snapshot.data ?? 0;
              return Stack(
                children: [
                  IconButton(
                    icon: const Icon(Icons.mail, color: Colors.white),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const TenantInvitationsScreen(),
                        ),
                      );
                    },
                  ),
                  if (count > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          count > 9 ? '9+' : count.toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          NotificationBellWidget(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const NotificationsScreen(),
                ),
              );
            },
            iconColor: colorScheme.onPrimary,
          ),
          IconButton(
            icon: Icon(
              Icons.logout,
              color: colorScheme.onPrimary,
            ), // Icône blanche sur le dégradé ou couleur primaire
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (context) => const WelcomeScreen()),
              );
            },
          ),
        ],
      ),
      drawer: Drawer(
        backgroundColor: colorScheme.surface,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              accountName: Text(
                _currentUser?.displayName ?? 'Locataire',
                style: GoogleFonts.poppins(
                  color: colorScheme.onPrimary,
                ), // Texte blanc sur le dégradé ou couleur primaire
              ),
              accountEmail: Text(
                _currentUser?.email ?? 'email@example.com',
                style: GoogleFonts.poppins(
                  color: colorScheme.onPrimary.withOpacity(0.7),
                ), // Texte blanc sur le dégradé ou couleur primaire
              ),
              currentAccountPicture: CircleAvatar(
                backgroundColor:
                    colorScheme.onPrimary, // Cercle blanc pour contraste
                child: Icon(
                  Icons.person,
                  size: 50,
                  color: theme.primaryColor,
                ), // Icône de la couleur primaire du thème
              ),
              decoration:
                  themeProvider
                          .isDarkMode // Conditionnel au mode sombre
                      ? BoxDecoration(
                        gradient:
                            themeProvider
                                .currentGradient, // Dégradé du thème actuel
                      )
                      : BoxDecoration(
                        color:
                            theme
                                .primaryColor, // Couleur primaire du thème pour les autres modes
                      ),
            ),
            ListTile(
              leading: Icon(Icons.settings, color: theme.primaryColor),
              title: Text(
                'Paramètres',
                style: GoogleFonts.poppins(color: colorScheme.onSurface),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.color_lens, color: theme.primaryColor),
              title: Text(
                'Thèmes de l\'application',
                style: GoogleFonts.poppins(color: colorScheme.onSurface),
              ),
              onTap: () {
                Navigator.pop(context);
                _showThemeSelectionDialog(context);
              },
            ),
            // NOUVEAU: Ajout de l'option "Mes Favoris"
            ListTile(
              leading: Icon(
                Icons.favorite,
                color: Colors.red.shade700,
              ), // Icône de cœur rouge
              title: Text(
                'Mes Favoris',
                style: GoogleFonts.poppins(color: colorScheme.onSurface),
              ),
              onTap: () {
                Navigator.pop(context); // Ferme le tiroir
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const FavoritePropertiesScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.report_problem, color: theme.primaryColor),
              title: Text(
                'Signaler un Problème',
                style: GoogleFonts.poppins(color: colorScheme.onSurface),
              ),
              onTap: () {
                Navigator.pop(context);
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: Text(
                'Déconnexion',
                style: GoogleFonts.poppins(color: colorScheme.onSurface),
              ),
              onTap: () async {
                await FirebaseAuth.instance.signOut();
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (context) => const WelcomeScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
      body: Stack(children: [screens[_selectedIndex]]),
      bottomNavigationBar: BottomAppBar(
        elevation: 8,
        shape: const CircularNotchedRectangle(),
        color: colorScheme.surface,
        child: Container(
          height: 60.0,
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildBottomNavItem(0, Icons.dashboard, 'Accueil'),
              _buildBottomNavItem(1, Icons.search, 'Logements'),
              _buildBottomNavItem(2, Icons.home_work, 'Bien Loué'),
              _buildBottomNavItem(3, Icons.payment, 'Paiements'),
              _buildBottomNavItem(4, Icons.face_4, 'IA'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavItem(int index, IconData icon, String label) {
    final isSelected = _selectedIndex == index;
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final themeProvider = Provider.of<OptimizedThemeProvider>(
      context,
    ); // Accédez au nouveau ThemeProvider

    return Expanded(
      child: InkWell(
        onTap: () => _onItemTapped(index),
        child: Container(
          height: 55.0,
          alignment: Alignment.center,
          decoration:
              isSelected
                  ? (themeProvider
                          .isDarkMode // Conditionnel au mode sombre
                      ? BoxDecoration(
                        gradient:
                            themeProvider
                                .currentGradient, // Dégradé du thème actuel
                        borderRadius: BorderRadius.circular(12),
                      )
                      : BoxDecoration(
                        color:
                            theme
                                .primaryColor, // Couleur primaire du thème pour les autres modes
                        borderRadius: BorderRadius.circular(12),
                      ))
                  : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                // Utiliser colorScheme.onPrimary pour le texte/icône sur le dégradé ou couleur primaire
                color:
                    isSelected
                        ? colorScheme.onPrimary
                        : colorScheme.onSurface.withOpacity(0.6),
                size: 24,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: GoogleFonts.poppins(
                  // Utiliser colorScheme.onPrimary pour le texte/icône sur le dégradé ou couleur primaire
                  color:
                      isSelected
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface.withOpacity(0.6),
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
