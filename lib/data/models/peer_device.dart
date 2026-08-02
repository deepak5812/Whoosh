enum PeerConnectionStatus {
  available,
  connecting,
  connected,
  rejected,
  disconnected,
}

enum PeerConnectionType {
  nearbyApi,
  tcpSocket,
}

class PeerDevice {
  final String id;
  final String name;
  final String? ipAddress;
  final int? port;
  final String deviceType; // 'android', 'ios', 'desktop'
  final PeerConnectionStatus status;
  final PeerConnectionType connectionType;
  final int? rssi;
  final DateTime lastSeen;

  PeerDevice({
    required this.id,
    required this.name,
    this.ipAddress,
    this.port,
    this.deviceType = 'android',
    this.status = PeerConnectionStatus.available,
    this.connectionType = PeerConnectionType.nearbyApi,
    this.rssi,
    DateTime? lastSeen,
  }) : lastSeen = lastSeen ?? DateTime.now();

  PeerDevice copyWith({
    String? id,
    String? name,
    String? ipAddress,
    int? port,
    String? deviceType,
    PeerConnectionStatus? status,
    PeerConnectionType? connectionType,
    int? rssi,
    DateTime? lastSeen,
  }) {
    return PeerDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      ipAddress: ipAddress ?? this.ipAddress,
      port: port ?? this.port,
      deviceType: deviceType ?? this.deviceType,
      status: status ?? this.status,
      connectionType: connectionType ?? this.connectionType,
      rssi: rssi ?? this.rssi,
      lastSeen: lastSeen ?? this.lastSeen,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'ipAddress': ipAddress,
      'port': port,
      'deviceType': deviceType,
      'connectionType': connectionType.name,
    };
  }

  factory PeerDevice.fromJson(Map<String, dynamic> json) {
    return PeerDevice(
      id: json['id'] as String,
      name: json['name'] as String,
      ipAddress: json['ipAddress'] as String?,
      port: json['port'] as int?,
      deviceType: json['deviceType'] as String? ?? 'android',
      connectionType: json['connectionType'] == 'tcpSocket'
          ? PeerConnectionType.tcpSocket
          : PeerConnectionType.nearbyApi,
    );
  }
}
