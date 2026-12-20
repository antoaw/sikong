import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../config/app_config.dart';

class BackupInspectionSummary {
  final String appVersion;
  final int schemaVersion;
  final String exportedAt;
  final int plotCount;
  final int cycleCount;
  final int bedCount;
  final int transactionCount;
  final int inventoryCount;
  final int seedCount;
  final int pestCount;
  final int photoCount;
  final Map<String, dynamic> databaseMap;
  final Map<String, Uint8List> photoFiles;

  const BackupInspectionSummary({
    required this.appVersion,
    required this.schemaVersion,
    required this.exportedAt,
    required this.plotCount,
    required this.cycleCount,
    required this.bedCount,
    required this.transactionCount,
    required this.inventoryCount,
    required this.seedCount,
    required this.pestCount,
    required this.photoCount,
    required this.databaseMap,
    required this.photoFiles,
  });
}

/// Layanan cadangan (Backup) & pemulihan (Restore) lokal berbasis file `.zip`
/// berisi `database.json` + folder `photos/` (100% offline, murni Dart).
class ZipBackupService {
  ZipBackupService._();

  static final _dateStamp = DateFormat('yyyyMMdd');

  static String buildBackupFileName({DateTime? now}) {
    return 'UbiTrack_Backup_${_dateStamp.format(now ?? DateTime.now())}.zip';
  }

