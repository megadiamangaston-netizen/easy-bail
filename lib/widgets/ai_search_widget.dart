import 'package:flutter/material.dart';
import 'package:e_bail_intelligent/services/ai_property_search_service.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/models/result_wrapper.dart';
import 'package:google_fonts/google_fonts.dart';

class AISearchWidget extends StatefulWidget {
  final Function(List<Propriete>) onSearchResults;
  final VoidCallback? onClearResults;

  const AISearchWidget({
    super.key,
    required this.onSearchResults,
    this.onClearResults,
  });

  @override
  State<AISearchWidget> createState() => _AISearchWidgetState();
}

class _AISearchWidgetState extends State<AISearchWidget>
    with TickerProviderStateMixin {
  final _searchController = TextEditingController();
  final _aiService = AIPropertySearchService();
  final _focusNode = FocusNode();

  bool _isSearching = false;
  bool _showSuggestions = false;
  List<String> _suggestions = [];
  List<String> _searchHistory = [];
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _focusNode.addListener(() {
      if (_focusNode.hasFocus) {
        _showSuggestionsPanel();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _showSuggestionsPanel() async {
    setState(() {
      _showSuggestions = true;
    });
    _animationController.forward();

    if (_searchController.text.isNotEmpty) {
      final suggestions = await _aiService.getSearchSuggestions(
        _searchController.text,
      );
      setState(() {
        _suggestions = suggestions;
      });
    } else {
      setState(() {
        _suggestions = _getDefaultSuggestions();
      });
    }
  }

  void _hideSuggestionsPanel() {
    _animationController.reverse().then((_) {
      setState(() {
        _showSuggestions = false;
      });
    });
  }

  List<String> _getDefaultSuggestions() {
    return [
      'Appartement 2 chambres à Yaoundé',
      'Studio meublé moins de 100000 FCFA',
      'Maison à Douala',
      'Chambre étudiant Bastos',
      'Bureau à louer',
      'Logement entre 50000 et 150000 FCFA',
      'Villa 4 chambres',
      'Appartement meublé Bonanjo',
    ];
  }

  Future<void> _performSearch(String query) async {
    if (query.trim().isEmpty) return;

    setState(() {
      _isSearching = true;
    });

    _hideSuggestionsPanel();
    _focusNode.unfocus();

    try {
      final searchResult = await _aiService.intelligentSearch(query);

      // Ajouter à l'historique
      if (!_searchHistory.contains(query)) {
        _searchHistory.insert(0, query);
        if (_searchHistory.length > 10) {
          _searchHistory.removeLast();
        }
      }

      if (searchResult.isSuccess) {
        final results = searchResult.data!;
        widget.onSearchResults(results);

        // Afficher un message informatif
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                results.isEmpty
                    ? 'Aucun résultat trouvé pour "$query"'
                    : '${results.length} résultat(s) trouvé(s) pour "$query"',
              ),
              backgroundColor: results.isEmpty ? Colors.orange : Colors.green,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
        }
      } else {
        // Gérer l'erreur
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                searchResult.errorMessage ?? 'Erreur lors de la recherche',
              ),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la recherche: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  void _clearSearch() {
    _searchController.clear();
    widget.onClearResults?.call();
    _hideSuggestionsPanel();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Barre de recherche principale
        Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: Colors.blue.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: TextField(
            controller: _searchController,
            focusNode: _focusNode,
            decoration: InputDecoration(
              hintText: 'Décrivez le logement que vous cherchez...',
              hintStyle: GoogleFonts.poppins(
                color: Colors.grey[500],
                fontSize: 14,
              ),
              prefixIcon: Container(
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.smart_toy,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear, color: Colors.grey),
                      onPressed: _clearSearch,
                    ),
                  if (_isSearching)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else
                    IconButton(
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.search,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      onPressed: () => _performSearch(_searchController.text),
                    ),
                ],
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide(color: Colors.grey[300]!),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(
                  color: Color(0xFF2196F3),
                  width: 2,
                ),
              ),
            ),
            style: GoogleFonts.poppins(fontSize: 14),
            textInputAction: TextInputAction.search,
            onSubmitted: _performSearch,
            onChanged: (value) async {
              if (value.isNotEmpty && _showSuggestions) {
                final suggestions = await _aiService.getSearchSuggestions(
                  value,
                );
                setState(() {
                  _suggestions = suggestions;
                });
              }
            },
          ),
        ),

        // Panel de suggestions avec animation
        if (_showSuggestions)
          FadeTransition(
            opacity: _fadeAnimation,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_searchHistory.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.history,
                            size: 18,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Recherches récentes',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...(_searchHistory
                        .take(3)
                        .map(
                          (history) => _buildSuggestionItem(
                            history,
                            Icons.history,
                            isHistory: true,
                          ),
                        )),
                    const Divider(height: 1),
                  ],

                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.lightbulb_outline,
                          size: 18,
                          color: Colors.amber,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Suggestions',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),

                  ..._suggestions
                      .take(5)
                      .map(
                        (suggestion) =>
                            _buildSuggestionItem(suggestion, Icons.search),
                      ),

                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSuggestionItem(
    String text,
    IconData icon, {
    bool isHistory = false,
  }) {
    return InkWell(
      onTap: () {
        _searchController.text = text;
        _performSearch(text);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: isHistory ? Colors.grey[400] : Colors.blue[300],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: isHistory ? Colors.grey[600] : Colors.black87,
                ),
              ),
            ),
            if (isHistory)
              Icon(Icons.north_west, size: 14, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }
}
