import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../../../core/glass_card.dart';
import '../../../core/radar_painter.dart';
import '../../../../data/models/peer_device.dart';
import '../../../../data/models/transfer_item.dart';
import '../view_models/discovery_view_model.dart';
import '../../transfer/view_models/transfer_view_model.dart';
import '../../qr_pair/views/qr_pair_modal.dart';
import '../../transfer/views/transfer_screen.dart';

class DiscoveryScreen extends StatefulWidget {
  final DiscoveryRole role;
  final List<TransferItem>? selectedFilesToSend;

  const DiscoveryScreen({
    super.key,
    required this.role,
    this.selectedFilesToSend,
  });

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _radarController;

  @override
  void initState() {
    super.initState();
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final vm = Provider.of<DiscoveryViewModel>(context, listen: false);
      final transferVm = Provider.of<TransferViewModel>(context, listen: false);

      vm.onReceiverProgress = (batch) {
        transferVm.updateReceivingBatch(batch);
      };
      vm.onReceiverCompleted = (batch) {
        transferVm.completeReceivingBatch(batch);
      };
      vm.onReceiverError = (err) {
        transferVm.setReceivingError(err);
      };

      vm.init(widget.role);
    });
  }

  @override
  void dispose() {
    _radarController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<DiscoveryViewModel>(
      builder: (context, vm, child) {
        // Handle incoming connection request dialog on Receiver side
        if (vm.incomingRequest != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _showIncomingRequestDialog(context, vm);
          });
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(widget.role == DiscoveryRole.send
                ? 'Discover Nearby Receiver'
                : 'Waiting to Receive Files'),
            actions: [
              if (widget.role == DiscoveryRole.receive && vm.localIp != null)
                IconButton(
                  icon: const Icon(Icons.qr_code_rounded, color: AppColors.secondary),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => QrDisplayModal(
                        deviceName: vm.myDeviceName ?? 'Whoosh Device',
                        ipAddress: vm.localIp!,
                        port: 7889,
                      ),
                    );
                  },
                ),
            ],
          ),
          body: Column(
            children: [
              const SizedBox(height: 10),

              // Animated Radar Sonar Container
              Expanded(
                flex: 5,
                child: Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Custom Radar Sweep & Pulse Painter
                      AnimatedBuilder(
                        animation: _radarController,
                        builder: (context, _) {
                          return CustomPaint(
                            size: const Size(280, 280),
                            painter: RadarPainter(
                              animationValue: _radarController.value,
                              primaryColor: widget.role == DiscoveryRole.send
                                  ? AppColors.primary
                                  : AppColors.secondary,
                            ),
                          );
                        },
                      ),

                      // Center Device Icon Avatar
                      Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: widget.role == DiscoveryRole.send
                              ? AppColors.primaryGradient
                              : AppColors.receiveGradient,
                          boxShadow: [
                            BoxShadow(
                              color: (widget.role == DiscoveryRole.send
                                      ? AppColors.primary
                                      : AppColors.secondary)
                                  .withValues(alpha: 0.5),
                              blurRadius: 24,
                            ),
                          ],
                        ),
                        child: Icon(
                          widget.role == DiscoveryRole.send
                              ? Icons.cell_wifi_rounded
                              : Icons.radar_rounded,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Discovered Peers Section
              Expanded(
                flex: 4,
                child: GlassCard(
                  margin: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            widget.role == DiscoveryRole.send
                                ? 'Available Nearby Devices (${vm.peers.length})'
                                : 'Ready to accept incoming files',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          if (vm.isScanning)
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primaryLight,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: vm.peers.isEmpty
                            ? _buildEmptyState(context, vm)
                            : ListView.separated(
                                itemCount: vm.peers.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final peer = vm.peers[index];
                                  return _buildPeerTile(context, peer, vm);
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }
    );
  }

  Widget _buildPeerTile(BuildContext context, PeerDevice peer, DiscoveryViewModel vm) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.glassBorderDark),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.2),
          child: Icon(
            peer.deviceType == 'ios' ? Icons.phone_iphone : Icons.phone_android,
            color: AppColors.primaryLight,
          ),
        ),
        title: Text(
          peer.name,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Text(
          peer.ipAddress != null ? 'IP: ${peer.ipAddress}' : 'P2P Nearby Direct',
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
        trailing: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: () {
            if (widget.selectedFilesToSend != null) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => TransferScreen(
                    targetPeer: peer,
                    itemsToSend: widget.selectedFilesToSend!,
                  ),
                ),
              );
            }
          },
          child: const Text('Connect'),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, DiscoveryViewModel vm) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.wifi_find_rounded, size: 40, color: Colors.white38),
          const SizedBox(height: 10),
          Text(
            widget.role == DiscoveryRole.send
                ? 'Searching for nearby devices...'
                : 'Make sure sender device is on same Wi-Fi or scanning',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54, fontSize: 13),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
            label: const Text('Scan QR Code instead'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => QrScannerModal(
                    onScanned: (ip, port, name) {
                      final peer = PeerDevice(
                        id: 'qr_$ip',
                        name: name,
                        ipAddress: ip,
                        port: port,
                        connectionType: PeerConnectionType.tcpSocket,
                      );
                      if (widget.selectedFilesToSend != null) {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TransferScreen(
                              targetPeer: peer,
                              itemsToSend: widget.selectedFilesToSend!,
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showIncomingRequestDialog(BuildContext context, DiscoveryViewModel vm) {
    final req = vm.incomingRequest!;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.cardDark,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: const [
              Icon(Icons.file_download_rounded, color: AppColors.secondary),
              SizedBox(width: 10),
              Text('Incoming Transfer'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${req.peerName} wants to send you ${req.fileCount} file(s).',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                'Total Size: ${(req.totalSize / (1024 * 1024)).toStringAsFixed(1)} MB',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                vm.respondToRequest(false);
              },
              child: const Text('Decline', style: TextStyle(color: AppColors.danger)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                Navigator.pop(dialogContext);
                vm.respondToRequest(true);
                // Open Receiver progress screen
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const TransferScreen(isReceiver: true),
                  ),
                );
              },
              child: const Text('Accept & Receive', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }
}
