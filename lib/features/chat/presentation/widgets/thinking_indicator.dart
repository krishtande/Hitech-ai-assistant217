import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';

/// Three staggered pulsing dots shown while the AI is "thinking", matching active theme primary
class ThinkingIndicator extends StatefulWidget {
  const ThinkingIndicator({super.key});

  @override
  State<ThinkingIndicator> createState() => _ThinkingIndicatorState();
}

class _ThinkingIndicatorState extends State<ThinkingIndicator>
    with TickerProviderStateMixin {
  late List<AnimationController> _controllers;
  late List<Animation<double>> _scales;

  static const _dotCount = 3;
  static const _staggerMs = 150;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      _dotCount,
      (i) => AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 700),
      )..repeat(reverse: true),
    );

    for (var i = 0; i < _dotCount; i++) {
      Future.delayed(Duration(milliseconds: i * _staggerMs), () {
        if (mounted) _controllers[i].repeat(reverse: true);
      });
    }

    _scales = _controllers
        .map(
          (c) => Tween<double>(begin: 0.6, end: 1.0).animate(
            CurvedAnimation(parent: c, curve: Curves.easeInOut),
          ),
        )
        .toList();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = context.appTheme.primary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(_dotCount, (i) {
        return AnimatedBuilder(
          animation: _scales[i],
          builder: (_, __) => Container(
            width: 8.0,
            height: 8.0,
            margin: const EdgeInsets.symmetric(horizontal: 3.0),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: primaryColor.withValues(alpha: 0.5 + 0.5 * _scales[i].value),
            ),
            transform: Matrix4.diagonal3Values(
              _scales[i].value,
              _scales[i].value,
              1.0,
            ),
            transformAlignment: Alignment.center,
          ),
        );
      }),
    );
  }
}
