import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';

/// Brand colours. These are the same burgundy / charcoal / gold used in the
/// original app.
class AppColors {
  AppColors._();
  static const burgundy = Color(0xFF800020);
  static const charcoal = Color(0xFF2C2C2C);
  static const navBar = Color(0xFF2F2F2F);
  static const gold = Color(0xFFD4AF37);
  static const positive = Color(0xFF66BB6A);
  static const negative = Color(0xFFEF5350);
  static const warning = Color(0xFFFFB74D);
  static const success = Color(0xFF2E7D32);
}

/// Colours a category can use (chosen by index so saved data stays small).
const List<Color> kCategoryPalette = [
  Color(0xFFD4AF37), // gold
  Color(0xFF4DB6AC), // teal
  Color(0xFF64B5F6), // blue
  Color(0xFFE57373), // soft red
  Color(0xFFBA68C8), // purple
  Color(0xFF81C784), // green
  Color(0xFFFFB74D), // orange
  Color(0xFFF06292), // pink
  Color(0xFF90A4AE), // blue grey
  Color(0xFFA1887F), // brown
];

/// Icons a category can use (chosen by index).
const List<IconData> kCategoryIcons = [
  Icons.account_balance, // 0 bank
  Icons.payments, // 1 cash
  Icons.currency_bitcoin, // 2 crypto
  Icons.show_chart, // 3 shares / ETFs
  Icons.trending_up, // 4 investments
  Icons.savings, // 5 savings
  Icons.shield, // 6 retirement / insurance
  Icons.home, // 7 property
  Icons.directions_car, // 8 vehicle
  Icons.diamond, // 9 gold / metals
  Icons.business_center, // 10 business
  Icons.credit_card, // 11 cards
  Icons.pie_chart, // 12 portfolio
  Icons.account_balance_wallet, // 13 wallet
  Icons.work, // 14 work
  Icons.category, // 15 other
];

ThemeData buildAppTheme() {
  final scheme = ColorScheme.dark(
    primary: AppColors.gold,
    onPrimary: AppColors.charcoal,
    secondary: AppColors.gold,
    onSecondary: AppColors.charcoal,
    secondaryContainer: const Color(0xFF5C1426),
    onSecondaryContainer: Colors.white,
    surface: AppColors.charcoal,
    onSurface: Colors.white,
    error: AppColors.negative,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.charcoal,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.gold
            : Colors.white70,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.gold.withValues(alpha: 0.35)
            : Colors.white12,
      ),
    ),
  );
}

/// Text style for amounts: fixed-width digits so numbers don't jiggle.
TextStyle moneyStyle(double size,
    {FontWeight weight = FontWeight.bold, Color color = Colors.white}) {
  return TextStyle(
    fontSize: size,
    fontWeight: weight,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

InputDecoration fieldDecoration(String label,
    {String? hint, String? prefixText, Widget? suffixIcon}) {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixText: prefixText,
    suffixIcon: suffixIcon,
    labelStyle: const TextStyle(color: Colors.white70),
    hintStyle: const TextStyle(color: Colors.white38),
    prefixStyle: const TextStyle(color: Colors.white),
    counterStyle: const TextStyle(color: Colors.white38),
    enabledBorder: border(Colors.white30),
    focusedBorder: border(Colors.white, 1.5),
    border: border(Colors.white30),
    errorBorder: border(AppColors.negative),
    focusedErrorBorder: border(AppColors.negative, 1.5),
  );
}

/// The burgundy-to-charcoal gradient from the original app.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.burgundy, AppColors.charcoal],
        ),
      ),
      child: child,
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin = EdgeInsets.zero,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: AppColors.charcoal,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Small pill used for filters, ranges and category pickers.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.gold.withValues(alpha: 0.18)
          : Colors.white.withValues(alpha: 0.06),
      shape: StadiumBorder(
        side: BorderSide(color: selected ? AppColors.gold : Colors.white24),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: iconColor ?? Colors.white70),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.gold : Colors.white70,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Simple 2-4 option segmented control.
class AppSegmented<T> extends StatelessWidget {
  const AppSegmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<(T, String, IconData)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        children: [
          for (final o in options)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(o.$1),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: o.$1 == value
                        ? AppColors.gold.withValues(alpha: 0.2)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(o.$3,
                          size: 16,
                          color: o.$1 == value
                              ? AppColors.gold
                              : Colors.white60),
                      const SizedBox(width: 6),
                      Text(
                        o.$2,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: o.$1 == value
                              ? AppColors.gold
                              : Colors.white60,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

void showAppSnack(ScaffoldMessengerState messenger, String text,
    {bool error = false, SnackBarAction? action}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: error ? AppColors.negative : AppColors.success,
        content: Text(text, style: const TextStyle(color: Colors.white)),
        action: action,
      ),
    );
}
