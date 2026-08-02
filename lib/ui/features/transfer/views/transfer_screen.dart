import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../../../core/glass_card.dart';
import '../../../core/custom_button.dart';
import '../../../../data/models/peer_device.dart';
import '../../../../data/models/transfer_item.dart';
import '../../../../data/models/file_category.dart';
import '../view_models/transfer_view_model.dart';
import '../../home/views/home_screen.dart';

class TransferScreen extends StatefulWidget {
  final PeerDevice? targetPeer;
  final List<TransferItem>? itemsToSend;
  final bool isReceiver;

  const TransferScreen({
    super.key,
    this.targetPeer,
    this.itemsToSend,
    this.isReceiver = false,
  });

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {
  @override
  void initState() {
    super.initState();
    if (!widget.isReceiver && widget.targetPeer != null && widget.itemsToSend != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final vm = Provider.of<TransferViewModel>(context, listen: false);
        vm.startSending(
          targetPeer: widget.targetPeer!,
          items: widget.itemsToSend!,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TransferViewModel>(
      builder: (context, vm, child) {
        final batch = vm.activeBatch;
        final speedMBps = batch?.currentSpeedMBps ?? 0.0;
        final progressPct = batch?.overallProgressPercentage ?? 0;
        final eta = batch?.estimatedTimeRemaining;

        return Scaffold(
          appBar: AppBar(
            title: Text(widget.isReceiver ? 'Receiving Files' : 'Sending Files'),
            automaticallyImplyLeading: !vm.isTransferring,
          ),
          body: batch == null && vm.errorMessage == null
              ? const Center(child: CircularProgressIndicator())
              : vm.errorMessage != null
                  ? _buildErrorView(context, vm)
                  : Column(
                      children: [
                        const SizedBox(height: 10),

                        // Speed Gauge & Circular Progress Ring
                        Center(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 200,
                                height: 200,
                                child: CircularProgressIndicator(
                                  value: batch!.overallProgress,
                                  strokeWidth: 14,
                                  backgroundColor: AppColors.cardDark,
                                  color: widget.isReceiver ? AppColors.secondary : AppColors.primary,
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${speedMBps.toStringAsFixed(1)} MB/s',
                                    style: const TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$progressPct% Completed',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primaryLight,
                                    ),
                                  ),
                                  if (eta != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'ETA: ${eta.inSeconds}s remaining',
                                      style: const TextStyle(fontSize: 12, color: Colors.white54),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Peer Information Card
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20.0),
                          child: GlassCard(
                            child: Row(
                              children: [
                                Icon(
                                  widget.isReceiver ? Icons.download_rounded : Icons.upload_rounded,
                                  color: widget.isReceiver ? AppColors.secondary : AppColors.primaryLight,
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Peer: ${batch.peerName}',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Transferred: ${_formatBytes(batch.totalBytesTransferred)} / ${_formatBytes(batch.totalSize)}',
                                        style: const TextStyle(fontSize: 12, color: Colors.white70),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Active Items List Progress
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.cardDark,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.glassBorderDark),
                            ),
                            child: ListView.separated(
                              itemCount: batch.items.length,
                              separatorBuilder: (_, _) => const Divider(color: Colors.white10),
                              itemBuilder: (context, index) {
                                final item = batch.items[index];
                                return _buildTransferItemRow(item);
                              },
                            ),
                          ),
                        ),

                        // Control Buttons (Pause/Resume/Cancel/Done)
                        Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: vm.isCompleted
                              ? PrimaryButton(
                                  label: 'Back to Home',
                                  icon: Icons.home_rounded,
                                  onPressed: () {
                                    Navigator.pushAndRemoveUntil(
                                      context,
                                      MaterialPageRoute(builder: (_) => const HomeScreen()),
                                      (route) => false,
                                    );
                                  },
                                )
                              : Row(
                                  children: [
                                    Expanded(
                                      child: PrimaryButton(
                                        label: 'Cancel',
                                        backgroundColor: AppColors.danger,
                                        onPressed: () => vm.cancel(),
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

  Widget _buildTransferItemRow(TransferItem item) {
    final category = FileCategory.categories.firstWhere(
      (c) => c.type == item.category,
      orElse: () => FileCategory.categories.last,
    );

    IconData statusIcon = Icons.hourglass_empty_rounded;
    Color statusColor = Colors.white38;

    if (item.status == TransferStatus.transferring) {
      statusIcon = Icons.sync_rounded;
      statusColor = AppColors.primaryLight;
    } else if (item.status == TransferStatus.completed) {
      statusIcon = Icons.check_circle_rounded;
      statusColor = AppColors.success;
    } else if (item.status == TransferStatus.failed) {
      statusIcon = Icons.error_rounded;
      statusColor = AppColors.danger;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(category.icon, color: category.color, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            Icon(statusIcon, color: statusColor, size: 18),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: item.progress,
          backgroundColor: Colors.white10,
          color: category.color,
          minHeight: 4,
          borderRadius: BorderRadius.circular(2),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${_formatBytes(item.bytesTransferred)} of ${_formatBytes(item.size)}',
              style: const TextStyle(fontSize: 11, color: Colors.white54),
            ),
            Text(
              '${item.progressPercentage}%',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white70),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildErrorView(BuildContext context, TransferViewModel vm) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, size: 64, color: AppColors.danger),
            const SizedBox(height: 16),
            const Text(
              'Transfer Failed',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              vm.errorMessage ?? 'Connection lost or peer disconnected.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Return Home',
              onPressed: () {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const HomeScreen()),
                  (route) => false,
                );
              },
            ),
          ],
        ),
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
