import 'file_category.dart';

enum TransferStatus {
  pending,
  transferring,
  paused,
  completed,
  failed,
  cancelled,
}

enum TransferDirection {
  sent,
  received,
}

class TransferItem {
  final String id;
  final String name;
  final String path;
  final int size;
  final int bytesTransferred;
  final double speedBytesPerSec; // in Bytes/sec
  final TransferStatus status;
  final TransferDirection direction;
  final FileCategoryType category;
  final String peerId;
  final String peerName;
  final DateTime timestamp;
  final String? mimeType;
  final String? errorMessage;

  TransferItem({
    required this.id,
    required this.name,
    required this.path,
    required this.size,
    this.bytesTransferred = 0,
    this.speedBytesPerSec = 0.0,
    this.status = TransferStatus.pending,
    required this.direction,
    required this.category,
    required this.peerId,
    required this.peerName,
    DateTime? timestamp,
    this.mimeType,
    this.errorMessage,
  }) : timestamp = timestamp ?? DateTime.now();

  double get progress {
    if (size <= 0) return 0.0;
    return (bytesTransferred / size).clamp(0.0, 1.0);
  }

  int get progressPercentage => (progress * 100).toInt();

  double get speedMBps => speedBytesPerSec / (1024 * 1024);

  Duration? get estimatedTimeRemaining {
    if (speedBytesPerSec <= 0 || status != TransferStatus.transferring) return null;
    final remainingBytes = size - bytesTransferred;
    if (remainingBytes <= 0) return Duration.zero;
    final seconds = remainingBytes / speedBytesPerSec;
    return Duration(seconds: seconds.ceil());
  }

  TransferItem copyWith({
    String? id,
    String? name,
    String? path,
    int? size,
    int? bytesTransferred,
    double? speedBytesPerSec,
    TransferStatus? status,
    TransferDirection? direction,
    FileCategoryType? category,
    String? peerId,
    String? peerName,
    DateTime? timestamp,
    String? mimeType,
    String? errorMessage,
  }) {
    return TransferItem(
      id: id ?? this.id,
      name: name ?? this.name,
      path: path ?? this.path,
      size: size ?? this.size,
      bytesTransferred: bytesTransferred ?? this.bytesTransferred,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      status: status ?? this.status,
      direction: direction ?? this.direction,
      category: category ?? this.category,
      peerId: peerId ?? this.peerId,
      peerName: peerName ?? this.peerName,
      timestamp: timestamp ?? this.timestamp,
      mimeType: mimeType ?? this.mimeType,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'path': path,
      'size': size,
      'bytesTransferred': bytesTransferred,
      'status': status.name,
      'direction': direction.name,
      'category': category.name,
      'peerId': peerId,
      'peerName': peerName,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'mimeType': mimeType,
      'errorMessage': errorMessage,
    };
  }

  factory TransferItem.fromMap(Map<String, dynamic> map) {
    return TransferItem(
      id: map['id'] as String,
      name: map['name'] as String,
      path: map['path'] as String,
      size: map['size'] as int,
      bytesTransferred: map['bytesTransferred'] as int? ?? 0,
      status: TransferStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => TransferStatus.completed,
      ),
      direction: map['direction'] == 'sent'
          ? TransferDirection.sent
          : TransferDirection.received,
      category: FileCategoryType.values.firstWhere(
        (e) => e.name == map['category'],
        orElse: () => FileCategoryType.others,
      ),
      peerId: map['peerId'] as String,
      peerName: map['peerName'] as String,
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
      mimeType: map['mimeType'] as String?,
      errorMessage: map['errorMessage'] as String?,
    );
  }
}
