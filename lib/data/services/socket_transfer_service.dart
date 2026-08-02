// import 'dart:async';
// import 'dart:convert';
// import 'dart:io';
// import 'dart:typed_data';
// import 'package:network_info_plus/network_info_plus.dart';
// import 'package:device_info_plus/device_info_plus.dart';

// import '../models/file_category.dart';
// import '../models/peer_device.dart';
// import '../models/transfer_batch.dart';
// import '../models/transfer_item.dart';
// import 'storage_service.dart';

// typedef ProgressCallback = void Function(TransferBatch batch);
// typedef IncomingRequestCallback = Future<bool> Function(String peerName, int fileCount, int totalSize);

// class SocketTransferService {
//   final StorageService _storageService;
//   ServerSocket? _serverSocket;
//   Socket? _clientSocket;
  
//   static const int defaultPort = 7889;
//   static const int chunkSize = 64 * 1024; // 64 KB

//   TransferBatch? _activeBatch;
//   bool _isCancelled = false;
//   bool _isPaused = false;

//   SocketTransferService(this._storageService);

//   Future<String?> getLocalIpAddress() async {
//     try {
//       final info = NetworkInfo();
//       final wifiIp = await info.getWifiIP();
//       if (wifiIp != null && wifiIp.isNotEmpty && wifiIp != '0.0.0.0') {
//         return wifiIp;
//       }
//     } catch (_) {}

//     try {
//       for (final interface in await NetworkInterface.list()) {
//         for (final addr in interface.addresses) {
//           if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
//             return addr.address;
//           }
//         }
//       }
//     } catch (_) {}

//     return '127.0.0.1';
//   }

//   Future<String> getDeviceName() async {
//     final deviceInfo = DeviceInfoPlugin();
//     try {
//       if (Platform.isAndroid) {
//         final android = await deviceInfo.androidInfo;
//         return '${android.manufacturer} ${android.model}';
//       } else if (Platform.isIOS) {
//         final ios = await deviceInfo.iosInfo;
//         return ios.name;
//       }
//     } catch (_) {}
//     return 'Whoosh Device';
//   }

//   // --- SERVER (RECEIVER ROLE) ---
//   Future<void> startListening({
//     required IncomingRequestCallback onRequest,
//     required ProgressCallback onProgress,
//     required void Function(TransferBatch batch) onCompleted,
//     required void Function(String error) onError,
//   }) async {
//     try {
//       await stopListening();
//       _serverSocket = await ServerSocket.bind(
//         InternetAddress.anyIPv4,
//         defaultPort,
//         shared: true,
//       );

//       _serverSocket!.listen((socket) async {
//         _handleIncomingClient(
//           socket,
//           onRequest: onRequest,
//           onProgress: onProgress,
//           onCompleted: onCompleted,
//           onError: onError,
//         );
//       }, onError: (err) {
//         onError('Server error: $err');
//       });
//     } catch (e) {
//       // If defaultPort fails, try binding without strict reuse
//       try {
//         _serverSocket = await ServerSocket.bind(InternetAddress.anyIPv4, defaultPort);
//         _serverSocket!.listen((socket) async {
//           _handleIncomingClient(
//             socket,
//             onRequest: onRequest,
//             onProgress: onProgress,
//             onCompleted: onCompleted,
//             onError: onError,
//           );
//         });
//       } catch (err2) {
//         onError('Failed to start receiver server: $err2');
//       }
//     }
//   }

//   Future<void> stopListening() async {
//     try {
//       _clientSocket?.destroy();
//       await _clientSocket?.close();
//       await _serverSocket?.close();
//       _serverSocket = null;
//       _clientSocket = null;
//     } catch (_) {}
//   }

//   void _handleIncomingClient(
//     Socket socket, {
//     required IncomingRequestCallback onRequest,
//     required ProgressCallback onProgress,
//     required void Function(TransferBatch batch) onCompleted,
//     required void Function(String error) onError,
//   }) async {
//     _clientSocket = socket;
//     _isCancelled = false;
//     _isPaused = false;

