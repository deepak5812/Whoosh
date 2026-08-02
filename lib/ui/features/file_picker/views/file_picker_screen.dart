import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../../../core/glass_card.dart';
import '../../../core/custom_button.dart';
import '../../../../data/models/file_category.dart';
import '../../../../data/models/peer_device.dart';
import '../../../../data/models/transfer_item.dart';
import '../view_models/file_picker_view_model.dart';
import '../../discovery/views/discovery_screen.dart';
import '../../discovery/view_models/discovery_view_model.dart';
import '../../transfer/views/transfer_screen.dart';

class FilePickerScreen extends StatelessWidget {
  final String? targetPeerIp;
  final int? targetPeerPort;
  final String? targetPeerName;

  const FilePickerScreen({
    super.key,
    this.targetPeerIp,
    this.targetPeerPort,
    this.targetPeerName,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<FilePickerViewModel>(
      builder: (context, vm, child) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Select Files to Share'),
            actions: [
              IconButton(
                icon: const Icon(Icons.add_circle_outline_rounded, color: AppColors.primaryLight),
                onPressed: () => vm.pickSystemFiles(),
                tooltip: 'Pick System Files',
              ),
              if (vm.totalSelectedCount > 0)
                IconButton(
                  icon: const Icon(Icons.clear_all_rounded, color: Colors.white70),
                  onPressed: () => vm.clearSelection(),
                  tooltip: 'Clear Selection',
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
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: ChoiceChip(
                        showCheckmark: false,
                        avatar: Icon(
                          cat.icon,
                          size: 18,
                          color: isSelected ? Colors.white : cat.color,
                        ),
                        label: Text(cat.label),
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

              // File Selection Content Area
              Expanded(
                child: vm.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : vm.selectedFiles.isEmpty
                        ? _buildEmptyState(context, vm)
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: vm.selectedFiles.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final file = vm.selectedFiles[index];
                              final category = FileCategory.categories.firstWhere(
                                (c) => c.type == file.category,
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
                                    file.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                  ),
                                  subtitle: Text(
                                    _formatBytes(file.size),
                                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.remove_circle_outline, color: AppColors.danger),
                                    onPressed: () => vm.toggleFile(file),
                                  ),
                                ),
                              );
                            },
                          ),
              ),

              // Bottom Summary & Action Panel
              GlassCard(
                margin: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${vm.totalSelectedCount} file(s) selected',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Total size: ${_formatBytes(vm.totalSelectedSize)}',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: PrimaryButton(
                        label: 'Next',
                        icon: Icons.arrow_forward_rounded,
                        onPressed: vm.totalSelectedCount == 0
                            ? null
                            : () {
                                final itemsToSend = vm.selectedFiles.map((f) {
                                  return TransferItem(
                                    id: '${DateTime.now().millisecondsSinceEpoch}_${f.name.hashCode}',
                                    name: f.name,
                                    path: f.path,
                                    size: f.size,
                                    direction: TransferDirection.sent,
                                    category: f.category,
                                    peerId: targetPeerIp ?? 'pending_peer',
                                    peerName: targetPeerName ?? 'Recipient Device',
                                  );
                                }).toList();

                                if (targetPeerIp != null) {
                                  // Direct transfer to scanned target peer
                                  final peer = PeerDevice(
                                    id: 'qr_$targetPeerIp',
                                    name: targetPeerName ?? 'Scanned Peer',
                                    ipAddress: targetPeerIp,
                                    port: targetPeerPort ?? 7889,
                                    connectionType: PeerConnectionType.tcpSocket,
                                  );
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => TransferScreen(
                                        targetPeer: peer,
                                        itemsToSend: itemsToSend,
                                      ),
                                    ),
                                  );
                                } else {
                                  // Open Device Discovery Screen
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => DiscoveryScreen(
                                        role: DiscoveryRole.send,
                                        selectedFilesToSend: itemsToSend,
                                      ),
                                    ),
                                  );
                                }
                              },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context, FilePickerViewModel vm) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.create_new_folder_rounded, size: 54, color: Colors.white30),
          const SizedBox(height: 14),
          const Text(
            'No files selected yet',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tap button below or system picker to add files',
            style: TextStyle(color: Colors.white54, fontSize: 13),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            icon: const Icon(Icons.folder_open_rounded),
            label: const Text('Browse Device Storage'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () => vm.pickSystemFiles(),
          ),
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
