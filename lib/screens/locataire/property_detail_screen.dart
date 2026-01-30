import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:e_bail_intelligent/models/propriete.dart'; // Importez le modèle Propriete centralisé
import 'package:e_bail_intelligent/models/utilisateur.dart'; // NOUVEAU: Import du modèle Utilisateur
import 'package:e_bail_intelligent/screens/bailleur/map_picker_screen.dart'; // NOUVEAU: Import de l'écran de sélection de carte
import 'package:google_fonts/google_fonts.dart'; // Pour les polices personnalisées
import 'package:smooth_page_indicator/smooth_page_indicator.dart'; // NOUVEAU: Pour l'indicateur de page
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart' as GMapLatLng;


class PropertyDetailsScreen extends StatefulWidget {
  final Propriete bien;
  final String bienId;
  // NOUVEAU: Ajout d'un indicateur si l'utilisateur est un bailleur (pour masquer/afficher les actions spécifiques)
  final bool isBailleur; // Permet de savoir si l'utilisateur est un bailleur ou un locataire

  const PropertyDetailsScreen({
    super.key,
    required this.bien,
    required this.bienId,
    this.isBailleur = false, // Par défaut, l'écran est consulté par un locataire
  });

  @override
  State<PropertyDetailsScreen> createState() => _PropertyDetailsScreenState();
}

class _PropertyDetailsScreenState extends State<PropertyDetailsScreen> {
  User? _currentUser;
  late Propriete _currentProperty;
  final PageController _pageController = PageController();
  bool _isFavorite = false; // NOUVEAU: État pour le bouton favori

  // NOUVELLE VARIABLE: Clé API de Google Maps
  // REMPLACEZ 'VOTRE_CLÉ_API_GOOGLE_MAPS' par votre clé réelle
  final String googleMapsApiKey = 'AIzaSyD_7kY3J-gOmf7D5yK-SwlFap0TrhDp15s';


