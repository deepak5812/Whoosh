import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../models/file_category.dart';

class StorageService {
  Directory? _baseDownloadDir;

  Future<void> init() async {
    try {
      if (Platform.isAndroid) {
        // Try public download directory or fallback to external storage
        final dir = Directory('/storage/emulated/0/Download/Whoosh');
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        _baseDownloadDir = dir;
      } else {
        final appDocDir = await getApplicationDocumentsDirectory();
        final dir = Directory(p.join(appDocDir.path, 'Whoosh'));
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        _baseDownloadDir = dir;
      }
    } catch (e) {
      final fallbackDir = await getApplicationDocumentsDirectory();
      _baseDownloadDir = Directory(p.join(fallbackDir.path, 'Whoosh'));
      if (!await _baseDownloadDir!.exists()) {
        await _baseDownloadDir!.create(recursive: true);
      }
    }

    // Ensure category subdirectories exist
    for (final cat in FileCategory.categories) {
      final catDir = Directory(p.join(_baseDownloadDir!.path, cat.label));
      if (!await catDir.exists()) {
        await catDir.create(recursive: true);
      }
    }
  }

  Future<Directory> getCategoryDirectory(FileCategoryType categoryType) async {
    if (_baseDownloadDir == null) await init();
    final cat = FileCategory.categories.firstWhere(
      (c) => c.type == categoryType,
      orElse: () => FileCategory.categories.last,
    );
    final catDir = Directory(p.join(_baseDownloadDir!.path, cat.label));
    if (!await catDir.exists()) {
      await catDir.create(recursive: true);
    }
    return catDir;
  }

  Future<String> getSaveFilePath(String fileName, FileCategoryType categoryType) async {
    final catDir = await getCategoryDirectory(categoryType);
    String targetPath = p.join(catDir.path, fileName);
    
    // Handle duplicate filenames by appending counter
    if (await File(targetPath).exists()) {
      final extension = p.extension(fileName);
      final nameWithoutExt = p.basenameWithoutExtension(fileName);
      int counter = 1;
      while (await File(targetPath).exists()) {
        targetPath = p.join(catDir.path, '${nameWithoutExt}_$counter$extension');
        counter++;
      }
    }
    return targetPath;
  }

  Future<List<FileSystemEntity>> getReceivedFilesForCategory(FileCategoryType categoryType) async {
    final catDir = await getCategoryDirectory(categoryType);
    if (!await catDir.exists()) return [];
    return catDir.listSync().whereType<File>().toList();
  }

  Future<Map<FileCategoryType, List<File>>> getAllReceivedFiles() async {
    final Map<FileCategoryType, List<File>> result = {};
    for (final cat in FileCategory.categories) {
      final catDir = await getCategoryDirectory(cat.type);
      if (await catDir.exists()) {
        final files = catDir
            .listSync()
            .whereType<File>()
            .toList()
          ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
        result[cat.type] = files;
      } else {
        result[cat.type] = [];
      }
    }
    return result;
  }

  Future<bool> deleteFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
        return true;
      }
    } catch (_) {}
    return false;
  }

  String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const suffixes = ['B', 'KB', 'MB', 'GB', 'TB'];
    int i = 0;
    double d = bytes.toDouble();
    while (d >= 1024 && i < suffixes.length - 1) {
      d /= 1024;
      i++;
    }
    return '${d.toStringAsFixed(d < 10 && i > 0 ? 1 : 0)} ${suffixes[i]}';
  }
}
