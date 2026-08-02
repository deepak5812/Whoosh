import 'dart:async';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:nearby_connections/nearby_connections.dart';

import '../models/peer_device.dart';
import 'socket_transfer_service.dart';

typedef PeerDiscoveredCallback = void Function(PeerDevice device);
typedef PeerLostCallback = void Function(String deviceId);
typedef ConnectionInitiatedCallback = void Function(String endId, ConnectionInfo info);

class NearbyService {
  static const String serviceId = 'com.sharen.p2p';
  final Strategy strategy = Strategy.P2P_STAR;

  final Map<String, PeerDevice> _discoveredPeers = {};
  String? _connectedEndpointId;
  String? _myDeviceName;

  Future<String> getDeviceName() async {
    if (_myDeviceName != null) return _myDeviceName!;
    final deviceInfo = DeviceInfoPlugin();
    try {
      if (Platform.isAndroid) {
        final android = await deviceInfo.androidInfo;
        _myDeviceName = '${android.manufacturer} ${android.model}';
      } else if (Platform.isIOS) {
        final ios = await deviceInfo.iosInfo;
        _myDeviceName = ios.name;
      } else if (Platform.isMacOS) {
        final mac = await deviceInfo.macOsInfo;
        _myDeviceName = mac.computerName;
      }
    } catch (_) {
      _myDeviceName = 'Whoosh App';
    }
    return _myDeviceName!;
  }

  // --- ADVERTISING (RECEIVER) ---
  // Encodes the device name + local IP into the advertising name so that
  // the discovering peer can extract the IP address for direct TCP transfer.
  // Format: "DeviceName|192.168.1.x"
  Future<bool> startAdvertising({
    required ConnectionInitiatedCallback onConnectionInitiated,
    required void Function(String endId) onDisconnected,
    String? localIpAddress,
  }) async {
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    try {
      final baseName = await getDeviceName();
      // Embed IP address in the advertising name if available
      final advertisingName = (localIpAddress != null && localIpAddress.isNotEmpty)
          ? '$baseName|$localIpAddress'
          : baseName;
      return await Nearby().startAdvertising(
        advertisingName,
        strategy,
        onConnectionInitiated: (endId, info) {
          onConnectionInitiated(endId, info);
        },
        onConnectionResult: (endId, status) {
          if (status == Status.CONNECTED) {
            _connectedEndpointId = endId;
          }
        },
        onDisconnected: (endId) {
          if (_connectedEndpointId == endId) _connectedEndpointId = null;
          onDisconnected(endId);
        },
        serviceId: serviceId,
      );
    } catch (e) {
      return false;
    }
  }

  /// Parses a peer name that may contain an embedded IP address.
  /// Returns a record of (displayName, ipAddress).
  /// If no IP is embedded, ipAddress will be null.
  static ({String displayName, String? ipAddress}) parseAdvertisingName(String rawName) {
    final parts = rawName.split('|');
    if (parts.length >= 2) {
      final possibleIp = parts.last.trim();
      // Basic IPv4 validation
      final ipPattern = RegExp(r'^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$');
      if (ipPattern.hasMatch(possibleIp)) {
        return (displayName: parts.sublist(0, parts.length - 1).join('|'), ipAddress: possibleIp);
      }
    }
    return (displayName: rawName, ipAddress: null);
  }

  Future<void> stopAdvertising() async {
    try {
      await Nearby().stopAdvertising();
    } catch (_) {}
  }

  // --- DISCOVERY (SENDER) ---
  Future<bool> startDiscovery({
    required PeerDiscoveredCallback onPeerFound,
    required PeerLostCallback onPeerLost,
  }) async {
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    try {
      _discoveredPeers.clear();
      final name = await getDeviceName();
      return await Nearby().startDiscovery(
        name,
        strategy,
        onEndpointFound: (endId, rawName, serviceId) {
          // Parse the advertising name to extract embedded IP (if any)
          final parsed = NearbyService.parseAdvertisingName(rawName);
          final peer = PeerDevice(
            id: endId,
            name: parsed.displayName,
            // If IP was embedded, use TCP socket for transfer; otherwise rely on Nearby
            ipAddress: parsed.ipAddress,
            port: parsed.ipAddress != null ? SocketTransferService.defaultPort : null,
            connectionType: parsed.ipAddress != null
                ? PeerConnectionType.tcpSocket
                : PeerConnectionType.nearbyApi,
            status: PeerConnectionStatus.available,
          );
          _discoveredPeers[endId] = peer;
          onPeerFound(peer);
        },
        onEndpointLost: (endId) {
          _discoveredPeers.remove(endId);
          if (endId != null) onPeerLost(endId);
        },
        serviceId: serviceId,
      );
    } catch (e) {
      return false;
    }
  }

  Future<void> stopDiscovery() async {
    try {
      await Nearby().stopDiscovery();
    } catch (_) {}
  }

  // --- CONNECTION HANDSHAKE ---
  Future<bool> requestConnection({
    required String endpointId,
    required ConnectionInitiatedCallback onConnectionInitiated,
    required void Function(String endId) onDisconnected,
  }) async {
    try {
      final name = await getDeviceName();
      return await Nearby().requestConnection(
        name,
        endpointId,
        onConnectionInitiated: onConnectionInitiated,
        onConnectionResult: (endId, status) {
          if (status == Status.CONNECTED) {
            _connectedEndpointId = endId;
          }
        },
        onDisconnected: (endId) {
          if (_connectedEndpointId == endId) _connectedEndpointId = null;
          onDisconnected(endId);
        },
      );
    } catch (e) {
      return false;
    }
  }

  Future<bool> acceptConnection({
    required String endpointId,
    required void Function(String endId, Payload payload) onPayloadReceived,
  }) async {
    try {
      return await Nearby().acceptConnection(
        endpointId,
        onPayLoadRecieved: (endId, payload) {
          onPayloadReceived(endId, payload);
        },
      );
    } catch (e) {
      return false;
    }
  }

  Future<bool> rejectConnection(String endpointId) async {
    try {
      return await Nearby().rejectConnection(endpointId);
    } catch (e) {
      return false;
    }
  }

  Future<void> stopAllEndpoints() async {
    try {
      await Nearby().stopAllEndpoints();
      _connectedEndpointId = null;
    } catch (_) {}
  }
}
