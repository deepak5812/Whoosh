import 'package:flutter/material.dart';
import '../../../../data/repositories/history_repository.dart';
import '../../../../data/services/permission_service.dart';

class HomeViewModel extends ChangeNotifier with WidgetsBindingObserver {
  final PermissionService _permissionService;
  final HistoryRepository _historyRepository;

  PermissionState? _permissionState;
  PermissionState? get permissionState => _permissionState;

  int _totalSentBytes = 0;
  int get totalSentBytes => _totalSentBytes;

  int _totalReceivedBytes = 0;
  int get totalReceivedBytes => _totalReceivedBytes;

  int _totalFilesTransferred = 0;
  int get totalFilesTransferred => _totalFilesTransferred;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  HomeViewModel({
    required this._permissionService,
    required this._historyRepository,
  }) {
    // Register lifecycle observer so we can re-check permissions when the
    // user returns from Android Settings after granting permissions.
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  /// Called automatically when the app resumes from background.
  /// This ensures the permission banner dismisses as soon as the user
  /// grants permissions in the system settings and returns to the app.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refresh();
    }
  }

  Future<void> refresh() async {
    _isLoading = true;
    notifyListeners();

    try {
      _permissionState = await _permissionService.checkPermissions();
      final stats = await _historyRepository.getTransferStats();
      _totalSentBytes = stats['totalSentBytes'] as int? ?? 0;
      _totalReceivedBytes = stats['totalReceivedBytes'] as int? ?? 0;
      _totalFilesTransferred = stats['totalFilesTransferred'] as int? ?? 0;
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }

  Future<void> requestPermissions() async {
    _permissionState = await _permissionService.requestTransferPermissions();
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
