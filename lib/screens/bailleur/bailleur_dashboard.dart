import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:e_bail_intelligent/screens/welcome_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/my_properties_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/requests_and_leases_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/reports_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/payments_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/profile_edit_screen.dart';
import 'package:e_bail_intelligent/providers/optimized_theme_provider.dart';
import 'package:e_bail_intelligent/models/theme_models.dart';
import 'package:e_bail_intelligent/widgets/harmonized_theme_selector.dart';
import 'package:e_bail_intelligent/screens/ai_chat/ai_chat_screen_integrated.dart';
import 'package:e_bail_intelligent/widgets/responsive_bottom_navigation.dart';
import 'package:e_bail_intelligent/widgets/notification_bell_widget.dart';
import 'package:e_bail_intelligent/screens/notifications/notifications_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/add_property_screen.dart';
import 'package:e_bail_intelligent/screens/ai_chat/assistance_type_selection.dart';

class BailleurDashboard extends StatefulWidget {
  const BailleurDashboard({super.key});

  @override
  State<BailleurDashboard> createState() => _BailleurDashboardState();
}

class _BailleurDashboardState extends State<BailleurDashboard> {
  int _currentIndex = 0;
  final User? _user = FirebaseAuth.instance.currentUser;

  final GlobalKey<MyPropertiesScreenState> _myPropertiesScreenKey =
      GlobalKey<MyPropertiesScreenState>();

  int _reportsCount = 0;
  int _paymentsCount = 0;

  static const List<String> _titles = [
    'Mes Biens',
    'Demandes & Baux',
    'Signalements',
    'Paiements',
    '',
  ];

  late final List<Widget> _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = [
      MyPropertiesScreen(key: _myPropertiesScreenKey),
      const RequestsAndLeasesScreen(),
      const ReportsScreen(),
      const PaymentsScreen(),
      AssistanceTypeSelection(userRole: 'bailleur'),
    ];
    _listenToNotificationCounts();
  }

  void _listenToNotificationCounts() {
    if (_user != null) {
      FirebaseFirestore.instance
          .collection('utilisateurs')
          .doc(_user!.uid)
          .snapshots()
          .listen((snapshot) {
            if (snapshot.exists &&
                snapshot.data()!.containsKey('notifications_count')) {
              final counts =
                  snapshot.data()!['notifications_count']
                      as Map<String, dynamic>;
              if (mounted) {
                setState(() {
                  _reportsCount = counts['reports'] ?? 0;
                  _paymentsCount = counts['payments'] ?? 0;
                });
              }
            }
          });
    }
  }

  void _onTap(int index) async {
    setState(() {
      _currentIndex = index;
    });

    if (_user != null) {
      String? fieldToUpdate;
      if (index == 2 && _reportsCount > 0) {
        fieldToUpdate = 'reports';
      }
      if (index == 3 && _paymentsCount > 0) {
        fieldToUpdate = 'payments';
      }

      if (fieldToUpdate != null) {
        await FirebaseFirestore.instance
            .collection('utilisateurs')
            .doc(_user!.uid)
            .update({'notifications_count.$fieldToUpdate': 0});
      }
    }
  }

  void _openProfile() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const ProfileEditScreen()));
  }

  void _logout() async {
    await FirebaseAuth.instance.signOut();
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const WelcomeScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final themeProvider = Provider.of<OptimizedThemeProvider>(
      context,
    ); // Accédez au nouveau ThemeProvider

    return Scaffold(
      backgroundColor: colorScheme.background,
      appBar: AppBar(
        // Rendre l'AppBar transparente pour laisser le dégradé du FlexibleSpace
        backgroundColor: Colors.transparent,
        elevation: 0, // Supprimer l'élévation pour un look plus plat
        iconTheme: theme.appBarTheme.iconTheme,
        titleTextStyle: theme.appBarTheme.titleTextStyle,
        title: Text(
          _titles[_currentIndex],
          style:
              theme.appBarTheme.titleTextStyle?.copyWith(
                color:
                    colorScheme
                        .onPrimary, // Texte blanc sur le dégradé ou couleur primaire
              ) ??
              TextStyle(color: colorScheme.onPrimary),
        ),
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: themeProvider.currentGradient, // Dégradé du thème actuel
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
          if (_currentIndex == 0)
            IconButton(
              icon: Icon(
                Icons.refresh,
                color: colorScheme.onPrimary,
              ), // Icône blanche sur le dégradé ou couleur primaire
              onPressed: () {
                _myPropertiesScreenKey.currentState?.refreshProperties();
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
                _user?.displayName ?? 'Bailleur',
                style: TextStyle(
                  color: colorScheme.onPrimary,
                ), // Texte blanc sur le dégradé ou couleur primaire
              ),
              accountEmail: Text(
                _user?.email ?? '',
                style: TextStyle(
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
              decoration: BoxDecoration(
                gradient: themeProvider.currentGradient,
              ),
            ),
            ListTile(
              leading: Icon(Icons.edit, color: theme.primaryColor),
              title: Text(
                'Modifier Profil',
                style: TextStyle(color: colorScheme.onSurface),
              ),
              onTap: () {
                Navigator.pop(context);
                _openProfile();
              },
            ),
            ListTile(
              leading: Icon(Icons.color_lens, color: theme.primaryColor),
              title: Text(
                'Thèmes de l\'application',
                style: TextStyle(color: colorScheme.onSurface),
              ),
              onTap: () {
                Navigator.pop(context);
                HarmonizedThemeSelector.show(
                  context: context,
                  userRole: UserRole.bailleur,
                  showAdvancedFeatures:
                      false, // Interface simplifiée pour les bailleurs
                  onThemeChanged: () => setState(() {}),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.logout, color: Colors.red),
              title: Text(
                'Se Déconnecter',
                style: TextStyle(color: colorScheme.onSurface),
              ),
              onTap: () {
                Navigator.pop(context);
                _logout();
              },
            ),
          ],
        ),
      ),
      body: _tabs[_currentIndex],
      floatingActionButton:
          _currentIndex == 0
              ? FloatingActionButton(
                onPressed:
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddPropertyScreen(),
                      ),
                    ),
                backgroundColor: theme.primaryColor,
                tooltip: 'Ajouter un logement',
                child: Icon(Icons.add, color: colorScheme.onPrimary),
              )
              : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: ResponsiveBottomNavigation(
        currentIndex: _currentIndex,
        onTap: _onTap,
        items: [
          NavigationItem(icon: Icons.grid_on, label: 'Biens', route: 'biens'),
          NavigationItem(
            icon: Icons.receipt_long,
            label: 'Demandes',
            route: 'demandes',
          ),
          NavigationItem(
            icon: Icons.report,
            label: 'Signalements',
            route: 'signalements',
          ),
          NavigationItem(
            icon: Icons.payment,
            label: 'Paiements',
            route: 'paiements',
          ),
          NavigationItem(icon: Icons.face_4, label: 'IA', route: 'ia'),
        ],
        notificationCounts: [
          0, // Biens
          0, // Demandes
          _reportsCount, // Signalements
          _paymentsCount, // Paiements
          0, // IA
        ],
        userRole: UserRole.bailleur, // Nouveau système avec enum
      ),
    );
  }
}
