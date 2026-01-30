import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ThemeProvider with ChangeNotifier {
  // Définition des dégradés spécifiques
  static const LinearGradient bailleurGradient = LinearGradient(
    colors: [Color(0xFF4A00E0), Color(0xFF8A2BE2)], // Violet dégradé
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient locataireGradient = LinearGradient(
    colors: [Color(0xFF0078FD), Color(0xFF00C6FF)], // Bleu dégradé
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient darkGradient = LinearGradient(
    colors: [Color(0xFF1E1E1E), Color(0xFF121212)], // Dégradé sombre
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient orangeGradient = LinearGradient(
    colors: [Color(0xFFFF8C00), Color(0xFFFFA500)], // Dégradé orange
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient greenGradient = LinearGradient(
    colors: [Color(0xFF2ECC71), Color(0xFF27AE60)], // Dégradé vert
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Nouveaux dégradés
  static const LinearGradient greenBlueGradient = LinearGradient(
    colors: [Color(0xFF27AE60), Color(0xFF0078FD)], // Vert-Bleu
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient yellowOrangeGradient = LinearGradient(
    colors: [Color(0xFFFFD700), Color(0xFFFF8C00)], // Jaune-Orange
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient greenYellowGradient = LinearGradient(
    colors: [Color(0xFF2ECC71), Color(0xFFDFFF00)], // Vert-Jaune
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient purpleGreenGradient = LinearGradient(
    colors: [Color(0xFF4A00E0), Color(0xFF2ECC71)], // Violet-Vert
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient purpleBlueGradient = LinearGradient(
    colors: [Color(0xFF4A00E0), Color(0xFF0078FD)], // Violet-Bleu
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Thème bailleur avec dégradé violet
  static final ThemeData bailleurLightTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: const Color(0xFF4A00E0),
    scaffoldBackgroundColor: Colors.grey[100],
    appBarTheme: const AppBarTheme(
      color: Colors.transparent,
      elevation: 0,
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Color(0xFF4A00E0),
      foregroundColor: Colors.white,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: Color(0xFF4A00E0),
      unselectedItemColor: Colors.grey,
    ),
    cardColor: Colors.white,
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: Colors.black87),
      bodyMedium: TextStyle(color: Colors.black54),
      titleLarge: TextStyle(color: Colors.black),
    ),
    colorScheme: ColorScheme.light(
      primary: const Color(0xFF4A00E0),
      secondary: Colors.deepPurple,
      surface: Colors.white,
      background: Colors.grey[100]!,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: Colors.black87,
      onBackground: Colors.black,
    ),
  );

  // Thème locataire avec dégradé bleu
  static final ThemeData locataireLightTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: const Color(0xFF0078FD),
    scaffoldBackgroundColor: Colors.blue[50],
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Color(0xFF0078FD),
      foregroundColor: Colors.white,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: Color(0xFF0078FD),
      unselectedItemColor: Colors.grey,
    ),
    cardColor: Colors.white,
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: Colors.black87),
      bodyMedium: TextStyle(color: Colors.black54),
      titleLarge: TextStyle(color: Colors.black),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        shadowColor: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    colorScheme: ColorScheme.light(
      primary: const Color(0xFF0078FD),
      secondary: Colors.lightBlueAccent,
      surface: Colors.white,
      background: Colors.blue[50]!,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: Colors.black87,
      onBackground: Colors.black,
    ),
  );

  // Thème sombre partagé
  static final ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    primaryColor: const Color(0xFF1E1E1E),
    scaffoldBackgroundColor: const Color(0xFF121212),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF1E1E1E),
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Color(0xFF3F51B5),
      foregroundColor: Colors.white,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Color(0xFF1E1E1E),
      selectedItemColor: Color(0xFF3F51B5),
      unselectedItemColor: Colors.grey,
    ),
    cardColor: const Color(0xFF1E1E1E),
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: Colors.white70),
      bodyMedium: TextStyle(color: Colors.white60),
      titleLarge: TextStyle(color: Colors.white),
      headlineLarge: TextStyle(color: Colors.white),
      headlineMedium: TextStyle(color: Colors.white),
      headlineSmall: TextStyle(color: Colors.white),
      titleMedium: TextStyle(color: Colors.white70),
      titleSmall: TextStyle(color: Colors.white70),
      labelLarge: TextStyle(color: Colors.white70),
      labelMedium: TextStyle(color: Colors.white60),
      labelSmall: TextStyle(color: Colors.white60),
      bodySmall: TextStyle(color: Colors.white60),
    ),
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFF3F51B5),
      secondary: Color(0xFF03DAC6),
      surface: Color(0xFF1E1E1E),
      background: Color(0xFF121212),
      onPrimary: Colors.white,
      onSecondary: Colors.black,
      onSurface: Colors.white,
      onBackground: Colors.white,
      error: Color(0xFFCF6679),
      onError: Colors.black,
    ),
  );

  // Thème orange
  static final ThemeData orangeTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: Colors.deepOrange,
    scaffoldBackgroundColor: Colors.orange[50],
    appBarTheme: const AppBarTheme(
      color: Colors.deepOrange,
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Colors.deepOrange,
      foregroundColor: Colors.white,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: Colors.orangeAccent,
      unselectedItemColor: Colors.grey,
    ),
    cardColor: Colors.white,
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: Colors.black87),
      bodyMedium: TextStyle(color: Colors.black54),
      titleLarge: TextStyle(color: Colors.black),
    ),
    colorScheme: ColorScheme.light(
      primary: Colors.deepOrange,
      secondary: Colors.orangeAccent,
      surface: Colors.white,
      background: Colors.orange[50]!,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: Colors.black87,
      onBackground: Colors.black,
    ),
  );

  // Thème vert
  static final ThemeData greenTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: Colors.green,
    scaffoldBackgroundColor: Colors.green[50],
    appBarTheme: const AppBarTheme(
      color: Colors.green,
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Colors.green,
      foregroundColor: Colors.white,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: Colors.greenAccent,
      unselectedItemColor: Colors.grey,
    ),
    cardColor: Colors.white,
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: Colors.black87),
      bodyMedium: TextStyle(color: Colors.black54),
      titleLarge: TextStyle(color: Colors.black),
    ),
    colorScheme: ColorScheme.light(
      primary: Colors.green,
      secondary: Colors.greenAccent,
      surface: Colors.white,
      background: Colors.green[50]!,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: Colors.black87,
      onBackground: Colors.black,
    ),
  );

  // Nouveaux thèmes
  static final ThemeData greenBlueTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: const Color(0xFF27AE60),
    scaffoldBackgroundColor: Colors.green[50],
    appBarTheme: const AppBarTheme(
      color: Color(0xFF27AE60),
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Color(0xFF27AE60),
      foregroundColor: Colors.white,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: Color(0xFF0078FD),
      unselectedItemColor: Colors.grey,
    ),
    cardColor: Colors.white,
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: Colors.black87),
      bodyMedium: TextStyle(color: Colors.black54),
      titleLarge: TextStyle(color: Colors.black),
    ),
    colorScheme: ColorScheme.light(
      primary: const Color(0xFF27AE60),
      secondary: const Color(0xFF0078FD),
      surface: Colors.white,
      background: Colors.green[50]!,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: Colors.black87,
      onBackground: Colors.black,
    ),
  );

  static final ThemeData yellowOrangeTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: const Color(0xFFFFD700),
    scaffoldBackgroundColor: Colors.yellow[50],
    appBarTheme: const AppBarTheme(
      color: Color(0xFFFFD700),
      iconTheme: IconThemeData(color: Colors.black),
      titleTextStyle: TextStyle(
        color: Colors.black,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Color(0xFFFFD700),
      foregroundColor: Colors.black,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: const Color(0xFFFF8C00),
      unselectedItemColor: Colors.grey,
    ),
    cardColor: Colors.white,
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: Colors.black87),
      bodyMedium: TextStyle(color: Colors.black54),
      titleLarge: TextStyle(color: Colors.black),
    ),
    colorScheme: ColorScheme.light(
      primary: const Color(0xFFFFD700),
      secondary: const Color(0xFFFF8C00),
      surface: Colors.white,
      background: Colors.yellow[50]!,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: Colors.black87,
      onBackground: Colors.black,
    ),
  );

  static final ThemeData greenYellowTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: const Color(0xFF2ECC71),
    scaffoldBackgroundColor: Colors.green[50],
    appBarTheme: const AppBarTheme(
      color: Color(0xFF2ECC71),
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Color(0xFF2ECC71),
      foregroundColor: Colors.white,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: const Color(0xFFDFFF00),
      unselectedItemColor: Colors.grey,
    ),
    cardColor: Colors.white,
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: Colors.black87),
      bodyMedium: TextStyle(color: Colors.black54),
      titleLarge: TextStyle(color: Colors.black),
    ),
    colorScheme: ColorScheme.light(
      primary: const Color(0xFF2ECC71),
      secondary: const Color(0xFFDFFF00),
      surface: Colors.white,
      background: Colors.green[50]!,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: Colors.black87,
      onBackground: Colors.black,
    ),
  );

  static final ThemeData purpleGreenTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: const Color(0xFF4A00E0),
    scaffoldBackgroundColor: Colors.deepPurple[50],
    appBarTheme: const AppBarTheme(
      color: Color(0xFF4A00E0),
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Color(0xFF4A00E0),
      foregroundColor: Colors.white,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: const Color(0xFF2ECC71),
      unselectedItemColor: Colors.grey,
    ),
    cardColor: Colors.white,
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: Colors.black87),
      bodyMedium: TextStyle(color: Colors.black54),
      titleLarge: TextStyle(color: Colors.black),
    ),
    colorScheme: ColorScheme.light(
      primary: const Color(0xFF4A00E0),
      secondary: const Color(0xFF2ECC71),
      surface: Colors.white,
      background: Colors.deepPurple[50]!,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: Colors.black87,
      onBackground: Colors.black,
    ),
  );

  static final ThemeData purpleBlueTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: const Color(0xFF4A00E0),
    scaffoldBackgroundColor: Colors.deepPurple[50],
    appBarTheme: const AppBarTheme(
      color: Color(0xFF4A00E0),
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Color(0xFF4A00E0),
      foregroundColor: Colors.white,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: const Color(0xFF0078FD),
      unselectedItemColor: Colors.grey,
    ),
    cardColor: Colors.white,
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: Colors.black87),
      bodyMedium: TextStyle(color: Colors.black54),
      titleLarge: TextStyle(color: Colors.black),
    ),
    colorScheme: ColorScheme.light(
      primary: const Color(0xFF4A00E0),
      secondary: const Color(0xFF0078FD),
      surface: Colors.white,
      background: Colors.deepPurple[50]!,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: Colors.black87,
      onBackground: Colors.black,
    ),
  );

  // Thèmes par rôle
  static final Map<String, List<ThemeData>> themesByRole = {
    'bailleur': [
      bailleurLightTheme,
      darkTheme,
      orangeTheme,
      greenTheme,
      purpleGreenTheme,
      purpleBlueTheme,
    ],
    'locataire': [
      locataireLightTheme,
      darkTheme,
      bailleurLightTheme,
      orangeTheme,
      greenTheme,
      greenBlueTheme,
      yellowOrangeTheme,
      greenYellowTheme,
    ],
  };

  // Map pour associer les thèmes avec leurs dégradés correspondants
  static final Map<ThemeData, LinearGradient> themeGradientMap = {
    bailleurLightTheme: bailleurGradient,
    locataireLightTheme: locataireGradient,
    darkTheme: darkGradient,
    orangeTheme: orangeGradient,
    greenTheme: greenGradient,
    greenBlueTheme: greenBlueGradient,
    yellowOrangeTheme: yellowOrangeGradient,
    greenYellowTheme: greenYellowGradient,
    purpleGreenTheme: purpleGreenGradient,
    purpleBlueTheme: purpleBlueGradient,
  };

  int _bailleurThemeIndex = 0;
  int _locataireThemeIndex = 0;
  bool _isDarkMode = false;
  String? _currentUserRole = 'locataire'; // Valeur par défaut

  ThemeProvider() {
    _loadThemes();
    _getCurrentUserRole();
  }

  Future<void> _getCurrentUserRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final idTokenResult = await user.getIdTokenResult();
      _currentUserRole =
          idTokenResult.claims?['role'] as String? ?? 'locataire';
      notifyListeners();
    }
  }

  ThemeData get themeData {
    if (_isDarkMode) return darkTheme;

    if (_currentUserRole == 'bailleur') {
      final themes = themesByRole['bailleur']!;
      return themes[_bailleurThemeIndex % themes.length];
    } else {
      final themes = themesByRole['locataire']!;
      return themes[_locataireThemeIndex % themes.length];
    }
  }

  bool get isDarkMode => _isDarkMode;

  LinearGradient get currentGradient {
    return themeGradientMap[themeData] ?? locataireGradient;
  }

  Future<void> _loadThemes() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    _bailleurThemeIndex = prefs.getInt('bailleur_theme_index') ?? 0;
    _locataireThemeIndex = prefs.getInt('locataire_theme_index') ?? 0;
    _isDarkMode = prefs.getBool('is_dark_mode') ?? false;
    notifyListeners();
  }

  Future<void> setTheme(int index) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    if (_currentUserRole == 'bailleur') {
      final themes = themesByRole['bailleur']!;
      if (index >= 0 && index < themes.length) {
        _bailleurThemeIndex = index;
        await prefs.setInt('bailleur_theme_index', index);
      }
    } else {
      final themes = themesByRole['locataire']!;
      if (index >= 0 && index < themes.length) {
        _locataireThemeIndex = index;
        await prefs.setInt('locataire_theme_index', index);
      }
    }

    // Si l'utilisateur choisit explicitement le mode sombre
    _isDarkMode = themeData.brightness == Brightness.dark;
    await prefs.setBool('is_dark_mode', _isDarkMode);

    notifyListeners();
  }

  Future<void> toggleDarkMode() async {
    _isDarkMode = !_isDarkMode;
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark_mode', _isDarkMode);
    notifyListeners();
  }

  List<ThemeData> get availableThemes {
    return themesByRole[_currentUserRole] ?? themesByRole['locataire']!;
  }

  int get currentThemeIndex {
    if (_isDarkMode) {
      // Find the index of the darkTheme in the current role's list
      final themes =
          themesByRole[_currentUserRole] ?? themesByRole['locataire']!;
      return themes.indexOf(darkTheme);
    }
    return _currentUserRole == 'bailleur'
        ? _bailleurThemeIndex
        : _locataireThemeIndex;
  }

  List<ThemeData> get themes => availableThemes;
}
