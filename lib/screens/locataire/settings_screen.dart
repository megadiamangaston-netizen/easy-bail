// lib/screens/locataire/settings_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:e_bail_intelligent/screens/locataire/profile_edit_screen.dart';
import 'package:e_bail_intelligent/screens/locataire/change_password_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Paramètres',
          style: GoogleFonts.poppins(color: colorScheme.onPrimary, fontWeight: FontWeight.w600),
        ),
        backgroundColor: Theme.of(context).primaryColor,
        iconTheme: IconThemeData(color: colorScheme.onPrimary),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Section Compte
          Text('Compte', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: colorScheme.onBackground)),
          const Divider(),
          ListTile(
            leading: Icon(Icons.person, color: Theme.of(context).primaryColor),
            title: Text('Modifier le profil', style: GoogleFonts.poppins(color: colorScheme.onSurface)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfileEditScreen()),
              );
            },
          ),
          ListTile(
            leading: Icon(Icons.lock, color: Theme.of(context).primaryColor),
            title: Text('Changer le mot de passe', style: GoogleFonts.poppins(color: colorScheme.onSurface)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
              );
            },
          ),

          const SizedBox(height: 20),

          // Section Préférences
          Text('Préférences de l\'application', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: colorScheme.onBackground)),
          const Divider(),
          ListTile(
            leading: Icon(Icons.notifications, color: Theme.of(context).primaryColor),
            title: Text('Notifications', style: GoogleFonts.poppins(color: colorScheme.onSurface)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              // TODO: Naviguer vers l'écran de gestion des notifications
            },
          ),
          ListTile(
            leading: Icon(Icons.color_lens, color: Theme.of(context).primaryColor),
            title: Text('Thèmes de l\'application', style: GoogleFonts.poppins(color: colorScheme.onSurface)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              // TODO: Naviguer vers un écran de sélection de thème ou appeler une méthode pour afficher le dialogue
              // Pour l'instant, nous pouvons conserver la logique dans le dashboard et l'appeler ici.
            },
          ),
        ],
      ),
    );
  }
}