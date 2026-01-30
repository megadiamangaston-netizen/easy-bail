// lib/screens/locataire/available_properties_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/models/demande_logement.dart';
import 'package:e_bail_intelligent/screens/locataire/property_detail_screen.dart';
import 'package:e_bail_intelligent/services/ai_property_search_service.dart';
//import 'package:e_bail_intelligent/services/ai_chat_service.dart';
import 'package:e_bail_intelligent/constants/theme_gradients.dart';

class AvailablePropertiesScreen extends StatefulWidget {
  final String searchVille;
  final List<Propriete>? properties;
  final String? searchQuery;

  const AvailablePropertiesScreen({
    super.key,
    this.searchVille = '',
    this.properties,
    this.searchQuery,
  });

  @override
  State<AvailablePropertiesScreen> createState() =>
      _AvailablePropertiesScreenState();
}

class _AvailablePropertiesScreenState extends State<AvailablePropertiesScreen> {
  User? _currentUser;
  String _searchVille = '';

  // États pour les filtres
  int? _filterNombreChambres;
  double? _filterPrixMax;
  String _filterMeuble = 'Tous';

  // Options
  final List<int> _nombreChambresOptions = [1, 2, 3, 4];
  final List<double> _prixMaxOptions = [25000, 50000, 100000, 150000, 200000];
  final List<String> _meubleOptions = ['Tous', 'Meublé', 'Non meublé'];

