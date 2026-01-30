// lib/screens/bailleur/my_properties_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/screens/bailleur/add_property_screen.dart';
import 'package:e_bail_intelligent/screens/bailleur/property_details_screen.dart';
import 'package:google_fonts/google_fonts.dart';

class MyPropertiesScreen extends StatefulWidget {
  const MyPropertiesScreen({super.key});

  @override
  State<MyPropertiesScreen> createState() => MyPropertiesScreenState();
}

class MyPropertiesScreenState extends State<MyPropertiesScreen> {
  late Stream<QuerySnapshot> _biensStream;

  @override
  void initState() {
    super.initState();
    _loadBiens();
  }

  void _loadBiens() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _biensStream = FirebaseFirestore.instance
          .collection('biens_immobiliers')
          .where('bailleurUid', isEqualTo: user.uid)
          .snapshots();
    }
  }

  void refreshProperties() {
    setState(() {
      _loadBiens();
    });
  }

  String _getCurrentMonthName() {
    final now = DateTime.now();
    final monthNames = [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
    ];
    return monthNames[now.month - 1];
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    if (user == null) {
      return Center(
        child: Text('Veuillez vous connecter pour voir vos biens.', style: GoogleFonts.poppins(color: theme.textTheme.bodyLarge!.color)),
      );
    }

    final LinearGradient semiTransparentBailleurGradient = LinearGradient(
      colors: [
        theme.primaryColor.withOpacity(0.6),
        theme.primaryColor.withOpacity(0.4),
      ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    return StreamBuilder<QuerySnapshot>(
      stream: _biensStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator(color: theme.primaryColor));
        }
        if (snapshot.hasError) {
          return Center(child: Text('Erreur: ${snapshot.error}', style: GoogleFonts.poppins(color: Colors.red)));
        }

        final docs = snapshot.data?.docs ?? [];

        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Vous n\'avez pas encore ajouté de biens.',
                  style: GoogleFonts.poppins(fontSize: 16, color: theme.textTheme.bodyLarge!.color),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AddPropertyScreen(),
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Ajouter mon premier bien'),
                ),
              ],
            ),
          );
        }

        final biens = docs.map((doc) => Propriete.fromFirestore(doc)).toList();

        return Padding(
          padding: const EdgeInsets.all(8.0),
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.85,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: biens.length,
            itemBuilder: (context, index) {
              final bien = biens[index];
              final doc = docs[index];
              final bienId = doc.id;
              final occupied = bien.locataireUid != null;

              final String displayImageUrl = bien.imageUrls.isNotEmpty
                  ? bien.imageUrls.first
                  : 'https://via.placeholder.com/150';

              return GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PropertyDetailsScreen(bien: bien, bienId: bienId),
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: occupied
                        ? [
                      BoxShadow(
                        // Lueur dynamique qui utilise la couleur primaire du thème
                        color: theme.primaryColor.withOpacity(0.4),
                        blurRadius: 10,
                        spreadRadius: 1.5, // Réduction de la propagation de la lueur
                        offset: const Offset(0, 0),
                      ),
                    ]
                        : [],
                  ),
                  child: Card(
                    color: theme.cardColor,
                    elevation: 5,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: occupied
                                    ? FutureBuilder<DocumentSnapshot>(
                                  future: FirebaseFirestore.instance
                                      .collection('utilisateurs')
                                      .doc(bien.locataireUid!)
                                      .get(),
                                  builder: (context, userSnapshot) {
                                    if (userSnapshot.connectionState == ConnectionState.waiting) {
                                      return Center(child: CircularProgressIndicator(strokeWidth: 2, color: theme.primaryColor));
                                    }
                                    if (userSnapshot.hasError ||
                                        !userSnapshot.hasData ||
                                        !userSnapshot.data!.exists) {
                                      return Container(
                                        width: double.infinity,
                                        color: isDarkMode ? Colors.grey.shade800 : Colors.blueGrey.shade50,
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            CircleAvatar(
                                              radius: 30,
                                              backgroundColor: isDarkMode ? Colors.grey.shade700 : Colors.grey[300],
                                              child: const Icon(Icons.person, size: 40, color: Colors.grey),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              'Locataire: Inconnu',
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.poppins(fontSize: 14, fontStyle: FontStyle.italic, color: isDarkMode ? Colors.white70 : Colors.black54),
                                            ),
                                          ],
                                        ),
                                      );
                                    }
                                    final userData = userSnapshot.data!.data() as Map<String, dynamic>;
                                    final nom = userData['displayName'] as String? ?? 'Inconnu';
                                    final photo = userData['photoUrl'] as String?;
                                    return Container(
                                      width: double.infinity,
                                      decoration: BoxDecoration(
                                        image: const DecorationImage(
                                          image: AssetImage(
                                            'assets/images/tenant_background.png',
                                          ),
                                          fit: BoxFit.cover,
                                          colorFilter: ColorFilter.mode(
                                            Colors.black26,
                                            BlendMode.darken,
                                          ),
                                        ),
                                        gradient: semiTransparentBailleurGradient,
                                      ),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          CircleAvatar(
                                            radius: 30,
                                            backgroundColor: Colors.white,
                                            backgroundImage: photo != null ? NetworkImage(photo) : null,
                                            child: photo == null
                                                ? Icon(Icons.person, size: 40, color: theme.primaryColor)
                                                : null,
                                          ),
                                          const SizedBox(height: 8),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                            child: Text(
                                              nom,
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                )
                                    : (displayImageUrl.isNotEmpty
                                    ? Image.network(
                                  displayImageUrl,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  height: double.infinity,
                                  errorBuilder: (context, error, stackTrace) =>
                                      Container(
                                        decoration: BoxDecoration(
                                          color: isDarkMode ? Colors.grey.shade800 : Colors.grey[100],
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Center(
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.home, size: 60, color: theme.primaryColor.withOpacity(0.5)),
                                              const SizedBox(height: 8),
                                              Text(
                                                'Image du bien introuvable',
                                                style: GoogleFonts.poppins(color: isDarkMode ? Colors.white70 : Colors.grey.shade600, fontSize: 13, fontStyle: FontStyle.italic),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                )
                                    : Container(
                                  decoration: BoxDecoration(
                                    color: isDarkMode ? Colors.grey.shade800 : Colors.grey[100],
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Center(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.apartment, size: 60, color: theme.primaryColor.withOpacity(0.5)),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Aucune image disponible',
                                          style: GoogleFonts.poppins(color: isDarkMode ? Colors.white70 : Colors.grey.shade600, fontSize: 13, fontStyle: FontStyle.italic),
                                        ),
                                      ],
                                    ),
                                  ),
                                )),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    bien.adresse,
                                    style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 15, color: theme.textTheme.bodyLarge!.color),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Mois actuel: ${_getCurrentMonthName()}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: theme.textTheme.bodyMedium!.color,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  if (occupied)
                                    Text(
                                      'Paiement: En attente',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.orange,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: occupied ? Colors.green.shade600 : Colors.amber.shade600,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.2),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              occupied ? 'Occupé' : 'Inoccupé',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}