import 'package:flutter/material.dart';
import '../../../../data/models/peer_device.dart';
import '../../../../data/models/transfer_batch.dart';
import '../../../../data/models/transfer_item.dart';
import '../../../../data/repositories/history_repository.dart';
import '../../../../data/services/socket_transfer_service.dart';

class TransferViewModel extends ChangeNotifier {
  final SocketTransferService _socketTransferService;
  final HistoryRepository _historyRepository;

  TransferBatch? _activeBatch;
  TransferBatch? get activeBatch => _activeBatch;

  bool _isTransferring = false;
  bool get isTransferring => _isTransferring;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  bool _isCompleted = false;
  bool get isCompleted => _isCompleted;

  TransferViewModel({
    required this._socketTransferService,
    required this._historyRepository,
  });

  void reset() {
    _activeBatch = null;
    _isTransferring = false;
    _isCompleted = false;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> startSending({
    required PeerDevice targetPeer,
    required List<TransferItem> items,
  }) async {
    _isTransferring = true;
    _isCompleted = false;
    _errorMessage = null;
    notifyListeners();

    await _socketTransferService.sendBatch(
      peer: targetPeer,
      items: items,
      onProgress: (batch) {
        _activeBatch = batch;
        notifyListeners();
      },
      onCompleted: (batch) async {
        _activeBatch = batch;
        _isTransferring = false;
        _isCompleted = true;
        await _historyRepository.addBatchTransfers(batch.items);
        notifyListeners();
      },
      onError: (err) {
        _errorMessage = err;
        _isTransferring = false;
        notifyListeners();
      },
    );
  }

  void updateReceivingBatch(TransferBatch batch) {
    _activeBatch = batch;
    _isTransferring = !batch.isFinished;
    _isCompleted = batch.isFinished;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> completeReceivingBatch(TransferBatch batch) async {
    _activeBatch = batch;
    _isTransferring = false;
    _isCompleted = true;
    await _historyRepository.addBatchTransfers(batch.items);
    notifyListeners();
  }

  void setReceivingError(String err) {
    _errorMessage = err;
    _isTransferring = false;
    notifyListeners();
  }

  void pause() {
    _socketTransferService.pauseTransfer();
    notifyListeners();
  }

  void resume() {
    _socketTransferService.resumeTransfer();
    notifyListeners();
  }

  void cancel() {
    _socketTransferService.cancelTransfer();
    _isTransferring = false;
    notifyListeners();
  }
}