  // couleur en gradient pour le locataire
  static const LinearGradient locataireGradient = LinearGradient(
    colors: [Color(0xFF0078FD), Color(0xFF00C6FF)], // gradient bleu
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Define a common border style for input fields
  OutlineInputBorder _inputBorder(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12), // Rounded corners for inputs
      borderSide: BorderSide(color: color, width: 1.5),
    );
  }

  // Stocke les IDs des propriétés pour lesquelles l'utilisateur actuel a une demande en attente
  Set<String> _pendingRequestPropertyIds = {};
  // Stocke le mappage de propertyId vers demandeDocId pour une annulation facile
  Map<String, String> _pendingRequestDocIds = {};

  // Stocke les IDs des propriétés favorites
  Set<String> _favoritePropertyIds = {};

  @override
  void initState() {
    super.initState();
    _searchVille = widget.searchVille;
    _listenToAuthChanges(); // Écoute les changements d'authentification
    _fetchPendingRequests(); // Récupère les demandes en attente au démarrage
    _loadFavoriteProperties(); // Charge les propriétés favorites
  }

  // Écoute les changements d'état d'authentification de l'utilisateur
  void _listenToAuthChanges() {
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (!mounted) return; // Vérifie si le widget est toujours monté
      setState(() {
        _currentUser = user;
      });
      if (user != null) {
        _fetchPendingRequests(); // Rafraîchit les demandes si l'utilisateur se connecte
      } else {
        setState(() {
          _pendingRequestPropertyIds
              .clear(); // Vide les listes si l'utilisateur se déconnecte
          _pendingRequestDocIds.clear();
        });
      }
    });
  }

  // Récupère les demandes en attente de l'utilisateur actuel en temps réel
  void _fetchPendingRequests() {
    if (_currentUser == null) return;

    FirebaseFirestore.instance
        .collection('demandes_logement')
        .where('locataireUid', isEqualTo: _currentUser!.uid)
        .where('statut', isEqualTo: 'En attente')
        .snapshots() // Utilise snapshots pour des mises à jour en temps réel
        .listen((snapshot) {
          if (!mounted) return;
          setState(() {
            _pendingRequestPropertyIds =
                snapshot.docs
                    .map(
                      (doc) =>
                          DemandeLogement.fromFirestore(doc).bienImmobilierId,
                    )
                    .toSet();
            _pendingRequestDocIds = {
              for (var doc in snapshot.docs)
                DemandeLogement.fromFirestore(doc).bienImmobilierId: doc.id,
            };
          });
        });
  }

  // Charge les propriétés favorites depuis Firestore (avec fallback SharedPreferences)
  void _loadFavoriteProperties() async {
    if (_currentUser == null) return;
    
    try {
      // Charger depuis Firestore en priorité
      final userDoc = await FirebaseFirestore.instance
          .collection('utilisateurs')
          .doc(_currentUser!.uid)
          .get();
      
      if (userDoc.exists) {
        final userData = userDoc.data() as Map<String, dynamic>;
        final firestoreFavorites = List<String>.from(userData['favoriteProperties'] ?? []);
        
        setState(() {
          _favoritePropertyIds = firestoreFavorites.toSet();
        });
        
        // Synchroniser avec SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList('favoritePropertyIds', firestoreFavorites);
      } else {
        // Fallback vers SharedPreferences si utilisateur n'existe pas dans Firestore
        final prefs = await SharedPreferences.getInstance();
        final localFavorites = prefs.getStringList('favoritePropertyIds') ?? [];
        
        setState(() {
          _favoritePropertyIds = localFavorites.toSet();
        });
        
        // Créer le document utilisateur avec les favoris locaux
        if (localFavorites.isNotEmpty) {
          await FirebaseFirestore.instance
              .collection('utilisateurs')
              .doc(_currentUser!.uid)
              .set({
            'favoriteProperties': localFavorites,
          }, SetOptions(merge: true));
        }
      }
    } catch (e) {
      // En cas d'erreur, utiliser SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final favoritePropertyIds = prefs.getStringList('favoritePropertyIds');
      if (favoritePropertyIds != null) {
        setState(() {
          _favoritePropertyIds = favoritePropertyIds.toSet();
        });
      }
    }
  }

  // Ajoute ou supprime une propriété des favoris
  void _toggleFavoriteProperty(Propriete property) async {
    if (_currentUser == null) return;
    
    try {
      final isCurrentlyFavorite = _favoritePropertyIds.contains(property.id);
      
      setState(() {
        if (isCurrentlyFavorite) {
          _favoritePropertyIds.remove(property.id);
        } else {
          _favoritePropertyIds.add(property.id);
        }
      });
      
      // Synchroniser avec Firestore ET SharedPreferences
      if (isCurrentlyFavorite) {
        // Retirer des favoris
        await FirebaseFirestore.instance
            .collection('utilisateurs')
            .doc(_currentUser!.uid)
            .update({
          'favoriteProperties': FieldValue.arrayRemove([property.id]),
        });
      } else {
        // Ajouter aux favoris
        await FirebaseFirestore.instance
            .collection('utilisateurs')
            .doc(_currentUser!.uid)
            .update({
          'favoriteProperties': FieldValue.arrayUnion([property.id]),
        });
      }
      
      // Sauvegarder aussi dans SharedPreferences pour cohérence
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('favoritePropertyIds', _favoritePropertyIds.toList());
      
      // Message de confirmation
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isCurrentlyFavorite
                ? '${property.titre} retiré des favoris'
                : '${property.titre} ajouté aux favoris',
          ),
          duration: const Duration(seconds: 2),
          backgroundColor: isCurrentlyFavorite
              ? Colors.orange.shade600
              : Colors.green.shade600,
        ),
      );
    } catch (e) {
      // Revenir à l'état précédent en cas d'erreur
      setState(() {
        if (_favoritePropertyIds.contains(property.id)) {
          _favoritePropertyIds.remove(property.id);
        } else {
          _favoritePropertyIds.add(property.id);
        }
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la mise à jour des favoris: $e'),
          backgroundColor: Colors.red.shade600,
        ),
      );
    }
  }

  // Méthode pour construire la requête Firestore dynamiquement
  Stream<QuerySnapshot> _getFilteredPropertiesStream() {
    Query query = FirebaseFirestore.instance.collection('biens_immobiliers');

    if (_filterNombreChambres != null) {
      query = query.where(
        'nombreChambres',
        isGreaterThanOrEqualTo: _filterNombreChambres,
      );
    }

    if (_filterPrixMax != null) {
      query = query.where('loyer', isLessThanOrEqualTo: _filterPrixMax);
    }

    if (_filterMeuble == 'Meublé') {
      query = query.where('meuble', isEqualTo: true);
    } else if (_filterMeuble == 'Non meublé') {
      query = query.where('meuble', isEqualTo: false);
    }

    // Filtre les propriétés pour n'afficher que celles disponibles.
    // Les propriétés "en attente" ou "occupées" par l'utilisateur actuel seront filtrées en mémoire.
    query = query.where('statut', isEqualTo: 'disponible');

    return query.snapshots();
  }

  // Stream pour les propriétés récemment ajoutées (les 10 plus récents)
  Stream<QuerySnapshot> _getRecentPropertiesStream() {
    Query query = FirebaseFirestore.instance.collection('biens_immobiliers');

    query = query.where('statut', isEqualTo: 'disponible');
    // CORRECTION: Le champ dateCreation n'existe pas dans le modèle Propriete
    // On prend simplement les 10 premiers logements disponibles
    query = query.limit(10);

    return query.snapshots();
  }

  // Stream pour les propriétés recommandées (prix abordable)
  Stream<QuerySnapshot> _getRecommendedPropertiesStream() {
    Query query = FirebaseFirestore.instance.collection('biens_immobiliers');

    query = query.where('statut', isEqualTo: 'disponible');
    query = query.where(
      'loyer',
      isLessThanOrEqualTo: 50000,
    ); // Prix abordable ≤ 50K FCFA
    query = query.orderBy('loyer', descending: false);
    query = query.limit(10);

    return query.snapshots();
  }

  // Widget pour construire une section horizontale
  Widget _buildHorizontalSection({
    required String title,
    required IconData icon,
    required Stream<QuerySnapshot> stream,
    String? emptyMessage,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: locataireGradient,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).textTheme.bodyLarge!.color,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        SizedBox(
          height: 320, // Augmenté de 280 à 320 pour plus d'espace
          child: StreamBuilder<QuerySnapshot>(
            stream: stream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'Erreur: ${snapshot.error}',
                    style: GoogleFonts.poppins(color: Colors.red),
                  ),
                );
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      emptyMessage ?? 'Aucun logement disponible',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                );
              }

              final properties =
                  snapshot.data!.docs
                      .map((doc) => Propriete.fromFirestore(doc))
                      .where((property) => property.statut == 'disponible')
                      .toList();

              if (properties.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'Aucun logement trouvé',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                );
              }

              return ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: properties.length,
                itemBuilder: (context, index) {
                  return _buildModernPropertyCard(
                    properties[index],
                    isHorizontal: true,
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  // Widget pour construire une carte de propriété moderne
  Widget _buildModernPropertyCard(
    Propriete property, {
    bool isHorizontal = false,
  }) {
    final String displayImageUrl =
        property.imageUrls.isNotEmpty
            ? property.imageUrls.first
            : 'https://via.placeholder.com/300x200?text=No+Image';

    final cardWidth =
        isHorizontal ? 270.0 : double.infinity; // Augmenté de 250 à 270
    final imageHeight =
        isHorizontal
            ? 170.0 // Augmenté de 160 à 170
            : 240.0; // Augmenté de 220 à 240

    return Container(
      width: cardWidth,
      margin: EdgeInsets.only(
        right: isHorizontal ? 16 : 0,
        bottom: isHorizontal ? 0 : 16,
      ),
      child: Card(
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder:
                    (_) => PropertyDetailsScreen(
                      bien: property,
                      bienId: property.id,
                    ),
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Image avec overlay et badges
              Container(
                height: imageHeight,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                  image: DecorationImage(
                    image: NetworkImage(displayImageUrl),
                    fit: BoxFit.cover,
                    onError:
                        (error, stackTrace) =>
                            const AssetImage('assets/images/placeholder.png'),
                  ),
                ),
                child: Stack(
                  children: [
                    // Overlay gradient
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.3),
                          ],
                        ),
                      ),
                    ),

                    // Bouton favori en haut à gauche
                    Positioned(
                      top: 12,
                      left: 12,
                      child: GestureDetector(
                        onTap: () => _toggleFavoriteProperty(property),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.9),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            _favoritePropertyIds.contains(property.id)
                                ? Icons.favorite
                                : Icons.favorite_border,
                            color:
                                _favoritePropertyIds.contains(property.id)
                                    ? Colors.red
                                    : Colors.grey.shade600,
                            size: 18,
                          ),
                        ),
                      ),
                    ),

                    // Badge prix
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.shade700,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${property.loyer.toStringAsFixed(0)} FCFA',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    // Badge meublé
                    if (property.meuble)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade600,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Meublé',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Détails texte et bouton
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.all(10), // Réduit de 12 à 10
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment
                            .stretch, // Étend sur toute la largeur
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Titre - une seule ligne pour économiser l'espace
                      Text(
                        property.titre,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).textTheme.bodyLarge!.color,
                        ),
                        maxLines: 1, // Réduit de 2 à 1
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 4), // Réduit de 6 à 4
                      // Adresse
                      Row(
                        children: [
                          Icon(
                            Icons.location_on,
                            size: 14,
                            color: Theme.of(context).primaryColor,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              property.adresse,
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: Theme.of(
                                  context,
                                ).textTheme.bodyMedium?.color?.withOpacity(0.8),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 4), // Réduit de 6 à 4
                      // Chambres et salles de bain
                      Row(
                        children: [
                          Icon(
                            Icons.bed,
                            size: 14,
                            color: Theme.of(context).primaryColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${property.nombreChambres} ch.',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: Theme.of(
                                context,
                              ).textTheme.bodyMedium?.color?.withOpacity(0.8),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Icon(
                            Icons.bathtub,
                            size: 14,
                            color: Theme.of(context).primaryColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${property.nombreSallesBain ?? 1} sdb',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: Theme.of(
                                context,
                              ).textTheme.bodyMedium?.color?.withOpacity(0.8),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 8), // Augmenté de 4 à 8
                      // Zone bouton avec plus d'espace
                      Container(
                        height: 44, // Hauteur fixe pour le bouton
                        width: double.infinity,
                        child: _buildActionButton(property),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Widget pour construire le bouton d'action/widget de statut
  Widget _buildActionButton(Propriete property) {
    // Vérifie si l'utilisateur actuel a une demande en attente pour cette propriété
    final bool isDemandeEnAttente = _pendingRequestPropertyIds.contains(
      property.id,
    );
    // Vérifie si la propriété est actuellement occupée par l'utilisateur actuel
    final bool isOccupeParMoi =
        property.statut == 'occupé' &&
        _currentUser != null &&
        property.locataireUid == _currentUser!.uid;
    // Vérifie si la propriété est disponible (statut 'disponible')
    final bool isAvailable = property.statut == 'disponible';

    if (isDemandeEnAttente) {
      return SizedBox(
            height: 44,
            width: double.infinity,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.red.shade600,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.red.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ElevatedButton.icon(
                onPressed: () => _cancelRequest(property),
                icon: const Icon(Icons.cancel, color: Colors.white, size: 16),
                label: Text(
                  'Annuler',
                  style: GoogleFonts.poppins(color: Colors.white, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  shadowColor: Colors.transparent,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: const Size(double.infinity,38),
                ),
              ),
            ),
          );

    } else if (isOccupeParMoi) {
      return Text(
        'Loué par vous ',
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.bold,
          color: Colors.green.shade700,
          fontSize: 12,
        ), // Taille de police plus petite pour le statut
      );
    } else if (isAvailable) {
      return SizedBox(
        width: double.infinity,
        child: Container(
          decoration: BoxDecoration(
            gradient: locataireGradient,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0078FD).withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ElevatedButton.icon(
            onPressed: () => _requestProperty(property),
            icon: const Icon(Icons.send, color: Colors.white, size: 16),
            label: Text(
              'Demander',
              style: GoogleFonts.poppins(color: Colors.white, fontSize: 13),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              shadowColor: Colors.transparent,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              minimumSize: const Size(double.infinity, 44),
            ),
          ),
        ),
      );
    } else {
      // Ce cas gère les propriétés qui sont 'occupé' mais pas par l'utilisateur actuel, ou tout autre statut.
      return Text(
        'Indisponible',
        style: GoogleFonts.poppins(
          color: Colors.grey.shade600,
          fontStyle: FontStyle.italic,
          fontSize: 12,
        ), // Taille de police plus petite pour le statut
      );
    }
  }

  // Fonction pour envoyer une demande de location
  Future<void> _requestProperty(Propriete property) async {
    if (_currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez vous connecter pour envoyer une demande.'),
        ),
      );
      return;
    }

    // Vérifie si une demande en attente existe déjà pour ce bien par cet utilisateur
    if (_pendingRequestPropertyIds.contains(property.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vous avez déjà une demande en attente pour ce logement.',
          ),
        ),
      );
      return;
    }

    final bool confirm =
        await showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Confirmer la demande ?'),
              content: Text(
                'Voulez-vous envoyer une demande de location pour "${property.titre}" ?',
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text(
                    'Annuler',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(
                      0xFF0078FD,
                    ), // Utilise le bleu locataire
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Confirmer'),
                ),
              ],
            );
          },
        ) ??
        false;

    if (!confirm) return;

    try {
      // Crée un nouveau document de demande dans la collection 'demandes_logement'
      await FirebaseFirestore.instance.collection('demandes_logement').add({
        'bienImmobilierId': property.id,
        'locataireUid': _currentUser!.uid,
        'bailleurUid':
            property
                .bailleurUid, // Assurez-vous que bailleurUid est disponible dans le modèle Propriete
        'statut': 'En attente',
        'dateDemande': Timestamp.now(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Demande envoyée pour ${property.titre} ! En attente de validation du bailleur.',
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur lors de l\'envoi de la demande: $e')),
      );
    }
  }

  // Fonction pour annuler une demande de location
  Future<void> _cancelRequest(Propriete property) async {
    if (_currentUser == null) return;

    final String? demandeDocId = _pendingRequestDocIds[property.id];
    if (demandeDocId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aucune demande en attente trouvée pour ce logement.'),
        ),
      );
      return;
    }

    final bool confirm =
        await showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: const Text('Annuler la demande ?'),
              content: Text(
                'Voulez-vous annuler votre demande de location pour "${property.titre}" ?',
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text(
                    'Non',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Oui, annuler'),
                ),
              ],
            );
          },
        ) ??
        false;

    if (!confirm) return;

    try {
      // Supprime le document de demande correspondant dans la collection 'demandes_logement'
      await FirebaseFirestore.instance
          .collection('demandes_logement')
          .doc(demandeDocId)
          .delete();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Votre demande pour ${property.titre} a été annulée.'),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur lors de l\'annulation: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Utilisation de Theme.of(context) pour les couleurs
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    if (_currentUser == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.person_off, size: 60, color: Colors.grey),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30.0),
                child: Text(
                  'Veuillez vous connecter pour voir les logements et gérer vos demandes.',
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
      backgroundColor: theme.scaffoldBackgroundColor,
      // Suppression de l'AppBar
      body: Column(
        children: [
          // Barre de recherche
          Padding(
            padding: const EdgeInsets.all(12.0), // Padding augmenté
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    style: GoogleFonts.poppins(
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Rechercher par adresse...',
                      hintStyle: GoogleFonts.poppins(
                        color: isDarkMode ? Colors.grey[400] : Colors.grey[600],
                      ),
                      prefixIcon: Icon(Icons.search, color: theme.primaryColor),
                      filled: true,
                      fillColor:
                          isDarkMode ? Colors.grey[850] : Colors.blue.shade50,
                      // Fond bleu plus clair
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 14.0,
                        horizontal: 20.0,
                      ),
                      // Padding augmenté
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30.0),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30.0),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30.0),
                        borderSide: BorderSide(
                          color: theme.primaryColor,
                          width: 2,
                        ), // Couleur de la bordure de focus
                      ),
                    ),
                    onChanged: (value) {
                      setState(() {
                        _searchVille = value.trim();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 10),
                // CORRECTION: Simplifier l'intégration du widget IA
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(25),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.blue.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: IconButton(
                    onPressed: () {
                      // La recherche IA a été remplacée par des sections défilables
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'La recherche IA est désormais intégrée dans l\'interface principale',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.face_4,
                      color: Colors.white,
                      size: 20,
                    ),
                    tooltip: 'Recherche IA',
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10), // Espacement cohérent
          // Filtres
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            // Padding horizontal cohérent
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  // Filtre Chambres
                  SizedBox(
                    width: 130, // Largeur ajustée
                    child: DropdownButtonFormField<int?>(
                      dropdownColor: theme.cardColor,
                      style: GoogleFonts.poppins(
                        color: theme.textTheme.bodyLarge!.color,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Chambres',
                        labelStyle: GoogleFonts.poppins(
                          color:
                              isDarkMode
                                  ? Colors.grey[400]
                                  : Colors.grey.shade700,
                        ),
                        border: _inputBorder(
                          isDarkMode
                              ? Colors.grey.shade600!
                              : Colors.grey.shade400!,
                        ),
                        enabledBorder: _inputBorder(
                          isDarkMode
                              ? Colors.grey.shade600!
                              : Colors.grey.shade400!,
                        ),
                        focusedBorder: _inputBorder(theme.primaryColor),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                      value: _filterNombreChambres,
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text('Tous', style: GoogleFonts.poppins()),
                        ),
                        ..._nombreChambresOptions.map(
                          (ch) => DropdownMenuItem(
                            value: ch,
                            child: Text('$ch+', style: GoogleFonts.poppins()),
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        setState(() {
                          _filterNombreChambres = val;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 15), // Espacement augmenté
                  // Filtre Prix
                  SizedBox(
                    width: 160, // Largeur ajustée
                    child: DropdownButtonFormField<double?>(
                      dropdownColor: theme.cardColor,
                      style: GoogleFonts.poppins(
                        color: theme.textTheme.bodyLarge!.color,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Prix max (FCFA)',
                        labelStyle: GoogleFonts.poppins(
                          color:
                              isDarkMode
                                  ? Colors.grey[400]
                                  : Colors.grey.shade700,
                        ),
                        border: _inputBorder(
                          isDarkMode
                              ? Colors.grey.shade600!
                              : Colors.grey.shade400!,
                        ),
                        enabledBorder: _inputBorder(
                          isDarkMode
                              ? Colors.grey.shade600!
                              : Colors.grey.shade400!,
                        ),
                        focusedBorder: _inputBorder(theme.primaryColor),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                      ),
                      value: _filterPrixMax,
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text('Aucun', style: GoogleFonts.poppins()),
                        ),
                        ..._prixMaxOptions.map(
                          (prix) => DropdownMenuItem(
                            value: prix,
                            child: Text(
                              '${prix.toInt()}',
                              style: GoogleFonts.poppins(),
                            ),
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        setState(() {
                          _filterPrixMax = val;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 15),
                  // Filtre Meublé
                  SizedBox(
                    width: 200, // Largeur ajustée de 140 à 130
                    child: DropdownButtonFormField<String>(
                      dropdownColor: theme.cardColor,
                      style: GoogleFonts.poppins(
                        color: theme.textTheme.bodyLarge!.color,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Meublé',
                        labelStyle: GoogleFonts.poppins(
                          color:
                              isDarkMode
                                  ? Colors.grey[400]
                                  : Colors.grey.shade700,
                        ),
                        border: _inputBorder(
                          isDarkMode
                              ? Colors.grey.shade600!
                              : Colors.grey.shade400!,
                        ),
                        enabledBorder: _inputBorder(
                          isDarkMode
                              ? Colors.grey.shade600!
                              : Colors.grey.shade400!,
                        ),
                        focusedBorder: _inputBorder(theme.primaryColor),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 26,
                          vertical: 14,
                        ),
                      ),
                      value: _filterMeuble,
                      items:
                          _meubleOptions
                              .map(
                                (meuble) => DropdownMenuItem(
                                  value: meuble,
                                  // MODIFICATION : Ajout d'un Padding pour contrôler la taille et la position
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8.0,
                                    ),
                                    child: Text(
                                      meuble,
                                      style: GoogleFonts.poppins(),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _filterMeuble = val;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 30), // Espacement cohérent
          // Nouveau contenu principal avec sections
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 16),

                  // Section Récemment ajoutés
                  _buildHorizontalSection(
                    title: 'Récemment ajoutés',
                    icon: Icons.new_releases,
                    stream: _getRecentPropertiesStream(),
                    emptyMessage: 'Aucun nouveau logement cette semaine',
                  ),

                  const SizedBox(height: 24),

                  // Section Recommandations
                  _buildHorizontalSection(
                    title: 'Recommandations',
                    icon: Icons.recommend,
                    stream: _getRecommendedPropertiesStream(),
                    emptyMessage: 'Aucune recommandation disponible',
                  ),

                  const SizedBox(height: 24),

                  // Section Tous les logements
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            gradient: locataireGradient,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.home,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Tous les logements',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).textTheme.bodyLarge!.color,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Liste verticale de tous les logements
                  StreamBuilder<QuerySnapshot>(
                    stream: _getFilteredPropertiesStream(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Padding(
                          padding: EdgeInsets.all(50),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }

                      if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              'Erreur: ${snapshot.error}',
                              style: GoogleFonts.poppins(color: Colors.red),
                            ),
                          ),
                        );
                      }

                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(50),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.house_siding,
                                  size: 80,
                                  color: Colors.grey.shade400,
                                ),
                                const SizedBox(height: 15),
                                Text(
                                  'Aucun logement disponible',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final allProperties =
                          snapshot.data!.docs
                              .map((doc) => Propriete.fromFirestore(doc))
                              .toList();

                      final filteredProperties =
                          allProperties.where((property) {
                            final matchVille =
                                _searchVille.isEmpty ||
                                property.adresse.toLowerCase().contains(
                                  _searchVille.toLowerCase(),
                                );
                            final isOccupiedByMe =
                                property.statut == 'occupé' &&
                                _currentUser != null &&
                                property.locataireUid == _currentUser!.uid;
                            final hasPendingRequest = _pendingRequestPropertyIds
                                .contains(property.id);

                            return (property.statut == 'disponible' &&
                                    matchVille) ||
                                isOccupiedByMe ||
                                hasPendingRequest;
                          }).toList();

                      if (filteredProperties.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(50),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.filter_alt_off,
                                  size: 80,
                                  color: Colors.grey.shade400,
                                ),
                                const SizedBox(height: 15),
                                Text(
                                  'Aucun logement correspondant aux filtres',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children:
                              filteredProperties
                                  .map(
                                    (property) => Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 16,
                                      ),
                                      child: _buildModernPropertyCard(property),
                                    ),
                                  )
                                  .toList(),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
