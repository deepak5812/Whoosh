import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionState {
  final bool locationGranted;
  final bool storageGranted;
  final bool cameraGranted;
  final bool nearbyWifiGranted;
  final bool bluetoothGranted;

  PermissionState({
    required this.locationGranted,
    required this.storageGranted,
    required this.cameraGranted,
    required this.nearbyWifiGranted,
    required this.bluetoothGranted,
  });

  bool get isAllGranted =>
      locationGranted && storageGranted && cameraGranted && nearbyWifiGranted;

  bool get isTransferReady => locationGranted && storageGranted && nearbyWifiGranted;
}

class PermissionService {
  /// Returns the Android SDK version, or -1 on non-Android platforms.
  Future<int> _getAndroidSdk() async {
    if (!Platform.isAndroid) return -1;
    try {
      final info = await DeviceInfoPlugin().androidInfo;
      return info.version.sdkInt;
    } catch (_) {
      return -1;
    }
  }

  Future<PermissionState> checkPermissions() async {
    if (Platform.isMacOS || Platform.isLinux || Platform.isWindows) {
      return PermissionState(
        locationGranted: true,
        storageGranted: true,
        cameraGranted: true,
        nearbyWifiGranted: true,
        bluetoothGranted: true,
      );
    }

    final location = await Permission.location.isGranted;
    final camera = await Permission.camera.isGranted;

    bool storage = false;
    if (Platform.isAndroid) {
      final sdk = await _getAndroidSdk();
      if (sdk >= 33) {
        // Android 13+: Permission.storage is deprecated and always denied.
        // Only media-specific permissions are relevant.
        storage = await Permission.photos.isGranted ||
            await Permission.videos.isGranted ||
            await Permission.audio.isGranted ||
            await Permission.manageExternalStorage.isGranted;
      } else {
        // Android 12 and below: use legacy storage permission.
        storage = await Permission.storage.isGranted ||
            await Permission.manageExternalStorage.isGranted;
      }
    } else {
      storage = await Permission.photos.isGranted;
    }

    bool nearbyWifi = true;
    if (Platform.isAndroid) {
      final sdk = await _getAndroidSdk();
      // NEARBY_WIFI_DEVICES permission was added in Android 12 (API 31).
      if (sdk >= 31) {
        nearbyWifi = await Permission.nearbyWifiDevices.isGranted;
      }
    }

    bool bluetooth = true;
    if (Platform.isAndroid) {
      bluetooth = await Permission.bluetoothScan.isGranted &&
          await Permission.bluetoothConnect.isGranted &&
          await Permission.bluetoothAdvertise.isGranted;
    } else {
      bluetooth = await Permission.bluetooth.isGranted;
    }

    return PermissionState(
      locationGranted: location,
      storageGranted: storage,
      cameraGranted: camera,
      nearbyWifiGranted: nearbyWifi,
      bluetoothGranted: bluetooth,
    );
  }

  Future<PermissionState> requestTransferPermissions() async {
    if (Platform.isMacOS || Platform.isLinux || Platform.isWindows) {
      return PermissionState(
        locationGranted: true,
        storageGranted: true,
        cameraGranted: true,
        nearbyWifiGranted: true,
        bluetoothGranted: true,
      );
    }

    final sdk = await _getAndroidSdk();

    final Map<Permission, PermissionStatus> statuses = await [
      Permission.location,
      Permission.camera,
      if (Platform.isAndroid && sdk >= 31) Permission.nearbyWifiDevices,
      if (Platform.isAndroid) Permission.bluetoothScan,
      if (Platform.isAndroid) Permission.bluetoothConnect,
      if (Platform.isAndroid) Permission.bluetoothAdvertise,
      // Android 13+: only request media permissions, not legacy storage
      if (Platform.isAndroid && sdk >= 33) Permission.photos,
      if (Platform.isAndroid && sdk >= 33) Permission.videos,
      if (Platform.isAndroid && sdk >= 33) Permission.audio,
      // Android 12 and below: request legacy storage
      if (Platform.isAndroid && sdk < 33) Permission.storage,
      if (Platform.isIOS) Permission.photos,
    ].request();

    final locationGranted =
        (statuses[Permission.location] ?? PermissionStatus.denied).isGranted;
    final cameraGranted =
        (statuses[Permission.camera] ?? PermissionStatus.denied).isGranted;

    bool storageGranted = false;
    if (Platform.isAndroid) {
      if (sdk >= 33) {
        storageGranted = (statuses[Permission.photos]?.isGranted ?? false) ||
            (statuses[Permission.videos]?.isGranted ?? false) ||
            (statuses[Permission.audio]?.isGranted ?? false) ||
            await Permission.manageExternalStorage.isGranted;
      } else {
        storageGranted = (statuses[Permission.storage]?.isGranted ?? false) ||
            await Permission.manageExternalStorage.isGranted;
      }
    } else {
      storageGranted = (statuses[Permission.photos]?.isGranted ?? false);
    }

    bool nearbyWifiGranted = true;
    if (Platform.isAndroid && sdk >= 31) {
      nearbyWifiGranted =
          (statuses[Permission.nearbyWifiDevices]?.isGranted ?? true);
    }

    bool bluetoothGranted = true;
    if (Platform.isAndroid) {
      bluetoothGranted =
          (statuses[Permission.bluetoothScan]?.isGranted ?? true) &&
              (statuses[Permission.bluetoothConnect]?.isGranted ?? true);
    }

    return PermissionState(
      locationGranted: locationGranted,
      storageGranted: storageGranted,
      cameraGranted: cameraGranted,
      nearbyWifiGranted: nearbyWifiGranted,
      bluetoothGranted: bluetoothGranted,
    );
  }

  Future<void> openSettings() async {
    if (Platform.isMacOS || Platform.isLinux || Platform.isWindows) return;
    await openAppSettings();
  }
}
