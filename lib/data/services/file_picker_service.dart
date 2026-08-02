import 'dart:io';
import 'package:file_picker/file_picker.dart';

import '../models/file_category.dart';
import '../models/transfer_item.dart';

class SelectedFile {
  final String path;
  final String name;
  final int size;
  final FileCategoryType category;
  final String? extension;

  SelectedFile({
    required this.path,
    required this.name,
    required this.size,
    required this.category,
    this.extension,
  });

  TransferItem toTransferItem({
    required String peerId,
    required String peerName,
    required TransferDirection direction,
  }) {
    return TransferItem(
      id: '${DateTime.now().millisecondsSinceEpoch}_${name.hashCode}',
      name: name,
      path: path,
      size: size,
      direction: direction,
      category: category,
      peerId: peerId,
      peerName: peerName,
    );
  }
}

class FilePickerService {
  Future<List<SelectedFile>> pickFiles({
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    bool allowMultiple = true,
  }) async {
    final result = await FilePicker.platform.pickFiles(
      type: type,
      allowedExtensions: allowedExtensions,
      allowMultiple: allowMultiple,
      withData: false,
      withReadStream: false,
    );

    if (result == null || result.files.isEmpty) return [];

    final List<SelectedFile> files = [];
    for (final platformFile in result.files) {
      if (platformFile.path != null) {
        final file = File(platformFile.path!);
        if (await file.exists()) {
          final ext = platformFile.extension ?? '';
          final category = FileCategory.fromExtension(ext).type;
          files.add(SelectedFile(
            path: platformFile.path!,
            name: platformFile.name,
            size: platformFile.size,
            category: category,
            extension: ext,
          ));
        }
      }
    }
    return files;
  }

  Future<List<SelectedFile>> pickPhotos() async {
    return pickFiles(type: FileType.image);
  }

  Future<List<SelectedFile>> pickVideos() async {
    return pickFiles(type: FileType.video);
  }

  Future<List<SelectedFile>> pickAudio() async {
    return pickFiles(type: FileType.audio);
  }

  Future<List<SelectedFile>> pickApps() async {
    // Custom picker for APKs or custom files
    return pickFiles(
      type: FileType.custom,
      allowedExtensions: ['apk', 'aab', 'ipa'],
    );
  }
}
