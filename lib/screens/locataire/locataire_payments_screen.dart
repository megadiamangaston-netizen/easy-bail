import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class LocatairePaymentsScreen extends StatefulWidget {
  const LocatairePaymentsScreen({super.key});

  @override
  State<LocatairePaymentsScreen> createState() => _LocatairePaymentsScreenState();
}

class _LocatairePaymentsScreenState extends State<LocatairePaymentsScreen> {
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  String _selectedMonth = '';
  String _selectedYear = '';
  final List<String> _months = [
    'Tous',
    'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
    'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
  ];
  List<String> _years = ['Tous'];
  String _searchQuery = '';
  bool _isPaymentProcessing = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = 'Tous';

    for (int i = 0; i <= 5; i++) {
      _years.add((now.year - i).toString());
    }
    _selectedYear = 'Tous';
  }

  Stream<QuerySnapshot> _getPaymentsStream() {
    Query paymentsQuery = FirebaseFirestore.instance
        .collection('paiements')
        .where('locataireUid', isEqualTo: _currentUser!.uid);

    if (_selectedMonth.isNotEmpty && _selectedMonth != 'Tous') {
      paymentsQuery = paymentsQuery.where('mois', isEqualTo: _selectedMonth);
    }
    if (_selectedYear.isNotEmpty && _selectedYear != 'Tous') {
      paymentsQuery = paymentsQuery.where('annee', isEqualTo: int.parse(_selectedYear));
    }

    return paymentsQuery.snapshots();
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUser == null) {
      return Center(
        child: Text(
          'Veuillez vous connecter pour voir vos paiements.',
          style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Section de recherche et de filtres
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: TextField(
                    decoration: InputDecoration(
                      labelText: 'Rechercher un paiement...',
                      labelStyle: GoogleFonts.poppins(color: Colors.grey[600]),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.grey[200],
                      prefixIcon: const Icon(Icons.search, color: Color(0xFF0078FD)),
                    ),
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value.toLowerCase();
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _selectedMonth,
                          decoration: InputDecoration(
                            labelText: 'Mois',
                            labelStyle: GoogleFonts.poppins(fontSize: 14),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            prefixIcon: const Icon(Icons.calendar_today, size: 20, color: Color(0xFF0078FD)),
                          ),
                          items: _months.map((month) => DropdownMenuItem(
                            value: month,
                            child: Text(month, style: GoogleFonts.poppins(fontSize: 14)),
                          )).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedMonth = value!;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 8), // Réduction de l'espacement
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _selectedYear,
                          decoration: InputDecoration(
                            labelText: 'Année',
                            labelStyle: GoogleFonts.poppins(fontSize: 14),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            prefixIcon: const Icon(Icons.calendar_month, size: 20, color: Color(0xFF0078FD)),
                          ),
                          items: _years.map((year) => DropdownMenuItem(
                            value: year,
                            child: Text(year, style: GoogleFonts.poppins(fontSize: 14)),
                          )).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedYear = value!;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Liste des paiements
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _getPaymentsStream(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: Text('Erreur : ${snapshot.error}', style: GoogleFonts.poppins()));
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Text(
                    'Aucun paiement pour cette période.',
                    style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey),
                  ),
                );
              }

              final paiements = snapshot.data!.docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>?;
                if (data == null) {
                  return false;
                }
                final bienAdresse = data['adresseBien'] ?? '';
                final bailleurName = data['bailleurNom'] ?? '';
                final matchesSearchQuery = bienAdresse.toLowerCase().contains(_searchQuery) ||
                    bailleurName.toLowerCase().contains(_searchQuery);
                return matchesSearchQuery;
              }).toList();

              if (paiements.isEmpty) {
                return Center(
                  child: Text(
                    'Aucun paiement ne correspond à votre recherche.',
                    style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey),
                  ),
                );
              }

              return ListView.builder(
                itemCount: paiements.length,
                itemBuilder: (context, index) {
                  final data = paiements[index].data() as Map<String, dynamic>;
                  final montant = data['montant'] ?? 0;
                  final statut = data['statut'] ?? 'En attente';
                  final bienAdresse = data['adresseBien'] ?? 'Adresse inconnue';
                  final datePaiement = (data['datePaiement'] as Timestamp?)?.toDate();

                  return AnimatedPaymentCard(
                    index: index,
                    child: Card(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      elevation: 6,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: InkWell(
                        onTap: () {
                          // Action au clic sur la carte, si nécessaire
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: statut.toLowerCase() == 'payé' ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  statut.toLowerCase() == 'payé' ? Icons.check_circle_outline : Icons.pending_actions,
                                  size: 30,
                                  color: statut.toLowerCase() == 'payé' ? Colors.green : Colors.red,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      bienAdresse,
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    if (datePaiement != null)
                                      Text(
                                        'Date de paiement : ${DateFormat('dd/MM/yyyy à HH:mm').format(datePaiement)}',
                                        style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
                                      ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Statut : $statut',
                                      style: GoogleFonts.poppins(
                                        color: statut.toLowerCase() == 'payé'
                                            ? Colors.green.shade600
                                            : Colors.red.shade600,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Montant: ${NumberFormat.currency(locale: 'fr_FR', symbol: 'FCFA', decimalDigits: 0).format(montant)}',
                                      style: GoogleFonts.poppins(
                                        color: statut.toLowerCase() == 'payé' ? Colors.green : Colors.black,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Align(
                                alignment: Alignment.center,
                                child: ElevatedButton(
                                  onPressed: _isPaymentProcessing || statut.toLowerCase() == 'payé'
                                      ? null
                                      : () {
                                    setState(() {
                                      _isPaymentProcessing = true;
                                    });
                                    // TODO: Logique de paiement ici
                                    Future.delayed(const Duration(seconds: 2), () {
                                      if (mounted) {
                                        setState(() {
                                          _isPaymentProcessing = false;
                                        });
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Simuler le paiement pour ce mois')),
                                        );
                                      }
                                    });
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: statut.toLowerCase() == 'payé' ? Colors.grey : Colors.blue.shade600,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  ),
                                  child: _isPaymentProcessing
                                      ? const SizedBox(
                                    height: 16,
                                    width: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                      : Text(
                                    statut.toLowerCase() == 'payé' ? 'Payé' : 'Payer',
                                    style: GoogleFonts.poppins(fontSize: 14),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class AnimatedPaymentCard extends StatefulWidget {
  final Widget child;
  final int index;
  const AnimatedPaymentCard({super.key, required this.child, required this.index});

  @override
  _AnimatedPaymentCardState createState() => _AnimatedPaymentCardState();
}

class _AnimatedPaymentCardState extends State<AnimatedPaymentCard> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacity;
  late Animation<Offset> _position;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );

    _position = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );

    Future.delayed(Duration(milliseconds: widget.index * 100), () {
      if (mounted) {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _position,
        child: widget.child,
      ),
    );
  }
}
