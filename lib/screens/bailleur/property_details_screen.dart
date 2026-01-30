// lib/screens/bailleur/property_details_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/screens/bailleur/add_tenant_dialog.dart';
import 'package:e_bail_intelligent/screens/bailleur/edit_property_screen.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:open_filex/open_filex.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:e_bail_intelligent/providers/optimized_theme_provider.dart';

class PropertyDetailsScreen extends StatefulWidget {
  final Propriete bien;
  final String bienId;

  const PropertyDetailsScreen({
    super.key,
    required this.bien,
    required this.bienId,
  });

  @override
  State<PropertyDetailsScreen> createState() => _PropertyDetailsScreenState();
}

class _PropertyDetailsScreenState extends State<PropertyDetailsScreen> {
  Map<String, dynamic>? locataireData;
  Map<String, dynamic>? dernierPaiement;
  bool _isPaiementEnRetard = false;
  final PageController _pageController = PageController();
  bool _isGeneratingContract = false;
  bool _isLoadingContract = false;

  @override
  void initState() {
    super.initState();
    initializeDateFormatting('fr', null);
    if (widget.bien.statut == 'occupé' || widget.bien.statut == 'occupe') {
      _loadTenantData();
      _loadPaymentData();
    }
  }

  // Charge les données du locataire depuis Firestore
  Future<void> _loadTenantData() async {
    if (widget.bien.locataireUid != null) {
      try {
        final doc =
            await FirebaseFirestore.instance
                .collection('utilisateurs')
                .doc(widget.bien.locataireUid)
                .get();
        if (doc.exists) {
          if (mounted) {
            setState(() {
              locataireData = doc.data();
            });
          }
        }
      } catch (e) {
        print('Erreur lors du chargement des données locataire: $e');
      }
    }
  }

  // Charge le dernier paiement du locataire
  Future<void> _loadPaymentData() async {
    try {
      final paymentsQuery =
          await FirebaseFirestore.instance
              .collection('paiements')
              .where('bailId', isEqualTo: 'bail_${widget.bienId}')
              .where('locataireUid', isEqualTo: widget.bien.locataireUid)
              .orderBy('datePaiement', descending: true)
              .limit(1)
              .get();

      if (paymentsQuery.docs.isNotEmpty) {
        if (mounted) {
          setState(() {
            dernierPaiement = paymentsQuery.docs.first.data();
            _checkPaymentStatus();
          });
        }
      }
    } catch (e) {
      print('Erreur lors du chargement des paiements: $e');
    }
  }

  // Vérifie si le paiement est en retard
  void _checkPaymentStatus() {
    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month, 1);
    bool isPaidForCurrentMonth = false;

    if (dernierPaiement != null) {
      final datePaiement =
          (dernierPaiement!['datePaiement'] as Timestamp).toDate();
      if (datePaiement.year == now.year && datePaiement.month == now.month) {
        isPaidForCurrentMonth = true;
      }
    }

