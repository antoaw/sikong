import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'zip_backup_service.dart';

enum ImportDataType {
  inventaris,
  bibit,
  transaksi,
  bedengan,
  panen,
}

class TemplateTypeSpec {
  final ImportDataType type;
  final String title;
  final String subtitle;
  final String fileName;
  final String dbTable;
  final List<String> headers;
  final List<List<String>> exampleRows;
  final Map<String, List<String>> dropdownsByColLetter;
  final List<String> instructions;

  const TemplateTypeSpec({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.fileName,
    required this.dbTable,
    required this.headers,
    required this.exampleRows,
    required this.dropdownsByColLetter,
    required this.instructions,
  });
}

/// Pembuat file template Excel (.xlsx) 3-sheet (`Petunjuk`, `Data`, `Pilihan`)
/// dengan validasi dropdown Excel (`<dataValidations>`) dan format tanggal DD/MM/YYYY.
class ExcelTemplateService {
  ExcelTemplateService._();

  static const List<String> inventoryConditions = ['Baik', 'Cukup', 'Rusak'];
  static const List<String> seedConditions = [
    'Sangat Baik',
    'Baik',
    'Kurang Baik',
  ];
  static const List<String> txTypes = ['Biaya', 'Pemasukan'];
  static const List<String> txCategories = [
    'Bibit',
    'Pupuk',
    'Tenaga Kerja',
    'Transportasi',
    'Olah Lahan',
    'Pestisida / Perawatan',
    'Panen',
    'Penjualan Panen',
    'Lainnya',
  ];
  static const List<String> bedFertilizers = [
    'Pupuk Kompos / Kandang',
    'Pupuk Kimia (NPK / Urea / KCl)',
    'Campuran Kompos + Kimia',
    'Tanpa Pupuk (Kontrol)',
  ];
  static const List<String> harvestChannels = [
    'Mentah',
    'Keripik',
    'Pakan',
    'Gaplek',
  ];

