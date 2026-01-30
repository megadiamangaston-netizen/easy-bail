import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:avatar_glow/avatar_glow.dart';
import 'package:animated_text_kit/animated_text_kit.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:e_bail_intelligent/services/firebase_ai_service.dart';
import 'package:e_bail_intelligent/models/propriete.dart';
import 'package:e_bail_intelligent/utils/app_logger.dart';
import 'ai_search_results_screen.dart';

/// Assistant IA Ornella - Interface révolutionnaire avec chat vocal
class IntegratedAIChatScreen extends StatefulWidget {
  final String userRole;
  final String assistanceType;

  const IntegratedAIChatScreen({
    super.key,
    required this.userRole,
    required this.assistanceType,
  });

  @override
  State<IntegratedAIChatScreen> createState() => _IntegratedAIChatScreenState();
}

class _IntegratedAIChatScreenState extends State<IntegratedAIChatScreen>
    with TickerProviderStateMixin {
  final TextEditingController _messageController = TextEditingController();
  final FirebaseAIService _aiService = FirebaseAIService();
  final FlutterTts _flutterTts = FlutterTts();
  final SpeechToText _speechToText = SpeechToText();
  final ScrollController _scrollController = ScrollController();

  List<OrnellaMessage> _messages = [];
  bool _isLoading = false;
  bool _isListening = false;
  bool _isSpeaking = false;
  bool _speechEnabled = false;
  String _selectedFilter = 'Tout';
  Set<String> _selectedFilters = {};
  String _userRole = '';
  String _assistanceType = '';

  late AnimationController _fadeController;
  late AnimationController _waveController;

  @override
  void initState() {
    super.initState();
    _userRole = widget.userRole;
    _assistanceType = widget.assistanceType;
    _setupAnimations();
    _initializeServices();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _fadeController.dispose();
    _waveController.dispose();
    _flutterTts.stop();
    super.dispose();
  }

  void _setupAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _waveController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
  }

  Future<void> _initializeServices() async {
    await _initializeTTS();
    await _initializeSpeech();
    _loadWelcomeMessage();
    _fadeController.forward();

    // Log de démarrage pour debug
    print('🚀 Easy bail initialisée avec succès');
    print('👤 Rôle utilisateur: $_userRole');
    print('🎤 TTS disponible: ${_flutterTts != null}');
    print('📱 STT disponible: ${_speechToText.isAvailable}');
  }

  Future<void> _initializeTTS() async {
    await _flutterTts.setLanguage('fr-FR');
    await _flutterTts.setSpeechRate(0.9);
    await _flutterTts.setVolume(0.8);
    _flutterTts.setStartHandler(() => setState(() => _isSpeaking = true));
    _flutterTts.setCompletionHandler(() => setState(() => _isSpeaking = false));
  }

  Future<void> _initializeSpeech() async {
    try {
      // Vérifier les permissions microphone
      final permissionStatus = await Permission.microphone.status;

      if (permissionStatus != PermissionStatus.granted) {
        final result = await Permission.microphone.request();
        if (result != PermissionStatus.granted) {
          print('❌ Permission microphone refusée');
          return;
        }
      }

      // Initialiser le service speech-to-text
      final available = await _speechToText.initialize(
        onError: (error) {
          print('❌ Erreur Speech-to-Text: ${error.errorMsg}');
          setState(() => _isListening = false);
        },
        onStatus: (status) {
          print('📱 Statut Speech-to-Text: $status');
          if (status == 'notListening' && _isListening) {
            setState(() => _isListening = false);
            _waveController.stop();
            _waveController.reset();
          }
        },
      );

      if (!available) {
        print('❌ mode vocal non disponible sur cet appareil');
      } else {
        print('✅ Speech-to-text initialisé avec succès');
      }
    } catch (e) {
      print('❌ Erreur initialisation microphone: $e');
    }
  }

  void _loadWelcomeMessage() {
    final welcomeText =
        _userRole == 'bailleur'
            ? " Bonjour ! Je suis easy bail, votre assistante IA immobilière.\n\n"
                "En tant que bailleur, je peux vous aider à :\n"
                "• Analyser le marché locatif\n"
                "• Estimer vos biens immobiliers\n"
                "• Optimiser vos annonces\n\n"
                "Comment puis-je vous aider ?"
            : "Salut ! Je suis Easy bail, votre assistante pour trouver le logement parfait !\n\n"
                "Je peux vous aider à :\n"
                "• Rechercher par ville (Yaoundé, Douala...)\n"
                "• Filtrer par nombre de chambres\n"
                "• Comparer les prix par quartier\n\n"
                "Que cherchez-vous ?";

    final welcomeMessage = OrnellaMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      content: welcomeText,
      isUser: false,
      timestamp: DateTime.now(),
      category: 'welcome',
      confidence: 1.0,
      /*suggestions:
          _userRole == 'bailleur'
              ? [
                "Estimer prix Bastos",
                "Analyser marché Yaoundé",
                "Conseils locataires",
              ]
              : [
                "Appartement 2 chambres Yaoundé",
                "Studio Douala",
                "Maison jardin",
              ],*/
    );

    setState(() => _messages.add(welcomeMessage));
    _speakMessage(welcomeText);
  }

  Future<void> _speakMessage(String text) async {
    if (_isSpeaking) {
      // Attendre un petit délai avant d'arrêter pour éviter les coupures brusques
      await Future.delayed(const Duration(milliseconds: 150));
      await _flutterTts.stop();
    }

    String cleanText =
        text
            .replaceAll(
              RegExp(r'[🏠🏡💼📊🎯✨💰🔍👋🌟🏘️👤💡📋💬⚠️🚀📈✅📱🏢💼]'),
              '',
            )
            .replaceAll(
              RegExp(r'\*\*([^*]+)\*\*'),
              r'\1',
            ) // Enlever markdown gras
            .replaceAll(RegExp(r'•\s*'), '') // Enlever puces
            .replaceAll(
              RegExp(r'\n+'),
              ' ',
            ) // Remplacer sauts de ligne par espaces
            .replaceAll(RegExp(r'\s+'), ' ') // Normaliser espaces multiples
            .trim();

    if (cleanText.isEmpty) return;

    setState(() => _isSpeaking = true);

    try {
      // Paramètres optimisés pour fluidité vocale
      await _flutterTts.setLanguage('fr-FR');
      await _flutterTts.setSpeechRate(
        0.6,
      ); // Vitesse optimisée (plus lent = plus fluide)
      await _flutterTts.setVolume(0.8); // Volume modéré
      await _flutterTts.setPitch(
        1.1,
      ); // Pitch légèrement élevé pour voix féminine

      // Paramètres avancés pour réduire les interruptions
      await _flutterTts.setQueueMode(
        1,
      ); // Mode queue pour éviter les chevauchements
      await _flutterTts.awaitSpeakCompletion(
        true,
      ); // Attendre la fin avant nouvelle synthèse

      // Diviser les longs textes en segments pour fluidité
      final sentences = _splitIntoSentences(cleanText);

      for (int i = 0; i < sentences.length; i++) {
        if (!_isSpeaking) break; // Vérifier si on doit s'arrêter

        await _flutterTts.speak(sentences[i]);

        // Petite pause entre phrases pour respirations naturelles
        if (i < sentences.length - 1) {
          await Future.delayed(const Duration(milliseconds: 200));
        }
      }
    } catch (e) {
      print('❌ Erreur TTS: $e');
    } finally {
      setState(() => _isSpeaking = false);
    }
  }

  /// Diviser le texte en phrases courtes pour fluidité vocale
  List<String> _splitIntoSentences(String text) {
    // Diviser par phrases courtes (max 100 caractères)
    final sentences = <String>[];
    final words = text.split(' ');
    String currentSentence = '';

    for (final word in words) {
      if (currentSentence.length + word.length + 1 > 100) {
        if (currentSentence.isNotEmpty) {
          sentences.add(currentSentence.trim());
          currentSentence = word;
        }
      } else {
        currentSentence += (currentSentence.isEmpty ? '' : ' ') + word;
      }
    }

    if (currentSentence.isNotEmpty) {
      sentences.add(currentSentence.trim());
    }

    return sentences.where((s) => s.isNotEmpty).toList();
  }

  void _startListening() async {
    if (!_speechToText.isAvailable) return;
    setState(() => _isListening = true);
    _waveController.repeat();
    HapticFeedback.lightImpact();

    await _speechToText.listen(
      onResult: (result) {
        setState(() => _messageController.text = result.recognizedWords);
      },
      listenFor: const Duration(seconds: 30),
      localeId: 'fr_FR',
    );
  }

  void _stopListening() async {
    if (!_isListening) return;

    try {
      await _speechToText.stop();
      setState(() => _isListening = false);
      _waveController.stop();
      _waveController.reset();
      print('🎤 Écoute arrêtée');

      if (_messageController.text.isNotEmpty) {
        _sendMessage(_messageController.text);
      }
    } catch (e) {
      print('❌ Erreur arrêt écoute: $e');
      setState(() => _isListening = false);
      _waveController.stop();
      _waveController.reset();
    }
  }

  Future<void> _sendMessage([String? prefilledMessage]) async {
    final message = prefilledMessage ?? _messageController.text.trim();
    if (message.isEmpty || _isLoading) return;

    if (_isSpeaking) await _flutterTts.stop();

    final userMessage = OrnellaMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      content: message,
      isUser: true,
      timestamp: DateTime.now(),
    );

    setState(() {
      _messages.add(userMessage);
      _isLoading = true;
    });

    _messageController.clear();
    _scrollToBottom();

    try {
      print('🚀 Envoi message: $message');
      final result = await _aiService.processQuery(
        query: message,
        userType: _userRole,
        context: {
          'sessionId': 'easy_bail_${DateTime.now().millisecondsSinceEpoch}',
          'timestamp': DateTime.now().toIso8601String(),
        },
        assistanceType: _assistanceType, // Correction critique: passer le type d'assistance
      );

      if (result.isSuccess && result.data != null) {
        final aiResponse = result.data!;

        print('✅ Réponse IA reçue: ${aiResponse.content.substring(0, 50)}...');

        final ornellaMessage = OrnellaMessage(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content: aiResponse.content,
          isUser: false,
          timestamp: DateTime.now(),
          category: aiResponse.category,
          confidence: aiResponse.confidence,
          suggestions: aiResponse.suggestedActions,
          properties: aiResponse.properties,
        );

        setState(() => _messages.add(ornellaMessage));
        _speakMessage(aiResponse.content);

        if (aiResponse.hasPropertyResults && aiResponse.properties != null) {
          Future.delayed(const Duration(seconds: 2), () {
            _navigateToProperties(aiResponse.properties!);
          });
        }
      } else {
        print(
          '❌ Erreur réponse IA: ${result.errorMessage ?? "Erreur inconnue"}',
        );
        final errorMessage = OrnellaMessage(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content:
              "Je rencontre une difficulté pour traiter votre demande. "
              "Pouvez-vous reformuler différemment ? 🤔",
          isUser: false,
          timestamp: DateTime.now(),
          category: 'error',
          confidence: 0.0,
          suggestions: [
            'Recherche logement Yaoundé',
            'Studio 2 chambres',
            'Appartement meublé',
          ],
        );

        setState(() => _messages.add(errorMessage));
        _speakMessage(errorMessage.content);
      }
    } catch (e) {
      print('❌ Erreur envoi message: $e');
      final errorMessage = OrnellaMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        content: 'Erreur technique lors de la recherche. Veuillez réessayer.',
        isUser: false,
        timestamp: DateTime.now(),
        category: 'error',
        confidence: 0.0,
      );

      setState(() => _messages.add(errorMessage));
      _speakMessage(errorMessage.content);
    } finally {
      setState(() => _isLoading = false);
      _scrollToBottom();
    }
  }

  void _navigateToProperties(List<Propriete> properties) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AISearchResultsScreen(
          properties: properties,
          searchQuery: "Résultats easy_bail IA",
          userRole: _userRole,
        ),
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _onFilterSelected(String filter) {
    setState(() {
      _selectedFilters.add(filter);
    });

    // Déclencher une recherche intelligente optimisée
    _performSmartSearch(filter);
  }

  Future<void> _performSmartSearch(String searchTerm) async {
    setState(() {
      _isLoading = true;
    });

    try {
      print('🔍 Recherche intelligente: $searchTerm');

      // Ajouter le message utilisateur
      final userMessage = OrnellaMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        content: searchTerm,
        isUser: true,
        timestamp: DateTime.now(),
        suggestions: [],
      );

      setState(() => _messages.add(userMessage));

      // Utiliser smartPropertySearch pour les recherches immobilières
      final result = await _aiService.smartSearch(query: searchTerm, limit: 20);

      if (result.isSuccess) {
        final response = result.data!;

        // Ajouter la réponse IA avec résultats optimisés
        final ornellaMessage = OrnellaMessage(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content: response.content,
          isUser: false,
          timestamp: DateTime.now(),
          category: response.category,
          suggestions: [],
          properties: response.properties,
        );

        setState(() => _messages.add(ornellaMessage));
        _speakMessage(response.content);

        print(
          '✅ Recherche réussie: ${response.properties.length} biens trouvés',
        );

        // Naviguer vers les résultats si disponibles
        if (response.hasPropertyResults && response.properties.isNotEmpty) {
          _navigateToPropertyResults(response.properties);
        }
      } else {
        final errorMessage = OrnellaMessage(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content:
              'Erreur lors de la recherche intelligente: ${result.errorMessage}',
          isUser: false,
          timestamp: DateTime.now(),
          suggestions: [],
        );
        setState(() => _messages.add(errorMessage));
        _speakMessage(errorMessage.content);
      }
    } catch (e) {
      print('❌ Erreur recherche intelligente: $e');
      final errorMessage = OrnellaMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        content: 'Erreur technique lors de la recherche. Veuillez réessayer.',
        isUser: false,
        timestamp: DateTime.now(),
        suggestions: [],
      );
      setState(() => _messages.add(errorMessage));
      _speakMessage(errorMessage.content);
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _navigateToPropertyResults(List<Propriete> properties) {
    // Navigation vers l'écran des résultats de recherche
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AISearchResultsScreen(
          properties: properties,
          searchQuery: _selectedFilter,
          userRole: _userRole,
        ),
      ),
    );
  }

  void _addMessage(String content, bool isUser, {String? category}) {
    final message = OrnellaMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      content: content,
      isUser: isUser,
      timestamp: DateTime.now(),
      category: category,
      suggestions: [],
    );

    setState(() => _messages.add(message));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0A0A2E) : const Color(0xFFF8F9FF),
      body: Column(
        children: [
          _buildOrnellaHeader(isDark),
          Expanded(child: _buildMessagesArea(isDark)),
          // Ne montrer les filtres que pour l'assistance immobilière
          if (_assistanceType != 'general') _buildSmartFilters(isDark),
          _buildVoiceInputArea(isDark),
        ],
      ),
    );
  }

  Widget _buildOrnellaHeader(bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 50, 20, 25),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors:
              isDark
                  ? [const Color(0xFF1A1A2E), const Color(0xFF16213E)]
                  : [const Color(0xFFE8F2FF), const Color(0xFFF0F8FF)],
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black26 : Colors.black.withOpacity(0.08),
            blurRadius: 25,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(
              Icons.arrow_back_ios_rounded,
              color: isDark ? Colors.white : const Color(0xFF2D3748),
            ),
          ),
          const SizedBox(width: 16),

          AvatarGlow(
            glowColor: const Color(0xFF6366F1),
            glowRadiusFactor: _isSpeaking ? 0.8 : 0.3,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF6366F1),
                    Color(0xFF8B5CF6),
                    Color(0xFFEC4899),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6366F1).withOpacity(0.4),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.psychology_alt_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
          ),

          const SizedBox(width: 20),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Easy bail',
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : const Color(0xFF2D3748),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.green.withOpacity(0.3),
                            Colors.blue.withOpacity(0.3),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            size: 12,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'IA+',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text(
                      _isSpeaking
                          ? '🗣️ Je parle...'
                          : _isListening
                          ? '👂 J\'écoute...'
                          : 'Assistant intelligent',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color:
                            isDark
                                ? Colors.grey.shade300
                                : const Color(0xFF718096),
                      ),
                    ),
                    if (_messages.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${_messages.length} msg',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            color: Colors.blue.shade700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          if (_isSpeaking)
            GestureDetector(
              onTap: () => _flutterTts.stop(),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.stop_rounded,
                  color: Colors.red,
                  size: 20,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMessagesArea(bool isDark) {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      itemCount: _messages.length + (_isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length && _isLoading) {
          return _buildTypingIndicator(isDark);
        }
        return _buildMessageBubble(_messages[index], isDark);
      },
    );
  }

  Widget _buildMessageBubble(OrnellaMessage message, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment:
                message.isUser
                    ? MainAxisAlignment.end
                    : MainAxisAlignment.start,
            children: [
              if (!message.isUser) ...[
                _buildAvatar(false, isDark),
                const SizedBox(width: 12),
              ],
              Flexible(
                child: Column(
                  crossAxisAlignment:
                      message.isUser
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.start,
                  children: [
                    if (!message.isUser) _buildMessageHeader(message, isDark),
                    _buildMessageContent(message, isDark),
                    _buildMessageFooter(message, isDark),
                  ],
                ),
              ),
              if (message.isUser) ...[
                const SizedBox(width: 12),
                _buildAvatar(true, isDark),
              ],
            ],
          ),
          if (message.suggestions.isNotEmpty)
            _buildSuggestions(message.suggestions, isDark),
          if (message.properties != null && message.properties!.isNotEmpty)
            _buildPropertyResults(message.properties!, isDark),
        ],
      ),
    );
  }

  Widget _buildAvatar(bool isUser, bool isDark) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient:
            isUser
                ? LinearGradient(
                  colors: [const Color(0xFF4F46E5), const Color(0xFF7C3AED)],
                )
                : const LinearGradient(
                  colors: [
                    Color(0xFF6366F1),
                    Color(0xFF8B5CF6),
                    Color(0xFFEC4899),
                  ],
                ),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: (isUser ? Colors.blue : const Color(0xFF6366F1)).withOpacity(
              0.3,
            ),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Icon(
        isUser ? Icons.person_rounded : Icons.psychology_alt_rounded,
        color: Colors.white,
        size: 22,
      ),
    );
  }

  Widget _buildMessageHeader(OrnellaMessage message, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Ornella',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF6366F1),
            ),
          ),
          if (message.category != null) ...[
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _getCategoryColor(message.category!).withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _getCategoryColor(message.category!).withOpacity(0.3),
                ),
              ),
              child: Text(
                message.category!.toUpperCase(),
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _getCategoryColor(message.category!),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMessageContent(OrnellaMessage message, bool isDark) {
    return Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.75,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color:
            message.isUser
                ? (isDark ? const Color(0xFF4F46E5) : const Color(0xFF6366F1))
                : (isDark ? const Color(0xFF1E293B) : Colors.white),
        borderRadius: BorderRadius.circular(22).copyWith(
          bottomLeft:
              message.isUser
                  ? const Radius.circular(22)
                  : const Radius.circular(6),
          bottomRight:
              message.isUser
                  ? const Radius.circular(6)
                  : const Radius.circular(22),
        ),
        boxShadow: [
          BoxShadow(
            color:
                isDark
                    ? Colors.black.withOpacity(0.3)
                    : Colors.black.withOpacity(0.1),
            blurRadius: 15,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        message.content,
        style: GoogleFonts.inter(
          fontSize: 15.5,
          height: 1.5,
          color:
              message.isUser
                  ? Colors.white
                  : (isDark ? Colors.grey.shade100 : const Color(0xFF2D3748)),
          fontWeight: FontWeight.w400,
        ),
      ),
    );
  }

  Widget _buildMessageFooter(OrnellaMessage message, bool isDark) {
    return Padding(
      padding: EdgeInsets.only(
        top: 8,
        left: message.isUser ? 0 : 4,
        right: message.isUser ? 4 : 0,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _formatTimestamp(message.timestamp),
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade500,
            ),
          ),
          if (!message.isUser && message.confidence != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: _getConfidenceColor(
                  message.confidence!,
                ).withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${(message.confidence! * 100).round()}%',
                style: GoogleFonts.poppins(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: _getConfidenceColor(message.confidence!),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSuggestions(List<String> suggestions, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(top: 16, left: 52),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children:
            suggestions.take(3).map((suggestion) {
              return GestureDetector(
                onTap: () => _sendMessage(suggestion),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors:
                          isDark
                              ? [
                                Colors.grey.shade800.withOpacity(0.8),
                                Colors.grey.shade700.withOpacity(0.6),
                              ]
                              : [
                                const Color(0xFFF7FAFC),
                                const Color(0xFFEDF2F7),
                              ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF6366F1).withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 16,
                        color: const Color(0xFF6366F1),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        suggestion,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
      ),
    );
  }

  Widget _buildPropertyResults(List<Propriete> properties, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(top: 16, left: 52),
      child: GestureDetector(
        onTap: () => _navigateToProperties(properties),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.home_outlined, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(
                '${properties.length} logements trouvés',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward, color: Colors.white, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSmartFilters(bool isDark) {
    final filters =
        _userRole == 'bailleur'
            ? ['Tout', 'Mes biens', 'Demandes', 'Revenus', 'Statistiques']
            : [
              'Tout',
              'Appartements',
              'Maisons',
              'Studios',
              'Yaoundé',
              'Douala',
            ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors:
              isDark
                  ? [const Color(0xFF2A2A3E), const Color(0xFF1A1A2E)]
                  : [Colors.grey.shade50, Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.tune_rounded,
                color: const Color(0xFF6366F1),
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Recherche intelligente',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : const Color(0xFF2D3748),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children:
                filters
                    .map((filter) => _buildFilterChip(filter, isDark))
                    .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isDark) {
    final isSelected = _selectedFilter == label;

    return GestureDetector(
      onTap: () {
        setState(() => _selectedFilter = label);
        _onFilterSelected(label);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient:
              isSelected
                  ? const LinearGradient(
                    colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                  )
                  : null,
          color:
              !isSelected
                  ? (isDark ? const Color(0xFF2A2A3E) : Colors.white)
                  : null,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color:
                isSelected
                    ? Colors.transparent
                    : const Color(0xFF6366F1).withOpacity(0.3),
          ),
          boxShadow:
              isSelected
                  ? [
                    BoxShadow(
                      color: const Color(0xFF6366F1).withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                  : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelected) ...[
              Icon(Icons.check_circle_rounded, size: 16, color: Colors.white),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color:
                    isSelected
                        ? Colors.white
                        : (isDark ? Colors.white : const Color(0xFF2D3748)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleFilterSelection(String filter) {
    String searchQuery = '';

    switch (filter) {
      case 'Appartements':
        searchQuery = 'Je recherche un appartement';
        break;
      case 'Maisons':
        searchQuery = 'Je cherche une maison';
        break;
      case 'Studios':
        searchQuery = 'Studio disponible';
        break;
      case 'Yaoundé':
        searchQuery = 'Logements à Yaoundé';
        break;
      case 'Douala':
        searchQuery = 'Propriétés à Douala';
        break;
      case 'Mes biens':
        searchQuery = 'Afficher mes propriétés';
        break;
      case 'Demandes':
        searchQuery = 'Mes demandes locatives';
        break;
      case 'Revenus':
        searchQuery = 'Statistiques de revenus';
        break;
      case 'Statistiques':
        searchQuery = 'Analyse du portefeuille';
        break;
      default:
        return;
    }

    if (searchQuery.isNotEmpty) {
      _messageController.text = searchQuery;
      _sendMessage(searchQuery);
    }
  }

  Widget _buildVoiceInputArea(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black26 : Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF2A2A3E) : Colors.grey.shade50,
                borderRadius: BorderRadius.circular(25),
                border: Border.all(
                  color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                ),
              ),
              child: TextField(
                controller: _messageController,
                decoration: InputDecoration(
                  hintText: 'Parlez ou tapez à Easy bail...',
                  hintStyle: GoogleFonts.inter(
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade400,
                    fontSize: 15,
                  ),
                  prefixIcon: Icon(
                    Icons.psychology_alt_rounded,
                    color: const Color(0xFF6366F1),
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                style: GoogleFonts.inter(
                  fontSize: 15,
                  color: isDark ? Colors.white : Colors.black87,
                ),
                maxLines: null,
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Bouton vocal
          GestureDetector(
            onTapDown: (_) => _startListening(),
            onTapUp: (_) => _stopListening(),
            onTapCancel: () => _stopListening(),
            child: AvatarGlow(
              animate: _isListening,
              glowColor: const Color(0xFF6366F1),
              child: Container(
                width: 40, // Réduit de 56 à 40
                height: 40, // Réduit de 56 à 40
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors:
                        _isListening
                            ? [Colors.red.shade400, Colors.red.shade600]
                            : [
                              const Color(0xFF6366F1),
                              const Color(0xFF8B5CF6),
                            ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _isListening ? Icons.mic : Icons.mic_none_rounded,
                  color: Colors.white,
                  size: 20, // Réduit de 26 à 20
                ),
              ),
            ),
          ),

          const SizedBox(width: 8),

          // Bouton envoi
          Container(
            width: 40, // Réduit de 48 à 40
            height: 40, // Réduit de 48 à 40
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
              ),
              shape: BoxShape.circle,
            ),
            child: InkWell(
              onTap: _isLoading ? null : () => _sendMessage(),
              borderRadius: BorderRadius.circular(20), // Ajusté de 24 à 20
              child: Icon(
                _isLoading ? Icons.hourglass_empty : Icons.send_rounded,
                color: Colors.white,
                size: 18, // Réduit de 22 à 18
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator(bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          _buildAvatar(false, isDark),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(
                18,
              ).copyWith(bottomLeft: const Radius.circular(4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...List.generate(
                  3,
                  (index) => Container(
                    margin: const EdgeInsets.only(right: 4),
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: const Color(0xFF6366F1),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Easy bail réfléchit...',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'property_search':
        return Colors.green;
      case 'market_analysis':
        return Colors.blue;
      case 'advice':
        return Colors.orange;
      case 'error':
        return Colors.red;
      default:
        return const Color(0xFF6366F1);
    }
  }

  Color _getConfidenceColor(double confidence) {
    if (confidence >= 0.8) return Colors.green;
    if (confidence >= 0.5) return Colors.orange;
    return Colors.red;
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inMinutes < 1) return 'À l\'instant';
    if (difference.inMinutes < 60) return 'Il y a ${difference.inMinutes} min';
    if (difference.inHours < 24) return 'Il y a ${difference.inHours}h';
    return '${timestamp.day}/${timestamp.month}';
  }
}

/// Modèle de message Ornella enrichi
class OrnellaMessage {
  final String id;
  final String content;
  final bool isUser;
  final DateTime timestamp;
  final String? category;
  final double? confidence;
  final List<String> suggestions;
  final List<Propriete>? properties;

  OrnellaMessage({
    required this.id,
    required this.content,
    required this.isUser,
    required this.timestamp,
    this.category,
    this.confidence,
    this.suggestions = const [],
    this.properties,
  });
}
