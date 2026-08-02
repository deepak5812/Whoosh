import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../core/theme.dart';
import '../../../core/glass_card.dart';

/// Mobile QR scanner widget using mobile_scanner.
Widget buildQrScanner({
  required Function(String ip, int port, String name) onScanned,
}) {
  return _MobileQrScanner(onScanned: onScanned);
}

class _MobileQrScanner extends StatefulWidget {
  final Function(String ip, int port, String name) onScanned;
  const _MobileQrScanner({required this.onScanned});

  @override
  State<_MobileQrScanner> createState() => _MobileQrScannerState();
}

class _MobileQrScannerState extends State<_MobileQrScanner> {
  final MobileScannerController _controller = MobileScannerController();
  bool _detected = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_detected) return;
    for (final barcode in capture.barcodes) {
      if (barcode.rawValue != null) {
        try {
          final data = jsonDecode(barcode.rawValue!) as Map<String, dynamic>;
          if (data['app'] == 'sharen' && data['ip'] != null) {
            _detected = true;
            _controller.stop();
            widget.onScanned(
              data['ip'] as String,
              data['port'] as int? ?? 7889,
              data['name'] as String? ?? 'Nearby Peer',
            );
            break;
          }
        } catch (_) {}
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: _onDetect,
        ),
        Center(
          child: Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.secondary, width: 3),
              borderRadius: BorderRadius.circular(24),
            ),
          ),
        ),
        Positioned(
          bottom: 40,
          left: 20,
          right: 20,
          child: GlassCard(
            child: const Text(
              'Align QR code within the frame to connect automatically',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