  static TemplateTypeSpec specFor(ImportDataType type) {
    switch (type) {
      case ImportDataType.inventaris:
        return const TemplateTypeSpec(
          type: ImportDataType.inventaris,
          title: 'Inventaris Barang',
          subtitle: 'Alat kebun seperti cangkul, sprayer, karung, parang.',
          fileName: 'Template_UbiTrack_Inventaris.xlsx',
          dbTable: 'inventory_items',
          headers: ['nama', 'harga_satuan', 'jumlah', 'kondisi', 'catatan'],
          exampleRows: [
            ['CONTOH - Cangkul Baja', '85000', '2', 'Baik', 'CONTOH - Baris ini tidak ikut diimpor'],
            ['CONTOH - Sprayer 16L', '250000', '1', 'Cukup', 'CONTOH - Hapus atau biarkan saja'],
          ],
          dropdownsByColLetter: {'D': inventoryConditions},
          instructions: [
            'Isi data di sheet "Data" mulai dari baris ke-4 (di bawah 2 baris CONTOH).',
            'Baris yang bertanda "CONTOH" otomatis dilewati saat impor.',
            'Kolom nama, harga_satuan, dan jumlah WAJIB diisi. Angka tidak boleh negatif.',
            'Harga boleh memakai Rp atau titik ribuan (contoh: 85.000 atau Rp 85.000).',
            'Kolom kondisi gunakan pilihan: Baik, Cukup, atau Rusak.',
            'Simpan file sebagai .xlsx atau .csv lalu impor melalui menu Template dan Impor Data.',
          ],
        );
      case ImportDataType.bibit:
        return const TemplateTypeSpec(
          type: ImportDataType.bibit,
          title: 'Stok Bibit',
          subtitle: 'Daftar stok stek bibit singkong beserta asal dan harga.',
          fileName: 'Template_UbiTrack_Bibit.xlsx',
          dbTable: 'seed_stocks',
          headers: ['jenis', 'jumlah', 'harga', 'asal_bibit', 'kondisi'],
          exampleRows: [
            ['CONTOH - Singkong Manis / Lokal', '500', '1000', 'Kebun Sendiri', 'Sangat Baik'],
            ['CONTOH - Singkong Gajah', '300', '1200', 'Kelompok Tani', 'Baik'],
          ],
          dropdownsByColLetter: {'E': seedConditions},
          instructions: [
            'Isi data di sheet "Data" mulai baris ke-4.',
            'Kolom jenis, jumlah (stek), dan harga (per stek) WAJIB diisi.',
            'Angka jumlah dan harga tidak boleh negatif.',
            'Kolom kondisi gunakan pilihan: Sangat Baik, Baik, atau Kurang Baik.',
            'Baris bertanda CONTOH otomatis tidak diimpor.',
          ],
        );
      case ImportDataType.transaksi:
        return const TemplateTypeSpec(
          type: ImportDataType.transaksi,
          title: 'Transaksi Keuangan',
          subtitle: 'Catatan biaya kebun dan pemasukan penjualan.',
          fileName: 'Template_UbiTrack_Transaksi.xlsx',
          dbTable: 'transactions',
          headers: ['tanggal', 'jenis', 'kategori', 'keterangan', 'jumlah_rupiah'],
          exampleRows: [
            ['15/01/2026', 'Biaya', 'Pupuk', 'CONTOH - Beli Urea 2 karung', '240000'],
            ['20/10/2026', 'Pemasukan', 'Penjualan Panen', 'CONTOH - Jual umbi segar', '1500000'],
          ],
          dropdownsByColLetter: {
            'B': txTypes,
            'C': txCategories,
          },
          instructions: [
            'Format tanggal WAJIB DD/MM/YYYY (contoh: 15/01/2026).',
            'Kolom jenis pilih: Biaya atau Pemasukan.',
            'Kolom kategori pilih sesuai daftar di sheet "Pilihan".',
            'Kolom jumlah_rupiah wajib berupa angka positif (boleh Rp 240.000 atau 240000).',
            'Transaksi yang diimpor otomatis memperbarui ringkasan Keuangan dan Beranda.',
          ],
        );
      case ImportDataType.bedengan:
        return const TemplateTypeSpec(
          type: ImportDataType.bedengan,
          title: 'Bedengan',
          subtitle: 'Daftar bedengan uji coba, jumlah pokok, bibit, dan pupuk.',
          fileName: 'Template_UbiTrack_Bedengan.xlsx',
          dbTable: 'beds',
          headers: ['nama', 'jumlah_pokok', 'varietas', 'jenis_pupuk', 'biaya'],
          exampleRows: [
            ['CONTOH - Bedengan 1', '100', 'Singkong Manis / Lokal', 'Pupuk Kompos / Kandang', '150000'],
            ['CONTOH - Bedengan 2', '100', 'Singkong Gajah', 'Tanpa Pupuk (Kontrol)', '50000'],
          ],
          dropdownsByColLetter: {'D': bedFertilizers},
          instructions: [
            'Isi data di sheet "Data" mulai baris ke-4.',
            'Kolom nama dan jumlah_pokok WAJIB diisi (jumlah pokok > 0).',
            'Kolom jenis_pupuk gunakan pilihan dari sheet "Pilihan".',
            'Kolom biaya adalah biaya perlakuan (pupuk/bibit) dalam Rupiah (boleh 0).',
            'Bedengan yang diimpor masuk ke siklus tanam aktif saat ini.',
          ],
        );
      case ImportDataType.panen:
        return const TemplateTypeSpec(
          type: ImportDataType.panen,
          title: 'Panen',
          subtitle: 'Catatan hasil panen (kg), harga jual, pembeli, dan jenis jual.',
          fileName: 'Template_UbiTrack_Panen.xlsx',
          dbTable: 'transactions',
          headers: [
            'tanggal',
            'bedengan_atau_petak',
            'berat_kg',
            'harga_per_kg',
            'pembeli',
            'jenis_penjualan',
          ],
          exampleRows: [
            ['10/11/2026', 'CONTOH - Kebun Utama', '500', '2000', 'Pak Budi', 'Mentah'],
            ['18/11/2026', 'CONTOH - Bedengan 1', '120', '2500', 'Bu Sari', 'Keripik'],
          ],
          dropdownsByColLetter: {'F': harvestChannels},
          instructions: [
            'Format tanggal WAJIB DD/MM/YYYY (contoh: 10/11/2026).',
            'Kolom berat_kg dan harga_per_kg WAJIB diisi dengan angka positif.',
            'Desimal boleh memakai koma atau titik (contoh: 125,5 atau 125.5).',
            'Kolom jenis_penjualan pilih: Mentah, Keripik, Pakan, atau Gaplek.',
            'Total pemasukan (berat_kg x harga_per_kg) otomatis masuk ke Keuangan & Beranda.',
          ],
        );
    }
  }

