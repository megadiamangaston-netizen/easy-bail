// lib/screens/bailleur/my_properties_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart'; // Import for Google Fonts

import 'package:e_bail_intelligent/screens/bailleur/add_property_screen.dart'; // Pour la navigation vers l'ajout de propriété
import 'package:e_bail_intelligent/models/propriete.dart'; // Import du modèle Propriete mis à jour

// Renommé de BailleurPropertiesScreen à MyPropertiesScreen
class MyPropertiesScreen extends StatefulWidget {
  // Ajout d'une clé pour permettre l'accès à l'état depuis le parent (BailleurDashboard)
  const MyPropertiesScreen({super.key});

  @override
  State<MyPropertiesScreen> createState() => MyPropertiesScreenState();
}

// Renommé de _BailleurPropertiesScreenState à MyPropertiesScreenState
class MyPropertiesScreenState extends State<MyPropertiesScreen> {
  User? _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    // Écoute les changements d'état d'authentification pour mettre à jour l'interface
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (!mounted) return; // S'assurer que le widget est toujours monté
      setState(() {
        _currentUser = user;
      });
    });
  }

  // Méthode pour rafraîchir les propriétés (appelée par le BailleurDashboard)
  void refreshProperties() {
    setState(() {
      // En déclenchant un setState, le StreamBuilder se reconstruira et rechargera les données
      // si le stream sous-jacent a changé ou si l'état local a été modifié.
      // Pour Firestore, le StreamBuilder gère déjà les mises à jour en temps réel.
      // Cette méthode est plus un "re-trigger" visuel ou pour forcer un rechargement si nécessaire.
    });
  }

  @override
  Widget build(BuildContext context) {
    // Affiche un message si l'utilisateur n'est pas connecté
    if (_currentUser == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            'Mes Logements (Bailleur)',
            style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)], // Purple gradient
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.person_off, size: 60, color: Colors.grey.shade400),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30.0),
                child: Text(
                  'Veuillez vous connecter en tant que bailleur pour gérer vos logements.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Mes Logements (Bailleur)',
          style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.transparent, // Make AppBar background transparent
        elevation: 1,
        iconTheme: const IconThemeData(color: Colors.white), // Changed icon color to white
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)], // Purple gradient
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AddPropertyScreen()),
              );
            },
            tooltip: 'Ajouter un nouveau logement',
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              // L'AuthWrapper dans main.dart gérera la redirection après déconnexion
            },
            tooltip: 'Déconnexion',
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        // Récupère les propriétés où l'utilisateur actuel est le bailleurUid
        stream: FirebaseFirestore.instance
            .collection('biens_immobiliers')
            .where('bailleurUid', isEqualTo: _currentUser!.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Erreur: ${snapshot.error}', style: GoogleFonts.poppins(color: Colors.red)));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.house_siding, size: 80, color: Colors.grey.shade400),
                  const SizedBox(height: 15),
                  Text('Vous n\'avez pas encore ajouté de logements.', style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey)),
                ],
              ),
            );
          }

          final myProperties = snapshot.data!.docs
              .map((doc) => Propriete.fromFirestore(doc))
              .toList();

          return ListView.builder(
            padding: const EdgeInsets.all(8.0),
            itemCount: myProperties.length,
            itemBuilder: (context, index) {
              final property = myProperties[index];

              // Détermine l'URL de l'image à afficher (la première de la liste, ou un placeholder)
              final String displayImageUrl = property.imageUrls.isNotEmpty
                  ? property.imageUrls.first
                  : 'https://via.placeholder.com/150'; // Placeholder si aucune image

              return Card(
                margin: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                elevation: 6,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                shadowColor: Colors.deepPurple.shade100, // Ombre colorée
                child: InkWell(
                  onTap: () {
                    // TODO: Naviguer vers un écran de modification/détails du logement pour le bailleur
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Détails/Modification de ${property.titre} à implémenter.')),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          property.titre,
                          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.deepPurple),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            displayImageUrl, // Utilise la première URL d'image ou le placeholder
                            height: 180,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                height: 180,
                                width: double.infinity,
                                color: Colors.grey[200],
                                child: Icon(Icons.broken_image, size: 80, color: Colors.grey.shade400),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text('Loyer: ${property.loyer.toStringAsFixed(0)} FCFA/mois', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.green.shade700)),
                        const SizedBox(height: 4),
                        Text('Adresse: ${property.adresse}', style: GoogleFonts.poppins(fontSize: 14, color: Colors.black87)),
                        const SizedBox(height: 4),
                        Text('Chambres: ${property.nombreChambres}', style: GoogleFonts.poppins(fontSize: 14, color: Colors.black87)),
                        const SizedBox(height: 4),
                        Text('Meublé: ${property.meuble ? "Oui" : "Non"}', style: GoogleFonts.poppins(fontSize: 14, color: Colors.black87)),
                        const SizedBox(height: 12),

                        // Affichage du statut avec une couleur conditionnelle
                        Row(
                          children: [
                            Text('Statut: ', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold)),
                            Text(
                              property.statut == 'disponible' && property.demandesLocatairesUid.isNotEmpty
                                  ? 'Demandes en attente (${property.demandesLocatairesUid.length})'
                                  : (property.statut == 'disponible' ? 'Disponible' : (property.statut == 'occupé' ? 'Occupé' : 'Inconnu')),
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: property.statut == 'disponible' && property.demandesLocatairesUid.isNotEmpty
                                    ? Colors.orange.shade700 // Couleur pour demandes en attente
                                    : (property.statut == 'disponible' ? Colors.green.shade700 : (property.statut == 'occupé' ? Colors.red.shade700 : Colors.grey)),
                              ),
                            ),
                          ],
                        ),

                        // Afficher l'UID du locataire si le bien est occupé
                        if (property.statut == 'occupé' && property.locataireUid != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(
                              'Loué par: ${property.locataireUid}', // Idéalement, afficher le nom du locataire
                              style: GoogleFonts.poppins(fontSize: 14, color: Colors.blueGrey.shade700),
                            ),
                          ),
                        const SizedBox(height: 10),
                        // Boutons d'action génériques (modifier, supprimer) pour le bailleur
                        Align(
                          alignment: Alignment.bottomRight,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit, color: Colors.blue),
                                onPressed: () {
                                  // TODO: Gérer la modification du logement
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Fonctionnalité de modification de ${property.titre} à implémenter.')),
                                  );
                                },
                                tooltip: 'Modifier',
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () {
                                  // TODO: Gérer la suppression du logement
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Fonctionnalité de suppression de ${property.titre} à implémenter.')),
                                  );
                                },
                                tooltip: 'Supprimer',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
