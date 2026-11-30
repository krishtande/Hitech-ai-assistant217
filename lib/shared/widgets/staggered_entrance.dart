import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/constants/motion_helper.dart';

/// 60fps compositor-friendly staggered fade + subtle slide entrance for cards/items.
/// Uses capped stagger intervals and disables animations cleanly when `reduceMotion` is ON.
class StaggeredEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration duration;
  final double verticalOffset;

  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 340),
    this.verticalOffset = 0.035,
  });

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _fade;
  Animation<Offset>? _slide;
  Timer? _delayTimer;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      if (MotionHelper.isReduced(context)) {
        _delayTimer?.cancel();
        _controller?.value = 1.0;
      }
      return;
    }
    _initialized = true;
    if (!MotionHelper.isReduced(context)) {
      _initAnimation();
    }
  }

  void _initAnimation() {
    final ctrl = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _fade = CurvedAnimation(parent: ctrl, curve: Curves.easeOutCubic);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.verticalOffset),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: ctrl, curve: Curves.easeOutCubic));
    _controller = ctrl;

    final delayMs = (widget.index.clamp(0, 6)) * 45;
    if (delayMs == 0) {
      ctrl.forward();
    } else {
      _delayTimer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MotionHelper.isReduced(context);
    if (reduced || _controller == null || _fade == null || _slide == null) {
      return widget.child;
    }

    return FadeTransition(
      opacity: _fade!,
      child: SlideTransition(
        position: _slide!,
        child: widget.child,
      ),
    );
  }
}

/// Lightweight tactile button / card press scale wrapper respecting Reduce Motion.
class AnimatedPressFeedback extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;

  const AnimatedPressFeedback({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.97,
  });

  @override
  State<AnimatedPressFeedback> createState() => _AnimatedPressFeedbackState();
}

class _AnimatedPressFeedbackState extends State<AnimatedPressFeedback> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MotionHelper.isReduced(context);
    if (reduced) {
      return widget.onTap == null
          ? widget.child
          : GestureDetector(onTap: widget.onTap, child: widget.child);
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: AppDurations.fast,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