//     final StreamController<Uint8List> streamController = StreamController();
//     socket.listen(
//       (data) => streamController.add(data),
//       onError: (err) => onError('Connection error: $err'),
//       onDone: () => streamController.close(),
//     );

//     final streamReader = ChunkReader(streamController.stream);

//     try {
//       // 1. Read Handshake JSON
//       final headerLenBytes = await streamReader.readExactBytes(4);
//       final headerLen = ByteData.sublistView(headerLenBytes).getUint32(0);
//       final headerBytes = await streamReader.readExactBytes(headerLen);
//       final headerJson = jsonDecode(utf8.decode(headerBytes)) as Map<String, dynamic>;

//       final peerName = headerJson['peerName'] as String;
//       final fileCount = headerJson['fileCount'] as int;
//       final totalSize = headerJson['totalSize'] as int;
//       final fileMetaList = (headerJson['files'] as List).cast<Map<String, dynamic>>();

//       // Ask receiver approval
//       final accepted = await onRequest(peerName, fileCount, totalSize);
//       final responseJson = jsonEncode({'accepted': accepted});
//       final responseBytes = utf8.encode(responseJson);
//       final respLen = ByteData(4)..setUint32(0, responseBytes.length);
//       socket.add(respLen.buffer.asUint8List());
//       socket.add(responseBytes);
//       await socket.flush();

//       if (!accepted) {
//         await socket.close();
//         return;
//       }

//       // Prepare Receiver Batch
//       final List<TransferItem> items = [];
//       for (final meta in fileMetaList) {
//         final fileName = meta['name'] as String;
//         final fileSize = meta['size'] as int;
//         final categoryExt = FileCategory.fromExtension(fileName).type;
//         final savePath = await _storageService.getSaveFilePath(fileName, categoryExt);

//         items.add(TransferItem(
//           id: meta['id'] as String,
//           name: fileName,
//           path: savePath,
//           size: fileSize,
//           direction: TransferDirection.received,
//           category: categoryExt,
//           peerId: socket.remoteAddress.address,
//           peerName: peerName,
//         ));
//       }

//       _activeBatch = TransferBatch(
//         batchId: '${DateTime.now().millisecondsSinceEpoch}',
//         peerId: socket.remoteAddress.address,
//         peerName: peerName,
//         direction: TransferDirection.received,
//         items: items,
//       );

//       onProgress(_activeBatch!);

//       // 2. Receive Files
//       for (int i = 0; i < _activeBatch!.items.length; i++) {
//         if (_isCancelled) break;
//         final item = _activeBatch!.items[i];
//         final file = File(item.path);
//         final sink = file.openWrite();

//         int bytesReceivedForItem = 0;
//         final startTime = DateTime.now();
//         int lastBytesSample = 0;
//         DateTime lastSampleTime = startTime;

//         _updateItemState(i, status: TransferStatus.transferring);

//         while (bytesReceivedForItem < item.size && !_isCancelled) {
//           final remaining = item.size - bytesReceivedForItem;
//           final fetchSize = remaining < chunkSize ? remaining : chunkSize;
//           final chunk = await streamReader.readExactBytes(fetchSize);
//           sink.add(chunk);
//           bytesReceivedForItem += chunk.length;

//           final now = DateTime.now();
//           final sampleElapsed = now.difference(lastSampleTime).inMilliseconds;
//           double currentSpeed = item.speedBytesPerSec;

//           if (sampleElapsed >= 250) {
//             final deltaBytes = bytesReceivedForItem - lastBytesSample;
//             currentSpeed = (deltaBytes / (sampleElapsed / 1000.0));
//             lastSampleTime = now;
//             lastBytesSample = bytesReceivedForItem;
//           }

//           _updateItemState(
//             i,
//             bytesTransferred: bytesReceivedForItem,
//             speedBytesPerSec: currentSpeed,
//           );
//           onProgress(_activeBatch!);
//         }

