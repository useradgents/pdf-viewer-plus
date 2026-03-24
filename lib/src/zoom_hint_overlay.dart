import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// An animated overlay that shows a pinch-to-zoom hint gesture using a Lottie animation.
///
/// This widget displays a pinch gesture animation that demonstrates
/// the pinch-to-zoom gesture, then fades out.
class ZoomHintOverlay extends StatefulWidget {
  /// Duration of the fade out animation
  final Duration fadeOutDuration;

  /// Number of times the pinch animation repeats
  final int repeatCount;

  /// Callback when the overlay is dismissed
  final VoidCallback? onDismissed;

  /// Semantic label for the zoom hint overlay
  final String? semanticLabel;

  const ZoomHintOverlay({
    super.key,
    this.fadeOutDuration = const Duration(milliseconds: 400),
    this.repeatCount = 2,
    this.onDismissed,
    this.semanticLabel,
  });

  @override
  State<ZoomHintOverlay> createState() => _ZoomHintOverlayState();
}

class _ZoomHintOverlayState extends State<ZoomHintOverlay> with TickerProviderStateMixin {
  late AnimationController _lottieController;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  int _currentRepeat = 0;

  @override
  void initState() {
    super.initState();

    // Lottie animation controller
    _lottieController = AnimationController(vsync: this);

    // Fade out animation controller
    _fadeController = AnimationController(duration: widget.fadeOutDuration, vsync: this);

    _fadeAnimation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));

    _lottieController.addStatusListener(_onLottieAnimationStatus);
    _fadeController.addStatusListener(_onFadeAnimationStatus);
  }

  void _onLottieAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _currentRepeat++;
      if (_currentRepeat < widget.repeatCount) {
        // Repeat animation
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            _lottieController.reset();
            _lottieController.forward();
          }
        });
      } else {
        // Start fade out after last repeat
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            _fadeController.forward();
          }
        });
      }
    }
  }

  void _onFadeAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      widget.onDismissed?.call();
    }
  }

  @override
  void dispose() {
    _lottieController.removeStatusListener(_onLottieAnimationStatus);
    _fadeController.removeStatusListener(_onFadeAnimationStatus);
    _lottieController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.semanticLabel,
      liveRegion: true,
      child: AnimatedBuilder(
        animation: _fadeAnimation,
        builder: (context, child) {
          return Opacity(
            opacity: _fadeAnimation.value,
            child: Center(
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(color: Colors.grey.withAlpha(200), borderRadius: BorderRadius.circular(24)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Lottie.asset(
                  'assets/pinch_out.json',
                  package: 'pdf_viewer_plus',
                  controller: _lottieController,
                  width: 100,
                  height: 100,
                  fit: BoxFit.contain,
                  onLoaded: (composition) {
                    _lottieController.duration = composition.duration;
                    _lottieController.forward();
                  },
                ),
              ),
            ),
          ),
          );
        },
      ),
    );
  }
}
