import 'package:flutter/material.dart';
import '../../../../data/models/transfer_item.dart';
import '../../../../data/repositories/history_repository.dart';

enum HistoryFilter {
  all,
  sent,
  received,
}

class HistoryViewModel extends ChangeNotifier {
  final HistoryRepository _historyRepository;

  HistoryFilter _filter = HistoryFilter.all;
  HistoryFilter get filter => _filter;

  List<TransferItem> _historyItems = [];
  List<TransferItem> get historyItems => _historyItems;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  HistoryViewModel({required this._historyRepository}) {
    loadHistory();
  }

  Future<void> loadHistory() async {
    _isLoading = true;
    notifyListeners();

    try {
      if (_filter == HistoryFilter.sent) {
        _historyItems = await _historyRepository.getHistoryByDirection(TransferDirection.sent);
      } else if (_filter == HistoryFilter.received) {
        _historyItems = await _historyRepository.getHistoryByDirection(TransferDirection.received);
      } else {
        _historyItems = await _historyRepository.getAllHistory();
      }
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }

  void setFilter(HistoryFilter filter) {
    _filter = filter;
    loadHistory();
  }

  Future<void> clearAll() async {
    await _historyRepository.clearHistory();
    await loadHistory();
  }

  Future<void> deleteItem(String id) async {
    await _historyRepository.deleteHistoryItem(id);
    await loadHistory();
  }
}
