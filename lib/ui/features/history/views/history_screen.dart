import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../../../../data/models/file_category.dart';
import '../../../../data/models/transfer_item.dart';
import '../view_models/history_view_model.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<HistoryViewModel>(context, listen: false).loadHistory();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<HistoryViewModel>(
      builder: (context, vm, child) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Transfer History Log'),
            actions: [
              if (vm.historyItems.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.delete_sweep_rounded, color: AppColors.danger),
                  onPressed: () {
                    _showClearConfirmation(context, vm);
                  },
                  tooltip: 'Clear History',
                ),
            ],
          ),
          body: Column(
            children: [
              // Filter Chips Row
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8),
                child: Row(
                  children: [
                    _buildFilterChip('All', HistoryFilter.all, vm),
                    const SizedBox(width: 8),
                    _buildFilterChip('Sent', HistoryFilter.sent, vm),
                    const SizedBox(width: 8),
                    _buildFilterChip('Received', HistoryFilter.received, vm),
                  ],
                ),
              ),

              // History List
              Expanded(
                child: vm.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : vm.historyItems.isEmpty
                        ? _buildEmptyState()
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: vm.historyItems.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final item = vm.historyItems[index];
                              return _buildHistoryTile(item, vm);
                            },
                          ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterChip(String label, HistoryFilter filter, HistoryViewModel vm) {
    final isSelected = vm.filter == filter;
    return ChoiceChip(
      showCheckmark: false,
      label: Text(label),
      selected: isSelected,
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.cardDark,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.white70,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      onSelected: (_) => vm.setFilter(filter),
    );
  }

  Widget _buildHistoryTile(TransferItem item, HistoryViewModel vm) {
    final category = FileCategory.categories.firstWhere(
      (c) => c.type == item.category,
      orElse: () => FileCategory.categories.last,
    );
    final isSent = item.direction == TransferDirection.sent;
    final dateStr = DateFormat('MMM d, h:mm a').format(item.timestamp);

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
          item.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Text(
          '${isSent ? "Sent to" : "Received from"} ${item.peerName} • $dateStr',
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isSent ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                  size: 14,
                  color: isSent ? AppColors.accent : AppColors.success,
                ),
                const SizedBox(width: 4),
                Text(
                  _formatBytes(item.size),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: item.status == TransferStatus.completed
                    ? AppColors.success.withValues(alpha: 0.2)
                    : AppColors.danger.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                item.status.name.toUpperCase(),
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: item.status == TransferStatus.completed
                      ? AppColors.success
                      : AppColors.danger,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(Icons.history_toggle_off_rounded, size: 54, color: Colors.white30),
          SizedBox(height: 12),
          Text('No transfer history yet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          SizedBox(height: 4),
          Text('Completed file transfers will be logged here', style: TextStyle(color: Colors.white54, fontSize: 13)),
        ],
      ),
    );
  }

  void _showClearConfirmation(BuildContext context, HistoryViewModel vm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardDark,
        title: const Text('Clear History'),
        content: const Text('Are you sure you want to delete all transfer logs?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () {
              Navigator.pop(ctx);
              vm.clearAll();
            },
            child: const Text('Clear All'),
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
