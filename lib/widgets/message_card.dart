/// Card widget for displaying a decoded VLC message.
library;

import 'package:flutter/material.dart';

import '../models/detection_result.dart';

/// A stylised card showing a [DecodedMessage].
class MessageCard extends StatelessWidget {
  final DecodedMessage message;

  const MessageCard({super.key, required this.message});

  String _formatTime(DateTime t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    final s = t.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDCE8E0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF112219).withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF4EE),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.message_outlined,
                    color: Color(0xFF1B7A4B),
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message.text,
                    style: const TextStyle(
                      color: Color(0xFF112219),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F8F5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _formatTime(message.timestamp),
                    style: const TextStyle(
                      color: Color(0xFF52685C),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F9F6),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE5EFE9)),
              ),
              child: Text(
                message.bitPattern,
                style: const TextStyle(
                  color: Color(0xFF52685C),
                  fontSize: 11,
                  fontFamily: 'monospace',
                  letterSpacing: 1,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
