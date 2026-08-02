import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../data/models/peer_device.dart';
import '../../../../data/models/transfer_batch.dart';
import '../../../../data/services/nearby_service.dart';
import '../../../../data/services/socket_transfer_service.dart';

enum DiscoveryRole {
  send,
  receive,
}

class IncomingRequestInfo {
  final String peerName;
  final int fileCount;
  final int totalSize;
  final Completer<bool> responseCompleter;

  IncomingRequestInfo({
    required this.peerName,
    required this.fileCount,
    required this.totalSize,
    required this.responseCompleter,
  });
}

class DiscoveryViewModel extends ChangeNotifier {
  final NearbyService _nearbyService;
  final SocketTransferService _socketTransferService;

  DiscoveryRole _role = DiscoveryRole.send;
  DiscoveryRole get role => _role;

  bool _isScanning = false;
  bool get isScanning => _isScanning;

  final List<PeerDevice> _peers = [];
  List<PeerDevice> get peers => _peers;

  String? _localIp;
  String? get localIp => _localIp;

  String? _myDeviceName;
  String? get myDeviceName => _myDeviceName;

  IncomingRequestInfo? _incomingRequest;
  IncomingRequestInfo? get incomingRequest => _incomingRequest;

  // Receiver callbacks for progress, completion, and error
  Function(TransferBatch batch)? onReceiverProgress;
  Function(TransferBatch batch)? onReceiverCompleted;
  Function(String error)? onReceiverError;

  DiscoveryViewModel({
    required this._nearbyService,
    required this._socketTransferService,
  });

  Future<void> init(DiscoveryRole role) async {
    _role = role;
    _myDeviceName = await _socketTransferService.getDeviceName();
    _localIp = await _socketTransferService.getLocalIpAddress();

    if (_role == DiscoveryRole.send) {
      await startDiscovery();
    } else {
      await startAdvertising();
    }
  }

  Future<void> startDiscovery() async {
    _isScanning = true;
    _peers.clear();
    notifyListeners();

    await _nearbyService.startDiscovery(
      onPeerFound: (device) {
        if (!_peers.any((p) => p.id == device.id)) {
          _peers.add(device);
          notifyListeners();
        }
      },
      onPeerLost: (deviceId) {
        _peers.removeWhere((p) => p.id == deviceId);
        notifyListeners();
      },
    );

    if (_localIp != null && _localIp != '127.0.0.1') {
      final parts = _localIp!.split('.');
      if (parts.length == 4) {
        final subnet = '${parts[0]}.${parts[1]}.${parts[2]}';
        _peers.add(PeerDevice(
          id: 'tcp_direct',
          name: 'Local Network Peer ($subnet.x)',
          ipAddress: _localIp,
          port: SocketTransferService.defaultPort,
          connectionType: PeerConnectionType.tcpSocket,
        ));
        notifyListeners();
      }
    }
  }

  Future<void> startAdvertising() async {
    _isScanning = true;
    notifyListeners();

    // Listen on Socket server with receiver progress routing
    _socketTransferService.startListening(
      onRequest: (peerName, fileCount, totalSize) async {
        final completer = Completer<bool>();
        _incomingRequest = IncomingRequestInfo(
          peerName: peerName,
          fileCount: fileCount,
          totalSize: totalSize,
          responseCompleter: completer,
        );
        notifyListeners();
        return await completer.future;
      },
      onProgress: (batch) {
        if (onReceiverProgress != null) {
          onReceiverProgress!(batch);
        }
      },
      onCompleted: (batch) {
        if (onReceiverCompleted != null) {
          onReceiverCompleted!(batch);
        }
      },
      onError: (err) {
        if (onReceiverError != null) {
          onReceiverError!(err);
        }
      },
    );

    await _nearbyService.startAdvertising(
      onConnectionInitiated: (endId, info) {},
      onDisconnected: (endId) {},
      localIpAddress: _localIp,
    );
  }

  void respondToRequest(bool accept) {
    if (_incomingRequest != null && !_incomingRequest!.responseCompleter.isCompleted) {
      _incomingRequest!.responseCompleter.complete(accept);
      _incomingRequest = null;
      notifyListeners();
    }
  }

  void addManualIpPeer(String ip, {int port = SocketTransferService.defaultPort}) {
    final manualPeer = PeerDevice(
      id: 'manual_$ip',
      name: 'Peer Device ($ip)',
      ipAddress: ip,
      port: port,
      connectionType: PeerConnectionType.tcpSocket,
      status: PeerConnectionStatus.available,
    );
    _peers.insert(0, manualPeer);
    notifyListeners();
  }

  Future<void> stop() async {
    _isScanning = false;
    await _nearbyService.stopDiscovery();
    await _nearbyService.stopAdvertising();
    await _socketTransferService.stopListening();
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
