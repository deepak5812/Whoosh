import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../../../../data/models/file_category.dart';
import '../view_models/storage_view_model.dart';

class ReceivedFilesScreen extends StatefulWidget {
  const ReceivedFilesScreen({super.key});

  @override
  State<ReceivedFilesScreen> createState() => _ReceivedFilesScreenState();
}

class _ReceivedFilesScreenState extends State<ReceivedFilesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StorageViewModel>(context, listen: false).loadFiles();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<StorageViewModel>(
      builder: (context, vm, child) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Received Files Manager'),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                onPressed: () => vm.loadFiles(),
              ),
            ],
          ),
          body: Column(
            children: [
              // Category Tabs Header
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: FileCategory.categories.map((cat) {
                    final isSelected = vm.selectedCategory == cat.type;
                    final files = vm.categorizedFiles[cat.type] ?? [];
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: ChoiceChip(
                        showCheckmark: false,
                        avatar: Icon(cat.icon, size: 18, color: isSelected ? Colors.white : cat.color),
                        label: Text('${cat.label} (${files.length})'),
                        selected: isSelected,
                        selectedColor: cat.color,
                        backgroundColor: AppColors.cardDark,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : Colors.white70,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                        onSelected: (_) => vm.selectCategory(cat.type),
                      ),
                    );
                  }).toList(),
                ),
              ),

              // Files List Area
              Expanded(
                child: vm.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : vm.currentCategoryFiles.isEmpty
                        ? _buildEmptyState()
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: vm.currentCategoryFiles.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final file = vm.currentCategoryFiles[index];
                              final filename = p.basename(file.path);
                              final size = file.lengthSync();
                              final category = FileCategory.categories.firstWhere(
                                (c) => c.type == vm.selectedCategory,
                                orElse: () => FileCategory.categories.last,
                              );

                              return Container(
                                decoration: BoxDecoration(
                                  color: AppColors.cardDark,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppColors.glassBorderDark),
                                ),
                                child: ListTile(
                                  leading: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: category.color.withValues(alpha: 0.2),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(category.icon, color: category.color, size: 20),
                                  ),
                                  title: Text(
                                    filename,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                  subtitle: Text(
                                    _formatBytes(size),
                                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.share_rounded, color: AppColors.primaryLight, size: 20),
                                        onPressed: () => vm.shareFile(file.path),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger, size: 20),
                                        onPressed: () => vm.deleteFile(file.path),
                                      ),
                                    ],
                                  ),
                                  onTap: () => vm.openFile(file.path),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(Icons.folder_open_rounded, size: 54, color: Colors.white30),
          SizedBox(height: 12),
          Text('No received files in this category', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          SizedBox(height: 4),
          Text('Received files will be organized here automatically', style: TextStyle(color: Colors.white54, fontSize: 13)),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    double mb = bytes / (1024 * 1024);
    if (mb >= 1024) {
      return '${(mb / 1024).toStringAsFixed(1)} GB';
    }
    return '${mb.toStringAsFixed(1)} MB';
  }
}
