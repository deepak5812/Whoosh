import 'package:flutter/material.dart';

enum FileCategoryType {
  apps,
  photos,
  videos,
  audio,
  documents,
  others,
}

class FileCategory {
  final FileCategoryType type;
  final String label;
  final IconData icon;
  final Color color;
  final List<String> extensions;

  const FileCategory({
    required this.type,
    required this.label,
    required this.icon,
    required this.color,
    required this.extensions,
  });

  static const List<FileCategory> categories = [
    FileCategory(
      type: FileCategoryType.photos,
      label: 'Photos',
      icon: Icons.image_rounded,
      color: Color(0xFF6C5CE7),
      extensions: ['jpg', 'jpeg', 'png', 'gif', 'webp', 'heic', 'bmp', 'svg'],
    ),
    FileCategory(
      type: FileCategoryType.videos,
      label: 'Videos',
      icon: Icons.movie_rounded,
      color: Color(0xFFFF7675),
      extensions: ['mp4', 'mkv', 'avi', 'mov', 'wmv', 'flv', 'webm', '3gp'],
    ),
    FileCategory(
      type: FileCategoryType.audio,
      label: 'Audio',
      icon: Icons.audiotrack_rounded,
      color: Color(0xFF00CEC9),
      extensions: ['mp3', 'wav', 'aac', 'flac', 'm4a', 'ogg', 'wma', 'opus'],
    ),
    FileCategory(
      type: FileCategoryType.documents,
      label: 'Documents',
      icon: Icons.description_rounded,
      color: Color(0xFF00B894),
      extensions: ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'csv', 'zip', 'rar', '7z'],
    ),
    FileCategory(
      type: FileCategoryType.apps,
      label: 'Apps',
      icon: Icons.android_rounded,
      color: Color(0xFFFDCB6E),
      extensions: ['apk', 'aab', 'ipa'],
    ),
    FileCategory(
      type: FileCategoryType.others,
      label: 'Files',
      icon: Icons.insert_drive_file_rounded,
      color: Color(0xFFA29BFE),
      extensions: [],
    ),
  ];

  static FileCategory fromExtension(String pathOrExt) {
    String cleanExt = pathOrExt;
    if (cleanExt.contains('.')) {
      cleanExt = cleanExt.split('.').last;
    }
    cleanExt = cleanExt.toLowerCase().trim();
    for (final category in categories) {
      if (category.extensions.contains(cleanExt)) {
        return category;
      }
    }
    return categories.lastWhere((c) => c.type == FileCategoryType.others);
  }
}
