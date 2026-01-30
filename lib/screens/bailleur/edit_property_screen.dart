// lib/screens/bailleur/edit_property_screen.dart
// ignore_for_file: use_build_context_synchronously

import 'dart:io'; // Required for File operations
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:e_bail_intelligent/models/propriete.dart';

// NOUVELLES IMPORTATIONS POUR LA GESTION D'IMAGE
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:http/http.dart' as http;
import 'dart:convert';
// NOUVEAU: Import pour l'écran de sélection de carte et LatLng
import 'package:e_bail_intelligent/screens/bailleur/map_picker_screen.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as GMapLatLng;

// NOTE: Assurez-vous que AppConstants est défini ou remplacez par des listes directes
// Pour l'exemple, je vais définir les listes ici si AppConstants n'est pas fourni.
// Si vous avez un fichier AppConstants.dart, assurez-vous qu'il contient ces listes.
class AppConstants {
  static const List<String> propertyTypes = [
    'Appartement',
    'Maison',
    'Bureau',
    'Chambre',
    'Studio',
    'Local Commercial',
  ];
  static const List<String> propertyStatuses = [
    'disponible',
    'en attente',
    'occupé',
  ];
}

class EditPropertyScreen extends StatefulWidget {
  final Propriete property;
  final String propertyId;

  const EditPropertyScreen({
    super.key,
    required this.property,
    required this.propertyId,
  });

  @override
  _EditPropertyScreenState createState() => _EditPropertyScreenState();
}

class _EditPropertyScreenState extends State<EditPropertyScreen> {
  final _formKey = GlobalKey<FormState>();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late TextEditingController _titreController;
  late TextEditingController _adresseController;
  late TextEditingController _loyerController;
  late TextEditingController _descriptionController;
  late TextEditingController _nombreChambresController;
  late TextEditingController _nombreSallesBainController;
  late TextEditingController _moisAvanceController;
  late TextEditingController _cautionController;

  String? _selectedType;
  bool _meuble = false;
  String? _selectedStatut;
  bool _isCertified =
      false; // Garder la valeur mais ne pas l'exposer à la modification directe

  // NOUVELLE VARIABLE: Clé API de Google Maps
  // REMPLACEZ 'VOTRE_CLÉ_API_GOOGLE_MAPS' par votre clé réelle
  final String googleMapsApiKey = 'AIzaSyD_7kY3J-gOmf7D5yK-SwlFap0TrhDp15s';

  // NOUVEAU: Variables pour la gestion de l'image
  final List<File> _newImageFiles =
      []; // Pour les nouvelles images sélectionnées
  List<String> _existingImageUrls =
      []; // Pour les URLs des images déjà existantes
  final _picker = ImagePicker(); // Instance de ImagePicker
  bool _isLoading = false; // Pour l'état de chargement

  // NOUVEAU: Variables pour la latitude et la longitude modifiables
  double? _latitude;
  double? _longitude;

