import 'package:flutter/material.dart';
import '../../../../data/models/file_category.dart';
import '../../../../data/services/file_picker_service.dart';

class FilePickerViewModel extends ChangeNotifier {
  final FilePickerService _filePickerService;

  FileCategoryType _selectedCategory = FileCategoryType.photos;
  FileCategoryType get selectedCategory => _selectedCategory;

  final List<SelectedFile> _selectedFiles = [];
  List<SelectedFile> get selectedFiles => List.unmodifiable(_selectedFiles);

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  FilePickerViewModel({required this._filePickerService});

  void selectCategory(FileCategoryType category) {
    _selectedCategory = category;
    notifyListeners();
  }

  int get totalSelectedCount => _selectedFiles.length;

  int get totalSelectedSize => _selectedFiles.fold(0, (sum, f) => sum + f.size);

  void toggleFile(SelectedFile file) {
    final index = _selectedFiles.indexWhere((f) => f.path == file.path);
    if (index >= 0) {
      _selectedFiles.removeAt(index);
    } else {
      _selectedFiles.add(file);
    }
    notifyListeners();
  }

  bool isSelected(String path) {
    return _selectedFiles.any((f) => f.path == path);
  }

  void clearSelection() {
    _selectedFiles.clear();
    notifyListeners();
  }

  Future<void> pickSystemFiles() async {
    _isLoading = true;
    notifyListeners();

    try {
      final picked = await _filePickerService.pickFiles(allowMultiple: true);
      for (final file in picked) {
        if (!isSelected(file.path)) {
          _selectedFiles.add(file);
        }
      }
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }
}
