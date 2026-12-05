/// Settings screen for configuring detection parameters and model loading.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/detection_provider.dart';
import '../services/led_detector_service.dart';

/// Allows the user to configure detection mode, LED contrast sensitivity,
/// and manage TFLite model files.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _pathController;
  late TextEditingController _urlController;

  @override
  void initState() {
    super.initState();
    final provider = context.read<DetectionProvider>();
    _pathController = TextEditingController(text: provider.modelPath);
    _urlController = TextEditingController(text: provider.modelUrl);
  }

  @override
  void dispose() {
    _pathController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth > 600 ? 32.0 : 16.0;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Settings'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Consumer<DetectionProvider>(
              builder: (context, provider, _) {
                final clampedSensitivity =
                    provider.sensitivity.clamp(8.0, 80.0);

                return ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: 16,
                  ),
                  children: [
                    // ── Detection Mode ────────────────────────────
                    _sectionTitle('Detection Mode'),
                    const SizedBox(height: 8),
                    _modeCard(
                      title: 'Built-in (Contrast)',
                      subtitle: 'Works out of the box — no model needed',
                      icon: Icons.lightbulb_outline,
                      selected:
                          provider.detectionMode == DetectionMode.builtIn,
                      onTap: () =>
                          provider.setDetectionMode(DetectionMode.builtIn),
                    ),
                    const SizedBox(height: 10),
                    _modeCard(
                      title: 'AI Model (TFLite)',
                      subtitle: provider.isModelLoaded
                          ? 'Model loaded ✓'
                          : 'Requires a .tflite model file',
                      icon: Icons.memory,
                      selected:
                          provider.detectionMode == DetectionMode.tfliteModel,
                      onTap: () =>
                          provider.setDetectionMode(DetectionMode.tfliteModel),
                    ),

                    const SizedBox(height: 24),

                    // ── Model Management ──────────────────────────
                    _sectionTitle('Model Management'),
                    const SizedBox(height: 8),
                    _card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _pathController,
                            style: const TextStyle(
                              color: Color(0xFF112219),
                              fontSize: 13,
                            ),
                            decoration: _inputDecoration(
                              'Model file path',
                              hint: '/path/to/model.tflite',
                            ),
                            onChanged: provider.setModelPath,
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: _buttonStyle(),
                              onPressed: () => provider.loadModelFromPath(),
                              icon: const Icon(Icons.folder_open, size: 18),
                              label: const Text('Load from Path'),
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _urlController,
                            style: const TextStyle(
                              color: Color(0xFF112219),
                              fontSize: 13,
                            ),
                            decoration: _inputDecoration(
                              'Model URL',
                              hint: 'https://example.com/model.tflite',
                            ),
                            onChanged: provider.setModelUrl,
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: _buttonStyle(),
                              onPressed: () => provider.downloadModel(),
                              icon: const Icon(Icons.download, size: 18),
                              label: const Text('Download & Load'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF1B7A4B),
                                side: const BorderSide(
                                  color: Color(0xFF1B7A4B),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () => provider.loadModelFromAsset(),
                              icon: const Icon(Icons.inventory_2, size: 18),
                              label: const Text('Load from Assets'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Place led_detector.tflite in assets/models/',
                            style: TextStyle(
                              color: Color(0xFF52685C),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Sensitivity ───────────────────────────────
                    _sectionTitle('Sensitivity (LED Contrast Threshold)'),
                    const SizedBox(height: 8),
                    _card(
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEAF4EE),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${clampedSensitivity.toStringAsFixed(0)} / 80',
                                  style: const TextStyle(
                                    color: Color(0xFF1B7A4B),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const Text(
                                'Higher = less sensitive',
                                style: TextStyle(
                                  color: Color(0xFF52685C),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: clampedSensitivity,
                            min: 8.0,
                            max: 80.0,
                            divisions: 36,
                            activeColor: const Color(0xFF1B7A4B),
                            inactiveColor: const Color(0xFFDCE8E0),
                            onChanged: provider.setSensitivity,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    // ── Reset ─────────────────────────────────────
                    Center(
                      child: TextButton.icon(
                        onPressed: () {
                          provider.resetSettings();
                          _pathController.clear();
                          _urlController.clear();
                        },
                        icon: const Icon(
                          Icons.restore,
                          color: Color(0xFFC62828),
                        ),
                        label: const Text(
                          'Reset to Defaults',
                          style: TextStyle(
                            color: Color(0xFFC62828),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ─── Helper builders ──────────────────────────────────────────────

  Widget _sectionTitle(String text) => Text(
        text,
        style: const TextStyle(
          color: Color(0xFF112219),
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      );

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFDCE8E0)),
        ),
        child: child,
      );

  Widget _modeCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEAF4EE) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? const Color(0xFF1B7A4B)
                : const Color(0xFFDCE8E0),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: selected ? Colors.white : const Color(0xFFF3F8F5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: selected
                    ? const Color(0xFF1B7A4B)
                    : const Color(0xFF52685C),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xFF112219),
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFF52685C),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(
                Icons.check_circle,
                color: Color(0xFF1B7A4B),
                size: 22,
              ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: Color(0xFF52685C), fontSize: 13),
      hintStyle: const TextStyle(color: Color(0xFF8AA696), fontSize: 12),
      filled: true,
      fillColor: const Color(0xFFF5F9F6),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFDCE8E0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF1B7A4B), width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }

  ButtonStyle _buttonStyle() => ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF1B7A4B),
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      );
}
