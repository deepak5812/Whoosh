import 'transfer_item.dart';

class TransferBatch {
  final String batchId;
  final String peerId;
  final String peerName;
  final TransferDirection direction;
  final List<TransferItem> items;
  final DateTime startTime;

  TransferBatch({
    required this.batchId,
    required this.peerId,
    required this.peerName,
    required this.direction,
    required this.items,
    DateTime? startTime,
  }) : startTime = startTime ?? DateTime.now();

  int get totalSize => items.fold(0, (sum, item) => sum + item.size);

  int get totalBytesTransferred => items.fold(0, (sum, item) => sum + item.bytesTransferred);

  double get overallProgress {
    if (totalSize <= 0) return 0.0;
    return (totalBytesTransferred / totalSize).clamp(0.0, 1.0);
  }

  int get overallProgressPercentage => (overallProgress * 100).toInt();

  double get currentSpeedBytesPerSec {
    final activeItems = items.where((i) => i.status == TransferStatus.transferring);
    if (activeItems.isEmpty) return 0.0;
    return activeItems.fold(0.0, (sum, i) => sum + i.speedBytesPerSec);
  }

  double get currentSpeedMBps => currentSpeedBytesPerSec / (1024 * 1024);

  Duration? get estimatedTimeRemaining {
    final speed = currentSpeedBytesPerSec;
    if (speed <= 0) return null;
    final remainingBytes = totalSize - totalBytesTransferred;
    if (remainingBytes <= 0) return Duration.zero;
    return Duration(seconds: (remainingBytes / speed).ceil());
  }

  bool get isFinished {
    return items.every((i) =>
        i.status == TransferStatus.completed ||
        i.status == TransferStatus.failed ||
        i.status == TransferStatus.cancelled);
  }

  bool get isPaused {
    return items.any((i) => i.status == TransferStatus.paused) &&
        !items.any((i) => i.status == TransferStatus.transferring);
  }

  TransferBatch copyWith({
    String? batchId,
    String? peerId,
    String? peerName,
    TransferDirection? direction,
    List<TransferItem>? items,
    DateTime? startTime,
  }) {
    return TransferBatch(
      batchId: batchId ?? this.batchId,
      peerId: peerId ?? this.peerId,
      peerName: peerName ?? this.peerName,
      direction: direction ?? this.direction,
      items: items ?? this.items,
      startTime: startTime ?? this.startTime,
    );
  }
}