  /// Menghasilkan file `.xlsx` 3-sheet (`Petunjuk`, `Data`, `Pilihan`) lengkap dengan dropdown.
  static Uint8List generateTemplateXlsx(ImportDataType type) {
    final spec = specFor(type);

    // Sheet 1: Petunjuk
    final petunjukRows = <List<Object>>[
      ['PETUNJUK PENGISIAN TEMPLATE UBITRACK - ${spec.title.toUpperCase()}'],
      ['No', 'Aturan Pengisian'],
      ...spec.instructions.asMap().entries.map((e) => [e.key + 1, e.value]),
      ['', ''],
      ['Format Tanggal', 'DD/MM/YYYY (contoh: 25/08/2026)'],
      ['Format Angka', 'Angka murni (150000) atau format Indonesia (Rp 150.000)'],
      ['Baris Contoh', '2 baris awal di sheet Data bertanda CONTOH tidak ikut diimpor.'],
    ];

    // Sheet 2: Data
    final dataRows = <List<Object>>[
      spec.headers,
      ...spec.exampleRows,
    ];

    // Sheet 3: Pilihan (satu kolom per daftar dropdown)
    final dropdownEntries = spec.dropdownsByColLetter.entries.toList();
    final maxOptions = dropdownEntries.fold<int>(
      0,
      (m, e) => e.value.length > m ? e.value.length : m,
    );
    final pilihanRows = <List<Object>>[];
    if (dropdownEntries.isEmpty) {
      pilihanRows.add(['Keterangan']);
      pilihanRows.add(['Tidak ada pilihan khusus untuk jenis data ini.']);
    } else {
      pilihanRows.add(
        dropdownEntries.map((e) => 'Pilihan Kolom ${e.key}').toList(),
      );
      for (var r = 0; r < maxOptions; r++) {
        pilihanRows.add(
          dropdownEntries
              .map((e) => r < e.value.length ? e.value[r] : '')
              .toList(),
        );
      }
    }

    // Bangun XML dataValidations untuk sheet Data (baris 2 s/d 500)
    final dvBuf = StringBuffer();
    if (dropdownEntries.isNotEmpty) {
      dvBuf.write('<dataValidations count="${dropdownEntries.length}">');
      for (var i = 0; i < dropdownEntries.length; i++) {
        final targetCol = dropdownEntries[i].key;
        final optCount = dropdownEntries[i].value.length;
        final pilihanCol = _colLetter(i);
        final lastRow = optCount + 1;
        dvBuf.write(
          '<dataValidation type="list" allowBlank="1" showInputMessage="1" '
          'showErrorMessage="1" sqref="${targetCol}2:${targetCol}500">'
          '<formula1>Pilihan!\$$pilihanCol\$2:\$$pilihanCol\$$lastRow</formula1>'
          '</dataValidation>',
        );
      }
      dvBuf.write('</dataValidations>');
    }

    return _buildMultiSheetXlsx([
      _TemplateSheetXml(name: 'Petunjuk', rows: petunjukRows),
      _TemplateSheetXml(
        name: 'Data',
        rows: dataRows,
        extraTrailingXml: dvBuf.toString(),
      ),
      _TemplateSheetXml(name: 'Pilihan', rows: pilihanRows),
    ]);
  }

  /// Membuat file Excel sederhana berisi daftar baris bermasalah beserta alasan errornya.
  static Uint8List generateErrorReportXlsx({
    required String title,
    required List<String> headers,
    required List<({int rowNumber, List<String> rawValues, String reason})>
        errors,
  }) {
    final rows = <List<Object>>[
      ['Baris_Ke', 'Alasan_Error', ...headers],
      ...errors.map(
        (e) => [
          e.rowNumber,
          e.reason,
          ...List.generate(
            headers.length,
            (i) => i < e.rawValues.length ? e.rawValues[i] : '',
          ),
        ],
      ),
    ];
    return _buildMultiSheetXlsx([
      _TemplateSheetXml(name: 'Daftar_Error', rows: rows),
    ]);
  }

