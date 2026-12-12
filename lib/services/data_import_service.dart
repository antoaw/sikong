import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import 'excel_template_service.dart';
import 'zip_backup_service.dart';

class ParsedImportRow {
  final int rowNumber;
  final List<String> rawValues;
  final Map<String, dynamic>? dbRow;
  final String? errorReason;
  final bool isDuplicate;
  final String summaryText;

  const ParsedImportRow({
    required this.rowNumber,
    required this.rawValues,
    this.dbRow,
    this.errorReason,
    this.isDuplicate = false,
    required this.summaryText,
  });

  bool get isValid => errorReason == null && dbRow != null;
}

class ImportPreviewResult {
  final ImportDataType type;
  final List<String> headers;
  final List<ParsedImportRow> validRows;
  final List<ParsedImportRow> errorRows;
  final int skippedExampleCount;
  final int skippedEmptyCount;

  const ImportPreviewResult({
    required this.type,
    required this.headers,
    required this.validRows,
    required this.errorRows,
    required this.skippedExampleCount,
    required this.skippedEmptyCount,
  });

  int get duplicateCount => validRows.where((r) => r.isDuplicate).length;
}

/// Parser & validator data impor `.xlsx` dan `.csv` 100% offline.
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
      // Format Indonesia standar: 1.500.000,50 -> titik ribuan, koma desimal
      if (s.lastIndexOf(',') > s.lastIndexOf('.')) {
        s = s.replaceAll('.', '').replaceAll(',', '.');
      } else {
        // Format US: 1,500,000.50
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
      // Jika pola ribuan Indonesia: 1.500 atau 1.500.000 -> hapus semua titik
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

    // DD/MM/YYYY atau DD-MM-YYYY
    final dmy = RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})$').firstMatch(s);
    if (dmy != null) {
      final d = int.tryParse(dmy.group(1)!);
      final m = int.tryParse(dmy.group(2)!);
      final y = int.tryParse(dmy.group(3)!);
      if (d != null && m != null && y != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        final dt = DateTime(y, m, d);
        if (dt.year == y && dt.month == m && dt.day == d) return dt;
      }
      return null;
    }

    // YYYY-MM-DD atau ISO8601
    final ymd = RegExp(r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})').firstMatch(s);
    if (ymd != null) {
      final y = int.tryParse(ymd.group(1)!);
      final m = int.tryParse(ymd.group(2)!);
      final d = int.tryParse(ymd.group(3)!);
      if (d != null && m != null && y != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        final dt = DateTime(y, m, d);
        if (dt.year == y && dt.month == m && dt.day == d) return dt;
      }
      return null;
    }

    // Nomor serial tanggal Excel (mis. 46023 -> 2026-01-01)
    final serial = double.tryParse(s);
    if (serial != null && serial >= 30000 && serial <= 80000) {
      return DateTime(1899, 12, 30).add(Duration(days: serial.floor()));
    }

    return null;
  }

  /// Membaca tabel baris-kolom dari file `.csv` (mendukung pemisah `,` atau `;` dan tanda kutip).
  static List<List<String>> parseCsvTable(String content) {
    var cleaned = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (cleaned.endsWith('\n')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    final lines = cleaned.split('\n');
    if (lines.isEmpty) return const [];

    // Deteksi pemisah koma vs titik koma dari baris pertama yang tidak kosong
    final firstLine = lines.firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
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

    // 1. Parse sharedStrings.xml jika ada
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

    // 2. Temukan path sheet bernama "Data" dari workbook.xml (fallback sheet2 -> sheet1)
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

    final sheetBytes = files[targetSheetPath] ?? files['xl/worksheets/sheet1.xml'];
    if (sheetBytes == null) {
      throw const FormatException('Sheet data tidak ditemukan di dalam file Excel.');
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

  /// Parsing & validasi penuh dari bytes file `.xlsx` atau `.csv` menjadi pratinjau impor.
  static ImportPreviewResult parseAndValidate({
    required ImportDataType type,
    required Uint8List bytes,
    required String fileName,
    required String activeCycleId,
    List<InventoryItem> existingInventory = const [],
    List<SeedStock> existingSeeds = const [],
    List<FarmTransaction> existingTransactions = const [],
    List<PlantingBed> existingBeds = const [],
  }) {
    final spec = ExcelTemplateService.specFor(type);
    final isCsv = fileName.toLowerCase().endsWith('.csv');
    final table = isCsv
        ? parseCsvTable(utf8.decode(bytes, allowMalformed: true))
        : parseXlsxTable(bytes);

    if (table.isEmpty) {
      return ImportPreviewResult(
        type: type,
        headers: spec.headers,
        validRows: const [],
        errorRows: [
          const ParsedImportRow(
            rowNumber: 1,
            rawValues: [],
            errorReason: 'File kosong atau tidak memiliki baris data.',
            summaryText: 'File kosong',
          ),
        ],
        skippedExampleCount: 0,
        skippedEmptyCount: 0,
      );
    }

    // Lewati baris header (baris pertama yang tidak kosong)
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

    for (var i = dataStart; i < table.length; i++) {
      final rowNumber = i + 1; // Nomor baris Excel (1-based)
      final raw = table[i].map((e) => e.trim()).toList();
      if (raw.isEmpty || raw.every((c) => c.isEmpty)) {
        skippedEmpty++;
        continue;
      }

      // Lewati baris contoh bertanda "CONTOH"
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

          final errs = <String>[];
          final dt = parseFlexibleDate(tglRaw);
          if (dt == null) {
            errs.add('tanggal tidak valid (pakai format DD/MM/YYYY)');
          }
          final jenis = _matchOption(jenisRaw, ExcelTemplateService.txTypes);
          if (jenis == null) {
            errs.add('jenis harus Biaya atau Pemasukan');
          }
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
                summaryText: keterangan.isEmpty ? 'Baris $rowNumber' : keterangan,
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
              cycleId: activeCycleId,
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
          if (biaya == null) {
            errs.add('biaya harus berupa angka');
          } else if (biaya < 0) {
            errs.add('biaya tidak boleh negatif');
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
                  b.bedName.trim().toLowerCase() == nama.toLowerCase() &&
                  b.plantCount == pokok,
            );
            final model = PlantingBed(
              id: _uuid.v4(),
              cycleId: activeCycleId,
              bedName: nama,
              plantCount: pokok,
              seedVariety: varietas,
              fertilizerType: pupuk!,
              treatmentCostIdr: biaya!,
              plantedDate: DateTime.now(),
              updatedAt: nowIso,
            );
            validRows.add(
              ParsedImportRow(
                rowNumber: rowNumber,
                rawValues: raw,
                dbRow: model.toMap(),
                isDuplicate: isDup,
                summaryText: '$nama ($pokok pokok - $varietas)',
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

          final errs = <String>[];
          final dt = parseFlexibleDate(tglRaw);
          if (dt == null) {
            errs.add('tanggal tidak valid (pakai format DD/MM/YYYY)');
          }
          final berat = parseIndonesianNumber(beratRaw);
          if (berat == null) {
            errs.add('berat_kg harus berupa angka');
          } else if (berat <= 0) {
            errs.add('berat_kg harus lebih dari 0');
          }
          final hargaPerKg = parseIndonesianNumber(hargaRaw);
          if (hargaPerKg == null) {
            errs.add('harga_per_kg harus berupa angka');
          } else if (hargaPerKg < 0) {
            errs.add('harga_per_kg tidak boleh negatif');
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
              cycleId: activeCycleId,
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
                isDuplicate: isDup,
                summaryText:
                    '${berat.toStringAsFixed(1)} kg ($jenisJual) - Rp ${totalRp.round()}',
              ),
            );
          }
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
    );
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
