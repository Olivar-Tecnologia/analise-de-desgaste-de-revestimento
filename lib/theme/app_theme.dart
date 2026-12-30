import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Controlador global reativo para alternância entre Modo Claro e Modo Escuro.
class ThemeController extends ChangeNotifier {
  static final ThemeController _instance = ThemeController._internal();
  factory ThemeController() => _instance;
  ThemeController._internal();

  ThemeMode _themeMode = ThemeMode.dark;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isDark = prefs.getBool('isDarkMode') ?? true; // Padrão modo escuro
      _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
      notifyListeners();
    } catch (e) {
      debugPrint('Erro ao carregar preferência de tema: $e');
    }
  }

  Future<void> toggleTheme() async {
    _themeMode = (_themeMode == ThemeMode.dark)
        ? ThemeMode.light
        : ThemeMode.dark;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isDarkMode', _themeMode == ThemeMode.dark);
    } catch (e) {
      debugPrint('Erro ao salvar preferência de tema: $e');
    }
  }

  Future<void> setDarkMode(bool isDark) async {
    _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isDarkMode', isDark);
    } catch (e) {
      debugPrint('Erro ao salvar preferência de tema: $e');
    }
  }
}

final themeController = ThemeController();

/// Paleta de cores semânticas adaptável para Modo Claro e Modo Escuro.
class AppColors {
  final bool isDark;

  // Fundos estruturais
  final Color scaffoldBg;
  final Color cardBg;
  final Color cardSecondaryBg;
  final Color innerBoxBg;
  final Color appbarBg;

  // Bordas e divisores
  final Color border;
  final Color borderSubtle;

  // Textos
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  // Destaques e cores de marca
  final Color primary;
  final Color primaryLight;
  final Color primarySurface;
  final Color accentInfoBg;
  final Color accentInfoText;

  // Status operacionais
  final Color success;
  final Color successLight;
  final Color successBg;
  final Color warning;
  final Color warningBg;
  final Color danger;
  final Color dangerBg;

  // Gráficos e elementos visuais
  final Color graphGrid;
  final Color graphText;
  final Color shadowColor;

  const AppColors({
    required this.isDark,
    required this.scaffoldBg,
    required this.cardBg,
    required this.cardSecondaryBg,
    required this.innerBoxBg,
    required this.appbarBg,
    required this.border,
    required this.borderSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.primary,
    required this.primaryLight,
    required this.primarySurface,
    required this.accentInfoBg,
    required this.accentInfoText,
    required this.success,
    required this.successLight,
    required this.successBg,
    required this.warning,
    required this.warningBg,
    required this.danger,
    required this.dangerBg,
    required this.graphGrid,
    required this.graphText,
    required this.shadowColor,
  });

  /// Configuração de cores para o Modo Escuro (Dark Cockpit Industrial)
  factory AppColors.dark() {
    return const AppColors(
      isDark: true,
      scaffoldBg: Color(0xFF0F1115),
      cardBg: Color(0xFF14171E),
      cardSecondaryBg: Color(0xFF1A1D23),
      innerBoxBg: Color(0xFF0F1115),
      appbarBg: Color(0xFF0F1115),
      border: Color(0xFF2A2E37),
      borderSubtle: Color(0xFF1F242D),
      textPrimary: Color(0xFFF3F4F6),
      textSecondary: Color(0xFF9CA3AF),
      textMuted: Color(0xFF6B7280),
      primary: Color(0xFF2563EB),
      primaryLight: Color(0xFF60A5FA),
      primarySurface: Color(0xFF1E3A8A),
      accentInfoBg: Color(0xFF1E293B),
      accentInfoText: Color(0xFF93C5FD),
      success: Color(0xFF10B981),
      successLight: Color(0xFF34D399),
      successBg: Color(0xFF064E3B),
      warning: Color(0xFFF59E0B),
      warningBg: Color(0xFF78350F),
      danger: Color(0xFFEF4444),
      dangerBg: Color(0xFF7F1D1D),
      graphGrid: Color(0xFF2A2E37),
      graphText: Color(0xFF9CA3AF),
      shadowColor: Colors.transparent,
    );
  }

  /// Configuração de cores para o Modo Claro (Clean Modern Enterprise)
  factory AppColors.light() {
    return const AppColors(
      isDark: false,
      scaffoldBg: Color(0xFFF1F5F9), // Slate 100
      cardBg: Color(0xFFFFFFFF), // White
      cardSecondaryBg: Color(0xFFF8FAFC), // Slate 50
      innerBoxBg: Color(0xFFF8FAFC),
      appbarBg: Color(0xFFFFFFFF),
      border: Color(0xFFE2E8F0), // Slate 200
      borderSubtle: Color(0xFFF1F5F9),
      textPrimary: Color(0xFF0F172A), // Slate 900
      textSecondary: Color(0xFF475569), // Slate 600
      textMuted: Color(0xFF94A3B8), // Slate 400
      primary: Color(0xFF2563EB), // Blue 600
      primaryLight: Color(0xFF3B82F6), // Blue 500
      primarySurface: Color(0xFFDBEAFE), // Blue 100
      accentInfoBg: Color(0xFFEFF6FF), // Blue 50
      accentInfoText: Color(0xFF1D4ED8), // Blue 700
      success: Color(0xFF059669), // Emerald 600
      successLight: Color(0xFF10B981),
      successBg: Color(0xFFD1FAE5), // Emerald 100
      warning: Color(0xFFD97706), // Amber 600
      warningBg: Color(0xFFFEF3C7), // Amber 100
      danger: Color(0xFFDC2626), // Red 600
      dangerBg: Color(0xFFFEE2E2), // Red 100
      graphGrid: Color(0xFFE2E8F0),
      graphText: Color(0xFF64748B),
      shadowColor: Color(0x0A000000), // Sombra muito sutil
    );
  }

  /// Atalho de conveniência para obter as cores do tema corrente
  static AppColors of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? AppColors.dark() : AppColors.light();
  }
}

/// Temas Flutter oficiais (Material 3)
class AppThemes {
  static ThemeData get darkTheme {
    final c = AppColors.dark();
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: c.scaffoldBg,
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: c.primary,
        brightness: Brightness.dark,
      ),
      cardColor: c.cardSecondaryBg,
      appBarTheme: AppBarTheme(
        backgroundColor: c.appbarBg,
        foregroundColor: c.textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.cardSecondaryBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: c.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.cardBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        labelStyle: TextStyle(color: c.textSecondary, fontSize: 13),
        hintStyle: TextStyle(color: c.textMuted, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.primary, width: 1.5),
        ),
      ),
    );
  }

  static ThemeData get lightTheme {
    final c = AppColors.light();
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: c.scaffoldBg,
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: c.primary,
        brightness: Brightness.light,
      ),
      cardColor: c.cardBg,
      appBarTheme: AppBarTheme(
        backgroundColor: c.appbarBg,
        foregroundColor: c.textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: c.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.innerBoxBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        labelStyle: TextStyle(color: c.textSecondary, fontSize: 13),
        hintStyle: TextStyle(color: c.textMuted, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.primary, width: 1.5),
        ),
      ),
    );
  }
}