//         await sink.flush();
//         await sink.close();

//         if (bytesReceivedForItem >= item.size) {
//           _updateItemState(i, status: TransferStatus.completed, bytesTransferred: item.size);
//         } else if (_isCancelled) {
//           _updateItemState(i, status: TransferStatus.cancelled);
//         }
//         onProgress(_activeBatch!);
//       }

//       if (_isCancelled) {
//         onError('Transfer was cancelled');
//       } else {
//         onCompleted(_activeBatch!);
//       }
//     } catch (e) {
//       onError('Transfer failed: $e');
//     } finally {
//       await socket.close();
//     }
//   }

//   // --- CLIENT (SENDER ROLE) ---
//   Future<void> sendBatch({
//     required PeerDevice peer,
//     required List<TransferItem> items,
//     required ProgressCallback onProgress,
//     required void Function(TransferBatch batch) onCompleted,
//     required void Function(String error) onError,
//   }) async {
//     _isCancelled = false;
//     _isPaused = false;

//     if (peer.ipAddress == null || peer.ipAddress!.isEmpty) {
//       onError('Peer IP address is missing');
//       return;
//     }

//     final targetPort = peer.port ?? defaultPort;
//     final deviceName = await getDeviceName();

//     try {
//       final socket = await Socket.connect(
//         peer.ipAddress!,
//         targetPort,
//         timeout: const Duration(seconds: 10),
//       );
//       _clientSocket = socket;

//       final StreamController<Uint8List> streamController = StreamController();
//       socket.listen(
//         (data) => streamController.add(data),
//         onError: (err) => onError('Socket error: $err'),
//       );
//       final streamReader = ChunkReader(streamController.stream);

//       // 1. Send Handshake
//       final totalSize = items.fold(0, (sum, i) => sum + i.size);
//       final filesMeta = items.map((i) => {'id': i.id, 'name': i.name, 'size': i.size}).toList();
//       final headerJson = jsonEncode({
//         'peerName': deviceName,
//         'fileCount': items.length,
//         'totalSize': totalSize,
//         'files': filesMeta,
//       });

//       final headerBytes = utf8.encode(headerJson);
//       final lenData = ByteData(4)..setUint32(0, headerBytes.length);
//       socket.add(lenData.buffer.asUint8List());
//       socket.add(headerBytes);
//       await socket.flush();

//       // 2. Read Receiver Response (Accept/Decline)
//       final respLenBytes = await streamReader.readExactBytes(4);
//       final respLen = ByteData.sublistView(respLenBytes).getUint32(0);
//       final respBytes = await streamReader.readExactBytes(respLen);
//       final respJson = jsonDecode(utf8.decode(respBytes)) as Map<String, dynamic>;

//       if (respJson['accepted'] != true) {
//         onError('Recipient declined the connection request.');
//         await socket.close();
//         return;
//       }

//       _activeBatch = TransferBatch(
//         batchId: '${DateTime.now().millisecondsSinceEpoch}',
//         peerId: peer.id,
//         peerName: peer.name,
//         direction: TransferDirection.sent,
//         items: items,
//       );

//       onProgress(_activeBatch!);

//       // 3. Stream File Chunks
//       for (int i = 0; i < items.length; i++) {
//         if (_isCancelled) break;
//         final item = items[i];
//         final file = File(item.path);
//         if (!await file.exists()) {
//           _updateItemState(i, status: TransferStatus.failed, errorMessage: 'File not found');
//           continue;
//         }

//         final fileStream = file.openRead();
//         int bytesSentForItem = 0;
//         DateTime lastSampleTime = DateTime.now();
//         int lastBytesSample = 0;

//         _updateItemState(i, status: TransferStatus.transferring);

//         await for (final chunk in fileStream) {
//           while (_isPaused && !_isCancelled) {
//             await Future.delayed(const Duration(milliseconds: 200));
//           }
//           if (_isCancelled) break;

//           socket.add(chunk);
//           bytesSentForItem += chunk.length;

