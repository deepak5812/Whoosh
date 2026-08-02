import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/theme.dart';
import '../../../core/glass_card.dart';
import '../../../core/custom_button.dart';
import 'qr_scanner_stub.dart'
    if (dart.library.io) 'qr_scanner_mobile.dart';

class QrDisplayModal extends StatelessWidget {
  final String deviceName;
  final String ipAddress;
  final int port;

  const QrDisplayModal({
    super.key,
    required this.deviceName,
    required this.ipAddress,
    required this.port,
  });

  @override
  Widget build(BuildContext context) {
    final payload = jsonEncode({
      'app': 'sharen',
      'name': deviceName,
      'ip': ipAddress,
      'port': port,
    });

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: AppColors.bgDarkSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.qr_code_2_rounded, color: AppColors.secondary, size: 28),
                SizedBox(width: 10),
                Text(
                  'Receive via QR Code',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Scan this code on the sender device to pair instantly',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.secondary.withValues(alpha: 0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: QrImageView(
                data: payload,
                version: QrVersions.auto,
                size: 200.0,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 20),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.wifi_rounded, color: AppColors.primaryLight, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$deviceName  •  $ipAddress:$port',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Close',
              backgroundColor: Colors.white12,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

class QrScannerModal extends StatefulWidget {
  final Function(String ip, int port, String name) onScanned;

  const QrScannerModal({super.key, required this.onScanned});

  @override
  State<QrScannerModal> createState() => _QrScannerModalState();
}

class _QrScannerModalState extends State<QrScannerModal> {
  final TextEditingController _ipInputController = TextEditingController();
  // On macOS/desktop always show manual input
  bool _isManualInput = Platform.isMacOS || Platform.isLinux || Platform.isWindows;

  @override
  void dispose() {
    _ipInputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      appBar: AppBar(
        title: const Text('Connect to Device'),
        actions: [
          if (!Platform.isMacOS && !Platform.isLinux && !Platform.isWindows)
            IconButton(
              icon: Icon(_isManualInput ? Icons.qr_code_scanner : Icons.edit_note_rounded),
              onPressed: () => setState(() => _isManualInput = !_isManualInput),
              tooltip: _isManualInput ? 'Scan QR' : 'Manual IP',
            ),
        ],
      ),
      body: _isManualInput
          ? _buildManualInput()
          : buildQrScanner(
              onScanned: (ip, port, name) {
                Navigator.pop(context);
                widget.onScanned(ip, port, name);
              },
            ),
    );
  }

  Widget _buildManualInput() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.wifi_tethering_rounded, size: 60, color: AppColors.primary),
          const SizedBox(height: 16),
          const Text(
            'Connect via IP Address',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            Platform.isMacOS
                ? 'Enter the IP address shown on the mobile/receiving device'
                : 'Enter the IP address shown on the recipient device',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _ipInputController,
            keyboardType: TextInputType.url,
            style: const TextStyle(color: Colors.white, fontSize: 16),
            decoration: InputDecoration(
              hintText: '192.168.1.50',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: AppColors.cardDark,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              prefixIcon: const Icon(Icons.router_rounded, color: AppColors.primary),
            ),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            label: 'Connect Directly',
            onPressed: () {
              final ip = _ipInputController.text.trim();
              if (ip.isNotEmpty) {
                Navigator.pop(context);
                widget.onScanned(ip, 7889, 'Peer ($ip)');
              }
            },
          ),
        ],
      ),
    );
  }
}