  // Define a common border style for input fields
  OutlineInputBorder _inputBorder(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: 1.5),
    );
  }

  @override
  void initState() {
    super.initState();
    _titreController = TextEditingController(text: widget.property.titre);
    _adresseController = TextEditingController(text: widget.property.adresse);
    _loyerController = TextEditingController(
      text: widget.property.loyer.toString(),
    );
    _descriptionController = TextEditingController(
      text: widget.property.description,
    );
    _nombreChambresController = TextEditingController(
      text: widget.property.nombreChambres.toString(),
    );
    _nombreSallesBainController = TextEditingController(
      text: widget.property.nombreSallesBain.toString(),
    );
    _moisAvanceController = TextEditingController(
      text: widget.property.moisAvance.toString(),
    );
    _cautionController = TextEditingController(
      text: widget.property.caution.toString(),
    );

    // Initialise _existingImageUrls avec les images actuelles du bien
    _existingImageUrls = List.from(widget.property.imageUrls);

    // Initialise la latitude et la longitude avec les valeurs existantes
    _latitude = widget.property.latitude;
    _longitude = widget.property.longitude;

    // MODIFIÉ: Vérifier si le type et le statut du bien existent dans les listes AppConstants
    _selectedType =
        AppConstants.propertyTypes.contains(widget.property.type)
            ? widget.property.type
            : null; // Si non trouvé, mettez à null pour éviter l'erreur d'assertion

    _meuble = widget.property.meuble;
    _isCertified = widget.property.isCertified; // Initialise l'état isCertified

    _selectedStatut =
        AppConstants.propertyStatuses.contains(widget.property.statut)
            ? widget.property.statut
            : null; // Si non trouvé, mettez à null pour éviter l'erreur d'assertion
  }

  @override
  void dispose() {
    _titreController.dispose();
    _adresseController.dispose();
    _loyerController.dispose();
    _descriptionController.dispose();
    _nombreChambresController.dispose();
    _nombreSallesBainController.dispose();
    _moisAvanceController.dispose();
    _cautionController.dispose();
    super.dispose();
  }

  // NOUVEAU: Fonctions de gestion d'image (copiées/adaptées de AddPropertyScreen)
  Future<void> _pickImages() async {
    final List<XFile> pickedFiles = await _picker.pickMultiImage();
    if (pickedFiles.isNotEmpty) {
      setState(() {
        _newImageFiles.addAll(
          pickedFiles.map((xFile) => File(xFile.path)).toList(),
        );
      });
    }
  }

  // MODIFIÉ: Fonction pour supprimer une image (existante ou nouvelle)
  void _removeImage(dynamic item) {
    setState(() {
      if (item is File) {
        _newImageFiles.remove(item);
      } else if (item is String) {
        _existingImageUrls.remove(item);
      }
    });
  }

  Future<String> _uploadToCloudinary(File imageFile) async {
    const cloudName = 'dxkyosefy'; // Votre Cloudinary Cloud Name
    const uploadPreset =
        'e_bail_preset'; // Votre Cloudinary Upload Preset (unsigned)

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );

    final request =
        http.MultipartRequest('POST', uri)
          ..fields['upload_preset'] = uploadPreset
          ..files.add(
            await http.MultipartFile.fromPath('file', imageFile.path),
          );

    final response = await request.send();
    final resBody = await response.stream.bytesToString();

    if (response.statusCode == 200) {
      final data = json.decode(resBody);
      return data['secure_url'];
    } else {
      throw Exception(
        'Erreur lors de l\'upload Cloudinary: ${response.statusCode} - $resBody',
      );
    }
  }

  Future<File> _compressImage(File file) async {
    final dir = await getTemporaryDirectory();
    final targetPath = path.join(
      dir.absolute.path,
      'temp_compressed_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );

    final XFile? resultXFile = await FlutterImageCompress.compressAndGetFile(
      file.absolute.path,
      targetPath,
      quality: 80,
      minWidth: 600,
      minHeight: 800,
    );

    if (resultXFile != null) {
      return File(resultXFile.path);
    } else {
      return file;
    }
  }
  // FIN NOUVEAU: Fonctions de gestion d'image

  // NOUVEAU: Fonction pour ouvrir l'écran de sélection de carte
  Future<void> _pickLocationOnMap() async {
    final GMapLatLng.LatLng? pickedLatLng = await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => MapPickerScreen(
              googleMapsApiKey: googleMapsApiKey, // Passage de la clé API
              initialLatitude: _latitude,
              initialLongitude: _longitude,
              isPickingMode: true, // Mode sélection activé
            ),
      ),
    );

    if (pickedLatLng != null) {
      setState(() {
        _latitude = pickedLatLng.latitude;
        _longitude = pickedLatLng.longitude;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nouvelle position sélectionnée !')),
      );
    }
  }

  Future<void> _updateProperty() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    // Vérifie qu'au moins une image est présente (nouvelle ou existante)
    if (_newImageFiles.isEmpty && _existingImageUrls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Veuillez sélectionner au moins une image pour le bien.',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true); // Activer l'indicateur de chargement

    try {
      List<String> finalImageUrls = List.from(
        _existingImageUrls,
      ); // Commence avec les URLs existantes

      // Uploader les nouvelles images et ajouter leurs URLs à la liste finale
      for (final imageFile in _newImageFiles) {
        final compressed = await _compressImage(imageFile);
        final url = await _uploadToCloudinary(compressed);
        finalImageUrls.add(url);
      }

      final updatedProperty = Propriete(
        id: widget.property.id,
        titre: _titreController.text.trim(),
        description: _descriptionController.text.trim(),
        imageUrls: finalImageUrls, // Utiliser la liste finale des URLs
        type: _selectedType!,
        adresse: _adresseController.text.trim(),
        loyer: double.parse(_loyerController.text.trim()),
        bailleurUid: widget.property.bailleurUid,
        locataireUid:
            widget
                .property
                .locataireUid, // Conserver l'UID du locataire existant
        statut: _selectedStatut!,
        nombreChambres: int.parse(_nombreChambresController.text.trim()),
        nombreSallesBain: int.parse(_nombreSallesBainController.text.trim()),
        meuble: _meuble,
        moisAvance: double.parse(_moisAvanceController.text.trim()),
        caution: double.parse(_cautionController.text.trim()),
        demandesLocatairesUid:
            widget
                .property
                .demandesLocatairesUid, // Conserver la liste des demandes existantes
        latitude: _latitude, // Utiliser la latitude modifiée
        longitude: _longitude, // Utiliser la longitude modifiée
        isCertified:
            widget
                .property
                .isCertified, // Conserver le statut certifié existant (non modifiable ici)
      );

      await _firestore
          .collection('biens_immobiliers')
          .doc(widget.propertyId)
          .update(updatedProperty.toFirestore());

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bien immobilier mis à jour avec succès !'),
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur lors de la mise à jour du bien: $e')),
      );
      print('Erreur détaillée lors de la mise à jour: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const LinearGradient bailleurGradient = LinearGradient(
      colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    // Combine existing and new image files/URLs for display
    final List<dynamic> allImages = [..._existingImageUrls, ..._newImageFiles];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Modifier le Bien',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        flexibleSpace: Container(
          decoration: const BoxDecoration(gradient: bailleurGradient),
        ),
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Padding(
                padding: const EdgeInsets.all(20.0),
                child: Form(
                  key: _formKey,
                  child: ListView(
                    children: [
                      // NOUVEAU: Section pour l'affichage et la gestion des images
                      Container(
                        height: 180,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade400),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child:
                            allImages.isEmpty
                                ? const Center(
                                  child: Text('Aucune image sélectionnée.'),
                                )
                                : ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: allImages.length,
                                  itemBuilder: (context, index) {
                                    final item = allImages[index];
                                    return Padding(
                                      padding: const EdgeInsets.all(4.0),
                                      child: Stack(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            child:
                                                item
                                                        is String // Si c'est une URL existante
                                                    ? Image.network(
                                                      item,
                                                      width: 160,
                                                      height: 170,
                                                      fit: BoxFit.cover,
                                                      errorBuilder:
                                                          (
                                                            context,
                                                            error,
                                                            stackTrace,
                                                          ) => const Center(
                                                            child: Text(
                                                              'Erreur image',
                                                            ),
                                                          ),
                                                    )
                                                    : Image.file(
                                                      // Si c'est un nouveau fichier
                                                      item as File,
                                                      width: 160,
                                                      height: 170,
                                                      fit: BoxFit.cover,
                                                    ),
                                          ),
                                          Positioned(
                                            top: 0,
                                            right: 0,
                                            child: GestureDetector(
                                              onTap: () => _removeImage(item),
                                              // Supprime l'image
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: Colors.red.shade700,
                                                  shape: BoxShape.circle,
                                                ),
                                                padding: const EdgeInsets.all(
                                                  4,
                                                ),
                                                child: const Icon(
                                                  Icons.close,
                                                  color: Colors.white,
                                                  size: 18,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _pickImages,
                            icon: const Icon(Icons.add_photo_alternate),
                            label: const Text('Ajouter des photos'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // FIN NOUVEAU: Section pour l'image
                      TextFormField(
                        controller: _titreController,
                        decoration: InputDecoration(
                          labelText: 'Titre du Bien',
                          hintText: 'Ex: Appartement spacieux',
                          border: _inputBorder(Colors.grey.shade400),
                          enabledBorder: _inputBorder(Colors.grey.shade400),
                          focusedBorder: _inputBorder(const Color(0xFF4A00E0)),
                          prefixIcon: const Icon(
                            Icons.title,
                            color: Colors.grey,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez entrer un titre';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _adresseController,
                        decoration: InputDecoration(
                          labelText: 'Adresse Complète',
                          hintText: 'Ex: 123 Rue de la Paix, Paris',
                          border: _inputBorder(Colors.grey.shade400),
                          enabledBorder: _inputBorder(Colors.grey.shade400),
                          focusedBorder: _inputBorder(const Color(0xFF4A00E0)),
                          prefixIcon: const Icon(
                            Icons.location_on,
                            color: Colors.grey,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez entrer une adresse';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      // NOUVEAU: Bouton pour modifier la position sur la carte
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 20.0),
                        decoration: BoxDecoration(
                          gradient:
                              bailleurGradient, // Utilise le dégradé du bailleur
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF4A00E0).withOpacity(0.4),
                              blurRadius: 10,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: _pickLocationOnMap,
                          icon: const Icon(
                            Icons.map,
                            size: 28,
                            color: Colors.white,
                          ),
                          label: Text(
                            _latitude != null && _longitude != null
                                ? 'Position: ${_latitude!.toStringAsFixed(3)}, ${_longitude!.toStringAsFixed(3)}'
                                : 'Modifier la position sur la carte',
                            style: const TextStyle(
                              fontSize: 16,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            shadowColor: Colors.transparent,
                            minimumSize: const Size(double.infinity, 50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(
                        height: 20,
                      ), // Espacement après le bouton de carte

                      TextFormField(
                        controller: _loyerController,
                        decoration: InputDecoration(
                          labelText: 'Loyer Mensuel (Fcfa)',
                          hintText: 'Ex: 500000',
                          border: _inputBorder(Colors.grey.shade400),
                          enabledBorder: _inputBorder(Colors.grey.shade400),
                          focusedBorder: _inputBorder(const Color(0xFF4A00E0)),
                          prefixIcon: const Icon(
                            Icons.payments,
                            color: Colors.grey,
                          ),
                        ),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez entrer le loyer mensuel';
                          }
                          if (double.tryParse(value) == null) {
                            return 'Veuillez entrer un nombre valide';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _descriptionController,
                        decoration: InputDecoration(
                          labelText: 'Description',
                          hintText: 'Décrivez votre bien...',
                          alignLabelWithHint: true,
                          border: _inputBorder(Colors.grey.shade400),
                          enabledBorder: _inputBorder(Colors.grey.shade400),
                          focusedBorder: _inputBorder(const Color(0xFF4A00E0)),
                          prefixIcon: const Icon(
                            Icons.description,
                            color: Colors.grey,
                          ),
                        ),
                        maxLines: 4,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez entrer une description';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _nombreChambresController,
                        decoration: InputDecoration(
                          labelText: 'Nombre de Chambres',
                          hintText: 'Ex: 3',
                          border: _inputBorder(Colors.grey.shade400),
                          enabledBorder: _inputBorder(Colors.grey.shade400),
                          focusedBorder: _inputBorder(const Color(0xFF4A00E0)),
                          prefixIcon: const Icon(Icons.bed, color: Colors.grey),
                        ),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez entrer le nombre de chambres';
                          }
                          if (int.tryParse(value) == null) {
                            return 'Veuillez entrer un nombre entier valide';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _nombreSallesBainController,
                        decoration: InputDecoration(
                          labelText: 'Nombre de Salles de Bain',
                          hintText: 'Ex: 2',
                          border: _inputBorder(Colors.grey.shade400),
                          enabledBorder: _inputBorder(Colors.grey.shade400),
                          focusedBorder: _inputBorder(const Color(0xFF4A00E0)),
                          prefixIcon: const Icon(
                            Icons.bathtub,
                            color: Colors.grey,
                          ),
                        ),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez entrer le nombre de salles de bain';
                          }
                          if (int.tryParse(value) == null) {
                            return 'Veuillez entrer un nombre entier valide';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      SwitchListTile(
                        title: const Text(
                          'Meublé',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        value: _meuble,
                        onChanged: (bool value) {
                          setState(() {
                            _meuble = value;
                          });
                        },
                        activeColor: const Color(0xFF4A00E0),
                        inactiveThumbColor: Colors.grey,
                        inactiveTrackColor: Colors.grey.shade300,
                        contentPadding: EdgeInsets.zero,
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _moisAvanceController,
                        decoration: InputDecoration(
                          labelText: 'Mois d\'Avance',
                          hintText: 'Ex: 1 (mois)',
                          border: _inputBorder(Colors.grey.shade400),
                          enabledBorder: _inputBorder(Colors.grey.shade400),
                          focusedBorder: _inputBorder(const Color(0xFF4A00E0)),
                          prefixIcon: const Icon(
                            Icons.calendar_month,
                            color: Colors.grey,
                          ),
                        ),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez entrer le nombre de mois d\'avance';
                          }
                          if (double.tryParse(value) == null) {
                            return 'Veuillez entrer un nombre valide';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _cautionController,
                        decoration: InputDecoration(
                          labelText: 'Caution (Fcfa)',
                          hintText: 'Ex: 1000000',
                          border: _inputBorder(Colors.grey.shade400),
                          enabledBorder: _inputBorder(Colors.grey.shade400),
                          focusedBorder: _inputBorder(const Color(0xFF4A00E0)),
                          prefixIcon: const Icon(
                            Icons.security,
                            color: Colors.grey,
                          ),
                        ),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez entrer le montant de la caution';
                          }
                          if (double.tryParse(value) == null) {
                            return 'Veuillez entrer un nombre valide';
                          }
                          return null;
                        },
                      ),
                      // L'URL de l'image n'est plus un champ texte modifiable directement
                      const SizedBox(height: 20),
                      DropdownButtonFormField<String>(
                        value: _selectedType,
                        decoration: InputDecoration(
                          labelText: 'Type de Bien',
                          border: _inputBorder(Colors.grey.shade400),
                          enabledBorder: _inputBorder(Colors.grey.shade400),
                          focusedBorder: _inputBorder(const Color(0xFF4A00E0)),
                          prefixIcon: const Icon(
                            Icons.category,
                            color: Colors.grey,
                          ),
                        ),
                        items:
                            AppConstants.propertyTypes.map((type) {
                              return DropdownMenuItem(
                                value: type,
                                child: Text(type),
                              );
                            }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedType = value;
                          });
                        },
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez sélectionner un type de bien';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      DropdownButtonFormField<String>(
                        value: _selectedStatut,
                        decoration: InputDecoration(
                          labelText: 'Statut du Bien',
                          border: _inputBorder(Colors.grey.shade400),
                          enabledBorder: _inputBorder(Colors.grey.shade400),
                          focusedBorder: _inputBorder(const Color(0xFF4A00E0)),
                          prefixIcon: const Icon(
                            Icons.info,
                            color: Colors.grey,
                          ),
                        ),
                        items:
                            AppConstants.propertyStatuses.map((statut) {
                              return DropdownMenuItem(
                                value: statut,
                                child: Text(statut),
                              );
                            }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedStatut = value;
                          });
                        },
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez sélectionner un statut';
                          }
                          return null;
                        },
                      ),
                      // NOUVEAU: Affichage du statut "Certifié" en lecture seule
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Icon(
                            _isCertified
                                ? Icons.verified
                                : Icons.verified_user_outlined,
                            color:
                                _isCertified
                                    ? Colors.blue.shade700
                                    : Colors.grey,
                            size: 24,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _isCertified
                                ? 'Propriété Certifiée'
                                : 'Non Certifiée',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color:
                                  _isCertified
                                      ? Colors.blue.shade700
                                      : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 30),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: bailleurGradient,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF4A00E0).withOpacity(0.4),
                              blurRadius: 10,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: _updateProperty,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            elevation: 0,
                          ),
                          child: const Text(
                            'Mettre à Jour le Bien',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
    );
  }
}
