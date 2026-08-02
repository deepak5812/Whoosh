import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'ui/core/theme.dart';
import 'data/services/storage_service.dart';
import 'data/services/permission_service.dart';
import 'data/services/file_picker_service.dart';
import 'data/services/nearby_service.dart';
import 'data/services/socket_transfer_service.dart';
import 'data/repositories/history_repository.dart';

import 'ui/features/home/view_models/home_view_model.dart';
import 'ui/features/home/views/home_screen.dart';
import 'ui/features/discovery/view_models/discovery_view_model.dart';
import 'ui/features/file_picker/view_models/file_picker_view_model.dart';
import 'ui/features/transfer/view_models/transfer_view_model.dart';
import 'ui/features/history/view_models/history_view_model.dart';
import 'ui/features/storage/view_models/storage_view_model.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Services
  final storageService = StorageService();
  await storageService.init();

  final permissionService = PermissionService();
  final filePickerService = FilePickerService();
  final nearbyService = NearbyService();
  final socketTransferService = SocketTransferService(storageService);
  final historyRepository = HistoryRepository();

  runApp(
    MultiProvider(
      providers: [
        // Services & Repositories Providers
        Provider<StorageService>.value(value: storageService),
        Provider<PermissionService>.value(value: permissionService),
        Provider<FilePickerService>.value(value: filePickerService),
        Provider<NearbyService>.value(value: nearbyService),
        Provider<SocketTransferService>.value(value: socketTransferService),
        Provider<HistoryRepository>.value(value: historyRepository),

        // ViewModels
        ChangeNotifierProvider<HomeViewModel>(
          create: (_) => HomeViewModel(
            permissionService: permissionService,
            historyRepository: historyRepository,
          ),
        ),
        ChangeNotifierProvider<DiscoveryViewModel>(
          create: (_) => DiscoveryViewModel(
            nearbyService: nearbyService,
            socketTransferService: socketTransferService,
          ),
        ),
        ChangeNotifierProvider<FilePickerViewModel>(
          create: (_) => FilePickerViewModel(
            filePickerService: filePickerService,
          ),
        ),
        ChangeNotifierProvider<TransferViewModel>(
          create: (_) => TransferViewModel(
            socketTransferService: socketTransferService,
            historyRepository: historyRepository,
          ),
        ),
        ChangeNotifierProvider<HistoryViewModel>(
          create: (_) => HistoryViewModel(
            historyRepository: historyRepository,
          ),
        ),
        ChangeNotifierProvider<StorageViewModel>(
          create: (_) => StorageViewModel(
            storageService: storageService,
          ),
        ),
      ],
      child: const WhooshApp(),
    ),
  );
}

class WhooshApp extends StatelessWidget {
  const WhooshApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Whoosh',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: AppTheme.darkTheme,
      theme: AppTheme.lightTheme,
      home: const HomeScreen(),
    );
  }
}
