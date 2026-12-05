/// Real-time brightness level bar.
library;

import 'package:flutter/material.dart';

/// Horizontal bar that visualises a brightness value (0 – 255).
class BrightnessBar extends StatelessWidget {
  /// Current brightness (0 – 255).
  final double brightness;

  /// Threshold at which LED is considered ON.
  final double? threshold;

  const BrightnessBar({
    super.key,
    required this.brightness,
    required this.threshold,
  });

  @override
  Widget build(BuildContext context) {
    final fraction = (brightness / 255.0).clamp(0.0, 1.0);
    final thresholdFraction = (threshold ?? 0) / 255.0;
    final isAbove = threshold != null && brightness >= threshold!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'LED contrast',
              style: TextStyle(
                color: Color(0xFF52685C),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              brightness.toStringAsFixed(0),
              style: TextStyle(
                color: isAbove
                    ? const Color(0xFF1B7A4B)
                    : const Color(0xFF52685C),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        SizedBox(
          height: 10,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth;
              return Stack(
                children: [
                  // Background.
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5EFE9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  // Fill.
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 100),
                    width: maxWidth * fraction,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      gradient: LinearGradient(
                        colors: isAbove
                            ? [
                                const Color(0xFF22C55E),
                                const Color(0xFF1B7A4B),
                              ]
                            : [
                                const Color(0xFF9BB5A6),
                                const Color(0xFF83A090),
                              ],
                      ),
                    ),
                  ),
                  if (threshold != null)
                    Positioned(
                      left: (maxWidth * thresholdFraction - 1)
                          .clamp(0.0, maxWidth - 2),
                      top: 0,
                      bottom: 0,
                      child: Container(
                        width: 2,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD97706),
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
