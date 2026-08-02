import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../data/models/file_category.dart';
import '../../../../data/services/storage_service.dart';

// Use open_filex only on mobile/desktop supported platforms
import 'open_file_helper_stub.dart'
    if (dart.library.io) 'open_file_helper.dart';

class StorageViewModel extends ChangeNotifier {
  final StorageService _storageService;

  FileCategoryType _selectedCategory = FileCategoryType.photos;
  FileCategoryType get selectedCategory => _selectedCategory;

  Map<FileCategoryType, List<File>> _categorizedFiles = {};
  Map<FileCategoryType, List<File>> get categorizedFiles => _categorizedFiles;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  StorageViewModel({required this._storageService}) {
    loadFiles();
  }

  Future<void> loadFiles() async {
    _isLoading = true;
    notifyListeners();

    try {
      _categorizedFiles = await _storageService.getAllReceivedFiles();
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }

  void selectCategory(FileCategoryType category) {
    _selectedCategory = category;
    notifyListeners();
  }

  List<File> get currentCategoryFiles {
    return _categorizedFiles[_selectedCategory] ?? [];
  }

  Future<void> openFile(String path) async {
    try {
      await openFileNative(path);
    } catch (_) {}
  }

  Future<void> shareFile(String path) async {
    try {
      await Share.shareXFiles([XFile(path)]);
    } catch (_) {}
  }

  Future<void> deleteFile(String path) async {
    final success = await _storageService.deleteFile(path);
    if (success) {
      await loadFiles();
    }
  }
}
