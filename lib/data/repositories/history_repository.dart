import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/transfer_item.dart';

class HistoryRepository {
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDB();
    return _db!;
  }

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'sharen_history.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE history (
            id TEXT PRIMARY KEY,
            name TEXT,
            path TEXT,
            size INTEGER,
            bytesTransferred INTEGER,
            status TEXT,
            direction TEXT,
            category TEXT,
            peerId TEXT,
            peerName TEXT,
            timestamp INTEGER,
            mimeType TEXT,
            errorMessage TEXT
          )
        ''');
      },
    );
  }

  Future<void> addTransfer(TransferItem item) async {
    final db = await database;
    await db.insert(
      'history',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> addBatchTransfers(List<TransferItem> items) async {
    final db = await database;
    final batch = db.batch();
    for (final item in items) {
      batch.insert(
        'history',
        item.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<TransferItem>> getAllHistory() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'history',
      orderBy: 'timestamp DESC',
    );
    return List.generate(maps.length, (i) => TransferItem.fromMap(maps[i]));
  }

  Future<List<TransferItem>> getHistoryByDirection(TransferDirection direction) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'history',
      where: 'direction = ?',
      whereArgs: [direction.name],
      orderBy: 'timestamp DESC',
    );
    return List.generate(maps.length, (i) => TransferItem.fromMap(maps[i]));
  }

  Future<void> clearHistory() async {
    final db = await database;
    await db.delete('history');
  }

  Future<void> deleteHistoryItem(String id) async {
    final db = await database;
    await db.delete('history', where: 'id = ?', whereArgs: [id]);
  }

  Future<Map<String, dynamic>> getTransferStats() async {
    final history = await getAllHistory();
    int totalSentBytes = 0;
    int totalReceivedBytes = 0;
    int completedCount = 0;

    for (final item in history) {
      if (item.status == TransferStatus.completed) {
        completedCount++;
        if (item.direction == TransferDirection.sent) {
          totalSentBytes += item.size;
        } else {
          totalReceivedBytes += item.size;
        }
      }
    }

    return {
      'totalSentBytes': totalSentBytes,
      'totalReceivedBytes': totalReceivedBytes,
      'totalFilesTransferred': completedCount,
    };
  }
}
