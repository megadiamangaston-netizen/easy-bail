// lib/screens/locataire/favorite_properties_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/models/utilisateur.dart'; // Import corrigé
import 'package:e_bail_intelligent/screens/locataire/property_detail_screen.dart';

class FavoritePropertiesScreen extends StatefulWidget {
  const FavoritePropertiesScreen({super.key});

  @override
  State<FavoritePropertiesScreen> createState() => _FavoritePropertiesScreenState();
}

class _FavoritePropertiesScreenState extends State<FavoritePropertiesScreen> {
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  List<String> _favoritePropertyIds = [];

  @override
  void initState() {
    super.initState();
    _listenToFavoriteChanges();
  }

  void _listenToFavoriteChanges() {
    if (_currentUser == null) {
      if (mounted) {
        setState(() {
          _favoritePropertyIds = [];
        });
      }
      return;
    }

    FirebaseFirestore.instance
        .collection('utilisateurs')
        .doc(_currentUser!.uid)
        .snapshots()
        .listen((userDoc) {
      if (userDoc.exists) {
        final utilisateur = Utilisateur.fromFirestore(userDoc);
        if (mounted) {
          setState(() {
            _favoritePropertyIds = utilisateur.favoriteProperties;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _favoritePropertyIds = [];
          });
        }
      }
    });
  }

  Future<void> _removeFromFavorites(String propertyId) async {
    if (_currentUser == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('utilisateurs')
          .doc(_currentUser!.uid)
          .update({
        'favoriteProperties': FieldValue.arrayRemove([propertyId]),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Propriété retirée des favoris.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors du retrait des favoris: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    if (_currentUser == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off, size: 60, color: Colors.grey),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30.0),
              child: Text(
                'Veuillez vous connecter pour voir vos logements favoris.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey),
              ),
            ),
          ],
        ),
      );
    }

    if (_favoritePropertyIds.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.favorite_border, size: 80, color: Colors.grey.shade400),
            const SizedBox(height: 15),
            Text('Vous n\'avez pas encore de propriétés favorites.',
                style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey)),
            const SizedBox(height: 10),
            Text('Ajoutez des biens à vos favoris depuis la liste des logements disponibles !',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey.shade600)),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Mes Favoris', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0078FD), Color(0xFF00C6FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('biens_immobiliers')
            .where(FieldPath.documentId, whereIn: _favoritePropertyIds.isEmpty ? ['dummy'] : _favoritePropertyIds)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: theme.primaryColor));
          }
          if (snapshot.hasError) {
            return Center(child: Text('Erreur: ${snapshot.error}', style: GoogleFonts.poppins(color: Colors.red)));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.favorite_border, size: 80, color: Colors.grey.shade400),
                  const SizedBox(height: 15),
                  Text('Aucun logement trouvé dans vos favoris.', style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey)),
                ],
              ),
            );
          }

          final favoriteProperties = snapshot.data!.docs
              .map((doc) => Propriete.fromFirestore(doc))
              .toList();

          return ListView.builder(
            padding: const EdgeInsets.all(8.0),
            itemCount: favoriteProperties.length,
            itemBuilder: (context, index) {
              final property = favoriteProperties[index];
              final String displayImageUrl = property.imageUrls.isNotEmpty
                  ? property.imageUrls.first
                  : 'https://via.placeholder.com/150';

              return Card(
                color: theme.cardColor,
                margin: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                elevation: 6,
                shadowColor: theme.shadowColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(15),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PropertyDetailsScreen(bien: property, bienId: property.id, isBailleur: false),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 80,
                          height: 60,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              displayImageUrl,
                              height: 60,
                              width: 80,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  Container(
                                    height: 60,
                                    width: 80,
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.surface,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Center(
                                      child: Icon(Icons.house_outlined, size: 30, color: theme.colorScheme.onSurface.withOpacity(0.4)),
                                    ),
                                  ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                property.titre,
                                style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge!.color),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Loyer: ${property.loyer.toStringAsFixed(0)} FCFA/mois',
                                style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.green.shade700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Adresse: ${property.adresse}',
                                style: GoogleFonts.poppins(fontSize: 13, color: theme.textTheme.bodyMedium!.color),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (property.isCertified)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4.0),
                                  child: Row(
                                    children: [
                                      Icon(Icons.verified, color: Colors.blue.shade700, size: 16),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Certifié',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blue.shade700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.favorite, color: Colors.red),
                          onPressed: () => _removeFromFavorites(property.id),
                          tooltip: 'Retirer des favoris',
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
