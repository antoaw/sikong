import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import 'business_calculator_service.dart';
import 'calculator_service.dart';
import 'excel_template_service.dart';
import 'photo_quality_service.dart';
import 'schedule_service.dart';
import 'zip_backup_service.dart';

class StagedImportPhoto {
  final String fileName;
  final String caption;
  final Uint8List bytes;

  const StagedImportPhoto({
    required this.fileName,
    required this.caption,
    required this.bytes,
  });
}

class ParsedImportRow {
  final int rowNumber;
  final List<String> rawValues;
  final Map<String, dynamic>? dbRow;
  final Map<String, List<Map<String, dynamic>>> extraTableRows;
  final List<StagedImportPhoto> stagedPhotos;
  final List<String> missingPhotoNames;
  final String? errorReason;
  final bool isDuplicate;
  final String summaryText;

  const ParsedImportRow({
    required this.rowNumber,
    required this.rawValues,
    this.dbRow,
    this.extraTableRows = const {},
    this.stagedPhotos = const [],
    this.missingPhotoNames = const [],
    this.errorReason,
    this.isDuplicate = false,
    required this.summaryText,
  });

  bool get isValid =>
      errorReason == null && (dbRow != null || extraTableRows.isNotEmpty);
}

class ImportPreviewResult {
  final ImportDataType type;
  final List<String> headers;
  final List<ParsedImportRow> validRows;
  final List<ParsedImportRow> errorRows;
  final int skippedExampleCount;
  final int skippedEmptyCount;
  final bool importedFromZip;
  final String? innerSpreadsheetName;

  const ImportPreviewResult({
    required this.type,
    required this.headers,
    required this.validRows,
    required this.errorRows,
    required this.skippedExampleCount,
    required this.skippedEmptyCount,
    this.importedFromZip = false,
    this.innerSpreadsheetName,
  });

  int get duplicateCount => validRows.where((r) => r.isDuplicate).length;
  int get totalMatchedPhotos =>
      validRows.fold<int>(0, (s, r) => s + r.stagedPhotos.length);
  int get totalMissingPhotos =>
      validRows.fold<int>(0, (s, r) => s + r.missingPhotoNames.length);
}

class CalculatorBatchRow {
  final int rowNumber;
  final String scenarioName;
  final double areaHa;
  final int spacingRowCm;
  final int spacingColCm;
  final double? soilPh;
  final HarvestScenario scenario;
  final CalculationResult result;

  const CalculatorBatchRow({
    required this.rowNumber,
    required this.scenarioName,
    required this.areaHa,
    required this.spacingRowCm,
    required this.spacingColCm,
    this.soilPh,
    required this.scenario,
    required this.result,
  });
}

class BusinessBatchRow {
  final int rowNumber;
  final String scenarioName;
  final double freshHarvestKg;
  final BusinessComparisonResult comparison;

  const BusinessBatchRow({
    required this.rowNumber,
    required this.scenarioName,
    required this.freshHarvestKg,
    required this.comparison,
  });
}

/// Parser & validator data impor `.xlsx`, `.csv`, dan paket `.zip` (Excel + foto) 100% offline.
class DataImportService {
  DataImportService._();

  static const _uuid = Uuid();

  /// Parsing angka format Indonesia (mis. `Rp 1.500.000`, `2.500,5`, `0,5`, `85000`).
  static double? parseIndonesianNumber(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return null;
    s = s.replaceAll(RegExp(r'^rp\.?\s*', caseSensitive: false), '');
    s = s.replaceAll(RegExp(r'\s+'), '');

    if (s.isEmpty) return null;
    final hasDot = s.contains('.');
    final hasComma = s.contains(',');

    if (hasDot && hasComma) {
      if (s.lastIndexOf(',') > s.lastIndexOf('.')) {
        s = s.replaceAll('.', '').replaceAll(',', '.');
      } else {
        s = s.replaceAll(',', '');
      }
    } else if (hasComma) {
      final parts = s.split(',');
      if (parts.length == 2 && parts[1].length <= 2) {
        s = '${parts[0]}.${parts[1]}';
      } else {
        s = s.replaceAll(',', '');
      }
    } else if (hasDot) {
      if (RegExp(r'^-?\d{1,3}(\.\d{3})+$').hasMatch(s)) {
        s = s.replaceAll('.', '');
      }
    }

    return double.tryParse(s);
  }

