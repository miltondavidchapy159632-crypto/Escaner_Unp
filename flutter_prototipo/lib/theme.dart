import 'package:material_ui/material_ui.dart';

/// Paleta del tema oscuro (idéntica a la versión web).
const Color ctFondo = Color(0xFF0D1017);
const Color ctFondo2 = Color(0xFF10141D);
const Color ctSuperficie = Color(0xFF141924);
const Color ctTarjeta = Color(0xFF161C29);
const Color ctBorde = Color(0xFF232B3B);
const Color ctTexto = Color(0xFFE8ECF4);
const Color ctTextoSuave = Color(0xFFA7B1C5);
const Color ctTextoMudo = Color(0xFF6F7A90);
const Color ctTurquesa = Color(0xFF2DD4BF);
const Color ctEsmeralda = Color(0xFF10B981);
const Color ctExito = Color(0xFF34D399);
const Color ctAviso = Color(0xFFFBBF24);
const Color ctPeligro = Color(0xFFF87171);
const Color ctInfo = Color(0xFF38BDF8);

/// Gradiente primario turquesa → esmeralda.
const LinearGradient ctGradiente = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [ctTurquesa, ctEsmeralda],
);

ThemeData buildTemaOscuro() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: ctFondo,
    colorScheme: base.colorScheme.copyWith(
      primary: ctTurquesa,
      secondary: ctEsmeralda,
      surface: ctTarjeta,
      error: ctPeligro,
      onPrimary: const Color(0xFF04241F),
      onSurface: ctTexto,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ctFondo2,
      foregroundColor: ctTexto,
      elevation: 0,
    ),
    cardTheme: const CardThemeData(
      color: ctTarjeta,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        side: BorderSide(color: ctBorde),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ctFondo2,
      hintStyle: const TextStyle(color: ctTextoMudo),
      labelStyle: const TextStyle(color: ctTextoSuave),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: ctBorde),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: ctBorde),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: ctTurquesa, width: 1.6),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.transparent,
        shadowColor: Colors.transparent,
        foregroundColor: const Color(0xFF04241F),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: ctSuperficie,
      contentTextStyle: TextStyle(color: ctTexto),
      behavior: SnackBarBehavior.floating,
    ),
    dividerTheme: const DividerThemeData(color: ctBorde, thickness: 1),
    drawerTheme: const DrawerThemeData(backgroundColor: ctFondo2),
  );
}