//           final now = DateTime.now();
//           final elapsed = now.difference(lastSampleTime).inMilliseconds;
//           double currentSpeed = _activeBatch!.items[i].speedBytesPerSec;

//           if (elapsed >= 250) {
//             final deltaBytes = bytesSentForItem - lastBytesSample;
//             currentSpeed = (deltaBytes / (elapsed / 1000.0));
//             lastSampleTime = now;
//             lastBytesSample = bytesSentForItem;
//           }

//           _updateItemState(
//             i,
//             bytesTransferred: bytesSentForItem,
//             speedBytesPerSec: currentSpeed,
//           );
//           onProgress(_activeBatch!);
//         }

//         await socket.flush();

//         if (bytesSentForItem >= item.size) {
//           _updateItemState(i, status: TransferStatus.completed, bytesTransferred: item.size);
//         } else if (_isCancelled) {
//           _updateItemState(i, status: TransferStatus.cancelled);
//         }
//         onProgress(_activeBatch!);
//       }

//       if (_isCancelled) {
//         onError('Transfer was cancelled');
//       } else {
//         onCompleted(_activeBatch!);
//       }
//     } catch (e) {
//       onError('Sender error: $e');
//     } finally {
//       await _clientSocket?.close();
//       _clientSocket = null;
//     }
//   }

//   void pauseTransfer() => _isPaused = true;
//   void resumeTransfer() => _isPaused = false;
//   void cancelTransfer() {
//     _isCancelled = true;
//     _clientSocket?.close();
//   }

//   void _updateItemState(
//     int index, {
//     TransferStatus? status,
//     int? bytesTransferred,
//     double? speedBytesPerSec,
//     String? errorMessage,
//   }) {
//     if (_activeBatch == null || index >= _activeBatch!.items.length) return;
//     final oldItem = _activeBatch!.items[index];
//     final newItem = oldItem.copyWith(
//       status: status ?? oldItem.status,
//       bytesTransferred: bytesTransferred ?? oldItem.bytesTransferred,
//       speedBytesPerSec: speedBytesPerSec ?? oldItem.speedBytesPerSec,
//       errorMessage: errorMessage ?? oldItem.errorMessage,
//     );
//     final newItems = List<TransferItem>.from(_activeBatch!.items);
//     newItems[index] = newItem;
//     _activeBatch = _activeBatch!.copyWith(items: newItems);
//   }
// }

// // Utility class to buffer socket stream data cleanly
// class ChunkReader {
//   final Stream<Uint8List> _stream;
//   final List<int> _buffer = [];
//   Completer<void>? _dataCompleter;
//   bool _isClosed = false;

//   ChunkReader(this._stream) {
//     _stream.listen(
//       (data) {
//         _buffer.addAll(data);
//         if (_dataCompleter != null && !_dataCompleter!.isCompleted) {
//           _dataCompleter!.complete();
//         }
//       },
//       onDone: () => _isClosed = true,
//       onError: (_) => _isClosed = true,
//     );
//   }

//   Future<Uint8List> readExactBytes(int count) async {
//     while (_buffer.length < count) {
//       if (_isClosed && _buffer.isEmpty) {
//         throw Exception('Socket closed unexpectedly');
//       }
//       _dataCompleter = Completer<void>();
//       await _dataCompleter!.future;
//     }

//     final bytes = _buffer.sublist(0, count);
//     _buffer.removeRange(0, count);
//     return Uint8List.fromList(bytes);
//   }
// }
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';

import '../models/file_category.dart';
import '../models/peer_device.dart';
import '../models/transfer_batch.dart';
import '../models/transfer_item.dart';
import 'storage_service.dart';

typedef ProgressCallback = void Function(TransferBatch batch);
typedef IncomingRequestCallback = Future<bool> Function(String peerName, int fileCount, int totalSize);

class SocketTransferService {
  final StorageService _storageService;
  ServerSocket? _serverSocket;
  Socket? _clientSocket;

