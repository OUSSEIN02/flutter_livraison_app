import 'dart:math' as math;
import 'package:flutter/material.dart';

// ============================================================
// 1) AppLoader — petit loader à points animés (réutilisable)
// ============================================================
class AppLoader extends StatefulWidget {
  const AppLoader({
    super.key,
    this.dotSize = 10,
    this.spacing = 6,
    this.color,
    this.label,
    this.labelStyle,
  });

  /// Diamètre des points
  final double dotSize;

  /// Espace entre les points
  final double spacing;

  /// Couleur (par défaut : couleur primaire du thème)
  final Color? color;

  /// Texte optionnel sous les points
  final String? label;

  final TextStyle? labelStyle;

  @override
  State<AppLoader> createState() => _AppLoaderState();
}

class _AppLoaderState extends State<AppLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Vague séquentielle : chaque point saute l'un après l'autre
  double _wave(int index) {
    final v = (_controller.value * 3 - index).clamp(0.0, 1.0);
    return math.sin(v * math.pi);
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < 3; i++) ...[
                  if (i > 0) SizedBox(width: widget.spacing),
                  Transform.translate(
                    offset: Offset(0, -widget.dotSize * 0.8 * _wave(i)),
                    child: Opacity(
                      opacity: 0.35 + 0.65 * _wave(i),
                      child: Container(
                        width: widget.dotSize,
                        height: widget.dotSize,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        if (widget.label != null) ...[
          const SizedBox(height: 12),
          Text(
            widget.label!,
            style: widget.labelStyle ??
                TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color.withOpacity(0.8),
                ),
          ),
        ],
      ],
    );
  }
}

// ============================================================
// 2) ScooterLoader — loader signature "livraison" 🛵
// ============================================================
class ScooterLoader extends StatefulWidget {
  const ScooterLoader({
    super.key,
    this.width = 180,
    this.height = 52,
    this.color = const Color(0xFFFF7A00),
    this.label,
  });

  final double width;
  final double height;
  final Color color;
  final String? label;

  @override
  State<ScooterLoader> createState() => _ScooterLoaderState();
}

class _ScooterLoaderState extends State<ScooterLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final travel = widget.width - 32;
            final x = Curves.easeInOut.transform(_controller.value) * travel;
            return SizedBox(
              width: widget.width,
              height: widget.height,
              child: Stack(
                children: [
                  // Route pointillée
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 6,
                    child: Row(
                      children: List.generate(
                        10,
                        (i) => Expanded(
                          child: Container(
                            height: 2,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: widget.color.withOpacity(0.25),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Scooter qui roule
                  Positioned(
                    left: x,
                    bottom: 12,
                    child: Icon(
                      Icons.two_wheeler_rounded,
                      color: widget.color,
                      size: 30,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        if (widget.label != null) ...[
          const SizedBox(height: 10),
          Text(
            widget.label!,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: widget.color.withOpacity(0.8),
            ),
          ),
        ],
      ],
    );
  }
}

// ============================================================
// 3) LoadingOverlay — loader modal plein écran
// ============================================================
class LoadingOverlay {
  const LoadingOverlay._();

  static void show(
    BuildContext context, {
    String? message,
    Color? color,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.45),
      builder: (context) => PopScope(
        canPop: false, // bloque le bouton retour pendant le chargement
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppLoader(dotSize: 11, color: color),
                if (message != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF5A5A66),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static void hide(BuildContext context) {
    final navigator = Navigator.of(context, rootNavigator: true);
    if (navigator.canPop()) navigator.pop();
  }
}