  /// Parsing tanggal format `DD/MM/YYYY`, `DD-MM-YYYY`, `YYYY-MM-DD`, atau Excel serial date.
  static DateTime? parseFlexibleDate(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;

    final dmy = RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})$').firstMatch(s);
    if (dmy != null) {
      final d = int.tryParse(dmy.group(1)!);
      final m = int.tryParse(dmy.group(2)!);
      final y = int.tryParse(dmy.group(3)!);
      if (d != null &&
          m != null &&
          y != null &&
          m >= 1 &&
          m <= 12 &&
          d >= 1 &&
          d <= 31) {
        final dt = DateTime(y, m, d);
        if (dt.year == y && dt.month == m && dt.day == d) return dt;
      }
      return null;
    }

    final ymd = RegExp(r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})').firstMatch(s);
    if (ymd != null) {
      final y = int.tryParse(ymd.group(1)!);
      final m = int.tryParse(ymd.group(2)!);
      final d = int.tryParse(ymd.group(3)!);
      if (d != null &&
          m != null &&
          y != null &&
          m >= 1 &&
          m <= 12 &&
          d >= 1 &&
          d <= 31) {
        final dt = DateTime(y, m, d);
        if (dt.year == y && dt.month == m && dt.day == d) return dt;
      }
      return null;
    }

    final serial = double.tryParse(s);
    if (serial != null && serial >= 30000 && serial <= 80000) {
      return DateTime(1899, 12, 30).add(Duration(days: serial.floor()));
    }

    return null;
  }

  /// Membaca tabel baris-kolom dari file `.csv`.
  static List<List<String>> parseCsvTable(String content) {
    var cleaned = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (cleaned.endsWith('\n')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    final lines = cleaned.split('\n');
    if (lines.isEmpty) return const [];

    final firstLine =
        lines.firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
    final semicolonCount = ';'.allMatches(firstLine).length;
    final commaCount = ','.allMatches(firstLine).length;
    final sep = semicolonCount > commaCount ? ';' : ',';

    final rows = <List<String>>[];
    for (final line in lines) {
      final cells = <String>[];
      final buf = StringBuffer();
      var inQuotes = false;
      for (var i = 0; i < line.length; i++) {
        final ch = line[i];
        if (ch == '"') {
          if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
            buf.write('"');
            i++;
          } else {
            inQuotes = !inQuotes;
          }
        } else if (ch == sep && !inQuotes) {
          cells.add(buf.toString().trim());
          buf.clear();
        } else {
          buf.write(ch);
        }
      }
      cells.add(buf.toString().trim());
      rows.add(cells);
    }
    return rows;
  }

  /// Membaca sheet `Data` (atau sheet pertama bila tidak ditemukan) dari file `.xlsx`.
  static List<List<String>> parseXlsxTable(Uint8List bytes) {
    final files = ZipBackupService.decodeZip(bytes);

    final sharedStrings = <String>[];
    final ssBytes = files['xl/sharedStrings.xml'];
    if (ssBytes != null) {
      final ssXml = utf8.decode(ssBytes, allowMalformed: true);
      final siMatches = RegExp(r'<si\b[^>]*>([\s\S]*?)</si>').allMatches(ssXml);
      for (final m in siMatches) {
        final inner = m.group(1) ?? '';
        final tParts = RegExp(r'<t\b[^>]*>([\s\S]*?)</t>')
            .allMatches(inner)
            .map((tm) => _unescapeXml(tm.group(1) ?? ''))
            .join();
        sharedStrings.add(tParts);
      }
    }

    String? targetSheetPath;
    final wbBytes = files['xl/workbook.xml'];
    if (wbBytes != null) {
      final wbXml = utf8.decode(wbBytes, allowMalformed: true);
      final sheetMatches = RegExp(r'<sheet\b([^>]+)/?>').allMatches(wbXml);
      var idx = 0;
      for (final sm in sheetMatches) {
        idx++;
        final attrs = sm.group(1) ?? '';
        final nameMatch = RegExp(r'name="([^"]+)"').firstMatch(attrs);
        final sheetName = (nameMatch?.group(1) ?? '').trim().toLowerCase();
        if (sheetName == 'data') {
          targetSheetPath = 'xl/worksheets/sheet$idx.xml';
          break;
        }
      }
    }
    targetSheetPath ??= files.containsKey('xl/worksheets/sheet2.xml')
        ? 'xl/worksheets/sheet2.xml'
        : 'xl/worksheets/sheet1.xml';

    final sheetBytes =
        files[targetSheetPath] ?? files['xl/worksheets/sheet1.xml'];
    if (sheetBytes == null) {
      throw const FormatException(
        'Sheet data tidak ditemukan di dalam file Excel.',
      );
    }

    final xml = utf8.decode(sheetBytes, allowMalformed: true);
    final rows = <List<String>>[];
    final rowMatches = RegExp(r'<row\b[^>]*>([\s\S]*?)</row>').allMatches(xml);

    for (final rm in rowMatches) {
      final rowBody = rm.group(1) ?? '';
      final cellMap = <int, String>{};
      var maxCol = -1;

      final cellMatches =
          RegExp(r'<c\b([^>]*)>([\s\S]*?)</c>').allMatches(rowBody);
      for (final cm in cellMatches) {
        final attrs = cm.group(1) ?? '';
        final body = cm.group(2) ?? '';
        final refMatch = RegExp(r'r="([A-Z]+)\d+"').firstMatch(attrs);
        final colIdx = refMatch != null
            ? _colLetterToIndex(refMatch.group(1)!)
            : (maxCol + 1);
        if (colIdx > maxCol) maxCol = colIdx;

        final typeMatch = RegExp(r't="([^"]+)"').firstMatch(attrs);
        final cellType = typeMatch?.group(1) ?? '';

        String value = '';
        if (cellType == 's') {
          final vMatch = RegExp(r'<v>(\d+)</v>').firstMatch(body);
          final idx = int.tryParse(vMatch?.group(1) ?? '');
          if (idx != null && idx >= 0 && idx < sharedStrings.length) {
            value = sharedStrings[idx];
          }
        } else if (cellType == 'inlineStr') {
          value = RegExp(r'<t\b[^>]*>([\s\S]*?)</t>')
              .allMatches(body)
              .map((tm) => _unescapeXml(tm.group(1) ?? ''))
              .join();
        } else {
          final vMatch = RegExp(r'<v>([\s\S]*?)</v>').firstMatch(body);
          value = _unescapeXml((vMatch?.group(1) ?? '').trim());
        }
        cellMap[colIdx] = value.trim();
      }

      if (maxCol < 0) {
        rows.add(const []);
      } else {
        rows.add(
          List<String>.generate(maxCol + 1, (c) => cellMap[c] ?? ''),
        );
      }
    }

    return rows;
  }

  /// Mengekstrak tabel Excel/CSV serta kamus foto dari file `.xlsx`, `.csv`, atau paket `.zip`.
  static ({
    List<List<String>> table,
    Map<String, Uint8List> photoPool,
    bool fromZip,
    String? innerName,
  }) _extractSpreadsheetAndPhotos(Uint8List bytes, String fileName) {
    final lowerName = fileName.toLowerCase();
    if (lowerName.endsWith('.csv')) {
      return (
        table: parseCsvTable(utf8.decode(bytes, allowMalformed: true)),
        photoPool: const {},
        fromZip: false,
        innerName: fileName,
      );
    }
    if (lowerName.endsWith('.xlsx')) {
      return (
        table: parseXlsxTable(bytes),
        photoPool: const {},
        fromZip: false,
        innerName: fileName,
      );
    }
    if (lowerName.endsWith('.zip')) {
      final zipEntries = ZipBackupService.decodeZip(bytes);
      String? sheetKey;
      Uint8List? sheetBytes;
      final photos = <String, Uint8List>{};

      for (final entry in zipEntries.entries) {
        final key = entry.key.replaceAll('\\', '/');
        if (key.startsWith('__MACOSX/') || key.endsWith('/')) continue;
        final base = p.basename(key).toLowerCase();
        if (base.startsWith('._') || base.startsWith('~\$')) continue;

        if (sheetKey == null &&
            (base.endsWith('.xlsx') || base.endsWith('.csv'))) {
          sheetKey = key;
          sheetBytes = entry.value;
        } else if (base.endsWith('.jpg') ||
            base.endsWith('.jpeg') ||
            base.endsWith('.png') ||
            base.endsWith('.webp')) {
          photos[key.toLowerCase()] = entry.value;
          photos[base] = entry.value;
        }
      }

      if (sheetKey == null || sheetBytes == null) {
        throw const FormatException(
          'File ZIP tidak berisi file Excel (.xlsx) atau CSV (.csv).',
        );
      }

      final tbl = sheetKey.toLowerCase().endsWith('.csv')
          ? parseCsvTable(utf8.decode(sheetBytes, allowMalformed: true))
          : parseXlsxTable(sheetBytes);
      return (
        table: tbl,
        photoPool: photos,
        fromZip: true,
        innerName: p.basename(sheetKey),
      );
    }

    throw const FormatException(
      'Format file tidak didukung. Gunakan file .xlsx, .csv, atau .zip.',
    );
  }

  /// Mencocokkan daftar nama file foto & keterangan pada satu baris impor.
  static ({List<StagedImportPhoto> matched, List<String> missing})
      _matchRowPhotos({
    required String rawNames,
    required String rawCaptions,
    required Map<String, Uint8List> photoPool,
  }) {
    if (rawNames.trim().isEmpty) {
      return (matched: const [], missing: const []);
    }
    final names = rawNames
        .split(RegExp(r'[;|,\n]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final captions = rawCaptions
        .split(RegExp(r'[;|\n]+'))
        .map((e) => e.trim())
        .toList();

    final matched = <StagedImportPhoto>[];
    final missing = <String>[];

    for (var i = 0; i < names.length; i++) {
      final raw = names[i];
      final cap = i < captions.length ? captions[i] : '';
      final norm = raw.replaceAll('\\', '/').toLowerCase();
      final base = p.basename(norm);

      Uint8List? bytes = photoPool[norm] ?? photoPool[base];
      if (bytes == null && !kIsWeb) {
        try {
          final localFile = File(raw);
          if (localFile.existsSync()) {
            bytes = localFile.readAsBytesSync();
          }
        } catch (_) {}
      }

      if (bytes != null && bytes.isNotEmpty) {
        matched.add(
          StagedImportPhoto(
            fileName: p.basename(raw),
            caption: cap,
            bytes: bytes,
          ),
        );
      } else {
        missing.add(raw);
      }
    }

    return (matched: matched, missing: missing);
  }

  /// Mencari ID siklus berdasarkan kolom opsional `nama_petak_atau_siklus` (dukungan multi-lahan).
  static String _resolveCycleId({
    required String rawPlotOrCycle,
    required String fallbackCycleId,
    required List<Plot> plots,
    required List<PlantingCycle> cycles,
  }) {
    final q = rawPlotOrCycle.trim().toLowerCase();
    if (q.isEmpty || cycles.isEmpty) return fallbackCycleId;

    // 1. Cocokkan nama siklus persis atau mengandung
    for (final c in cycles) {
      if (c.name.trim().toLowerCase() == q) return c.id;
    }
    // 2. Cocokkan nama petak -> ambil siklus terbaru/aktif di petak itu
    for (final pl in plots) {
      if (pl.name.trim().toLowerCase() == q ||
          pl.name.trim().toLowerCase().contains(q)) {
        final matches = cycles.where((c) => c.plotId == pl.id).toList();
        if (matches.isNotEmpty) {
          final active = matches.where((c) => c.status == 'aktif').toList();
          return (active.isNotEmpty ? active.first : matches.first).id;
        }
      }
    }
    for (final c in cycles) {
      if (c.name.trim().toLowerCase().contains(q)) return c.id;
    }
    return fallbackCycleId;
  }

  /// Menyimpan foto-foto yang cocok dari ZIP ke folder lokal aplikasi dan mengisi `photo_path` & `photos_json`.
  static Future<List<Map<String, dynamic>>> materializeStagedPhotos({
    required ImportDataType type,
    required List<ParsedImportRow> rows,
  }) async {
    final subfolder = switch (type) {
      ImportDataType.hama => 'sikong_ai_photos',
      ImportDataType.bedengan => 'sikong_bed_photos',
      ImportDataType.inventaris => 'sikong_inventory_photos',
      _ => 'sikong_finance_photos',
    };

    Directory? targetDir;
    if (!kIsWeb) {
      final appDir = await getApplicationDocumentsDirectory();
      targetDir = Directory(p.join(appDir.path, subfolder));
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }
    }

    final result = <Map<String, dynamic>>[];
    var seq = 0;

    for (final r in rows) {
      final map = Map<String, dynamic>.from(r.dbRow!);
      if (r.stagedPhotos.isNotEmpty && targetDir != null) {
        final attachments = <PhotoAttachment>[];
        final now = DateTime.now();
        for (final photo in r.stagedPhotos) {
          seq++;
          final compressed = PhotoQualityService.compressScanBytes(photo.bytes);
          final safeBase = p
              .basenameWithoutExtension(photo.fileName)
              .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
              .toLowerCase();
          final ts = now.millisecondsSinceEpoch;
          final dest = p.join(
            targetDir.path,
            'imp_${safeBase}_${ts}_$seq.jpg',
          );
          await File(dest).writeAsBytes(compressed, flush: true);
          attachments.add(
            PhotoAttachment(
              path: dest,
              caption: photo.caption,
              takenAt: now,
            ),
          );
        }
        if (attachments.isNotEmpty) {
          map['photos_json'] = PhotoAttachment.encodeList(attachments);
          if (map.containsKey('photo_path')) {
            map['photo_path'] = attachments.first.path;
          }
        }
      }
      result.add(map);
    }

    return result;
  }

  /// Parsing & validasi penuh dari file `.xlsx`, `.csv`, atau `.zip` (Excel + foto).
  static ImportPreviewResult parseAndValidate({
    required ImportDataType type,
    required Uint8List bytes,
    required String fileName,
    required String activeCycleId,
    String farmerId = 'farmer-default',
    List<Plot> existingPlots = const [],
    List<PlantingCycle> existingCycles = const [],
    List<InventoryItem> existingInventory = const [],
    List<SeedStock> existingSeeds = const [],
    List<FarmTransaction> existingTransactions = const [],
    List<PlantingBed> existingBeds = const [],
    List<ScheduleTask> existingTasks = const [],
    List<BuyerPrice> existingBuyerPrices = const [],
    List<GroupMember> existingGroupMembers = const [],
    List<PestLog> existingPestLogs = const [],
  }) {
    final spec = ExcelTemplateService.specFor(type);
    final extracted = _extractSpreadsheetAndPhotos(bytes, fileName);
    final table = extracted.table;
    final photoPool = extracted.photoPool;

    if (table.isEmpty) {
      return ImportPreviewResult(
        type: type,
        headers: spec.headers,
        validRows: const [],
        errorRows: const [
          ParsedImportRow(
            rowNumber: 1,
            rawValues: [],
            errorReason: 'File kosong atau tidak memiliki baris data.',
            summaryText: 'File kosong',
          ),
        ],
        skippedExampleCount: 0,
        skippedEmptyCount: 0,
        importedFromZip: extracted.fromZip,
        innerSpreadsheetName: extracted.innerName,
      );
    }

    var startIndex = 0;
    while (startIndex < table.length &&
        table[startIndex].every((c) => c.trim().isEmpty)) {
      startIndex++;
    }
    final dataStart = startIndex + 1;

    final validRows = <ParsedImportRow>[];
    final errorRows = <ParsedImportRow>[];
    var skippedExample = 0;
    var skippedEmpty = 0;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final createdPlotIdsByName = <String, String>{
      for (final pl in existingPlots) pl.name.trim().toLowerCase(): pl.id,
    };

    for (var i = dataStart; i < table.length; i++) {
      final rowNumber = i + 1;
      final raw = table[i].map((e) => e.trim()).toList();
      if (raw.isEmpty || raw.every((c) => c.isEmpty)) {
        skippedEmpty++;
        continue;
      }

      if (raw.any((c) => c.toUpperCase().contains('CONTOH'))) {
        skippedExample++;
        continue;
      }

      String cell(int idx) => idx < raw.length ? raw[idx].trim() : '';

      switch (type) {
        case ImportDataType.inventaris:
          final nama = cell(0);
          final hargaRaw = cell(1);
          final jumlahRaw = cell(2);
          final kondisiRaw = cell(3).isEmpty ? 'Baik' : cell(3);
          final catatan = cell(4);
          final photoMatch = _matchRowPhotos(
            rawNames: cell(5),
            rawCaptions: cell(6),
            photoPool: photoPool,
          );

          final errs = <String>[];
          if (nama.isEmpty) errs.add('nama barang wajib diisi');
          final harga = parseIndonesianNumber(hargaRaw);
          if (harga == null) {
            errs.add('harga_satuan harus berupa angka');
          } else if (harga < 0) {
            errs.add('harga_satuan tidak boleh negatif');
          }
          final jumlahNum = parseIndonesianNumber(jumlahRaw);
          if (jumlahNum == null || jumlahNum % 1 != 0) {
            errs.add('jumlah harus berupa angka bulat');
          } else if (jumlahNum <= 0) {
            errs.add('jumlah harus lebih dari 0');
          }
          final kondisi = _matchOption(
            kondisiRaw,
            ExcelTemplateService.inventoryConditions,
          );
          if (kondisi == null) {
            errs.add('kondisi harus Baik, Cukup, atau Rusak');
          }

          if (errs.isNotEmpty) {
            errorRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                errorReason: 'Baris $rowNumber: ${errs.join('; ')}',
                summaryText: nama.isEmpty ? 'Baris $rowNumber' : nama,
              ),
            );
          } else {
            final qty = jumlahNum!.round();
            final isDup = existingInventory.any(
              (item) =>
                  item.name.trim().toLowerCase() == nama.toLowerCase() &&
                  item.quantity == qty &&
                  (item.priceIdr - harga!).abs() < 1,
            );
            final model = InventoryItem(
              id: _uuid.v4(),
              name: nama,
              priceIdr: harga!,
              quantity: qty,
              condition: kondisi!,
              note: catatan,
              updatedAt: nowIso,
            );
            validRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                dbRow: model.toMap(),
                stagedPhotos: photoMatch.matched,
                missingPhotoNames: photoMatch.missing,
                isDuplicate: isDup,
                summaryText: '$nama ($qty x Rp ${harga.round()})',
              ),
            );
          }
          break;

        case ImportDataType.bibit:
          final jenis = cell(0);
          final jumlahRaw = cell(1);
          final hargaRaw = cell(2);
          final asal = cell(3);
          final kondisiRaw = cell(4).isEmpty ? 'Baik' : cell(4);

          final errs = <String>[];
          if (jenis.isEmpty) errs.add('jenis bibit wajib diisi');
          final jumlahNum = parseIndonesianNumber(jumlahRaw);
          if (jumlahNum == null || jumlahNum % 1 != 0) {
            errs.add('jumlah harus berupa angka bulat');
          } else if (jumlahNum <= 0) {
            errs.add('jumlah harus lebih dari 0');
          }
          final harga = parseIndonesianNumber(hargaRaw);
          if (harga == null) {
            errs.add('harga harus berupa angka');
          } else if (harga < 0) {
            errs.add('harga tidak boleh negatif');
          }
          final kondisi = _matchOption(
            kondisiRaw,
            ExcelTemplateService.seedConditions,
          );
          if (kondisi == null) {
            errs.add('kondisi harus Sangat Baik, Baik, atau Kurang Baik');
          }

          if (errs.isNotEmpty) {
            errorRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                errorReason: 'Baris $rowNumber: ${errs.join('; ')}',
                summaryText: jenis.isEmpty ? 'Baris $rowNumber' : jenis,
              ),
            );
          } else {
            final qty = jumlahNum!.round();
            final isDup = existingSeeds.any(
              (s) =>
                  s.seedType.trim().toLowerCase() == jenis.toLowerCase() &&
                  s.quantity == qty &&
                  (s.priceIdr - harga!).abs() < 1,
            );
            final model = SeedStock(
              id: _uuid.v4(),
              seedType: jenis,
              quantity: qty,
              origin: asal,
              priceIdr: harga!,
              condition: kondisi!,
              updatedAt: nowIso,
            );
            validRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                dbRow: model.toMap(),
                isDuplicate: isDup,
                summaryText: '$jenis ($qty stek)',
              ),
            );
          }
          break;

        case ImportDataType.transaksi:
          final tglRaw = cell(0);
          final jenisRaw = cell(1);
          final kategoriRaw = cell(2);
          final keterangan = cell(3);
          final nominalRaw = cell(4);
          final targetCycleId = _resolveCycleId(
            rawPlotOrCycle: cell(5),
            fallbackCycleId: activeCycleId,
            plots: existingPlots,
            cycles: existingCycles,
          );
          final photoMatch = _matchRowPhotos(
            rawNames: cell(6),
            rawCaptions: cell(7),
            photoPool: photoPool,
          );

          final errs = <String>[];
          final dt = parseFlexibleDate(tglRaw);
          if (dt == null) {
            errs.add('tanggal tidak valid (pakai format DD/MM/YYYY)');
          }
          final jenis = _matchOption(jenisRaw, ExcelTemplateService.txTypes);
          if (jenis == null) errs.add('jenis harus Biaya atau Pemasukan');
          final kategori = kategoriRaw.isEmpty
              ? null
              : _matchOption(kategoriRaw, ExcelTemplateService.txCategories);
          if (kategori == null) {
            errs.add('kategori tidak sesuai daftar Pilihan');
          }
          final nominal = parseIndonesianNumber(nominalRaw);
          if (nominal == null) {
            errs.add('jumlah_rupiah harus berupa angka');
          } else if (nominal <= 0) {
            errs.add('jumlah_rupiah harus lebih dari 0');
          }

          if (errs.isNotEmpty) {
            errorRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                errorReason: 'Baris $rowNumber: ${errs.join('; ')}',
                summaryText:
                    keterangan.isEmpty ? 'Baris $rowNumber' : keterangan,
              ),
            );
          } else {
            final txType = jenis == 'Pemasukan' ? 'income' : 'expense';
            final isDup = existingTransactions.any(
              (tx) =>
                  tx.type == txType &&
                  tx.txDate.year == dt!.year &&
                  tx.txDate.month == dt.month &&
                  tx.txDate.day == dt.day &&
                  (tx.amountIdr - nominal!).abs() < 1 &&
                  tx.note.trim().toLowerCase() == keterangan.toLowerCase(),
            );
            final model = FarmTransaction(
              id: _uuid.v4(),
              cycleId: targetCycleId,
              type: txType,
              category: kategori!,
              amountIdr: nominal!,
              txDate: dt!,
              note: keterangan,
              updatedAt: nowIso,
            );
            validRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                dbRow: model.toMap(),
                stagedPhotos: photoMatch.matched,
                missingPhotoNames: photoMatch.missing,
                isDuplicate: isDup,
                summaryText: '$jenis $kategori - Rp ${nominal.round()}',
              ),
            );
          }
          break;

        case ImportDataType.bedengan:
          final nama = cell(0);
          final pokokRaw = cell(1);
          final varietas = cell(2).isEmpty ? 'Singkong Manis / Lokal' : cell(2);
          final pupukRaw = cell(3).isEmpty
              ? ExcelTemplateService.bedFertilizers.first
              : cell(3);
          final biayaRaw = cell(4).isEmpty ? '0' : cell(4);
          final tglTanamRaw = cell(5);
          final detailPupuk = cell(6);
          final panenKgRaw = cell(7).isEmpty ? '0' : cell(7);
          final hargaJualRaw = cell(8).isEmpty ? '1800' : cell(8);
          final catatan = cell(9);
          final targetCycleId = _resolveCycleId(
            rawPlotOrCycle: cell(10),
            fallbackCycleId: activeCycleId,
            plots: existingPlots,
            cycles: existingCycles,
          );
          final photoMatch = _matchRowPhotos(
            rawNames: cell(11),
            rawCaptions: cell(12),
            photoPool: photoPool,
          );

          final errs = <String>[];
          if (nama.isEmpty) errs.add('nama bedengan wajib diisi');
          final pokokNum = parseIndonesianNumber(pokokRaw);
          if (pokokNum == null || pokokNum % 1 != 0) {
            errs.add('jumlah_pokok harus berupa angka bulat');
          } else if (pokokNum <= 0) {
            errs.add('jumlah_pokok harus lebih dari 0');
          }
          final pupuk =
              _matchOption(pupukRaw, ExcelTemplateService.bedFertilizers);
          if (pupuk == null) {
            errs.add('jenis_pupuk tidak sesuai daftar Pilihan');
          }
          final biaya = parseIndonesianNumber(biayaRaw);
          if (biaya == null || biaya < 0) {
            errs.add('biaya harus angka >= 0');
          }
          DateTime plantedDate = DateTime.now();
          if (tglTanamRaw.isNotEmpty) {
            final parsedDt = parseFlexibleDate(tglTanamRaw);
            if (parsedDt == null) {
              errs.add('tanggal_tanam tidak valid (pakai DD/MM/YYYY)');
            } else {
              plantedDate = parsedDt;
            }
          }
          final panenKg = parseIndonesianNumber(panenKgRaw);
          if (panenKg == null || panenKg < 0) {
            errs.add('panen_kg harus angka >= 0');
          }
          final hargaJual = parseIndonesianNumber(hargaJualRaw);
          if (hargaJual == null || hargaJual < 0) {
            errs.add('harga_jual_per_kg harus angka >= 0');
          }

          if (errs.isNotEmpty) {
            errorRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                errorReason: 'Baris $rowNumber: ${errs.join('; ')}',
                summaryText: nama.isEmpty ? 'Baris $rowNumber' : nama,
              ),
            );
          } else {
            final pokok = pokokNum!.round();
            final isDup = existingBeds.any(
              (b) =>
                  b.cycleId == targetCycleId &&
                  b.bedName.trim().toLowerCase() == nama.toLowerCase() &&
                  b.plantCount == pokok,
            );
            final model = PlantingBed(
              id: _uuid.v4(),
              cycleId: targetCycleId,
              bedName: nama,
              plantCount: pokok,
              seedVariety: AppConfig.cleanVarietyName(varietas),
              fertilizerType: pupuk!,
              fertilizerDetail: detailPupuk,
              treatmentCostIdr: biaya!,
              plantedDate: plantedDate,
              harvestedPlants: panenKg! > 0 ? pokok : 0,
              harvestKg: panenKg,
              harvestPricePerKg: hargaJual!,
              note: catatan,
              updatedAt: nowIso,
            );
            validRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                dbRow: model.toMap(),
                stagedPhotos: photoMatch.matched,
                missingPhotoNames: photoMatch.missing,
                isDuplicate: isDup,
                summaryText:
                    '$nama ($pokok pkk${panenKg > 0 ? ', panen ${panenKg.toStringAsFixed(1)} kg' : ''})',
              ),
            );
          }
          break;

        case ImportDataType.panen:
          final tglRaw = cell(0);
          final sumber = cell(1);
          final beratRaw = cell(2);
          final hargaRaw = cell(3);
          final pembeli = cell(4);
          final jenisJualRaw = cell(5).isEmpty ? 'Mentah' : cell(5);
          final targetCycleId = _resolveCycleId(
            rawPlotOrCycle: cell(6),
            fallbackCycleId: activeCycleId,
            plots: existingPlots,
            cycles: existingCycles,
          );
          final photoMatch = _matchRowPhotos(
            rawNames: cell(7),
            rawCaptions: cell(8),
            photoPool: photoPool,
          );

          final errs = <String>[];
          final dt = parseFlexibleDate(tglRaw);
          if (dt == null) {
            errs.add('tanggal tidak valid (pakai format DD/MM/YYYY)');
          }
          final berat = parseIndonesianNumber(beratRaw);
          if (berat == null || berat <= 0) {
            errs.add('berat_kg harus angka lebih dari 0');
          }
          final hargaPerKg = parseIndonesianNumber(hargaRaw);
          if (hargaPerKg == null || hargaPerKg < 0) {
            errs.add('harga_per_kg harus angka >= 0');
          }
          final jenisJual = _matchOption(
            jenisJualRaw,
            ExcelTemplateService.harvestChannels,
          );
          if (jenisJual == null) {
            errs.add('jenis_penjualan harus Mentah, Keripik, Pakan, atau Gaplek');
          }

          if (errs.isNotEmpty) {
            errorRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                errorReason: 'Baris $rowNumber: ${errs.join('; ')}',
                summaryText: sumber.isEmpty ? 'Baris $rowNumber' : sumber,
              ),
            );
          } else {
            final totalRp = berat! * hargaPerKg!;
            final note = sumber.isNotEmpty
                ? 'Panen $sumber (Impor)'
                : 'Hasil panen (Impor)';
            final isDup = existingTransactions.any(
              (tx) =>
                  tx.isIncome &&
                  tx.txDate.year == dt!.year &&
                  tx.txDate.month == dt.month &&
                  tx.txDate.day == dt.day &&
                  (tx.weightKg - berat).abs() < 0.01 &&
                  (tx.amountIdr - totalRp).abs() < 1,
            );
            final model = FarmTransaction(
              id: _uuid.v4(),
              cycleId: targetCycleId,
              type: 'income',
              category: 'Penjualan Panen',
              amountIdr: totalRp,
              weightKg: berat,
              salesChannel: jenisJual!,
              buyerName: pembeli,
              txDate: dt!,
              note: note,
              updatedAt: nowIso,
            );
            validRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                dbRow: model.toMap(),
                stagedPhotos: photoMatch.matched,
                missingPhotoNames: photoMatch.missing,
                isDuplicate: isDup,
                summaryText:
                    '${berat.toStringAsFixed(1)} kg ($jenisJual) - Rp ${totalRp.round()}',
              ),
            );
          }
          break;

        case ImportDataType.jadwal:
          final tglRaw = cell(0);
          final kegiatan = cell(1);
          final kategoriRaw = cell(2).isEmpty ? 'rawat' : cell(2);
          final catatan = cell(3);
          final statusRaw = cell(4).isEmpty ? 'pending' : cell(4);
          final targetCycleId = _resolveCycleId(
            rawPlotOrCycle: cell(5),
            fallbackCycleId: activeCycleId,
            plots: existingPlots,
            cycles: existingCycles,
          );

          final errs = <String>[];
          final dt = parseFlexibleDate(tglRaw);
          if (dt == null) {
            errs.add('tanggal tidak valid (pakai DD/MM/YYYY)');
          }
          if (kegiatan.isEmpty) errs.add('kegiatan wajib diisi');
          final kategori =
              _matchOption(kategoriRaw, ExcelTemplateService.taskCategories);
          if (kategori == null) {
            errs.add(
              'kategori harus persiapan, tanam, pupuk, rawat, hama, atau panen',
            );
          }
          final status =
              _matchOption(statusRaw, ExcelTemplateService.taskStatuses);
          if (status == null) {
            errs.add('status harus pending, done, atau cancelled');
          }

          if (errs.isNotEmpty) {
            errorRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                errorReason: 'Baris $rowNumber: ${errs.join('; ')}',
                summaryText: kegiatan.isEmpty ? 'Baris $rowNumber' : kegiatan,
              ),
            );
          } else {
            final isDup = existingTasks.any(
              (t) =>
                  t.cycleId == targetCycleId &&
                  t.title.trim().toLowerCase() == kegiatan.toLowerCase() &&
                  t.dueDate.year == dt!.year &&
                  t.dueDate.month == dt.month &&
                  t.dueDate.day == dt.day,
            );
            final model = ScheduleTask(
              id: _uuid.v4(),
              cycleId: targetCycleId,
              title: kegiatan,
              category: kategori!,
              dueDate: dt!,
              completedAt: status == 'done' ? dt : null,
              notes: catatan,
              isDone: status == 'done',
              status: status!,
              notifyEnabled: true,
              notificationId:
                  (DateTime.now().millisecondsSinceEpoch + rowNumber) &
                      0x7fffffff,
              updatedAt: nowIso,
            );
            validRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                dbRow: model.toMap(),
                isDuplicate: isDup,
                summaryText: '$kegiatan ($kategori - $status)',
              ),
            );
          }
          break;

        case ImportDataType.petak:
          final namaPetak = cell(0);
          final luasRaw = cell(1);
          final jenisTanah = cell(2).isEmpty ? 'Dugaan Ultisol' : cell(2);
          final phRaw = cell(3);
          final namaSiklus = cell(4);
          final varietas = cell(5).isEmpty ? 'Singkong Manis / Lokal' : cell(5);
          final rowCmRaw = cell(6).isEmpty ? '100' : cell(6);
          final colCmRaw = cell(7).isEmpty ? '80' : cell(7);
          final tglTanamRaw = cell(8);

          final errs = <String>[];
          if (namaPetak.isEmpty) errs.add('nama_petak wajib diisi');
          final luas = parseIndonesianNumber(luasRaw);
          if (luas == null || luas <= 0) {
            errs.add('luas_ha harus angka lebih dari 0');
          }
          double? ph;
          if (phRaw.isNotEmpty) {
            ph = parseIndonesianNumber(phRaw);
            if (ph == null || ph < 2.5 || ph > 10.0) {
              errs.add('ph_tanah tidak wajar (isi antara 3,0 - 9,0)');
            }
          }
          if (namaSiklus.isEmpty) errs.add('nama_siklus wajib diisi');
          final rowCm = parseIndonesianNumber(rowCmRaw)?.round();
          final colCm = parseIndonesianNumber(colCmRaw)?.round();
          if (rowCm == null || rowCm < 30 || colCm == null || colCm < 30) {
            errs.add('jarak_baris_cm & jarak_tanam_cm harus minimal 30 cm');
          }
          final tglTanam = parseFlexibleDate(tglTanamRaw);
          if (tglTanam == null) {
            errs.add('tanggal_tanam tidak valid (pakai DD/MM/YYYY)');
          }

          if (errs.isNotEmpty) {
            errorRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                errorReason: 'Baris $rowNumber: ${errs.join('; ')}',
                summaryText:
                    namaPetak.isEmpty ? 'Baris $rowNumber' : namaPetak,
              ),
            );
          } else {
            final plotKey = namaPetak.toLowerCase();
            final reusePlotId = createdPlotIdsByName[plotKey];
            final plotId = reusePlotId ?? _uuid.v4();
            createdPlotIdsByName[plotKey] = plotId;

            final cycleId = _uuid.v4();
            final cycleModel = PlantingCycle(
              id: cycleId,
              plotId: plotId,
              name: namaSiklus,
              variety: AppConfig.cleanVarietyName(varietas),
              spacingRowCm: rowCm!,
              spacingColCm: colCm!,
              plantingDate: tglTanam!,
              updatedAt: nowIso,
            );
            final autoTasks = ScheduleService.generateForCycle(
              cycle: cycleModel,
              areaHa: luas!,
            );

            final extra = <String, List<Map<String, dynamic>>>{
              if (reusePlotId == null)
                'plots': [
                  Plot(
                    id: plotId,
                    farmerId: farmerId,
                    name: namaPetak,
                    areaHa: luas!,
                    soilType: jenisTanah,
                    soilPh: ph,
                    updatedAt: nowIso,
                  ).toMap(),
                ],
              'planting_cycles': [cycleModel.toMap()],
              'schedule_tasks': autoTasks.map((t) => t.toMap()).toList(),
            };

            final isDup = existingCycles.any(
              (c) =>
                  c.plotId == plotId &&
                  c.name.trim().toLowerCase() == namaSiklus.toLowerCase(),
            );
            validRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                extraTableRows: extra,
                isDuplicate: isDup,
                summaryText:
                    '$namaPetak (${luas!.toStringAsFixed(2)} ha) - $namaSiklus',
              ),
            );
          }
          break;

        case ImportDataType.hargaPembeli:
          final namaPembeli = cell(0);
          final produkRaw = cell(1).isEmpty ? 'Umbi Mentah' : cell(1);
          final hargaRaw = cell(2);
          final lokasi = cell(3);
          final noWa = cell(4);
          final tglRaw = cell(5);
          final catatan = cell(6);

          final errs = <String>[];
          if (namaPembeli.isEmpty) errs.add('nama_pembeli wajib diisi');
          final produk =
              _matchOption(produkRaw, ExcelTemplateService.buyerProductTypes);
          if (produk == null) {
            errs.add(
              'jenis_produk harus Umbi Mentah, Gaplek, Keripik, atau Pakan / Silase',
            );
          }
          final harga = parseIndonesianNumber(hargaRaw);
          if (harga == null || harga <= 0) {
            errs.add('harga_per_kg harus angka lebih dari 0');
          }
          var dt = DateTime.now();
          if (tglRaw.isNotEmpty) {
            final parsed = parseFlexibleDate(tglRaw);
            if (parsed == null) {
              errs.add('tanggal tidak valid (pakai DD/MM/YYYY)');
            } else {
              dt = parsed;
            }
          }

          if (errs.isNotEmpty) {
            errorRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                errorReason: 'Baris $rowNumber: ${errs.join('; ')}',
                summaryText:
                    namaPembeli.isEmpty ? 'Baris $rowNumber' : namaPembeli,
              ),
            );
          } else {
            final isDup = existingBuyerPrices.any(
              (bp) =>
                  bp.buyerName.trim().toLowerCase() ==
                      namaPembeli.toLowerCase() &&
                  bp.productType.toLowerCase() == produk!.toLowerCase() &&
                  (bp.pricePerKg - harga!).abs() < 1,
            );
            final model = BuyerPrice(
              id: _uuid.v4(),
              buyerName: namaPembeli,
              productType: produk!,
              pricePerKg: harga!,
              location: lokasi,
              whatsappPhone: noWa,
              recordedAt: dt,
              note: catatan,
              updatedAt: nowIso,
            );
            validRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                dbRow: model.toMap(),
                isDuplicate: isDup,
                summaryText: '$namaPembeli ($produk - Rp ${harga.round()}/kg)',
              ),
            );
          }
          break;

        case ImportDataType.kelompokTani:
          final namaAnggota = cell(0);
          final luasRaw = cell(1);
          final varietas = cell(2).isEmpty ? 'Singkong Manis / Lokal' : cell(2);
          final tglTanamRaw = cell(3);
          final estTonRaw = cell(4).isEmpty ? '0' : cell(4);
          final noWa = cell(5);
          final catatan = cell(6);

          final errs = <String>[];
          if (namaAnggota.isEmpty) errs.add('nama_anggota wajib diisi');
          final luas = parseIndonesianNumber(luasRaw);
          if (luas == null || luas <= 0) {
            errs.add('luas_ha harus angka lebih dari 0');
          }
          final dt = parseFlexibleDate(tglTanamRaw);
          if (dt == null) {
            errs.add('tanggal_tanam tidak valid (pakai DD/MM/YYYY)');
          }
          final estTon = parseIndonesianNumber(estTonRaw);
          if (estTon == null || estTon < 0) {
            errs.add('perkiraan_panen_ton harus angka >= 0');
          }

          if (errs.isNotEmpty) {
            errorRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                errorReason: 'Baris $rowNumber: ${errs.join('; ')}',
                summaryText:
                    namaAnggota.isEmpty ? 'Baris $rowNumber' : namaAnggota,
              ),
            );
          } else {
            final isDup = existingGroupMembers.any(
              (m) =>
                  m.memberName.trim().toLowerCase() ==
                      namaAnggota.toLowerCase() &&
                  (m.areaHa - luas!).abs() < 0.01,
            );
            final model = GroupMember(
              id: _uuid.v4(),
              memberName: namaAnggota,
              areaHa: luas!,
              variety: AppConfig.cleanVarietyName(varietas),
              plantingDate: dt!,
              estimatedHarvestTon: estTon!,
              whatsappPhone: noWa,
              note: catatan,
              updatedAt: nowIso,
            );
            validRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                dbRow: model.toMap(),
                isDuplicate: isDup,
                summaryText: '$namaAnggota (${luas.toStringAsFixed(2)} ha)',
              ),
            );
          }
          break;

        case ImportDataType.hama:
          final tglRaw = cell(0);
          final targetCycleId = _resolveCycleId(
            rawPlotOrCycle: cell(1),
            fallbackCycleId: activeCycleId,
            plots: existingPlots,
            cycles: existingCycles,
          );
          final dugaan = cell(2);
          final labelRaw = cell(3).isEmpty ? 'belum_pasti' : cell(3);
          final bagianRaw = cell(4).isEmpty ? 'Daun' : cell(4);
          final hstRaw = cell(5).isEmpty ? '0' : cell(5);
          final cuacaRaw = cell(6);
          final gejalaHariRaw = cell(7).isEmpty ? '0' : cell(7);
          final tindakan = cell(8);
          final catatan = cell(9);
          final photoMatch = _matchRowPhotos(
            rawNames: cell(10),
            rawCaptions: cell(11),
            photoPool: photoPool,
          );

          final errs = <String>[];
          final dt = parseFlexibleDate(tglRaw);
          if (dt == null) {
            errs.add('tanggal tidak valid (pakai DD/MM/YYYY)');
          }
          if (dugaan.isEmpty) errs.add('dugaan_hama wajib diisi');
          final manualLabel = _matchOption(
                labelRaw,
                ExcelTemplateService.pestManualLabels,
              ) ??
              '';
          if (labelRaw.isNotEmpty && manualLabel.isEmpty) {
            errs.add('label_manual tidak sesuai daftar Pilihan');
          }
          final bagian =
              _matchOption(bagianRaw, ExcelTemplateService.plantParts);
          if (bagian == null) {
            errs.add('bagian_tanaman harus Daun, Batang, Akar/Umbi, atau Kebun');
          }
          final hst = parseIndonesianNumber(hstRaw);
          if (hst == null || hst < 0) {
            errs.add('umur_hst harus angka >= 0');
          }
          final gejalaHari = parseIndonesianNumber(gejalaHariRaw);
          if (gejalaHari == null || gejalaHari < 0) {
            errs.add('umur_gejala_hari harus angka >= 0');
          }

          if (errs.isNotEmpty) {
            errorRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                errorReason: 'Baris $rowNumber: ${errs.join('; ')}',
                summaryText: dugaan.isEmpty ? 'Baris $rowNumber' : dugaan,
              ),
            );
          } else {
            final cleanLabel = manualLabel == 'belum_pasti' ? '' : manualLabel;
            final isDup = existingPestLogs.any(
              (l) =>
                  l.cycleId == targetCycleId &&
                  l.observedAt.year == dt!.year &&
                  l.observedAt.month == dt.month &&
                  l.observedAt.day == dt.day &&
                  l.suspectedPest.trim().toLowerCase() == dugaan.toLowerCase(),
            );
            final model = PestLog(
              id: _uuid.v4(),
              cycleId: targetCycleId,
              observedAt: dt!,
              symptomIds: const [],
              suspectedPest: dugaan,
              matchScore: 0,
              manualLabel: cleanLabel,
              plantPart: bagian!,
              plantAgeDays: hst!.round(),
              weather: cuacaRaw,
              symptomAgeDays: gejalaHari!.round(),
              actionTaken: tindakan,
              note: catatan,
              updatedAt: nowIso,
            );
            validRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                dbRow: model.toMap(),
                stagedPhotos: photoMatch.matched,
                missingPhotoNames: photoMatch.missing,
                isDuplicate: isDup,
                summaryText:
                    '$dugaan ($bagian${photoMatch.matched.isNotEmpty ? ' • ${photoMatch.matched.length} foto' : ''})',
              ),
            );
          }
          break;

        case ImportDataType.kalkulator:
        case ImportDataType.simulasiOlahan:
          // Ditangani oleh parseCalculatorScenarios / parseBusinessScenarios
          break;
      }
    }

    return ImportPreviewResult(
      type: type,
      headers: spec.headers,
      validRows: validRows,
      errorRows: errorRows,
      skippedExampleCount: skippedExample,
      skippedEmptyCount: skippedEmpty,
      importedFromZip: extracted.fromZip,
      innerSpreadsheetName: extracted.innerName,
    );
  }

  /// Parsing & hitung otomatis banyak skenario Kalkulator Bibit, Pupuk & HOK dari Excel/CSV.
  static ({
    List<CalculatorBatchRow> rows,
    List<String> errors,
    int skippedExamples,
  }) parseCalculatorScenarios({
    required Uint8List bytes,
    required String fileName,
  }) {
    final extracted = _extractSpreadsheetAndPhotos(bytes, fileName);
    final table = extracted.table;
    if (table.isEmpty) {
      return (rows: const [], errors: ['File kosong.'], skippedExamples: 0);
    }

    var startIndex = 0;
    while (startIndex < table.length &&
        table[startIndex].every((c) => c.trim().isEmpty)) {
      startIndex++;
    }

    final rows = <CalculatorBatchRow>[];
    final errors = <String>[];
    var skippedExamples = 0;

    for (var i = startIndex + 1; i < table.length; i++) {
      final rowNum = i + 1;
      final raw = table[i].map((e) => e.trim()).toList();
      if (raw.isEmpty || raw.every((c) => c.isEmpty)) continue;
      if (raw.any((c) => c.toUpperCase().contains('CONTOH'))) {
        skippedExamples++;
        continue;
      }

      String cell(int idx) => idx < raw.length ? raw[idx].trim() : '';
      final name = cell(0);
      final area = parseIndonesianNumber(cell(1));
      if (name.isEmpty || area == null || area <= 0) {
        errors.add('Baris $rowNum: nama_skenario dan luas_ha (> 0) wajib diisi.');
        continue;
      }
      final rowCm = (parseIndonesianNumber(cell(2)) ?? 100).round().clamp(40, 250);
      final colCm = (parseIndonesianNumber(cell(3)) ?? 80).round().clamp(40, 250);
      final ph = cell(4).isEmpty ? null : parseIndonesianNumber(cell(4));
      final urea = parseIndonesianNumber(cell(5)) ?? 200;
      final sp36 = parseIndonesianNumber(cell(6)) ?? 100;
      final kcl = parseIndonesianNumber(cell(7)) ?? 150;
      final manMin = parseIndonesianNumber(cell(8)) ?? 10;
      final manMax = parseIndonesianNumber(cell(9)) ?? 20;
      final scenRaw = cell(10).toLowerCase();
      final scenario = scenRaw.contains('opt')
          ? HarvestScenario.optimis
          : (scenRaw.contains('norm')
              ? HarvestScenario.normal
              : HarvestScenario.konservatif);

      final calc = CalculatorService.calculate(
        areaHa: area,
        spacingRowCm: rowCm,
        spacingColCm: colCm,
        soilPh: ph,
        scenario: scenario,
        ureaKgPerHa: urea,
        sp36KgPerHa: sp36,
        kclKgPerHa: kcl,
        manureMinTonPerHa: manMin,
        manureMaxTonPerHa: manMax,
      );

      rows.add(
        CalculatorBatchRow(
          rowNumber: rowNum,
          scenarioName: name,
          areaHa: area,
          spacingRowCm: rowCm,
          spacingColCm: colCm,
          soilPh: ph,
          scenario: scenario,
          result: calc,
        ),
      );
    }

    return (rows: rows, errors: errors, skippedExamples: skippedExamples);
  }

  /// Parsing & hitung otomatis banyak skenario Simulasi Olahan Bisnis dari Excel/CSV.
  static ({
    List<BusinessBatchRow> rows,
    List<String> errors,
    int skippedExamples,
  }) parseBusinessScenarios({
    required Uint8List bytes,
    required String fileName,
  }) {
    final extracted = _extractSpreadsheetAndPhotos(bytes, fileName);
    final table = extracted.table;
    if (table.isEmpty) {
      return (rows: const [], errors: ['File kosong.'], skippedExamples: 0);
    }

    var startIndex = 0;
    while (startIndex < table.length &&
        table[startIndex].every((c) => c.trim().isEmpty)) {
      startIndex++;
    }

    final rows = <BusinessBatchRow>[];
    final errors = <String>[];
    var skippedExamples = 0;

    for (var i = startIndex + 1; i < table.length; i++) {
      final rowNum = i + 1;
      final raw = table[i].map((e) => e.trim()).toList();
      if (raw.isEmpty || raw.every((c) => c.isEmpty)) continue;
      if (raw.any((c) => c.toUpperCase().contains('CONTOH'))) {
        skippedExamples++;
        continue;
      }

      String cell(int idx) => idx < raw.length ? raw[idx].trim() : '';
      final name = cell(0);
      final harvestKg = parseIndonesianNumber(cell(1));
      if (name.isEmpty || harvestKg == null || harvestKg <= 0) {
        errors.add(
          'Baris $rowNum: nama_skenario dan panen_segar_kg (> 0) wajib diisi.',
        );
        continue;
      }

      final cmp = BusinessCalculatorService.compare(
        freshHarvestKg: harvestKg,
        rawPricePerKg: parseIndonesianNumber(cell(2)) ?? 1800,
        chipsYieldPercent: parseIndonesianNumber(cell(3)) ?? 32,
        chipsPricePerKg: parseIndonesianNumber(cell(4)) ?? 28000,
        chipsLaborCostPerFreshKg: parseIndonesianNumber(cell(5)) ?? 1200,
        chipsCookingOilCostPerFreshKg: parseIndonesianNumber(cell(6)) ?? 1500,
        chipsPackagingCostPerFreshKg: parseIndonesianNumber(cell(7)) ?? 700,
        chipsFuelCostPerFreshKg: parseIndonesianNumber(cell(8)) ?? 500,
        chipsPermitCostTotal: parseIndonesianNumber(cell(9)) ?? 150000,
        unsoldRiskPercent: parseIndonesianNumber(cell(10)) ?? 10,
        ownWorkDaysChips: parseIndonesianNumber(cell(11)) ?? 8,
        ownDailyWageIdr: parseIndonesianNumber(cell(12)) ?? 100000,
        feedYieldPercent: parseIndonesianNumber(cell(13)) ?? 85,
        feedValuePerKg: parseIndonesianNumber(cell(14)) ?? 2600,
        feedProcessCostPerFreshKg: parseIndonesianNumber(cell(15)) ?? 450,
      );

      rows.add(
        BusinessBatchRow(
          rowNumber: rowNum,
          scenarioName: name,
          freshHarvestKg: harvestKg,
          comparison: cmp,
        ),
      );
    }

    return (rows: rows, errors: errors, skippedExamples: skippedExamples);
  }

  static String? _matchOption(String raw, List<String> allowed) {
    final q = raw.trim().toLowerCase();
    for (final opt in allowed) {
      if (opt.toLowerCase() == q) return opt;
    }
    return null;
  }

  static int _colLetterToIndex(String col) {
    var result = 0;
    for (var i = 0; i < col.length; i++) {
      result = result * 26 + (col.codeUnitAt(i) - 64);
    }
    return result - 1;
  }

  static String _unescapeXml(String s) {
    return s
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&amp;', '&');
  }
}
