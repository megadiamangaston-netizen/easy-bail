// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:geocoding/geocoding.dart';

import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/screens/bailleur/map_picker_screen.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AddPropertyScreen extends StatefulWidget {
  const AddPropertyScreen({super.key});

  @override
  State<AddPropertyScreen> createState() => _AddPropertyScreenState();
}

class _AddPropertyScreenState extends State<AddPropertyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  final List<File> _imageFiles = [];
  final _picker = ImagePicker();

  final String googleMapsApiKey = dotenv.env['GOOGLE_MAPS_API_KEY'] ?? '';

  String _titre = '';
  String _description = '';
  String _type = 'Appartement';
  String _adresse = '';
  double _loyer = 0.0;
  int _nombreChambres = 1;
  int _nombreSallesBain = 1;
  bool _meuble = false;
  double _moisAvance = 0.0;
  double _caution = 0.0;

  double? _latitude;
  double? _longitude;

  bool _isLoading = false;

  final List<String> _typesDeBien = [
    'Appartement',
    'Maison',
    'Bureau',
    'Chambre',
    'Studio',
    'Local Commercial',
  ];

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  // Sélectionner une location sur la carte
  Future<void> _selectLocation() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => MapPickerScreen(
          googleMapsApiKey: googleMapsApiKey,
          initialLatitude: _latitude,
          initialLongitude: _longitude,
          isPickingMode: true,
        ),
      ),
    );

    if (result != null) {
      setState(() {
        _latitude = result.latitude;
        _longitude = result.longitude;
      });

      // Récupérer l'adresse à partir des coordonnées
      try {
        List<Placemark> placemarks = await placemarkFromCoordinates(
          _latitude!,
          _longitude!,
        );
        if (placemarks.isNotEmpty) {
          final placemark = placemarks.first;
          final address =
              '${placemark.street}, ${placemark.locality}, ${placemark.country}';
          setState(() {
            _adresse = address;
          });
        }
      } catch (e) {
        print('Erreur lors de la récupération de l\'adresse: $e');
      }
    }
  }

  // Affiche un menu pour choisir la source média (photo, vidéo, galerie)
  Future<void> _showMediaSourceSelection() async {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext bc) {
        return SafeArea(
          child: Wrap(
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('Prendre une photo'),
                onTap: () {
                  Navigator.of(context).pop();
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Sélectionner des photos'),
                onTap: () {
                  Navigator.of(context).pop();
                  _pickMultiImages();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // Sélectionner une seule image
  Future<void> _pickImage(ImageSource source) async {
    try {
      final pickedFile = await _picker.pickImage(source: source);
      if (pickedFile != null) {
        setState(() {
          _imageFiles.clear(); // Efface les photos existantes
          _imageFiles.add(File(pickedFile.path));
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erreur lors de la sélection d'image : $e")),
      );
    }
  }

  // Sélectionner plusieurs images
  Future<void> _pickMultiImages() async {
    try {
      final pickedFiles = await _picker.pickMultiImage(imageQuality: 75);
      if (pickedFiles.isNotEmpty) {
        setState(() {
          _imageFiles.clear(); // Efface les photos existantes
          _imageFiles.addAll(pickedFiles.map((xFile) => File(xFile.path)));
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erreur lors de la sélection d'images : $e")),
      );
    }
  }

  // Compresser une image
  Future<File> _compressImage(File file) async {
    final dir = await getTemporaryDirectory();
    final targetPath = path.join(
      dir.path,
      'compressed_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );

    final result = await FlutterImageCompress.compressAndGetFile(
      file.path,
      targetPath,
      quality: 70,
      minWidth: 600,
      minHeight: 800,
    );

    if (result != null) {
      return File(result.path);
    } else {
      return file;
    }
  }

  // Uploader vers Cloudinary
  Future<String> _uploadToCloudinary(File imageFile) async {
    final cloudName = dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '';
    final uploadPreset = dotenv.env['CLOUDINARY_UPLOAD_PRESET'] ?? '';

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = uploadPreset;

    try {
      // Add the file to the request as a multipart file.
      request.files.add(
        await http.MultipartFile.fromPath(
          'file',
          imageFile.path,
        ),
      );

      // Send the request and get the response stream.
      final response = await request.send();
      final resBody = await response.stream.bytesToString();

      // Check for a successful status code (200 OK).
      if (response.statusCode == 200) {
        final data = json.decode(resBody);
        // The secure_url is the final URL of the uploaded image.
        return data['secure_url'] as String;
      } else {
        // Throw a detailed exception if the upload was not successful.
        throw Exception(
          'Cloudinary upload failed: ${response.statusCode} - $resBody',
        );
      }
    } catch (e) {
      // Catch any exceptions that might occur during the process,
      // such as network errors or file access issues.
      throw Exception('Failed to upload to Cloudinary: $e');
    }
  }

  // Ajouter la propriété
  Future<void> _addProperty() async {
    if (!_formKey.currentState!.validate()) return;

    // Vérifier qu'au moins une image ou une vidéo est sélectionnée
    if (_imageFiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Veuillez sélectionner au moins une image pour le bien.',
          ),
        ),
      );
      return;
    }

    // Vérifier qu'une adresse est sélectionnée
    if (_adresse.isEmpty || _latitude == null || _longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez sélectionner une adresse sur la carte.'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      List<String> imageUrls = [];

      // Uploader les images
      for (final imageFile in _imageFiles) {
        final compressed = await _compressImage(imageFile);
        final url = await _uploadToCloudinary(compressed);
        imageUrls.add(url);
      }

      // Créer la propriété
      final propriete = Propriete(
        id: '', // Sera généré par Firestore
        titre: _titre,
        description: _description,
        imageUrls: imageUrls,
        type: _type,
        adresse: _adresse,
        loyer: _loyer,
        bailleurUid: _auth.currentUser!.uid,
        locataireUid: null,
        statut: 'disponible',
        nombreChambres: _nombreChambres,
        nombreSallesBain: _nombreSallesBain,
        meuble: _meuble,
        moisAvance: _moisAvance,
        caution: _caution,
        demandesLocatairesUid: [],
        latitude: _latitude!,
        longitude: _longitude!,
        isCertified: false,
      );

      // Sauvegarder dans Firestore
      await _firestore
          .collection('biens_immobiliers')
          .add(propriete.toFirestore());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bien immobilier ajouté avec succès !')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors de l\'ajout du bien: $e')),
        );
      }
      print('Erreur détaillée: $e');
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

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Ajouter un Bien',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        flexibleSpace: Container(
          decoration: const BoxDecoration(gradient: bailleurGradient),
        ),
        actions: [
          // Bouton pour effacer les données sauvegardées
          IconButton(
            icon: const Icon(Icons.clear_all, color: Colors.white),
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder:
                    (context) => AlertDialog(
                  title: const Text('Effacer les données'),
                  content: const Text(
                    'Voulez-vous effacer toutes les données saisies ?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Annuler'),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Effacer'),
                    ),
                  ],
                ),
              );

              if (confirmed == true) {
                setState(() {
                  _titre = '';
                  _description = '';
                  _type = 'Appartement';
                  _adresse = '';
                  _loyer = 0.0;
                  _nombreChambres = 1;
                  _nombreSallesBain = 1;
                  _meuble = false;
                  _moisAvance = 0.0;
                  _caution = 0.0;
                  _latitude = null;
                  _longitude = null;
                  _imageFiles.clear();
                });

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Données effacées')),
                  );
                }
              }
            },
            tooltip: 'Effacer les données',
          ),
        ],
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
              // Section images
              Container(
                height: 180,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade400),
                  borderRadius: BorderRadius.circular(10),
                ),
                child:
                _imageFiles.isEmpty
                    ? const Center(
                  child: Text('Aucune image sélectionnée.'),
                )
                    : ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _imageFiles.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Stack(
                        children: [
                          Image.file(
                            _imageFiles[index],
                            width: 160,
                            height: 160,
                            fit: BoxFit.cover,
                          ),
                          Positioned(
                            top: 0,
                            right: 0,
                            child: IconButton(
                              icon: const Icon(
                                Icons.close,
                                color: Colors.white,
                              ),
                              onPressed: () {
                                setState(() {
                                  _imageFiles.removeAt(index);
                                });
                              },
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
                    onPressed: _showMediaSourceSelection,
                    icon: const Icon(Icons.add_photo_alternate),
                    label: const Text('Ajouter des photos'),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Titre
              TextFormField(
                controller: TextEditingController(text: _titre),
                decoration: const InputDecoration(
                  labelText: 'Titre de l\'annonce',
                  prefixIcon: Icon(Icons.title),
                ),
                validator:
                    (v) =>
                v!.isEmpty ? 'Veuillez entrer un titre.' : null,
                onSaved: (v) => _titre = v!,
                onChanged: (v) {
                  _titre = v;
                },
              ),
              const SizedBox(height: 20),

              // Adresse (lecture seule, sélectionnée sur la carte)
              TextFormField(
                controller: TextEditingController(text: _adresse),
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: 'Adresse complète',
                  prefixIcon: Icon(Icons.location_on),
                  suffixIcon: Icon(Icons.location_searching),
                ),
                validator:
                    (v) =>
                v!.isEmpty
                    ? 'Veuillez sélectionner une adresse sur la carte.'
                    : null,
                onSaved: (v) => _adresse = v!,
                onTap: _selectLocation,
              ),
              const SizedBox(height: 20),

              // Type de bien
              DropdownButtonFormField<String>(
                value: _type,
                decoration: const InputDecoration(
                  labelText: 'Type de Bien',
                  prefixIcon: Icon(Icons.home_work),
                ),
                items:
                _typesDeBien
                    .map(
                      (type) => DropdownMenuItem(
                    value: type,
                    child: Text(type),
                  ),
                )
                    .toList(),
                onChanged: (v) {
                  setState(() => _type = v!);
                },
              ),
              const SizedBox(height: 20),

              // Nombre de chambres
              TextFormField(
                controller: TextEditingController(
                  text: _nombreChambres.toString(),
                ),
                decoration: const InputDecoration(
                  labelText: 'Nombre de chambres',
                  prefixIcon: Icon(Icons.bed),
                ),
                keyboardType: TextInputType.number,
                validator:
                    (v) =>
                (int.tryParse(v!) == null || int.parse(v) < 0)
                    ? 'Nombre invalide.'
                    : null,
                onSaved: (v) => _nombreChambres = int.parse(v!),
                onChanged: (v) {
                  _nombreChambres = int.tryParse(v) ?? 1;
                },
              ),
              const SizedBox(height: 20),

              // Nombre de salles de bain
              TextFormField(
                controller: TextEditingController(
                  text: _nombreSallesBain.toString(),
                ),
                decoration: const InputDecoration(
                  labelText: 'Nombre de salles de bain',
                  prefixIcon: Icon(Icons.bathtub),
                ),
                keyboardType: TextInputType.number,
                validator:
                    (v) =>
                (int.tryParse(v!) == null || int.parse(v) < 0)
                    ? 'Nombre invalide.'
                    : null,
                onSaved: (v) => _nombreSallesBain = int.parse(v!),
                onChanged: (v) {
                  _nombreSallesBain = int.tryParse(v) ?? 1;
                },
              ),
              const SizedBox(height: 20),

              // Loyer
              TextFormField(
                controller: TextEditingController(
                  text: _loyer.toString(),
                ),
                decoration: const InputDecoration(
                  labelText: 'Loyer Mensuel (Fcfa)',
                  prefixIcon: Icon(Icons.payments),
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v!.isEmpty) return 'Veuillez entrer le loyer.';
                  if (double.tryParse(v) == null)
                    return 'Montant invalide.';
                  if (double.parse(v) <= 0)
                    return 'Le loyer doit être positif.';
                  return null;
                },
                onSaved: (v) => _loyer = double.parse(v!),
                onChanged: (v) {
                  _loyer = double.tryParse(v) ?? 0.0;
                },
              ),
              const SizedBox(height: 20),

              // Description
              TextFormField(
                controller: TextEditingController(text: _description),
                decoration: const InputDecoration(
                  labelText: 'Description',
                  prefixIcon: Icon(Icons.description),
                ),
                maxLines: 4,
                validator:
                    (v) =>
                v!.isEmpty
                    ? 'Veuillez entrer une description.'
                    : null,
                onSaved: (v) => _description = v!,
                onChanged: (v) {
                  _description = v;
                },
              ),
              const SizedBox(height: 20),

              // Meublé
              SwitchListTile(
                title: const Text('Meublé'),
                value: _meuble,
                onChanged: (value) {
                  setState(() => _meuble = value);
                },
              ),
              const SizedBox(height: 20),

              // Mois d'avance
              TextFormField(
                controller: TextEditingController(
                  text: _moisAvance.toString(),
                ),
                decoration: const InputDecoration(
                  labelText: 'Mois d\'avance',
                  prefixIcon: Icon(Icons.schedule),
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v!.isEmpty)
                    return 'Veuillez entrer le nombre de mois d\'avance.';
                  if (double.tryParse(v) == null)
                    return 'Nombre invalide.';
                  if (double.parse(v) < 0)
                    return 'Le nombre de mois doit être positif.';
                  return null;
                },
                onSaved: (v) => _moisAvance = double.parse(v!),
                onChanged: (v) {
                  _moisAvance = double.tryParse(v) ?? 0.0;
                },
              ),
              const SizedBox(height: 20),

              // Caution
              TextFormField(
                controller: TextEditingController(
                  text: _caution.toString(),
                ),
                decoration: const InputDecoration(
                  labelText: 'Caution (Fcfa)',
                  prefixIcon: Icon(Icons.security),
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v!.isEmpty) return 'Veuillez entrer la caution.';
                  if (double.tryParse(v) == null)
                    return 'Montant invalide.';
                  if (double.parse(v) < 0)
                    return 'La caution doit être positive.';
                  return null;
                },
                onSaved: (v) => _caution = double.parse(v!),
                onChanged: (v) {
                  _caution = double.tryParse(v) ?? 0.0;
                },
              ),
              const SizedBox(height: 30),

              // Bouton d'ajout
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _addProperty,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Ajouter le Bien',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
