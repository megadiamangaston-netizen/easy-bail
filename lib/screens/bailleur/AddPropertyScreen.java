import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:e_bail_intelligent/models/bien_immobilier.dart';

class AddPropertyScreen extends StatefulWidget {
  const AddPropertyScreen({Key? key}) : super(key: key);

  @override
  State<AddPropertyScreen> createState() => _AddPropertyScreenState();
}

class _AddPropertyScreenState extends State<AddPropertyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _picker = ImagePicker();

  String _adresse = '';
  String _ville = '';
  String _codePostal = '';
  String _typeDeBien = 'Appartement';
  double _loyerMensuel = 0.0;
  String? _description;
  bool _isLoading = false;

  final List<String> _typesDeBien = ['Appartement', 'Maison', 'Bureau', 'Local Commercial'];

  List<XFile> _images = [];

  Future<void> _pickImages() async {
    try {
      final pickedFiles = await _picker.pickMultiImage(imageQuality: 75);
      if (pickedFiles.isNotEmpty) {
        setState(() {
          _images = pickedFiles;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erreur lors de la sélection d'image : $e")),
      );
    }
  }

  Future<List<String>> _uploadImages(String propertyId) async {
    List<String> downloadUrls = [];

    for (var image in _images) {
      final ref = FirebaseStorage.instance
          .ref()
          .child('biens/$propertyId/${DateTime.now().millisecondsSinceEpoch}_${image.name}');

      final uploadTask = await ref.putFile(File(image.path));
      final url = await uploadTask.ref.getDownloadURL();
      downloadUrls.add(url);
    }

    return downloadUrls;
  }

  void _addProperty() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    setState(() => _isLoading = true);

    final user = _auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erreur: Utilisateur non connecté.')),
      );
      setState(() => _isLoading = false);
      return;
    }

    try {
      final docRef = _firestore.collection('biens_immobiliers').doc();
      List<String> uploadedImageUrls = [];

      if (_images.isNotEmpty) {
        uploadedImageUrls = await _uploadImages(docRef.id);
      }

      final newProperty = BienImmobilier(
        id: docRef.id,
        bailleurUid: user.uid,
        adresse: _adresse,
        ville: _ville,
        codePostal: _codePostal,
        typeDeBien: _typeDeBien,
        loyerMensuel: _loyerMensuel,
        description: _description,
        photosUrls: uploadedImageUrls,
        locataireUid: null,
        createdAt: Timestamp.now(),
      );

      await docRef.set(newProperty.toFirestore());

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bien immobilier ajouté avec succès !')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Erreur lors de l'ajout du bien : $e")),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajouter un Bien Immobilier'),
        backgroundColor: Colors.blueAccent,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    // Champs de formulaire
                    TextFormField(
                      decoration: const InputDecoration(labelText: 'Adresse'),
                      textCapitalization: TextCapitalization.words,
                      validator: (value) => value == null || value.isEmpty ? 'Veuillez entrer une adresse.' : null,
                      onSaved: (value) => _adresse = value!,
                    ),
                    TextFormField(
                      decoration: const InputDecoration(labelText: 'Ville'),
                      textCapitalization: TextCapitalization.words,
                      validator: (value) => value == null || value.isEmpty ? 'Veuillez entrer une ville.' : null,
                      onSaved: (value) => _ville = value!,
                    ),
                    TextFormField(
                      decoration: const InputDecoration(labelText: 'Code Postal'),
                      keyboardType: TextInputType.number,
                      validator: (value) => value == null || value.isEmpty ? 'Veuillez entrer un code postal.' : null,
                      onSaved: (value) => _codePostal = value!,
                    ),
                    DropdownButtonFormField<String>(
                      value: _typeDeBien,
                      decoration: const InputDecoration(labelText: 'Type de Bien'),
                      items: _typesDeBien.map((type) => DropdownMenuItem(value: type, child: Text(type))).toList(),
                      onChanged: (value) => setState(() => _typeDeBien = value!),
                      validator: (value) => value == null ? 'Veuillez sélectionner un type de bien.' : null,
                    ),
                    TextFormField(
                      decoration: const InputDecoration(labelText: 'Loyer Mensuel (€)'),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        final montant = double.tryParse(value ?? '');
                        return (montant == null || montant <= 0) ? 'Veuillez entrer un montant valide.' : null;
                      },
                      onSaved: (value) => _loyerMensuel = double.parse(value!),
                    ),
                    TextFormField(
                      decoration: const InputDecoration(labelText: 'Description (Optionnel)'),
                      maxLines: 3,
                      keyboardType: TextInputType.multiline,
                      onSaved: (value) => _description = value,
                    ),

                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _pickImages,
                      icon: const Icon(Icons.photo_library),
                      label: const Text("Sélectionner des Photos"),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey),
                    ),
                    if (_images.isNotEmpty)
                      Wrap(
                        spacing: 10,
                        children: _images
                            .map((img) => Image.file(
                                  File(img.path),
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                ))
                            .toList(),
                      ),

                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _addProperty,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                        textStyle: const TextStyle(fontSize: 18),
                      ),
                      child: const Text('Ajouter le Bien'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
