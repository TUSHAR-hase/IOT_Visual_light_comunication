/// Live camera detection screen with real-time LED detection overlay.
library;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/packet_delivery_run.dart';
import '../providers/detection_provider.dart';
import '../widgets/blink_indicator.dart';
import '../widgets/brightness_bar.dart';
import '../widgets/message_card.dart';

/// Camera-based real-time LED detection screen.
class DetectionScreen extends StatefulWidget {
  const DetectionScreen({super.key});

  @override
  State<DetectionScreen> createState() => _DetectionScreenState();
}

class _DetectionScreenState extends State<DetectionScreen> {
  final TextEditingController _totalSentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Auto-start camera and detection when entering the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DetectionProvider>().openCamera();
    });
  }

  @override
  void dispose() {
    _totalSentController.dispose();
    // We intentionally do NOT stop detection here so the provider keeps
    // running if the user navigates back.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF8),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF112219)),
          onPressed: () {
            context.read<DetectionProvider>().closeCamera();
            Navigator.pop(context);
          },
        ),
        title: const Text(
          'Live Detection',
          style: TextStyle(
            color: Color(0xFF112219),
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          Consumer<DetectionProvider>(
            builder: (context, p, _) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Rescan',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFF0F6F2),
                    ),
                    icon: const Icon(
                      Icons.refresh,
                      color: Color(0xFF112219),
                    ),
                    onPressed: p.rescan,
                  ),
                  const SizedBox(width: 6),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFEAF4EE),
                      ),
                      icon: Icon(
                        p.isDetecting ? Icons.pause : Icons.play_arrow,
                        color: const Color(0xFF1B7A4B),
                      ),
                      onPressed: () {
                        if (p.isDetecting) {
                          p.stopDetection();
                        } else {
                          p.openCamera();
                        }
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Consumer<DetectionProvider>(
          builder: (context, provider, _) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final isLandscape =
                    constraints.maxWidth > constraints.maxHeight &&
                        constraints.maxWidth >= 600;

                if (isLandscape) {
                  return Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: _cameraPreview(provider, isLandscape: true),
                        ),
                      ),
                      Expanded(
                        flex: 5,
                        child: _receiverDetailsList(provider),
                      ),
                    ],
                  );
                }

                return Column(
                  children: [
                    // Camera preview – top half of screen.
                    Expanded(
                      flex: 5,
                      child: _cameraPreview(provider, isLandscape: false),
                    ),

                    // Status, delivery test & decoded messages area.
                    Expanded(
                      flex: 5,
                      child: _receiverDetailsList(provider),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _receiverDetailsList(DetectionProvider provider) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        _statusPanel(provider),
        _deliveryTestPanel(provider),
        _messagesPanel(provider),
      ],
    );
  }

  Widget _statusPanel(DetectionProvider provider) {
    final isLedOn = provider.signalOn;
    final expected = provider.expectedBits;
    final received = provider.receivedBits;
    final progress = (expected != null && expected > 0)
        ? (received / expected).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCE8E0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF112219).withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // LED state & live fps badge.
          Row(
            children: [
              BlinkIndicator(isOn: isLedOn),
              const SizedBox(width: 10),
              Text(
                isLedOn ? 'LED ON' : 'LED OFF',
                style: TextStyle(
                  color: isLedOn
                      ? const Color(0xFF1B7A4B)
                      : const Color(0xFF52685C),
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const Spacer(),
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF4EE),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${provider.statusText} • ${provider.fps} fps',
                    style: const TextStyle(
                      color: Color(0xFF1B7A4B),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                    softWrap: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Full decoder state (no truncation).
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F9F6),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE5EFE9)),
            ),
            child: Text(
              provider.decoderState,
              style: const TextStyle(
                color: Color(0xFF112219),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              softWrap: true,
            ),
          ),
          const SizedBox(height: 10),

          // Signal bar.
          BrightnessBar(
            brightness: provider.signal,
            threshold: provider.signalThreshold,
          ),
          const SizedBox(height: 10),

          // Framing detail & bit count (full visibility, no ellipsis).
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  provider.framingDetail.isNotEmpty
                      ? provider.framingDetail
                      : 'Source: ${provider.signalSource}',
                  style: const TextStyle(
                    color: Color(0xFF52685C),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                  softWrap: true,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF4EE),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCBE0D3)),
                ),
                child: Text(
                  expected != null
                      ? '$received / $expected bits'
                      : '$received bits',
                  style: const TextStyle(
                    color: Color(0xFF1B7A4B),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (expected != null && expected > 0) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: const Color(0xFFE5EFE9),
                valueColor:
                    const AlwaysStoppedAnimation<Color>(Color(0xFF1B7A4B)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _deliveryTestPanel(DetectionProvider provider) {
    final PacketDeliveryRun run = provider.deliveryRun;
    final canEnterTotal = !run.isRunning && run.verified != null;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCE8E0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Packet Delivery Test',
                  style: TextStyle(
                    color: Color(0xFF112219),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (run.isRunning)
                OutlinedButton.icon(
                  onPressed: provider.stopDeliveryRun,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFC62828),
                    side: const BorderSide(color: Color(0xFFC62828)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.stop, size: 16),
                  label: const Text(
                    'Stop test',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                )
              else
                FilledButton.icon(
                  onPressed: () {
                    _totalSentController.clear();
                    provider.startDeliveryRun();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1B7A4B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow, size: 16),
                  label: const Text(
                    'Start test',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _metricTile(
                  label: 'Total sent',
                  value: run.totalSent?.toString() ?? '—',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _metricTile(
                  label: 'Verified',
                  value: run.verified?.toString() ?? '—',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _metricTile(
                  label: 'Delivery rate',
                  value: run.deliveryRate != null
                      ? '${run.deliveryRate!.toStringAsFixed(1)}%'
                      : '—',
                  highlight: run.deliveryRate != null,
                ),
              ),
            ],
          ),
          if (canEnterTotal) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _totalSentController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(
                      color: Color(0xFF112219),
                      fontSize: 13,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Enter Total sent (e.g. 10)',
                      hintStyle: const TextStyle(
                        color: Color(0xFF8AA696),
                        fontSize: 12,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF5F9F6),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Color(0xFFDCE8E0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(
                          color: Color(0xFF1B7A4B),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    final sent = int.tryParse(_totalSentController.text.trim());
                    if (sent != null) {
                      provider.setDeliveryTotal(sent);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B7A4B),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Apply',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _metricTile({
    required String label,
    required String value,
    bool highlight = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFFEAF4EE) : const Color(0xFFF5F9F6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlight ? const Color(0xFFC8E2D2) : const Color(0xFFE5EFE9),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF52685C),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: highlight
                  ? const Color(0xFF1B7A4B)
                  : const Color(0xFF112219),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _messagesPanel(DetectionProvider provider) {
    return Container(
      color: const Color(0xFFF7FAF8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Row(
              children: [
                const Text(
                  'Decoded Messages',
                  style: TextStyle(
                    color: Color(0xFF112219),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (provider.messages.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF4EE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${provider.messages.length}',
                      style: const TextStyle(
                        color: Color(0xFF1B7A4B),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (provider.messages.isEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFDCE8E0)),
              ),
              child: const Text(
                'Waiting for data…',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF52685C),
                  fontSize: 13,
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: provider.messages.length,
              itemBuilder: (context, index) =>
                  MessageCard(message: provider.messages[index]),
            ),
        ],
      ),
    );
  }

  Widget _cameraPreview(
    DetectionProvider provider, {
    required bool isLandscape,
  }) {
    if (!provider.isCameraInitialized ||
        provider.cameraController == null ||
        !provider.cameraController!.value.isInitialized) {
      return Container(
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4EE),
          borderRadius: isLandscape
              ? BorderRadius.circular(16)
              : const BorderRadius.vertical(bottom: Radius.circular(20)),
        ),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF1B7A4B)),
              SizedBox(height: 16),
              Text(
                'Initializing camera…',
                style: TextStyle(
                  color: Color(0xFF112219),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: isLandscape
          ? BorderRadius.circular(16)
          : const BorderRadius.vertical(bottom: Radius.circular(20)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(provider.cameraController!),
          // Central crosshair overlay.
          Center(
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: (provider.lastResult?.isLedOn ?? false)
                      ? const Color(0xFF00E676)
                      : Colors.white24,
                  width: 2,
                ),
              ),
            ),
          ),
          // Confidence badge.
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Conf: ${((provider.lastResult?.confidence ?? 0) * 100).toStringAsFixed(0)}%',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