  static const int defaultPort = 7889;
  static const int chunkSize = 256 * 1024; // 256 KB (was 64 KB)
  static const int progressThrottleMs = 150;
  static const int flushEveryNChunks = 50;

  TransferBatch? _activeBatch;
  bool _isCancelled = false;
  bool _isPaused = false;

  DateTime _lastProgressEmit = DateTime.fromMillisecondsSinceEpoch(0);

  SocketTransferService(this._storageService);

  Future<String?> getLocalIpAddress() async {
    try {
      final info = NetworkInfo();
      final wifiIp = await info.getWifiIP();
      if (wifiIp != null && wifiIp.isNotEmpty && wifiIp != '0.0.0.0') {
        return wifiIp;
      }
    } catch (_) {}

    try {
      for (final interface in await NetworkInterface.list()) {
        for (final addr in interface.addresses) {
          if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
            return addr.address;
          }
        }
      }
    } catch (_) {}

    return '127.0.0.1';
  }

  Future<String> getDeviceName() async {
    final deviceInfo = DeviceInfoPlugin();
    try {
      if (Platform.isAndroid) {
        final android = await deviceInfo.androidInfo;
        return '${android.manufacturer} ${android.model}';
      } else if (Platform.isIOS) {
        final ios = await deviceInfo.iosInfo;
        return ios.name;
      }
    } catch (_) {}
    return 'Whoosh Device';
  }

  // Reset progress throttle at the start of each transfer session.
  void _resetProgressThrottle() {
    _lastProgressEmit = DateTime.fromMillisecondsSinceEpoch(0);
  }

  // Throttled progress emitter - call this inside per-chunk loops.
  // Always emit unconditionally after the loop finishes so the UI reflects
  // the true final state (100%, completed, etc).
  void _emitProgress(ProgressCallback onProgress) {
    final now = DateTime.now();
    if (now.difference(_lastProgressEmit).inMilliseconds >= progressThrottleMs) {
      _lastProgressEmit = now;
      onProgress(_activeBatch!);
    }
  }

  // --- SERVER (RECEIVER ROLE) ---
  Future<void> startListening({
    required IncomingRequestCallback onRequest,
    required ProgressCallback onProgress,
    required void Function(TransferBatch batch) onCompleted,
    required void Function(String error) onError,
  }) async {
    try {
      await stopListening();
      _serverSocket = await ServerSocket.bind(
        InternetAddress.anyIPv4,
        defaultPort,
        shared: true,
      );

      _serverSocket!.listen((socket) async {
        _handleIncomingClient(
          socket,
          onRequest: onRequest,
          onProgress: onProgress,
          onCompleted: onCompleted,
          onError: onError,
        );
      }, onError: (err) {
        onError('Server error: $err');
      });
    } catch (e) {
      // If defaultPort fails, try binding without strict reuse
      try {
        _serverSocket = await ServerSocket.bind(InternetAddress.anyIPv4, defaultPort);
        _serverSocket!.listen((socket) async {
          _handleIncomingClient(
            socket,
            onRequest: onRequest,
            onProgress: onProgress,
            onCompleted: onCompleted,
            onError: onError,
          );
        });
      } catch (err2) {
        onError('Failed to start receiver server: $err2');
      }
    }
  }

  Future<void> stopListening() async {
    try {
      _clientSocket?.destroy();
      await _clientSocket?.close();
      await _serverSocket?.close();
      _serverSocket = null;
      _clientSocket = null;
    } catch (_) {}
  }

  void _handleIncomingClient(
    Socket socket, {
    required IncomingRequestCallback onRequest,
    required ProgressCallback onProgress,
    required void Function(TransferBatch batch) onCompleted,
    required void Function(String error) onError,
  }) async {
    try {
      socket.setOption(SocketOption.tcpNoDelay, true);
    } catch (_) {}

    _clientSocket = socket;
    _isCancelled = false;
    _isPaused = false;
    _resetProgressThrottle();

    final StreamController<Uint8List> streamController = StreamController();
    socket.listen(
      (data) => streamController.add(data),
      onError: (err) => onError('Connection error: $err'),
      onDone: () => streamController.close(),
    );

    final streamReader = ChunkReader(streamController.stream);

    try {
      // 1. Read Handshake JSON
      final headerLenBytes = await streamReader.readExactBytes(4);
      final headerLen = ByteData.sublistView(headerLenBytes).getUint32(0);
      final headerBytes = await streamReader.readExactBytes(headerLen);
      final headerJson = jsonDecode(utf8.decode(headerBytes)) as Map<String, dynamic>;

      final peerName = headerJson['peerName'] as String;
      final fileCount = headerJson['fileCount'] as int;
      final totalSize = headerJson['totalSize'] as int;
      final fileMetaList = (headerJson['files'] as List).cast<Map<String, dynamic>>();

      // Ask receiver approval
      final accepted = await onRequest(peerName, fileCount, totalSize);
      final responseJson = jsonEncode({'accepted': accepted});
      final responseBytes = utf8.encode(responseJson);
      final respLen = ByteData(4)..setUint32(0, responseBytes.length);
      socket.add(respLen.buffer.asUint8List());
      socket.add(responseBytes);
      await socket.flush();

      if (!accepted) {
        await socket.close();
        return;
      }

      // Prepare Receiver Batch
      final List<TransferItem> items = [];
      for (final meta in fileMetaList) {
        final fileName = meta['name'] as String;
        final fileSize = meta['size'] as int;
        final categoryExt = FileCategory.fromExtension(fileName).type;
        final savePath = await _storageService.getSaveFilePath(fileName, categoryExt);

        items.add(TransferItem(
          id: meta['id'] as String,
          name: fileName,
          path: savePath,
          size: fileSize,
          direction: TransferDirection.received,
          category: categoryExt,
          peerId: socket.remoteAddress.address,
          peerName: peerName,
        ));
      }

      _activeBatch = TransferBatch(
        batchId: '${DateTime.now().millisecondsSinceEpoch}',
        peerId: socket.remoteAddress.address,
        peerName: peerName,
        direction: TransferDirection.received,
        items: items,
      );

      onProgress(_activeBatch!);

      // 2. Receive Files
      for (int i = 0; i < _activeBatch!.items.length; i++) {
        if (_isCancelled) break;
        final item = _activeBatch!.items[i];
        final file = File(item.path);
        final sink = file.openWrite();

        int bytesReceivedForItem = 0;
        final startTime = DateTime.now();
        int lastBytesSample = 0;
        DateTime lastSampleTime = startTime;

        _updateItemState(i, status: TransferStatus.transferring);

        while (bytesReceivedForItem < item.size && !_isCancelled) {
          final remaining = item.size - bytesReceivedForItem;
          final fetchSize = remaining < chunkSize ? remaining : chunkSize;
          final chunk = await streamReader.readExactBytes(fetchSize);
          sink.add(chunk);
          bytesReceivedForItem += chunk.length;

          final now = DateTime.now();
          final sampleElapsed = now.difference(lastSampleTime).inMilliseconds;
          double currentSpeed = item.speedBytesPerSec;

          if (sampleElapsed >= 250) {
            final deltaBytes = bytesReceivedForItem - lastBytesSample;
            currentSpeed = (deltaBytes / (sampleElapsed / 1000.0));
            lastSampleTime = now;
            lastBytesSample = bytesReceivedForItem;
          }

          _updateItemState(
            i,
            bytesTransferred: bytesReceivedForItem,
            speedBytesPerSec: currentSpeed,
          );
          _emitProgress(onProgress);
        }

        await sink.flush();
        await sink.close();

        if (bytesReceivedForItem >= item.size) {
          _updateItemState(i, status: TransferStatus.completed, bytesTransferred: item.size);
        } else if (_isCancelled) {
          _updateItemState(i, status: TransferStatus.cancelled);
        }
        // Unconditional emit so each file's final state is always reflected.
        onProgress(_activeBatch!);
      }

      if (_isCancelled) {
        onError('Transfer was cancelled');
      } else {
        onCompleted(_activeBatch!);
      }
    } catch (e) {
      onError('Transfer failed: $e');
    } finally {
      await socket.close();
    }
  }

  // --- CLIENT (SENDER ROLE) ---
  Future<void> sendBatch({
    required PeerDevice peer,
    required List<TransferItem> items,
    required ProgressCallback onProgress,
    required void Function(TransferBatch batch) onCompleted,
    required void Function(String error) onError,
  }) async {
    _isCancelled = false;
    _isPaused = false;
    _resetProgressThrottle();

    if (peer.ipAddress == null || peer.ipAddress!.isEmpty) {
      onError('Peer IP address is missing');
      return;
    }

    final targetPort = peer.port ?? defaultPort;
    final deviceName = await getDeviceName();

    try {
      final socket = await Socket.connect(
        peer.ipAddress!,
        targetPort,
        timeout: const Duration(seconds: 10),
      );
      try {
        socket.setOption(SocketOption.tcpNoDelay, true);
      } catch (_) {}
      _clientSocket = socket;

      final StreamController<Uint8List> streamController = StreamController();
      socket.listen(
        (data) => streamController.add(data),
        onError: (err) => onError('Socket error: $err'),
      );
      final streamReader = ChunkReader(streamController.stream);

      // 1. Send Handshake
      final totalSize = items.fold(0, (sum, i) => sum + i.size);
      final filesMeta = items.map((i) => {'id': i.id, 'name': i.name, 'size': i.size}).toList();
      final headerJson = jsonEncode({
        'peerName': deviceName,
        'fileCount': items.length,
        'totalSize': totalSize,
        'files': filesMeta,
      });

      final headerBytes = utf8.encode(headerJson);
      final lenData = ByteData(4)..setUint32(0, headerBytes.length);
      socket.add(lenData.buffer.asUint8List());
      socket.add(headerBytes);
      await socket.flush();

      // 2. Read Receiver Response (Accept/Decline)
      final respLenBytes = await streamReader.readExactBytes(4);
      final respLen = ByteData.sublistView(respLenBytes).getUint32(0);
      final respBytes = await streamReader.readExactBytes(respLen);
      final respJson = jsonDecode(utf8.decode(respBytes)) as Map<String, dynamic>;

      if (respJson['accepted'] != true) {
        onError('Recipient declined the connection request.');
        await socket.close();
        return;
      }

      _activeBatch = TransferBatch(
        batchId: '${DateTime.now().millisecondsSinceEpoch}',
        peerId: peer.id,
        peerName: peer.name,
        direction: TransferDirection.sent,
        items: items,
      );

      onProgress(_activeBatch!);

      // 3. Stream File Chunks
      for (int i = 0; i < items.length; i++) {
        if (_isCancelled) break;
        final item = items[i];
        final file = File(item.path);
        if (!await file.exists()) {
          _updateItemState(i, status: TransferStatus.failed, errorMessage: 'File not found');
          continue;
        }

        final fileStream = file.openRead();
        int bytesSentForItem = 0;
        DateTime lastSampleTime = DateTime.now();
        int lastBytesSample = 0;
        int chunkCounter = 0;

        _updateItemState(i, status: TransferStatus.transferring);

        await for (final chunk in fileStream) {
          while (_isPaused && !_isCancelled) {
            await Future.delayed(const Duration(milliseconds: 200));
          }
          if (_isCancelled) break;

          socket.add(chunk);
          bytesSentForItem += chunk.length;
          chunkCounter++;

          // Periodic flush so the sender doesn't race far ahead of a slow
          // receiver / small socket buffer, without paying flush cost per chunk.
          if (chunkCounter % flushEveryNChunks == 0) {
            await socket.flush();
          }

          final now = DateTime.now();
          final elapsed = now.difference(lastSampleTime).inMilliseconds;
          double currentSpeed = _activeBatch!.items[i].speedBytesPerSec;

          if (elapsed >= 250) {
            final deltaBytes = bytesSentForItem - lastBytesSample;
            currentSpeed = (deltaBytes / (elapsed / 1000.0));
            lastSampleTime = now;
            lastBytesSample = bytesSentForItem;
          }

          _updateItemState(
            i,
            bytesTransferred: bytesSentForItem,
            speedBytesPerSec: currentSpeed,
          );
          _emitProgress(onProgress);
        }

        await socket.flush();

        if (bytesSentForItem >= item.size) {
          _updateItemState(i, status: TransferStatus.completed, bytesTransferred: item.size);
        } else if (_isCancelled) {
          _updateItemState(i, status: TransferStatus.cancelled);
        }
        // Unconditional emit so each file's final state is always reflected.
        onProgress(_activeBatch!);
      }

      if (_isCancelled) {
        onError('Transfer was cancelled');
      } else {
        onCompleted(_activeBatch!);
      }
    } catch (e) {
      onError('Sender error: $e');
    } finally {
      await _clientSocket?.close();
      _clientSocket = null;
    }
  }

  void pauseTransfer() => _isPaused = true;
  void resumeTransfer() => _isPaused = false;
  void cancelTransfer() {
    _isCancelled = true;
    _clientSocket?.close();
  }

  void _updateItemState(
    int index, {
    TransferStatus? status,
    int? bytesTransferred,
    double? speedBytesPerSec,
    String? errorMessage,
  }) {
    if (_activeBatch == null || index >= _activeBatch!.items.length) return;
    final oldItem = _activeBatch!.items[index];
    final newItem = oldItem.copyWith(
      status: status ?? oldItem.status,
      bytesTransferred: bytesTransferred ?? oldItem.bytesTransferred,
      speedBytesPerSec: speedBytesPerSec ?? oldItem.speedBytesPerSec,
      errorMessage: errorMessage ?? oldItem.errorMessage,
    );
    final newItems = List<TransferItem>.from(_activeBatch!.items);
    newItems[index] = newItem;
    _activeBatch = _activeBatch!.copyWith(items: newItems);
  }
}