  // Define the locataire gradient for consistency
  static const LinearGradient locataireGradient = LinearGradient(
    colors: [Color(0xFF0078FD), Color(0xFF00C6FF)], // Blue gradient from WelcomeScreen
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    _currentProperty = widget.bien;

    // Écouter les changements en temps réel du document de la propriété
    FirebaseFirestore.instance
        .collection('biens_immobiliers')
        .doc(_currentProperty.id)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists && mounted) {
        setState(() {
          _currentProperty = Propriete.fromFirestore(snapshot);
        });
      }
    });

    // NOUVEAU: Vérifie le statut favori au démarrage et écoute les changements
    _checkFavoriteStatus();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // NOUVEAU: Vérifie si la propriété est dans les favoris de l'utilisateur actuel
  void _checkFavoriteStatus() {
    if (_currentUser == null || widget.isBailleur) return; // Seuls les locataires peuvent avoir des favoris

    FirebaseFirestore.instance
        .collection('utilisateurs')
        .doc(_currentUser!.uid)
        .snapshots() // Utilise snapshots pour des mises à jour en temps réel
        .listen((userDoc) {
      if (userDoc.exists) {
        final utilisateur = Utilisateur.fromFirestore(userDoc);
        if (mounted) {
          setState(() {
            _isFavorite = utilisateur.favoriteProperties.contains(widget.bienId);
          });
        }
      }
    });
  }

  // NOUVEAU: Bascule le statut favori de la propriété
  Future<void> _toggleFavorite() async {
    if (_currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez vous connecter pour gérer vos favoris.')),
      );
      return;
    }

    try {
      final userDocRef = FirebaseFirestore.instance.collection('utilisateurs').doc(_currentUser!.uid);
      await userDocRef.update({
        'favoriteProperties': _isFavorite
            ? FieldValue.arrayRemove([widget.bienId]) // Retire des favoris
            : FieldValue.arrayUnion([widget.bienId]), // Ajoute aux favoris
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isFavorite
              ? 'Retiré des favoris.'
              : 'Ajouté aux favoris !'),
        ),
      );
      // L'état est mis à jour par le StreamBuilder dans _checkFavoriteStatus
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur lors de la mise à jour des favoris: $e')),
      );
    }
  }

  // Fonction pour envoyer une demande de location
  Future<void> _requestProperty() async {
    if (_currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez vous connecter pour envoyer une demande.')),
      );
      return;
    }

    // Vérifie si l'utilisateur a déjà une demande en attente pour ce bien
    final userDemands = await FirebaseFirestore.instance
        .collection('demandes_logement')
        .where('locataireUid', isEqualTo: _currentUser!.uid)
        .where('bienImmobilierId', isEqualTo: _currentProperty.id)
        .where('statut', isEqualTo: 'En attente')
        .get();

    if (userDemands.docs.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vous avez déjà une demande en attente pour ce logement.')),
      );
      return;
    }


    final bool confirm = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Confirmer la demande ?', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          content: Text('Voulez-vous envoyer une demande de location pour "${_currentProperty.titre}" ?', style: GoogleFonts.poppins()),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('Annuler', style: GoogleFonts.poppins(color: Colors.grey.shade700)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0078FD), // Use locataire blue
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text('Confirmer', style: GoogleFonts.poppins()),
            ),
          ],
        );
      },
    ) ?? false;

    if (!confirm) return;

    try {
      await FirebaseFirestore.instance.collection('demandes_logement').add({
        'bienImmobilierId': _currentProperty.id,
        'locataireUid': _currentUser!.uid,
        'bailleurUid': _currentProperty.bailleurUid,
        'statut': 'En attente',
        'dateDemande': FieldValue.serverTimestamp(),
      });

      // Mettre à jour le statut du bien en "en attente" si ce n'est pas déjà le cas
      // et ajouter l'UID du locataire à la liste des demandes du bien
      await FirebaseFirestore.instance.collection('biens_immobiliers').doc(_currentProperty.id).update({
        'statut': 'en attente', // Le statut du bien devient "en attente"
        'demandesLocatairesUid': FieldValue.arrayUnion([_currentUser!.uid]), // Ajoute l'UID du locataire à la liste des demandes
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Demande envoyée pour ${_currentProperty.titre} ! En attente de validation du bailleur.')),
      );
    } on FirebaseException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: ${e.message}')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Une erreur est survenue: $e')),
      );
    }
  }

  // Fonction pour annuler une demande de location
  Future<void> _cancelRequest() async {
    if (_currentUser == null) return;

    final bool confirm = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Annuler la demande ?', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          content: Text('Voulez-vous annuler votre demande de location pour "${_currentProperty.titre}" ?', style: GoogleFonts.poppins()),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('Non', style: GoogleFonts.poppins(color: Colors.grey.shade700)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text('Oui, annuler', style: GoogleFonts.poppins()),
            ),
          ],
        );
      },
    ) ?? false;

    if (!confirm) return;

    try {
      // Trouver et supprimer la demande spécifique de cet utilisateur pour ce bien
      final querySnapshot = await FirebaseFirestore.instance
          .collection('demandes_logement')
          .where('bienImmobilierId', isEqualTo: _currentProperty.id)
          .where('locataireUid', isEqualTo: _currentUser!.uid)
          .where('statut', isEqualTo: 'En attente')
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        for (var doc in querySnapshot.docs) {
          await doc.reference.delete();
        }
      }

      // Retirer l'UID du locataire de la liste des demandes du bien
      await FirebaseFirestore.instance.collection('biens_immobiliers').doc(_currentProperty.id).update({
        'demandesLocatairesUid': FieldValue.arrayRemove([_currentUser!.uid]),
      });

      // Si aucune autre demande n'existe pour ce bien, le remettre en statut "disponible"
      // Note: Cette logique est simplifiée. Une logique plus robuste vérifierait toutes les demandes.
      final remainingDemands = await FirebaseFirestore.instance
          .collection('demandes_logement')
          .where('bienImmobilierId', isEqualTo: _currentProperty.id)
          .where('statut', isEqualTo: 'En attente')
          .get();

      if (remainingDemands.docs.isEmpty) {
        await FirebaseFirestore.instance.collection('biens_immobiliers').doc(_currentProperty.id).update({
          'statut': 'disponible',
        });
      }


      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Votre demande pour ${_currentProperty.titre} a été annulée.')),
      );
    } on FirebaseException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: ${e.message}')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Une erreur est survenue: $e')),
      );
    }
  }

  // NOUVEAU: Fonction pour naviguer vers l'écran de la carte
  void _viewOnMap() {
    if (_currentProperty.latitude != null && _currentProperty.longitude != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => MapPickerScreen(
            googleMapsApiKey: googleMapsApiKey, // Passage de la clé API
            initialLatitude: _currentProperty.latitude!,
            initialLongitude: _currentProperty.longitude!,
            isPickingMode: false, // Indique que ce n'est pas un mode de sélection
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Coordonnées géographiques non disponibles pour ce bien.')),
      );
    }
  }


  @override
  Widget build(BuildContext context) {
    if (_currentUser == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            'Détails du Logement',
            style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: locataireGradient,
            ),
          ),
        ),
        body: Center(
          child: Text(
            'Erreur: Utilisateur non connecté.',
            style: GoogleFonts.poppins(fontSize: 16, color: Colors.red),
          ),
        ),
      );
    }

    bool isDemandeEnAttente = _currentProperty.statut == 'en attente' && _currentProperty.demandesLocatairesUid.contains(_currentUser!.uid);
    bool isOccupeParMoi = _currentProperty.statut == 'occupé' && _currentProperty.locataireUid == _currentUser!.uid;
    bool isAvailable = _currentProperty.statut == 'disponible';


    final List<String> imageUrls = _currentProperty.imageUrls.isNotEmpty
        ? _currentProperty.imageUrls
        : ['https://via.placeholder.com/600x400?text=Aucune+image'];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _currentProperty.titre,
          style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: locataireGradient,
          ),
        ),
        actions: [
          // NOUVEAU: Bouton favori pour le locataire
          if (!widget.isBailleur) // S'affiche uniquement si ce n'est PAS un bailleur
            IconButton(
              icon: Icon(
                _isFavorite ? Icons.favorite : Icons.favorite_border,
                color: _isFavorite ? Colors.red : Colors.white,
                size: 28, // Taille de l'icône augmentée
              ),
              onPressed: _toggleFavorite,
              tooltip: _isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // NOUVEAU: Section d'affichage des images avec PageView et indicateur
            SizedBox(
              height: 280,
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _pageController,
                    itemCount: imageUrls.length,
                    itemBuilder: (context, index) {
                      final imageUrl = imageUrls[index];
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: Image.network(
                          imageUrl,
                          height: 280,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              Container(
                                height: 280,
                                color: Colors.grey[300],
                                child: const Center(child: Icon(Icons.image_not_supported, size: 80, color: Colors.grey)),
                              ),
                        ),
                      );
                    },
                  ),
                  // Indicateur de page
                  Positioned(
                    bottom: 10,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: SmoothPageIndicator(
                        controller: _pageController,
                        count: imageUrls.length,
                        effect: const ExpandingDotsEffect(
                          dotColor: Colors.white54,
                          activeDotColor: Colors.white,
                          dotHeight: 8,
                          dotWidth: 8,
                          expansionFactor: 4,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),

            // NOUVEAU: Affichage de l'étiquette "Certifié"
            if (_currentProperty.isCertified)
              Padding(
                padding: const EdgeInsets.only(bottom: 15.0),
                child: Row(
                  children: [
                    Icon(Icons.verified, color: Colors.blue.shade700, size: 28),
                    const SizedBox(width: 10),
                    Text(
                      'Propriété Certifiée',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ],
                ),
              ),

            // NOUVEAU: Condition pour afficher la carte de statut de paiement ou de loyer
            if (isOccupeParMoi) // Si l'utilisateur est le locataire actuel
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                child: Padding(
                  padding: const EdgeInsets.all(18.0),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_outline, size: 30, color: Colors.green),
                      const SizedBox(width: 15),
                      Text(
                        'Statut de paiement: À jour 🎉', // Statut simulé
                        style: GoogleFonts.poppins(fontSize: 18, color: Colors.green, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              )
            else // Pour tous les autres cas (bailleur, non connecté, etc.)
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                child: Padding(
                  padding: const EdgeInsets.all(18.0),
                  child: Row(
                    children: [
                      Icon(Icons.payments, size: 30, color: Colors.green.shade700),
                      const SizedBox(width: 15),
                      Text(
                        'Loyer: ${_currentProperty.loyer.toStringAsFixed(0)} FCFA/mois',
                        style: GoogleFonts.poppins(fontSize: 18, color: Colors.green.shade700, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 20),

            // NOUVEAU: Bouton "Voir sur la carte"
            if (_currentProperty.latitude != null && _currentProperty.longitude != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 20.0),
                decoration: BoxDecoration(
                  gradient: locataireGradient,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0078FD).withOpacity(0.4),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  onPressed: _viewOnMap,
                  icon: const Icon(Icons.map, size: 28, color: Colors.white),
                  label: Text('Voir sur la carte', style: GoogleFonts.poppins(fontSize: 18, color: Colors.white, fontWeight: FontWeight.w600)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    shadowColor: Colors.transparent,
                    minimumSize: const Size(double.infinity, 55),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                ),
              ),

            // Détails de la propriété (Type, Adresse, Chambres, Meublé, Mois d'Avance, Caution)
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              child: Padding(
                padding: const EdgeInsets.all(18.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Détails du bien:',
                      style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
                    ),
                    const Divider(height: 25, thickness: 1, color: Colors.grey),
                    _buildDetailRow(Icons.category, 'Type', _currentProperty.type),
                    _buildDetailRow(Icons.location_on, 'Adresse', _currentProperty.adresse),
                    _buildDetailRow(Icons.bed, 'Chambres', _currentProperty.nombreChambres.toString()),
                    _buildDetailRow(Icons.chair, 'Meublé', _currentProperty.meuble ? "Oui" : "Non"),
                    _buildDetailRow(Icons.calendar_month, 'Mois d\'avance', '${_currentProperty.moisAvance.toStringAsFixed(0)} mois'),
                    _buildDetailRow(Icons.security, 'Caution', '${_currentProperty.caution.toStringAsFixed(0)} FCFA'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Description
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              child: Padding(
                padding: const EdgeInsets.all(18.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Description:',
                      style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
                    ),
                    const Divider(height: 25, thickness: 1, color: Colors.grey),
                    Text(
                      _currentProperty.description,
                      style: GoogleFonts.poppins(fontSize: 16, height: 1.5, color: Colors.black87),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 30),

            // Bouton d'action ou statut
            Center(
              child: Column(
                children: [
                  if (isDemandeEnAttente)
                    Column(
                      children: [
                        Text(
                          'Statut de votre demande: En attente d\'approbation',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.orange.shade700),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.red.shade600.withOpacity(0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: ElevatedButton.icon(
                            onPressed: _cancelRequest,
                            icon: const Icon(Icons.cancel, size: 28, color: Colors.white),
                            label: Text('Annuler la demande', style: GoogleFonts.poppins(fontSize: 18, color: Colors.white, fontWeight: FontWeight.w600)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red.shade600,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 55),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              elevation: 0,
                            ),
                          ),
                        ),
                      ],
                    )
                  else if (isOccupeParMoi)
                    Text(
                      'Statut: Loué par vous ! 🎉',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green.shade700),
                    )
                  else if (isAvailable)
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: locataireGradient,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0078FD).withOpacity(0.4),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: _requestProperty,
                          icon: const Icon(Icons.send, size: 28, color: Colors.white),
                          label: Text('Demander ce logement', style: GoogleFonts.poppins(fontSize: 18, color: Colors.white, fontWeight: FontWeight.w600)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            shadowColor: Colors.transparent,
                            minimumSize: const Size(double.infinity, 55),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            elevation: 0,
                          ),
                        ),
                      )
                    else
                      Text(
                        'Statut: Indisponible',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.blue.shade600, size: 24),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$label:',
                  style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w500, color: Colors.black54),
                ),
                Text(
                  value,
                  style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.black87),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
