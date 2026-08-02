import 'package:flutter/material.dart';

/// Mobile-only QR scanner widget built with mobile_scanner.
/// On macOS/desktop this file is never imported.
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
  @override
  Widget build(BuildContext context) {
    // Return manual IP input as scanner is not available in this stub
    return const Center(child: Text('QR Scanner not available on this platform'));
  }
}
