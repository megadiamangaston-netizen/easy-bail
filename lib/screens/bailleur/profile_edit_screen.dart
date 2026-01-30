// lib/screens/bailleur/profile_edit_screen.dart

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();

  // Contrôleurs pour les champs du formulaire
  final _nomController = TextEditingController();
  final _prenomController = TextEditingController();
  final _cniController = TextEditingController();
  final _dateNaissanceController = TextEditingController();
  final _lieuNaissanceController = TextEditingController();
  final _nationaliteController = TextEditingController();
  final _statutMatrimonialController = TextEditingController();
  final _adresseDomicileController = TextEditingController();
  final _telephoneController = TextEditingController();
  final _emailController = TextEditingController();

  final User? _user = FirebaseAuth.instance.currentUser;
  bool _isLoading = false;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  @override
  void dispose() {
    _nomController.dispose();
    _prenomController.dispose();
    _cniController.dispose();
    _dateNaissanceController.dispose();
    _lieuNaissanceController.dispose();
    _nationaliteController.dispose();
    _statutMatrimonialController.dispose();
    _adresseDomicileController.dispose();
    _telephoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserData() async {
    if (_user != null) {
      setState(() {
        _isLoading = true;
      });
      try {
        final userDoc = await _firestore.collection('utilisateurs').doc(_user!.uid).get();

        if (userDoc.exists) {
          final data = userDoc.data()!;
          _nomController.text = data['nom'] ?? '';
          _prenomController.text = data['prenom'] ?? '';
          _cniController.text = data['cni'] ?? '';
          _dateNaissanceController.text = data['dateNaissance'] ?? '';
          _lieuNaissanceController.text = data['lieuNaissance'] ?? '';
          _nationaliteController.text = data['nationalite'] ?? '';
          _statutMatrimonialController.text = data['statutMatrimonial'] ?? '';
          _adresseDomicileController.text = data['adresseDomicile'] ?? '';
          _telephoneController.text = data['telephone'] ?? '';
          _emailController.text = data['email'] ?? '';
        } else {
          if (_user!.displayName != null) {
            final names = _user!.displayName!.split(' ');
            if (names.isNotEmpty) _nomController.text = names.first;
            if (names.length > 1) _prenomController.text = names.sublist(1).join(' ');
          }
          _telephoneController.text = _user!.phoneNumber ?? '';
          _emailController.text = _user!.email ?? '';
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erreur lors du chargement des données: $e')),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  Future<void> _updateProfile() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        if (_user != null) {
          await _user!.updateDisplayName('${_nomController.text} ${_prenomController.text}');

          await _firestore.collection('utilisateurs').doc(_user!.uid).set({
            'nom': _nomController.text,
            'prenom': _prenomController.text,
            'cni': _cniController.text,
            'dateNaissance': _dateNaissanceController.text,
            'lieuNaissance': _lieuNaissanceController.text,
            'nationalite': _nationaliteController.text,
            'statutMatrimonial': _statutMatrimonialController.text,
            'adresseDomicile': _adresseDomicileController.text,
            'telephone': _telephoneController.text,
          }, SetOptions(merge: true));
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profil mis à jour avec succès')),
          );
        }
      } on FirebaseAuthException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erreur de mise à jour: ${e.message}')),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    final Color primaryColor = isDarkMode ? const Color(0xFFBB86FC) : const Color(0xFF6200EE);
    final Color onPrimaryColor = isDarkMode ? Colors.black : Colors.white;
    final Color surfaceColor = isDarkMode ? const Color(0xFF121212) : const Color(0xFFF0F0F0);
    final Color onSurfaceColor = isDarkMode ? Colors.white : Colors.black;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Modifier le profil',
          style: GoogleFonts.poppins(color: onPrimaryColor, fontWeight: FontWeight.w600),
        ),
        backgroundColor: primaryColor,
        iconTheme: IconThemeData(color: onPrimaryColor),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: primaryColor))
          : Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _nomController,
                decoration: _inputDecoration('Nom de famille', primaryColor, surfaceColor, onSurfaceColor),
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre nom' : null,
                style: GoogleFonts.poppins(color: onSurfaceColor),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _prenomController,
                decoration: _inputDecoration('Prénom(s)', primaryColor, surfaceColor, onSurfaceColor),
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre prénom' : null,
                style: GoogleFonts.poppins(color: onSurfaceColor),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _cniController,
                decoration: _inputDecoration('Numéro CNI', primaryColor, surfaceColor, onSurfaceColor),
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre numéro CNI' : null,
                style: GoogleFonts.poppins(color: onSurfaceColor),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _dateNaissanceController,
                decoration: _inputDecoration('Date de naissance', primaryColor, surfaceColor, onSurfaceColor),
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre date de naissance' : null,
                style: GoogleFonts.poppins(color: onSurfaceColor),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _lieuNaissanceController,
                decoration: _inputDecoration('Lieu de naissance', primaryColor, surfaceColor, onSurfaceColor),
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre lieu de naissance' : null,
                style: GoogleFonts.poppins(color: onSurfaceColor),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nationaliteController,
                decoration: _inputDecoration('Nationalité', primaryColor, surfaceColor, onSurfaceColor),
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre nationalité' : null,
                style: GoogleFonts.poppins(color: onSurfaceColor),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _statutMatrimonialController,
                decoration: _inputDecoration('Statut matrimonial', primaryColor, surfaceColor, onSurfaceColor),
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre statut matrimonial' : null,
                style: GoogleFonts.poppins(color: onSurfaceColor),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _adresseDomicileController,
                decoration: _inputDecoration('Adresse de domicile', primaryColor, surfaceColor, onSurfaceColor),
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre adresse de domicile' : null,
                style: GoogleFonts.poppins(color: onSurfaceColor),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _telephoneController,
                keyboardType: TextInputType.phone,
                decoration: _inputDecoration('Numéro de téléphone', primaryColor, surfaceColor, onSurfaceColor),
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre numéro de téléphone' : null,
                style: GoogleFonts.poppins(color: onSurfaceColor),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _emailController,
                decoration: _inputDecoration('Adresse e-mail', primaryColor, surfaceColor, onSurfaceColor),
                readOnly: true, // L'e-mail n'est généralement pas modifiable ici
                style: GoogleFonts.poppins(color: onSurfaceColor.withOpacity(0.6)),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _updateProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  'Enregistrer',
                  style: GoogleFonts.poppins(
                      color: onPrimaryColor,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String labelText, Color primaryColor, Color surfaceColor, Color onSurfaceColor) {
    return InputDecoration(
      labelText: labelText,
      labelStyle: GoogleFonts.poppins(color: onSurfaceColor),
      border: const OutlineInputBorder(),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: primaryColor),
      ),
    );
  }
}
