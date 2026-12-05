import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/detection_provider.dart';
import '../widgets/message_card.dart';
import 'detection_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final receiver = context.watch<DetectionProvider>();
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth > 600 ? 32.0 : 20.0;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF4EE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.sensors,
                color: Color(0xFF1B7A4B),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Text('VLC Receiver'),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: 'Settings',
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFFF0F6F2),
                foregroundColor: const Color(0xFF112219),
              ),
              icon: const Icon(Icons.tune),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 20,
              ),
              children: [
                // ── Hero Receiver Card ─────────────────────────────
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFE6F3EB), Color(0xFFF3F9F5)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFC8E2D2)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1B7A4B).withValues(alpha: 0.06),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFC8E2D2)),
                        ),
                        child: Icon(
                          Icons.light_mode_outlined,
                          color: theme.colorScheme.primary,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Read an LED signal',
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Aim your back camera at the ESP32 LED to receive its message.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF3D5A4C),
                        ),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: screenWidth < 400 ? double.infinity : null,
                        child: FilledButton.icon(
                          icon: const Icon(Icons.videocam_outlined),
                          label: const Text('Open receiver'),
                          onPressed: () {
                            unawaited(
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const DetectionScreen(),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ── ESP32 Setup Guide ──────────────────────────────
                Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFDCE8E0)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Theme(
                    data: theme.copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF4EE),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.cable_outlined,
                          color: Color(0xFF1B7A4B),
                          size: 20,
                        ),
                      ),
                      title: const Text(
                        'ESP32 setup',
                        style: TextStyle(
                          color: Color(0xFF112219),
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      children: const [
                        Divider(color: Color(0xFFE8F0EB), height: 1),
                        ListTile(
                          contentPadding: EdgeInsets.only(top: 6),
                          title: Text(
                            'Wire the LED',
                            style: TextStyle(
                              color: Color(0xFF112219),
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            'Connect GPIO 4 through a 220–330 Ω resistor to the LED anode. Connect the cathode to GND.',
                            style: TextStyle(
                              color: Color(0xFF52685C),
                              fontSize: 13,
                            ),
                          ),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Send the test message',
                            style: TextStyle(
                              color: Color(0xFF112219),
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            'Upload the ESP32 VLC sketch. Open the receiver, aim at the LED, then press EN on the board. The sketch repeats IOT by default.',
                            style: TextStyle(
                              color: Color(0xFF52685C),
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ── Verified Messages Header ───────────────────────
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            'Verified messages',
                            style: theme.textTheme.titleLarge,
                          ),
                          if (receiver.messages.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF4EE),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${receiver.messages.length}',
                                style: const TextStyle(
                                  color: Color(0xFF1B7A4B),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (receiver.messages.isNotEmpty)
                      TextButton.icon(
                        onPressed: receiver.clearMessages,
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Clear'),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF52685C),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),

                if (receiver.messages.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 28,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFDCE8E0)),
                    ),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.mark_chat_read_outlined,
                          size: 32,
                          color: Color(0xFF8AA696),
                        ),
                        SizedBox(height: 10),
                        Text(
                          'Received messages will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF52685C),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                for (final message in receiver.messages)
                  MessageCard(message: message),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
