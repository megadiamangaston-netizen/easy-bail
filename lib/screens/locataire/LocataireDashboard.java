import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:e_bail_intelligent/screens/welcome_screen.dart';
import 'package:e_bail_intelligent/screens/locataire/available_properties_screen.dart';
import 'package:e_bail_intelligent/screens/locataire/biens_loues_screen.dart';
import 'package:google_fonts/google_fonts.dart'; // Added for custom fonts

class LocataireDashboard extends StatefulWidget {
  const LocataireDashboard({Key? key}) : super(key: key);

  @override
  State<LocataireDashboard> createState() => _LocataireDashboardState();
}

class _LocataireDashboardState extends State<LocataireDashboard> {
  int _selectedIndex = 0;

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    // Define the locataire gradient for consistency
    const LinearGradient locataireGradient = LinearGradient(
      colors: [Color(0xFF0078FD), Color(0xFF00C6FF)], // Blue gradient from WelcomeScreen
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    final List<Widget> _screens = [
      Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Bienvenue,',
              style: GoogleFonts.poppins(
                fontSize: 28,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
            Text(
              user?.displayName ?? 'Locataire !',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                foreground: Paint()
                  ..shader = locataireGradient.createShader(
                    const Rect.fromLTWH(0.0, 0.0, 200.0, 70.0),
                  ),
              ),
            ),
            const SizedBox(height: 20),
            const Icon(Icons.waving_hand, size: 60, color: Colors.amber),
          ],
        ),
      ),
      const AvailablePropertiesScreen(),
      const BiensLouesScreen(),
      const Center(child: Text('Mes Paiements')), // (à implémenter)
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Tableau de Bord Locataire',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.transparent, // Make AppBar background transparent
        elevation: 0, // Remove shadow
        iconTheme: const IconThemeData(color: Colors.white), // Icon color white
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: locataireGradient, // Apply the locataire gradient
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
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
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.white, Color(0xFFE0F2F7)], // Lighter blue-grey gradient for drawer background
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              UserAccountsDrawerHeader(
                accountName: Text(
                  user?.displayName ?? 'Locataire',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                accountEmail: Text(
                  user?.email ?? 'email@example.com',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
                currentAccountPicture: CircleAvatar(
                  backgroundColor: Colors.white,
                  child: Icon(Icons.person, size: 50, color: Colors.blue.shade700), // Icon color from locataire gradient
                ),
                decoration: const BoxDecoration(
                  gradient: locataireGradient, // Apply the locataire gradient to the header
                ),
              ),
              ListTile(
                leading: Icon(Icons.dashboard, color: Colors.blue.shade700),
                title: Text('Accueil', style: GoogleFonts.poppins(fontSize: 16, color: Colors.black87)),
                selected: _selectedIndex == 0,
                selectedTileColor: Colors.blue.shade100, // Lighter blue for selected tile
                onTap: () {
                  _onItemTapped(0);
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: Icon(Icons.search, color: Colors.blue.shade700),
                title: Text('Logements Disponibles', style: GoogleFonts.poppins(fontSize: 16, color: Colors.black87)),
                selected: _selectedIndex == 1,
                selectedTileColor: Colors.blue.shade100,
                onTap: () {
                  _onItemTapped(1);
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: Icon(Icons.home_work, color: Colors.blue.shade700),
                title: Text('Mon Bien Loué', style: GoogleFonts.poppins(fontSize: 16, color: Colors.black87)),
                selected: _selectedIndex == 2,
                selectedTileColor: Colors.blue.shade100,
                onTap: () {
                  _onItemTapped(2);
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: Icon(Icons.payment, color: Colors.blue.shade700),
                title: Text('Mes Paiements', style: GoogleFonts.poppins(fontSize: 16, color: Colors.black87)),
                selected: _selectedIndex == 3,
                selectedTileColor: Colors.blue.shade100,
                onTap: () {
                  _onItemTapped(3);
                  Navigator.pop(context);
                },
              ),
              const Divider(height: 30, thickness: 1, indent: 16, endIndent: 16, color: Colors.grey),
              ListTile(
                leading: Icon(Icons.settings, color: Colors.blue.shade700),
                title: Text('Paramètres', style: GoogleFonts.poppins(fontSize: 16, color: Colors.black87)),
                onTap: () {
                  Navigator.pop(context);
                  // TODO: Implémenter l'écran des paramètres
                },
              ),
              ListTile(
                leading: Icon(Icons.report_problem, color: Colors.blue.shade700),
                title: Text('Signaler un Problème', style: GoogleFonts.poppins(fontSize: 16, color: Colors.black87)),
                onTap: () {
                  Navigator.pop(context);
                  // TODO: Implémenter l'écran de signalement
                },
              ),
              const Divider(height: 30, thickness: 1, indent: 16, endIndent: 16, color: Colors.grey),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.redAccent),
                title: Text('Déconnexion', style: GoogleFonts.poppins(fontSize: 16, color: Colors.redAccent)),
                onTap: () async {
                  await FirebaseAuth.instance.signOut();
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (context) => const WelcomeScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        selectedItemColor: const Color(0xFF0078FD), // Use a color from the locataire gradient
        unselectedItemColor: Colors.grey,
        onTap: _onItemTapped,
        type: BottomNavigationBarType.fixed, // Ensures all items are visible
        selectedLabelStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        unselectedLabelStyle: GoogleFonts.poppins(),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard),
            label: 'Accueil',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search),
            label: 'Logements',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.home_work),
            label: 'Bien Loué',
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