// Utility class to buffer socket stream data cleanly.
//
// Optimized for large transfers: keeps a queue of the raw Uint8List chunks
// as they arrive (no per-byte boxing into List<int>), and tracks an offset
// into the front chunk instead of doing an O(n) removeRange on every read.
class ChunkReader {
  final Stream<Uint8List> _stream;
  final List<Uint8List> _queue = [];
  int _queuedBytes = 0;
  int _offset = 0; // offset into the first chunk in _queue
  Completer<void>? _dataCompleter;
  bool _isClosed = false;

  ChunkReader(this._stream) {
    _stream.listen(
      (data) {
        _queue.add(data);
        _queuedBytes += data.length;
        if (_dataCompleter != null && !_dataCompleter!.isCompleted) {
          _dataCompleter!.complete();
        }
      },
      onDone: () {
        _isClosed = true;
        if (_dataCompleter != null && !_dataCompleter!.isCompleted) {
          _dataCompleter!.complete();
        }
      },
      onError: (_) => _isClosed = true,
    );
  }

  Future<Uint8List> readExactBytes(int count) async {
    while (_queuedBytes < count) {
      if (_isClosed) {
        throw Exception('Socket closed unexpectedly');
      }
      _dataCompleter = Completer<void>();
      await _dataCompleter!.future;
    }

    final result = Uint8List(count);
    int written = 0;
    while (written < count) {
      final chunk = _queue.first;
      final available = chunk.length - _offset;
      final needed = count - written;
      final take = available < needed ? available : needed;

      result.setRange(written, written + take, chunk, _offset);
      written += take;
      _offset += take;
      _queuedBytes -= take;

      if (_offset >= chunk.length) {
        _queue.removeAt(0);
        _offset = 0;
      }
    }
    return result;
  }
}