/// Animated LED indicator widget – pulses green when LED ON is detected.
library;

import 'package:flutter/material.dart';

/// A circular dot that animates (pulses) when [isOn] is true.
class BlinkIndicator extends StatefulWidget {
  final bool isOn;
  final double size;

  const BlinkIndicator({super.key, required this.isOn, this.size = 24.0});

  @override
  State<BlinkIndicator> createState() => _BlinkIndicatorState();
}

class _BlinkIndicatorState extends State<BlinkIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.35).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void didUpdateWidget(BlinkIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOn && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.isOn && _controller.isAnimating) {
      _controller.stop();
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isOn
        ? const Color(0xFF16A34A)
        : const Color(0xFFC5D6CC);

    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        final scale = widget.isOn ? _scaleAnimation.value : 1.0;
        return Transform.scale(
          scale: scale,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              border: Border.all(
                color: widget.isOn
                    ? const Color(0xFFBBF7D0)
                    : const Color(0xFFDCE8E0),
                width: 2,
              ),
              boxShadow: widget.isOn
                  ? [
                      BoxShadow(
                        color: const Color(0xFF16A34A).withValues(alpha: 0.4),
                        blurRadius: 12,
                        spreadRadius: 3,
                      ),
                    ]
                  : null,
            ),
          ),
        );
      },
    );
  }
}