  static Uint8List _buildMultiSheetXlsx(List<_TemplateSheetXml> sheets) {
    final entries = <String, Uint8List>{};

    final ctBuf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
          '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">')
      ..write(
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>')
      ..write('<Default Extension="xml" ContentType="application/xml"/>')
      ..write(
          '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>')
      ..write(
          '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>');

    final wbSheets = StringBuffer();
    final wbRels = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">')
      ..write(
          '<Relationship Id="rIdStyles" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>');

    for (var i = 0; i < sheets.length; i++) {
      final idx = i + 1;
      final s = sheets[i];
      ctBuf.write(
        '<Override PartName="/xl/worksheets/sheet$idx.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
      );
      wbSheets.write(
        '<sheet name="${_xmlEsc(s.name)}" sheetId="$idx" r:id="rId$idx"/>',
      );
      wbRels.write(
        '<Relationship Id="rId$idx" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$idx.xml"/>',
      );
      entries['xl/worksheets/sheet$idx.xml'] =
          Uint8List.fromList(utf8.encode(_buildSheetXml(s)));
    }

    ctBuf.write('</Types>');
    wbRels.write('</Relationships>');

    entries['[Content_Types].xml'] =
        Uint8List.fromList(utf8.encode(ctBuf.toString()));
    entries['_rels/.rels'] = Uint8List.fromList(
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>',
      ),
    );
    entries['xl/workbook.xml'] = Uint8List.fromList(
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets>$wbSheets</sheets>'
        '</workbook>',
      ),
    );
    entries['xl/_rels/workbook.xml.rels'] =
        Uint8List.fromList(utf8.encode(wbRels.toString()));
    entries['xl/styles.xml'] = Uint8List.fromList(
      utf8.encode(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<fonts count="2">'
        '<font><sz val="11"/><name val="Calibri"/></font>'
        '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>'
        '</fonts>'
        '<fills count="3">'
        '<fill><patternFill patternType="none"/></fill>'
        '<fill><patternFill patternType="gray125"/></fill>'
        '<fill><patternFill patternType="solid"><fgColor rgb="FF2E7D32"/></patternFill></fill>'
        '</fills>'
        '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
        '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
        '<cellXfs count="2">'
        '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
        '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/>'
        '</cellXfs>'
        '</styleSheet>',
      ),
    );

    return ZipBackupService.encodeZipStored(entries);
  }

  static String _buildSheetXml(_TemplateSheetXml sheet) {
    final maxCols = sheet.rows.fold<int>(
      0,
      (m, r) => r.length > m ? r.length : m,
    );
    final colWidths = List<int>.filled(maxCols, 14);
    for (final r in sheet.rows) {
      for (var c = 0; c < r.length; c++) {
        final len = r[c].toString().length + 4;
        if (len > colWidths[c]) colWidths[c] = len.clamp(12, 48);
      }
    }

    final buf = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
          '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">');

    if (maxCols > 0) {
      buf.write('<cols>');
      for (var c = 0; c < maxCols; c++) {
        buf.write(
          '<col min="${c + 1}" max="${c + 1}" width="${colWidths[c]}" customWidth="1"/>',
        );
      }
      buf.write('</cols>');
    }

    buf.write('<sheetData>');
    for (var rIdx = 0; rIdx < sheet.rows.length; rIdx++) {
      final rowNum = rIdx + 1;
      final row = sheet.rows[rIdx];
      buf.write('<row r="$rowNum">');
      for (var cIdx = 0; cIdx < row.length; cIdx++) {
        final ref = '${_colLetter(cIdx)}$rowNum';
        final val = row[cIdx];
        final styleAttr = rIdx == 0 ? ' s="1"' : '';
        if (val is num) {
          buf.write('<c r="$ref"$styleAttr><v>$val</v></c>');
        } else {
          buf.write(
            '<c r="$ref"$styleAttr t="inlineStr"><is><t>${_xmlEsc(val.toString())}</t></is></c>',
          );
        }
      }
      buf.write('</row>');
    }
    buf.write('</sheetData>');
    if (sheet.extraTrailingXml.isNotEmpty) {
      buf.write(sheet.extraTrailingXml);
    }
    buf.write('</worksheet>');
    return buf.toString();
  }

  static String _colLetter(int index) {
    var n = index;
    var result = '';
    while (n >= 0) {
      result = String.fromCharCode((n % 26) + 65) + result;
      n = (n ~/ 26) - 1;
    }
    return result;
  }

  static String _xmlEsc(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}

class _TemplateSheetXml {
  final String name;
  final List<List<Object>> rows;
  final String extraTrailingXml;

  const _TemplateSheetXml({
    required this.name,
    required this.rows,
    this.extraTrailingXml = '',
  });
}