    if (mounted) {
      setState(() {
        _isPaiementEnRetard = !isPaidForCurrentMonth;
      });
    }
  }

  // Gère la suppression du bien immobilier
  Future<void> _deleteProperty(BuildContext context) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Confirmer la suppression'),
            content: Text(
              'Êtes-vous sûr de vouloir supprimer le bien au ${widget.bien.adresse} ? Cette action est irréversible.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Annuler'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text(
                  'Supprimer',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
    );

    if (confirm == true) {
      try {
        await FirebaseFirestore.instance
            .collection('biens_immobiliers')
            .doc(widget.bienId)
            .delete();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bien immobilier supprimé avec succès !'),
          ),
        );
        Navigator.of(context).pop();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors de la suppression du bien: $e')),
        );
      }
    }
  }

  // Affiche les détails du locataire dans une boîte de dialogue
  Future<void> _showLeaseDetails() async {
    final locataireUid = widget.bien.locataireUid;
    if (locataireUid == null || locataireUid.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucun locataire associé à ce bien.')),
      );
      return;
    }

    try {
      final userDoc =
          await FirebaseFirestore.instance
              .collection('utilisateurs')
              .doc(locataireUid)
              .get();

      if (!userDoc.exists) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Informations du locataire introuvables.'),
          ),
        );
        return;
      }

      locataireData = userDoc.data();

      if (!mounted) return;

      showDialog(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Informations du Locataire'),
              content:
                  locataireData == null
                      ? const Text('Pas d\'informations disponibles.')
                      : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nom : ${locataireData!['displayName'] ?? 'Non renseigné'}',
                          ),
                          Text(
                            'Email : ${locataireData!['email'] ?? 'Non renseigné'}',
                          ),
                          Text(
                            'Téléphone : ${locataireData!['telephone'] ?? 'Non renseigné'}',
                          ),
                        ],
                      ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Fermer'),
                ),
              ],
            ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la récupération du locataire : $e'),
        ),
      );
    }
  }

  // Gère l'appel téléphonique
  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Impossible de passer l\'appel à $phoneNumber')),
      );
    }
  }

  // Consulte un contrat PDF
  Future<void> _consultContract() async {
    final contractUrl = widget.bien.contractUrl;
    if (contractUrl != null && contractUrl.isNotEmpty) {
      if (mounted) {
        setState(() {
          _isLoadingContract = true;
        });
      }
      try {
        final uri = Uri.parse(contractUrl);
        final response = await http.get(uri);

        print('Tentative de téléchargement du contrat. URL : $uri');
        print('Code de statut de la réponse HTTP : ${response.statusCode}');

        if (response.statusCode == 200) {
          final filename = contractUrl.split('/').last;
          final directory = await getTemporaryDirectory();
          final filePath = '${directory.path}/$filename';
          final file = File(filePath);
          await file.writeAsBytes(response.bodyBytes);

          final result = await OpenFilex.open(filePath);
          if (result.type != ResultType.done) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Impossible d\'ouvrir le fichier. Erreur : ${result.message}',
                ),
              ),
            );
          }
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Échec du téléchargement du contrat. Code de statut: ${response.statusCode}.',
              ),
            ),
          );
        }
      } catch (e) {
        if (!mounted) return;
        print('Erreur lors de l\'ouverture du contrat: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors de l\'ouverture du contrat: $e')),
        );
      } finally {
        if (!mounted) return;
        setState(() {
          _isLoadingContract = false;
        });
      }
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aucun contrat n\'a encore été généré pour ce bien.'),
        ),
      );
    }
  }

  // Résilie un contrat de location
  Future<void> _terminateContract() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Confirmer la résiliation du contrat'),
            content: Text(
              'Êtes-vous sûr de vouloir résilier le contrat pour le bien au ${widget.bien.adresse} ? '
              'Cette action retirera le locataire de ce logement et est irréversible.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Annuler'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text(
                  'Résilier',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
    );

    if (confirm == true) {
      try {
        await FirebaseFirestore.instance
            .collection('biens_immobiliers')
            .doc(widget.bienId)
            .update({
              'locataireUid': FieldValue.delete(),
              'statut': 'disponible',
              'contractUrl': FieldValue.delete(),
            });
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Contrat résilié et logement rendu disponible avec succès !',
            ),
          ),
        );
        Navigator.of(context).pop();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la résiliation du contrat: $e'),
          ),
        );
      }
    }
  }

  // Télécharge un PDF sur Supabase
  Future<String?> _uploadToSupabase(File pdfFile) async {
    try {
      final supabase = Supabase.instance.client;
      final fileName = 'contrat_${widget.bienId}.pdf';
      final bucket = 'contrats';
      await supabase.storage
          .from(bucket)
          .upload(
            fileName,
            pdfFile,
            fileOptions: const FileOptions(cacheControl: '3600', upsert: true),
          );
      final publicUrl = supabase.storage.from(bucket).getPublicUrl(fileName);
      return publicUrl;
    } catch (e) {
      print("Erreur lors de l'upload sur Supabase : $e");
      return null;
    }
  }

  // Crée et télécharge le contrat
  Future<void> _createAndUploadContract(
    String locataireUid,
    Map<String, dynamic> userData,
  ) async {
    if (mounted) {
      setState(() {
        _isGeneratingContract = true;
      });
    }

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        throw Exception("Utilisateur non authentifié.");
      }
      final bailleurDoc =
          await FirebaseFirestore.instance
              .collection('utilisateurs')
              .doc(currentUser.uid)
              .get();
      final bailleurData = bailleurDoc.data();
      final bailleurNom = bailleurData?['displayName'] as String?;

      if (bailleurNom == null || bailleurNom.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Erreur: Veuillez compléter votre profil bailleur (Nom) avant de générer un contrat.',
              ),
            ),
          );
        }
        return;
      }

      final doc = pw.Document();
      final locataireNom = userData['displayName'] ?? 'Locataire Inconnu';
      final today = DateFormat('dd/MM/yyyy', 'fr').format(DateTime.now());

      // Contenu du PDF
      doc.addPage(
        pw.Page(
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: pw.Text(
                    'CONTRAT DE BAIL',
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 20),
                pw.Text(
                  'Entre les soussignés,',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  'Le Bailleur, d\'une part :',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Monsieur/Madame $bailleurNom, demeurant au ....................................................',
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  'Le Locataire, d\'autre part :',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Monsieur/Madame $locataireNom, demeurant au ....................................................',
                ),
                pw.SizedBox(height: 20),
                pw.Center(
                  child: pw.Text(
                    'IL A ÉTÉ ARRÊTÉ ET CONVENU CE QUI SUIT :',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  'DESIGNATION :',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Le bailleur loue par les présentes au preneur qui accepte un local dont la teneur suit :',
                ),
                pw.Text(
                  widget.bien.description,
                  style: pw.TextStyle(fontStyle: pw.FontStyle.italic),
                ),
                pw.Text('Situé à : ${widget.bien.adresse}'),
                pw.SizedBox(height: 10),
                pw.Text(
                  'DURÉE :',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Le présent bail est conclu pour une durée d\'un an et prend effet à compter du $today.',
                ),
                pw.Text(
                  'Et renouvelable par tacite reconduction sauf dénonciation expresse de l\'une des parties notifiée trois mois à l\'avance à son co-contractant.',
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  'CLAUSES ET CONDITIONS :',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Les parties s\'engagent à respecter les clauses suivantes :',
                ),
                pw.Text(
                  '1-USAGE :',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Le preneur ne pourra donner à l\'immeuble loué d\'autre usage que celui d\'habitation.',
                ),
                pw.Text(
                  '2-ETAT DES LIEUX :',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Le preneur occupera les lieux cédés dans l\'état où il se trouve au moment de l\'entrée en jouissance. Le bailleur ne pourra être responsable des dégâts causés directement par la pluie, la rouille, la foudre ou le vent aux meubles ou mobiliers se trouvant dans les lieux.',
                ),
                pw.Text(
                  '3-TRANSFORMATION :',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Le locataire n\'est autorisé à faire aucune transformation supplémentaire. Tout embellissement ou construction nouvelle appartiendront de plein droit au bailleur.',
                ),
                pw.Text(
                  'En fin de bail, le locataire est tenu à remettre les lieux dans l\'état ou il se trouvait au moment de l\'entrée en jouissance.',
                ),
                pw.Text(
                  '4- REGLEMENT URBAIN :',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Le preneur satisfera à toutes les prescriptions de police et d\'hygiène.',
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  '8- LOYER :',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Le présent bail est consenti et accepté moyennant un loyer mensuel de ${widget.bien.loyer.toStringAsFixed(2)} Fcfa.',
                ),
                pw.Text(
                  'Le loyer est payable annuellement et la seconde payée trimestriellement à l\'avance. C\'est à dire, au début de chaque trimestre, contre délivrance d\'un reçu à la deuxième année.',
                ),
                pw.SizedBox(height: 20),
                pw.Text('Fait à Yaoundé, le $today'),
                pw.SizedBox(height: 20),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      children: [
                        pw.Text('Le Bailleur'),
                        pw.SizedBox(height: 20),
                        pw.Text('____________________'),
                      ],
                    ),
                    pw.Column(
                      children: [
                        pw.Text('Le Locataire'),
                        pw.SizedBox(height: 20),
                        pw.Text('____________________'),
                      ],
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      );

      final output = await getTemporaryDirectory();
      final file = File('${output.path}/contrat_${widget.bienId}.pdf');
      await file.writeAsBytes(await doc.save());

      final downloadUrl = await _uploadToSupabase(file);
      if (downloadUrl == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Échec de l\'upload du contrat sur Supabase. Veuillez vérifier vos identifiants.',
              ),
            ),
          );
        }
        return;
      }
      print('URL du contrat généré et téléchargé sur Supabase : $downloadUrl');
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final bienRef = FirebaseFirestore.instance
            .collection('biens_immobiliers')
            .doc(widget.bienId);
        transaction.update(bienRef, {
          'locataireUid': locataireUid,
          'statut': 'occupé',
          'contractUrl': downloadUrl,
        });
        final demandesSnapshot =
            await FirebaseFirestore.instance
                .collection('demandes_logement')
                .where('bienImmobilierId', isEqualTo: widget.bienId)
                .get();
        for (var doc in demandesSnapshot.docs) {
          if (doc.data()['locataireUid'] == locataireUid) {
            transaction.update(doc.reference, {'statut': 'Acceptée'});
          } else {
            transaction.update(doc.reference, {'statut': 'Rejetée'});
          }
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Contrat généré et attribué avec succès !'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Erreur lors de la génération ou de l\'attribution du contrat: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGeneratingContract = false;
        });
      }
    }
  }

  // Section du statut de paiement
  Widget _buildPaymentStatusSection() {
    return _buildInfoCard('Statut des Paiements', [
      Row(
        children: [
          Icon(
            _isPaiementEnRetard ? Icons.warning : Icons.check_circle,
            color: _isPaiementEnRetard ? Colors.red : Colors.green,
          ),
          const SizedBox(width: 8),
          Text(
            _isPaiementEnRetard ? 'En retard' : 'À jour',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: _isPaiementEnRetard ? Colors.red : Colors.green,
            ),
          ),
        ],
      ),
    ]);
  }

  // Affiche un dialogue pour choisir un locataire et générer un contrat
  Future<void> _generateContract() async {
    final demandesSnapshot =
        await FirebaseFirestore.instance
            .collection('demandes_logement')
            .where('bienImmobilierId', isEqualTo: widget.bienId)
            .where('statut', isEqualTo: 'En attente')
            .get();
    if (demandesSnapshot.docs.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aucune demande de location en attente pour ce bien.'),
        ),
      );
      return;
    }
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erreur: Utilisateur non authentifié.')),
      );
      return;
    }
    final bailleurDoc =
        await FirebaseFirestore.instance
            .collection('utilisateurs')
            .doc(currentUser.uid)
            .get();
    final bailleurData = bailleurDoc.data();
    final bailleurNom = bailleurData?['displayName'] as String?;
    if (bailleurNom == null || bailleurNom.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Erreur: Veuillez compléter votre profil bailleur (Nom) avant de générer un contrat.',
          ),
        ),
      );
      return;
    }
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Sélectionner un locataire'),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: demandesSnapshot.docs.length,
                itemBuilder: (context, index) {
                  final demande = demandesSnapshot.docs[index].data();
                  final locataireUid = demande['locataireUid'] as String;
                  return FutureBuilder<DocumentSnapshot>(
                    future:
                        FirebaseFirestore.instance
                            .collection('utilisateurs')
                            .doc(locataireUid)
                            .get(),
                    builder: (context, userSnapshot) {
                      if (userSnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const ListTile(title: Text('Chargement...'));
                      }
                      if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
                        return ListTile(
                          title: const Text('Locataire introuvable'),
                          subtitle: Text('UID: $locataireUid'),
                        );
                      }
                      final userData =
                          userSnapshot.data?.data() as Map<String, dynamic>?;
                      final locataireName =
                          userData?['displayName'] ?? 'Locataire inconnu';
                      final locataireEmail = userData?['email'] ?? '';
                      final locatairePhone = userData?['telephone'] ?? '';
                      final bool infoIncomplete =
                          locataireName == 'Locataire inconnu' ||
                          locatairePhone.isEmpty;
                      return ListTile(
                        title: Text(locataireName),
                        subtitle: Text(locataireEmail),
                        trailing:
                            infoIncomplete
                                ? const Icon(
                                  Icons.warning,
                                  color: Colors.orange,
                                  size: 20,
                                )
                                : const Icon(
                                  Icons.check_circle,
                                  color: Colors.green,
                                  size: 20,
                                ),
                        onTap: () {
                          if (infoIncomplete) {
                            Navigator.of(context).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Informations du locataire insuffisantes. Impossible de générer le contrat.',
                                ),
                              ),
                            );
                          } else {
                            Navigator.of(context).pop();
                            _createAndUploadContract(locataireUid, userData!);
                          }
                        },
                      );
                    },
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Annuler'),
              ),
            ],
          ),
    );
  }

  // Gère la génération d'un contrat pour un locataire existant
  Future<void> _generateContractForCurrentTenant() async {
    final locataireUid = widget.bien.locataireUid;
    if (locataireUid == null || locataireUid.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucun locataire associé à ce bien.')),
      );
      return;
    }
    final userDoc =
        await FirebaseFirestore.instance
            .collection('utilisateurs')
            .doc(locataireUid)
            .get();
    if (!userDoc.exists) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Informations du locataire introuvables.'),
        ),
      );
      return;
    }
    final userData = userDoc.data() as Map<String, dynamic>;
    final locataireName = userData['displayName'] ?? 'Locataire inconnu';
    final locatairePhone = userData['telephone'] ?? '';
    if (locataireName == 'Locataire inconnu' || locatairePhone.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Informations du locataire insuffisantes. Impossible de générer le contrat.',
          ),
        ),
      );
      return;
    }
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Confirmer la génération du contrat'),
            content: Text(
              'Êtes-vous sûr de vouloir générer un nouveau contrat pour ${locataireName} ?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Annuler'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Confirmer'),
              ),
            ],
          ),
    );
    if (confirm == true) {
      _createAndUploadContract(locataireUid, userData);
    }
  }

  // Affiche l'historique des paiements dans une boîte de dialogue
  Future<void> _showPaymentHistoryDialog() async {
    final locataireUid = widget.bien.locataireUid;
    if (locataireUid == null || locataireUid.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucun locataire associé à ce bien.')),
      );
      return;
    }

    try {
      final paymentsQuery =
          await FirebaseFirestore.instance
              .collection('paiements')
              .where('bailId', isEqualTo: 'bail_${widget.bienId}')
              .where('locataireUid', isEqualTo: locataireUid)
              .orderBy('datePaiement', descending: true)
              .get();

      if (paymentsQuery.docs.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Aucun historique de paiement trouvé.')),
        );
        return;
      }

      final payments = paymentsQuery.docs.map((doc) => doc.data()).toList();
      if (!mounted) return;
      showDialog(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Historique des paiements'),
              content: SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: payments.length,
                  itemBuilder: (context, index) {
                    final payment = payments[index];
                    final date =
                        (payment['datePaiement'] as Timestamp).toDate();
                    final amount = payment['montant'] as num;
                    final dateFormatted = DateFormat(
                      'dd MMMM yyyy',
                      'fr',
                    ).format(date);
                    return ListTile(
                      title: Text('Montant: ${amount.toStringAsFixed(2)} Fcfa'),
                      subtitle: Text('Date: $dateFormatted'),
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Fermer'),
                ),
              ],
            ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors du chargement de l\'historique: $e'),
        ),
      );
    }
  }

  // Marque le paiement comme reçu
  Future<void> _markPaymentAsReceived() async {
    final locataireUid = widget.bien.locataireUid;
    if (locataireUid == null || locataireUid.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucun locataire associé à ce bien.')),
      );
      return;
    }

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Confirmer la réception du paiement'),
            content: const Text(
              'Êtes-vous sûr de vouloir marquer le paiement de ce mois comme reçu ?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Annuler'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Confirmer'),
              ),
            ],
          ),
    );

    if (confirm == true) {
      try {
        await FirebaseFirestore.instance.collection('paiements').add({
          'bailId': 'bail_${widget.bienId}',
          'bailleurUid': FirebaseAuth.instance.currentUser?.uid,
          'locataireUid': locataireUid,
          'montant': widget.bien.loyer,
          'datePaiement': FieldValue.serverTimestamp(),
          'moisConcerne': DateFormat('MM-yyyy').format(DateTime.now()),
        });
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Paiement enregistré avec succès !')),
        );
        _loadPaymentData(); // Recharge les données pour mettre à jour l'état
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de l\'enregistrement du paiement: $e'),
          ),
        );
      }
    }
  }

  // Carte d'information réutilisable
  Widget _buildInfoCard(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(height: 16, thickness: 1),
            ...children,
          ],
        ),
      ),
    );
  }

  // Bouton d'action réutilisable
  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    required Color color,
    bool isLoading = false,
  }) {
    return ElevatedButton.icon(
      onPressed: isLoading ? null : onPressed,
      icon:
          isLoading
              ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
              : Icon(icon),
      label: Text(label, style: GoogleFonts.poppins()),
      style: ElevatedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool occupied =
        widget.bien.statut == 'occupé' || widget.bien.statut == 'occupe';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Détails du bien',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        backgroundColor:
            Provider.of<OptimizedThemeProvider>(context).isDarkMode
                ? Colors.grey[850]
                : Colors.blue,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder:
                      (context) => EditPropertyScreen(
                        property: widget.bien,
                        propertyId: widget.bienId,
                      ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete, color: Colors.red),
            onPressed: () => _deleteProperty(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section des images
            if (widget.bien.imageUrls.isNotEmpty)
              Column(
                children: [
                  SizedBox(
                    height: 250,
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: widget.bien.imageUrls.length,
                      itemBuilder: (context, index) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.network(
                            widget.bien.imageUrls[index],
                            fit: BoxFit.cover,
                            width: double.infinity,
                            errorBuilder:
                                (context, error, stackTrace) =>
                                    const Icon(Icons.broken_image, size: 100),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  SmoothPageIndicator(
                    controller: _pageController,
                    count: widget.bien.imageUrls.length,
                    effect: const WormEffect(
                      dotHeight: 8,
                      dotWidth: 8,
                      type: WormType.thinUnderground,
                    ),
                  ),
                ],
              )
            else
              // Affiche une icône si aucune image n'est disponible
              Container(
                height: 250,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Icon(
                    Icons.photo_library,
                    size: 100,
                    color: Colors.grey[600],
                  ),
                ),
              ),
            const SizedBox(height: 24),

            // Section du statut de paiement (première pour les biens occupés)
            if (occupied) _buildPaymentStatusSection(),

            // Section des détails de la propriété
            _buildInfoCard('Détails de la propriété', [
              _buildDetailRow(
                'Adresse',
                widget.bien.adresse,
                Icons.location_on,
              ),
              _buildDetailRow(
                'Loyer mensuel',
                '${NumberFormat.currency(locale: 'fr_FR', symbol: 'Fcfa', decimalDigits: 2).format(widget.bien.loyer)}',
                Icons.monetization_on,
              ),
              _buildDetailRow(
                'Description',
                widget.bien.description,
                Icons.description,
              ),
              _buildDetailRow(
                'Nombre de chambres',
                '${widget.bien.nombreChambres} chambre(s)',
                Icons.room,
              ),
              _buildDetailRow(
                'Statut',
                widget.bien.statut,
                occupied ? Icons.person : Icons.house_siding,
              ),
            ]),
            // Section des informations du locataire (si occupé)
            if (occupied)
              _buildInfoCard('Informations du locataire', [
                _buildDetailRow(
                  'Nom du locataire',
                  locataireData?['displayName'] ?? 'Chargement...',
                  Icons.person,
                ),
                _buildDetailRow(
                  'Email',
                  locataireData?['email'] ?? 'Chargement...',
                  Icons.email,
                ),
                _buildDetailRow(
                  'Téléphone',
                  locataireData?['telephone'] ?? 'Chargement...',
                  Icons.phone,
                ),
              ]),

            const SizedBox(height: 16),
            // Section des boutons d'action
            _buildActionButtons(occupied),
          ],
        ),
      ),
    );
  }

  // Ligne de détail réutilisable
  Widget _buildDetailRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).primaryColor, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Section des boutons d'action
  Widget _buildActionButtons(bool occupied) {
    return _buildInfoCard('Actions', [
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          if (occupied) ...[
            _buildActionButton(
              label: 'Consulter le contrat',
              icon: Icons.assignment,
              onPressed: _consultContract,
              color: const Color(0xFF42A5F5), // Bleu
              isLoading: _isLoadingContract,
            ),
            _buildActionButton(
              label: 'Historique des paiements',
              icon: Icons.history,
              onPressed: _showPaymentHistoryDialog,
              color: const Color(0xFFAB47BC), // Violet
            ),
            _buildActionButton(
              label: 'Marquer le paiement reçu',
              icon: Icons.payment,
              onPressed: _markPaymentAsReceived,
              color: const Color(0xFF66BB6A), // Vert
            ),
            _buildActionButton(
              label: 'Résilier le contrat',
              icon: Icons.close,
              onPressed: _terminateContract,
              color: const Color(0xFFEF5350), // Rouge
            ),
            _buildActionButton(
              label: 'Générer un nouveau contrat',
              icon: Icons.description,
              onPressed: _generateContractForCurrentTenant,
              color: const Color(0xFFFFCA28), // Ambre
              isLoading: _isGeneratingContract,
            ),
          ] else ...[
            _buildActionButton(
              label: 'Ajouter un locataire',
              icon: Icons.person_add,
              onPressed: () {
                showDialog(
                  context: context,
                  builder:
                      (context) => AddTenantDialog(
                        propertyId: widget.bienId,
                        property: widget.bien,
                      ),
                );
              },
              color: const Color(0xFF42A5F5), // Bleu
            ),
            _buildActionButton(
              label: 'Générer un contrat',
              icon: Icons.description,
              onPressed: _generateContract,
              color: const Color(0xFF66BB6A), // Vert
              isLoading: _isGeneratingContract,
            ),
          ],
        ],
      ),
    ]);
  }
}
