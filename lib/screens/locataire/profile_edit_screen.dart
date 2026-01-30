import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';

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
  String? _statutMatrimonialValue; // Utilisation d'une chaîne nullable pour le statut matrimonial
  final _adresseDomicileController = TextEditingController();
  final _telephoneController = TextEditingController();

  final User? _user = FirebaseAuth.instance.currentUser;
  bool _isLoading = false;

  // Liste de suggestions pour le statut matrimonial
  final List<String> _statutMatrimonialOptions = [
    'Célibataire',
    'Marié(e)',
    'Divorcé(e)',
    'Veuf(ve)',
    'Séparé(e)'
  ];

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
    _adresseDomicileController.dispose();
    _telephoneController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserData() async {
    if (_user != null) {
      setState(() {
        _isLoading = true;
      });
      try {
        final userDoc = await FirebaseFirestore.instance
            .collection('utilisateurs')
            .doc(_user!.uid)
            .get();

        if (userDoc.exists) {
          final data = userDoc.data()!;
          _nomController.text = data['nom'] ?? '';
          _prenomController.text = data['prenom'] ?? '';
          _cniController.text = data['cni'] ?? '';
          _dateNaissanceController.text = data['dateNaissance'] ?? '';
          _lieuNaissanceController.text = data['lieuNaissance'] ?? '';
          _nationaliteController.text = data['nationalite'] ?? '';
          _statutMatrimonialValue = data['statutMatrimonial'];
          _adresseDomicileController.text = data['adresseDomicile'] ?? '';
          _telephoneController.text = data['telephone'] ?? '';
        } else {
          if (_user!.displayName != null) {
            final names = _user!.displayName!.split(' ');
            if (names.isNotEmpty) _nomController.text = names.first;
            if (names.length > 1) _prenomController.text = names.sublist(1).join(' ');
          }
          _telephoneController.text = _user!.phoneNumber ?? '';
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

          await FirebaseFirestore.instance
              .collection('utilisateurs')
              .doc(_user!.uid)
              .set({
            'nom': _nomController.text,
            'prenom': _prenomController.text,
            'cni': _cniController.text,
            'dateNaissance': _dateNaissanceController.text,
            'lieuNaissance': _lieuNaissanceController.text,
            'nationalite': _nationaliteController.text,
            'statutMatrimonial': _statutMatrimonialValue,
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

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _dateNaissanceController.text = "${picked.day}/${picked.month}/${picked.year}";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Modifier le profil',
          style: GoogleFonts.poppins(color: theme.colorScheme.onPrimary, fontWeight: FontWeight.w600),
        ),
        backgroundColor: theme.primaryColor,
        iconTheme: IconThemeData(color: theme.colorScheme.onPrimary),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: theme.primaryColor))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _buildTextField(
                controller: _nomController,
                labelText: 'Nom de famille',
                icon: Icons.person,
                theme: theme,
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre nom' : null,
              ),
              _buildTextField(
                controller: _prenomController,
                labelText: 'Prénom(s)',
                icon: Icons.person_outline,
                theme: theme,
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre prénom' : null,
              ),
              _buildTextField(
                controller: _cniController,
                labelText: 'Numéro CNI',
                icon: Icons.badge,
                theme: theme,
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre numéro CNI' : null,
              ),
              // Champ de date de naissance avec sélecteur de calendrier
              _buildDateTextField(
                controller: _dateNaissanceController,
                labelText: 'Date de naissance',
                icon: Icons.calendar_today,
                theme: theme,
                onTap: () => _selectDate(context),
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre date de naissance' : null,
              ),
              _buildTextField(
                controller: _lieuNaissanceController,
                labelText: 'Lieu de naissance',
                icon: Icons.location_city,
                theme: theme,
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre lieu de naissance' : null,
              ),
              _buildTextField(
                controller: _nationaliteController,
                labelText: 'Nationalité',
                icon: Icons.flag,
                theme: theme,
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre nationalité' : null,
              ),
              // Champ du statut matrimonial avec liste déroulante
              _buildDropdownField(
                labelText: 'Statut matrimonial',
                icon: Icons.favorite_border,
                theme: theme,
                value: _statutMatrimonialValue,
                items: _statutMatrimonialOptions,
                onChanged: (String? newValue) {
                  setState(() {
                    _statutMatrimonialValue = newValue;
                  });
                },
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez sélectionner votre statut matrimonial' : null,
              ),
              // Champ d'adresse avec autocomplétion
              _buildAddressTextField(
                controller: _adresseDomicileController,
                labelText: 'Adresse de domicile',
                icon: Icons.home,
                theme: theme,
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre adresse de domicile' : null,
              ),
              _buildTextField(
                controller: _telephoneController,
                labelText: 'Numéro de téléphone',
                icon: Icons.phone,
                keyboardType: TextInputType.phone,
                theme: theme,
                validator: (value) => (value == null || value.isEmpty) ? 'Veuillez entrer votre numéro de téléphone' : null,
              ),
              const SizedBox(height: 30),
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: _isLoading ? 50 : double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _updateProfile,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 5,
                  ),
                  child: _isLoading
                      ? CircularProgressIndicator(color: theme.colorScheme.onPrimary)
                      : Text(
                    'Enregistrer',
                    style: GoogleFonts.poppins(
                      color: theme.colorScheme.onPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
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

  // Fonction utilitaire pour la décoration des champs de texte standards
  Widget _buildTextField({
    required TextEditingController controller,
    required String labelText,
    required IconData icon,
    required ThemeData theme,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: labelText,
          labelStyle: GoogleFonts.poppins(color: theme.colorScheme.onSurface.withOpacity(0.7)),
          prefixIcon: Icon(icon, color: theme.primaryColor),
          filled: true,
          fillColor: theme.colorScheme.onSurface.withOpacity(0.05),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15.0),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15.0),
            borderSide: BorderSide(color: theme.primaryColor, width: 2),
          ),
        ),
        validator: validator,
        style: GoogleFonts.poppins(color: theme.colorScheme.onSurface),
      ),
    );
  }

  // Fonction utilitaire pour le champ de texte avec sélecteur de date
  Widget _buildDateTextField({
    required TextEditingController controller,
    required String labelText,
    required IconData icon,
    required ThemeData theme,
    required VoidCallback onTap,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: TextFormField(
        controller: controller,
        readOnly: true, // Empêche la saisie manuelle
        onTap: onTap,
        decoration: InputDecoration(
          labelText: labelText,
          labelStyle: GoogleFonts.poppins(color: theme.colorScheme.onSurface.withOpacity(0.7)),
          prefixIcon: Icon(icon, color: theme.primaryColor),
          filled: true,
          fillColor: theme.colorScheme.onSurface.withOpacity(0.05),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15.0),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15.0),
            borderSide: BorderSide(color: theme.primaryColor, width: 2),
          ),
        ),
        validator: validator,
        style: GoogleFonts.poppins(color: theme.colorScheme.onSurface),
      ),
    );
  }

  // Fonction utilitaire pour le champ de liste déroulante
  Widget _buildDropdownField({
    required String labelText,
    required IconData icon,
    required ThemeData theme,
    required String? value,
    required List<String> items,
    required void Function(String?) onChanged,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(
          labelText: labelText,
          labelStyle: GoogleFonts.poppins(color: theme.colorScheme.onSurface.withOpacity(0.7)),
          prefixIcon: Icon(icon, color: theme.primaryColor),
          filled: true,
          fillColor: theme.colorScheme.onSurface.withOpacity(0.05),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15.0),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15.0),
            borderSide: BorderSide(color: theme.primaryColor, width: 2),
          ),
        ),
        items: items.map<DropdownMenuItem<String>>((String item) {
          return DropdownMenuItem<String>(
            value: item,
            child: Text(item, style: GoogleFonts.poppins(color: theme.colorScheme.onSurface)),
          );
        }).toList(),
        onChanged: onChanged,
        validator: validator,
      ),
    );
  }

  // Fonction utilitaire pour le champ de texte avec autocomplétion (simulation)
  Widget _buildAddressTextField({
    required TextEditingController controller,
    required String labelText,
    required IconData icon,
    required ThemeData theme,
    String? Function(String?)? validator,
  }) {
    // Simulation des suggestions. Dans une application réelle,
    // vous utiliseriez une API comme Google Maps Places.
    final List<String> mockSuggestions = [
      '123, Rue des Écoles, Yaoundé',
      'Avenue de la Concorde, Douala',
      'Rue 234, Bafoussam',
      'Rue 78, Garoua'
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: Autocomplete<String>(
        optionsBuilder: (TextEditingValue textEditingValue) {
          if (textEditingValue.text.isEmpty) {
            return const Iterable<String>.empty();
          }
          return mockSuggestions.where((String option) {
            return option.contains(textEditingValue.text);
          });
        },
        onSelected: (String selection) {
          controller.text = selection;
        },
        fieldViewBuilder: (BuildContext context, TextEditingController textEditingController, FocusNode focusNode, VoidCallback onFieldSubmitted) {
          controller = textEditingController; // Assurez-vous que le contrôleur est mis à jour
          return TextFormField(
            controller: textEditingController,
            focusNode: focusNode,
            decoration: InputDecoration(
              labelText: labelText,
              labelStyle: GoogleFonts.poppins(color: theme.colorScheme.onSurface.withOpacity(0.7)),
              prefixIcon: Icon(icon, color: theme.primaryColor),
              filled: true,
              fillColor: theme.colorScheme.onSurface.withOpacity(0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15.0),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15.0),
                borderSide: BorderSide(color: theme.primaryColor, width: 2),
              ),
            ),
            validator: validator,
            style: GoogleFonts.poppins(color: theme.colorScheme.onSurface),
          );
        },
      ),
    );
  }
}
