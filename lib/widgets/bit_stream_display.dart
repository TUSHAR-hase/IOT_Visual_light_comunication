/// Visual display of incoming bit stream.
library;

import 'package:flutter/material.dart';

/// Shows the most recent bits as coloured blocks scrolling left.
class BitStreamDisplay extends StatelessWidget {
  /// The list of bits (0 or 1).
  final List<int> bits;

  /// Maximum number of bits to display.
  final int maxVisible;

  const BitStreamDisplay({
    super.key,
    required this.bits,
    this.maxVisible = 32,
  });

  @override
  Widget build(BuildContext context) {
    final visible = bits.length > maxVisible
        ? bits.sublist(bits.length - maxVisible)
        : bits;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Bit Stream',
              style: TextStyle(
                color: Color(0xFF52685C),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '${bits.length} bits',
              style: const TextStyle(
                color: Color(0xFF1B7A4B),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        SizedBox(
          height: 26,
          child: visible.isEmpty
              ? Container(
                  width: double.infinity,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F8F5),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFE2ECE6)),
                  ),
                  child: const Text(
                    'No bits captured yet',
                    style: TextStyle(
                      color: Color(0xFF7B9385),
                      fontSize: 11,
                    ),
                  ),
                )
              : ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final bit = visible[index];
                    return Container(
                      width: 20,
                      height: 26,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        color: bit == 1
                            ? const Color(0xFF1B7A4B)
                            : const Color(0xFFEAF4EE),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: bit == 1
                              ? const Color(0xFF1B7A4B)
                              : const Color(0xFFCBE0D3),
                          width: 0.8,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$bit',
                        style: TextStyle(
                          color: bit == 1
                              ? Colors.white
                              : const Color(0xFF3D5A4C),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
