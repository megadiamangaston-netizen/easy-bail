// lib/screens/bailleur/bailleur_dashboard.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:e_bail_intelligent/screens/welcome_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/my_properties_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/requests_and_leases_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/reports_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/payments_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/profile_edit_screen.dart';

class BailleurDashboard extends StatefulWidget {
  const BailleurDashboard({Key? key}) : super(key: key);

  @override
  State<BailleurDashboard> createState() => _BailleurDashboardState();
}

class _BailleurDashboardState extends State<BailleurDashboard> {
  int _currentIndex = 0;
  final User? _user = FirebaseAuth.instance.currentUser;

  static const List<String> _titles = [
    'Mes Biens',
    'Demandes & Baux',
    'Signalements',
    'Paiements',
  ];

  final List<Widget> _tabs = [
    const MyPropertiesScreen(),
    const RequestsAndLeasesScreen(),
    const ReportsScreen(),
    const PaymentsScreen(),
  ];

  void _onTap(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  void _logout() async {
    await FirebaseAuth.instance.signOut();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
    );
  }

  void _openProfile() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ProfileEditScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_currentIndex]),
        backgroundColor: Colors.blueAccent,
        actions: [
          if (_currentIndex == 0)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => setState(() {}),
            ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              accountName: Text(_user?.displayName ?? 'Bailleur'),
              accountEmail: Text(_user?.email ?? ''),
              currentAccountPicture: const CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(Icons.person, size: 50, color: Colors.blueAccent),
              ),
              decoration: const BoxDecoration(
                color: Colors.blueAccent,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Modifier Profil'),
              onTap: () {
                Navigator.pop(context); // close drawer
                _openProfile();
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Se Déconnecter'),
              onTap: () {
                Navigator.pop(context);
                _logout();
              },
            ),
          ],
        ),
      ),
      body: _tabs[_currentIndex],
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MyPropertiesScreen()),
              ),
              child: const Icon(Icons.add),
              tooltip: 'Ajouter un logement',
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onTap,
        selectedItemColor: Colors.blueAccent,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.grid_on),
            label: 'Biens',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long),
            label: 'Demandes',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.report),
            label: 'Signalements',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.payment),
            label: 'Paiements',
          ),
        ],
      ),
    );
  }
}