  /// Mengemas seluruh Map database + file foto fisik menjadi satu arsip `.zip`.
  static Future<Uint8List> buildZipBackupBytes(
    Map<String, dynamic> rawDatabaseMap,
  ) async {
    final cloned =
        jsonDecode(jsonEncode(rawDatabaseMap)) as Map<String, dynamic>;
    final zipEntries = <String, Uint8List>{};
    final pathToZipKey = <String, String>{};
    var photoIndex = 0;

    Future<String?> packPhoto(String? localPath) async {
      if (localPath == null || localPath.trim().isEmpty) return localPath;
      if (localPath.startsWith('zip://')) return localPath;
      if (kIsWeb) return localPath;
      if (pathToZipKey.containsKey(localPath)) {
        return 'zip://${pathToZipKey[localPath]}';
      }
      final file = File(localPath);
      if (!file.existsSync()) return localPath;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return localPath;
      photoIndex++;
      final ext = p.extension(localPath).isEmpty ? '.jpg' : p.extension(localPath);
      final base = p
          .basenameWithoutExtension(localPath)
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final zipKey = 'photos/${photoIndex}_$base$ext';
      zipEntries[zipKey] = bytes;
      pathToZipKey[localPath] = zipKey;
      return 'zip://$zipKey';
    }

    Future<void> rewriteTablePhotos(String table) async {
      final rows = cloned[table];
      if (rows is! List) return;
      for (final row in rows) {
        if (row is! Map<String, dynamic>) continue;
        if (row['photo_path'] is String) {
          row['photo_path'] = await packPhoto(row['photo_path'] as String);
        }
        if (row['photos_json'] is String &&
            (row['photos_json'] as String).trim().isNotEmpty) {
          try {
            final parsed = jsonDecode(row['photos_json'] as String);
            if (parsed is List) {
              for (final item in parsed) {
                if (item is Map<String, dynamic> && item['path'] is String) {
                  item['path'] = await packPhoto(item['path'] as String);
                }
              }
              row['photos_json'] = jsonEncode(parsed);
            }
          } catch (_) {
            // Abaikan jika format JSON tidak standar
          }
        }
      }
    }

    await rewriteTablePhotos('farmers');
    await rewriteTablePhotos('beds');
    await rewriteTablePhotos('transactions');
    await rewriteTablePhotos('inventory_items');
    await rewriteTablePhotos('pest_logs');

    cloned['app'] = AppConfig.appName;
    cloned['app_version'] = AppConfig.appVersion;
    cloned['photo_count'] = zipEntries.length;

    final jsonBytes = Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(cloned)),
    );
    zipEntries['database.json'] = jsonBytes;

    return encodeZipStored(zipEntries);
  }

  /// Membaca & memvalidasi isi file `.zip` cadangan sebelum dipulihkan.
  static BackupInspectionSummary inspectZipBackupBytes(Uint8List zipBytes) {
    final entries = decodeZip(zipBytes);
    final dbBytes = entries['database.json'];
    if (dbBytes == null || dbBytes.isEmpty) {
      throw const FormatException(
        'File backup tidak berisi database.json yang valid.',
      );
    }

    final decoded = jsonDecode(utf8.decode(dbBytes));
    final appTag = decoded is Map<String, dynamic> ? decoded['app'] : null;
    if (decoded is! Map<String, dynamic> ||
        (appTag != 'UbiTrack' && appTag != 'SiKong')) {
      throw const FormatException(
        'File ini bukan cadangan aplikasi UbiTrack yang valid.',
      );
    }

    final schemaVersion = (decoded['schema_version'] as num?)?.toInt() ?? 1;
    if (schemaVersion > AppConfig.dbSchemaVersion) {
      throw FormatException(
        'Versi skema cadangan (v$schemaVersion) lebih baru dari aplikasi ini (v${AppConfig.dbSchemaVersion}). Perbarui aplikasi dulu.',
      );
    }

    final photoFiles = <String, Uint8List>{};
    for (final kv in entries.entries) {
      if (kv.key.startsWith('photos/') && kv.value.isNotEmpty) {
        photoFiles[kv.key] = kv.value;
      }
    }

    int countTable(String name) {
      final list = decoded[name];
      return list is List ? list.length : 0;
    }

    return BackupInspectionSummary(
      appVersion: (decoded['app_version'] as String?) ?? '1.x',
      schemaVersion: schemaVersion,
      exportedAt: (decoded['exported_at'] as String?) ?? '-',
      plotCount: countTable('plots'),
      cycleCount: countTable('planting_cycles'),
      bedCount: countTable('beds'),
      transactionCount: countTable('transactions'),
      inventoryCount: countTable('inventory_items'),
      seedCount: countTable('seed_stocks'),
      pestCount: countTable('pest_logs'),
      photoCount: photoFiles.length,
      databaseMap: decoded,
      photoFiles: photoFiles,
    );
  }

  /// Mengekstrak foto dari cadangan ke direktori lokal & mengubah path `zip://` menjadi path nyata.
  static Future<Map<String, dynamic>> materializeBackupPhotos(
    BackupInspectionSummary summary, {
    Directory? targetPhotoDir,
  }) async {
    final resolvedMap =
        jsonDecode(jsonEncode(summary.databaseMap)) as Map<String, dynamic>;
    final zipKeyToLocalPath = <String, String>{};

    if (!kIsWeb && summary.photoFiles.isNotEmpty) {
      final baseDir = targetPhotoDir ??
          Directory(
            p.join(
              (await getApplicationDocumentsDirectory()).path,
              'sikong_restored_photos',
            ),
          );
      if (!await baseDir.exists()) {
        await baseDir.create(recursive: true);
      }
      for (final kv in summary.photoFiles.entries) {
        final safeFileName = p.basename(kv.key);
        final destPath = p.join(baseDir.path, safeFileName);
        await File(destPath).writeAsBytes(kv.value, flush: true);
        zipKeyToLocalPath['zip://${kv.key}'] = destPath;
      }
    }

    String? remap(String? raw) {
      if (raw == null) return null;
      return zipKeyToLocalPath[raw] ?? raw;
    }

    void rewriteTable(String table) {
      final rows = resolvedMap[table];
      if (rows is! List) return;
      for (final row in rows) {
        if (row is! Map<String, dynamic>) continue;
        if (row['photo_path'] is String) {
          row['photo_path'] = remap(row['photo_path'] as String);
        }
        if (row['photos_json'] is String &&
            (row['photos_json'] as String).trim().isNotEmpty) {
          try {
            final parsed = jsonDecode(row['photos_json'] as String);
            if (parsed is List) {
              for (final item in parsed) {
                if (item is Map<String, dynamic> && item['path'] is String) {
                  item['path'] = remap(item['path'] as String);
                }
              }
              row['photos_json'] = jsonEncode(parsed);
            }
          } catch (_) {
            // Abaikan
          }
        }
      }
    }

    rewriteTable('farmers');
    rewriteTable('beds');
    rewriteTable('transactions');
    rewriteTable('inventory_items');
    rewriteTable('pest_logs');

    return resolvedMap;
  }

  /// Menyimpan file `.zip` secara permanen di folder `sikong_backups`.
  static Future<String?> saveLocalZipBackup({
    required String filename,
    required Uint8List bytes,
  }) async {
    if (kIsWeb) return null;
    final appDir = await getApplicationDocumentsDirectory();
    final backupDir = Directory(p.join(appDir.path, 'sikong_backups'));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    final destPath = p.join(backupDir.path, filename);
    await File(destPath).writeAsBytes(bytes, flush: true);
    return destPath;
  }

  /// Mendaftar semua file cadangan `.zip` yang ditemukan di folder aplikasi maupun Download Android.
  static Future<List<File>> listAvailableZipBackups() async {
    if (kIsWeb) return [];
    final found = <String, File>{};

    final appDir = await getApplicationDocumentsDirectory();
    final candidateDirs = <Directory>[
      Directory(p.join(appDir.path, 'sikong_backups')),
      Directory(p.join(appDir.path, 'UbiTrack_Exports')),
      if (Platform.isAndroid) Directory('/storage/emulated/0/Download'),
    ];
    try {
      final dl = await getDownloadsDirectory();
      if (dl != null) candidateDirs.add(dl);
    } catch (_) {}

    for (final dir in candidateDirs) {
      try {
        if (!dir.existsSync()) continue;
        for (final entity in dir.listSync()) {
          final lower = p.basename(entity.path).toLowerCase();
          if (entity is File &&
              lower.endsWith('.zip') &&
              (lower.contains('ubitrack') || lower.contains('sikong'))) {
            found[entity.path] = entity;
          }
        }
      } catch (_) {
        // Beberapa folder eksternal mungkin tidak dapat dibaca tanpa izin khusus
      }
    }

    final list = found.values.toList();
    list.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return list;
  }

  // ---------------------------------------------------------------------------
  // PURE-DART PKZIP ENCODER (STORED) & DECODER (STORED + DEFLATE)
  // ---------------------------------------------------------------------------
  static Uint8List encodeZipStored(Map<String, Uint8List> files) {
    final out = BytesBuilder();
    final centralDir = BytesBuilder();
    var offset = 0;
    var count = 0;

    for (final entry in files.entries) {
      final nameBytes = utf8.encode(entry.key);
      final data = entry.value;
      final crc = _crc32(data);
      final size = data.length;

      final localHeader = ByteData(30);
      localHeader.setUint32(0, 0x04034b50, Endian.little);
      localHeader.setUint16(4, 20, Endian.little);
      localHeader.setUint16(6, 0, Endian.little);
      localHeader.setUint16(8, 0, Endian.little); // Stored
      localHeader.setUint16(10, 0, Endian.little);
      localHeader.setUint16(12, 0x5421, Endian.little);
      localHeader.setUint32(14, crc, Endian.little);
      localHeader.setUint32(18, size, Endian.little);
      localHeader.setUint32(22, size, Endian.little);
      localHeader.setUint16(26, nameBytes.length, Endian.little);
      localHeader.setUint16(28, 0, Endian.little);

      out.add(localHeader.buffer.asUint8List());
      out.add(nameBytes);
      out.add(data);

      final cdHeader = ByteData(46);
      cdHeader.setUint32(0, 0x02014b50, Endian.little);
      cdHeader.setUint16(4, 20, Endian.little);
      cdHeader.setUint16(6, 20, Endian.little);
      cdHeader.setUint16(8, 0, Endian.little);
      cdHeader.setUint16(10, 0, Endian.little);
      cdHeader.setUint16(12, 0, Endian.little);
      cdHeader.setUint16(14, 0x5421, Endian.little);
      cdHeader.setUint32(16, crc, Endian.little);
      cdHeader.setUint32(20, size, Endian.little);
      cdHeader.setUint32(24, size, Endian.little);
      cdHeader.setUint16(28, nameBytes.length, Endian.little);
      cdHeader.setUint16(30, 0, Endian.little);
      cdHeader.setUint16(32, 0, Endian.little);
      cdHeader.setUint16(34, 0, Endian.little);
      cdHeader.setUint16(36, 0, Endian.little);
      cdHeader.setUint32(38, 0, Endian.little);
      cdHeader.setUint32(42, offset, Endian.little);

      centralDir.add(cdHeader.buffer.asUint8List());
      centralDir.add(nameBytes);

      offset += 30 + nameBytes.length + size;
      count++;
    }

    final cdBytes = centralDir.toBytes();
    out.add(cdBytes);

    final eocd = ByteData(22);
    eocd.setUint32(0, 0x06054b50, Endian.little);
    eocd.setUint16(4, 0, Endian.little);
    eocd.setUint16(6, 0, Endian.little);
    eocd.setUint16(8, count, Endian.little);
    eocd.setUint16(10, count, Endian.little);
    eocd.setUint32(12, cdBytes.length, Endian.little);
    eocd.setUint32(16, offset, Endian.little);
    eocd.setUint16(20, 0, Endian.little);
    out.add(eocd.buffer.asUint8List());

    return out.toBytes();
  }

  static Map<String, Uint8List> decodeZip(Uint8List bytes) {
    if (bytes.length < 22) {
      throw const FormatException('File ZIP tidak valid atau terpotong.');
    }
    final bd = ByteData.sublistView(bytes);

    // Cari End of Central Directory (0x06054b50) dari belakang
    var eocdOffset = -1;
    final minSearch = (bytes.length - 65557).clamp(0, bytes.length - 22);
    for (var i = bytes.length - 22; i >= minSearch; i--) {
      if (bd.getUint32(i, Endian.little) == 0x06054b50) {
        eocdOffset = i;
        break;
      }
    }
    if (eocdOffset < 0) {
      throw const FormatException('Header ZIP (EOCD) tidak ditemukan.');
    }

    final totalEntries = bd.getUint16(eocdOffset + 10, Endian.little);
    final cdOffset = bd.getUint32(eocdOffset + 16, Endian.little);

    final result = <String, Uint8List>{};
    var pos = cdOffset;

    for (var i = 0; i < totalEntries; i++) {
      if (pos + 46 > bytes.length ||
          bd.getUint32(pos, Endian.little) != 0x02014b50) {
        break;
      }
      final method = bd.getUint16(pos + 10, Endian.little);
      final compSize = bd.getUint32(pos + 20, Endian.little);
      final nameLen = bd.getUint16(pos + 28, Endian.little);
      final extraLen = bd.getUint16(pos + 30, Endian.little);
      final commentLen = bd.getUint16(pos + 32, Endian.little);
      final localOffset = bd.getUint32(pos + 42, Endian.little);

      final name = utf8.decode(bytes.sublist(pos + 46, pos + 46 + nameLen));
      pos += 46 + nameLen + extraLen + commentLen;

      if (localOffset + 30 > bytes.length ||
          bd.getUint32(localOffset, Endian.little) != 0x04034b50) {
        continue;
      }
      final lhNameLen = bd.getUint16(localOffset + 26, Endian.little);
      final lhExtraLen = bd.getUint16(localOffset + 28, Endian.little);
      final dataStart = localOffset + 30 + lhNameLen + lhExtraLen;
      final dataEnd = dataStart + compSize;
      if (dataEnd > bytes.length) continue;

      final rawSlice = bytes.sublist(dataStart, dataEnd);
      if (method == 0) {
        result[name] = Uint8List.fromList(rawSlice);
      } else if (method == 8) {
        final inflated = ZLibDecoder(raw: true).convert(rawSlice);
        result[name] = Uint8List.fromList(inflated);
      }
    }

    return result;
  }

  static int _crc32(Uint8List bytes) {
    var crc = 0xffffffff;
    for (final byte in bytes) {
      crc ^= byte;
      for (var i = 0; i < 8; i++) {
        if ((crc & 1) != 0) {
          crc = (crc >>> 1) ^ 0xedb88320;
        } else {
          crc = crc >>> 1;
        }
      }
    }
    return (~crc) & 0xffffffff;
  }
}
