import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../config/app_config.dart';
import 'export_service.dart';

class TourSlideData {
  final String title;
  final String body;
  final String icon;

  const TourSlideData({
    required this.title,
    required this.body,
    required this.icon,
  });
}

class ScreenHelpData {
  final String key;
  final String title;
  final String purpose;
  final List<String> steps;
  final String tips;
  final List<String> glossaryTerms;

  const ScreenHelpData({
    required this.key,
    required this.title,
    required this.purpose,
    required this.steps,
    required this.tips,
    this.glossaryTerms = const [],
  });
}

class FaqEntry {
  final String question;
  final String answer;
  final List<String> terms;

  const FaqEntry({
    required this.question,
    required this.answer,
    this.terms = const [],
  });
}

class HelpBundle {
  final List<TourSlideData> tour;
  final List<String> startFromScratch;
  final Map<String, ScreenHelpData> screens;
  final List<FaqEntry> faq;

  const HelpBundle({
    required this.tour,
    required this.startFromScratch,
    required this.screens,
    required this.faq,
  });
}

class HelpService {
  HelpService._();

  static HelpBundle? _cached;

  static Future<HelpBundle> load() async {
    if (_cached != null) return _cached!;
    final raw = await rootBundle.loadString('assets/help/help_id.json');
    _cached = parseFromJson(raw);
    return _cached!;
  }

  static HelpBundle parseFromJson(String jsonStr) {
    final map = jsonDecode(jsonStr) as Map<String, dynamic>;

    final tourList = ((map['tour'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (m) => TourSlideData(
            title: (m['title'] as String?) ?? '',
            body: (m['body'] as String?) ?? '',
            icon: (m['icon'] as String?) ?? 'eco',
          ),
        )
        .toList();

    final startSteps = ((map['start_from_scratch'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();

    final screenMap = <String, ScreenHelpData>{};
    final rawScreens = (map['screens'] as Map?) ?? const {};
    for (final kv in rawScreens.entries) {
      if (kv.value is! Map) continue;
      final m = Map<String, dynamic>.from(kv.value as Map);
      screenMap[kv.key.toString()] = ScreenHelpData(
        key: kv.key.toString(),
        title: (m['title'] as String?) ?? '',
        purpose: (m['purpose'] as String?) ?? '',
        steps: ((m['steps'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        tips: (m['tips'] as String?) ?? '',
        glossaryTerms: ((m['glossary_terms'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
    }

    final faqList = ((map['faq'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (m) => FaqEntry(
            question: (m['q'] as String?) ?? '',
            answer: (m['a'] as String?) ?? '',
            terms: ((m['terms'] as List?) ?? const [])
                .map((e) => e.toString())
                .toList(),
          ),
        )
        .toList();

    return HelpBundle(
      tour: tourList,
      startFromScratch: startSteps,
      screens: screenMap,
      faq: faqList,
    );
  }

  /// Membuat dokumen PDF Panduan Penggunaan SiKong untuk dibagikan ke kelompok tani.
  static Future<Uint8List> generateHelpGuidePdf(HelpBundle bundle) async {
    final doc = pw.Document();
    final printedAt = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(26, 26, 26, 36),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: PdfColors.grey300, width: 0.6),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                ExportService.sanitizePdfText(
                  'Panduan SiKong v${AppConfig.appVersion} | Dicetak: $printedAt',
                ),
                style:
                    const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
              ),
              pw.Text(
                'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
                style:
                    const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
              ),
            ],
          ),
        ),
        build: (_) => [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#2E7D32'),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'PANDUAN PENGGUNAAN APLIKASI SIKONG',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  ExportService.sanitizePdfText(
                    'Panduan Offline untuk Petani & Kelompok Tani | v${AppConfig.appVersion}',
                  ),
                  style: const pw.TextStyle(color: PdfColors.white, fontSize: 9),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            '1. Mulai dari Awal (Urutan Langkah)',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#1B5E20'),
            ),
          ),
          pw.SizedBox(height: 6),
          ...bundle.startFromScratch.asMap().entries.map(
                (e) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 4),
                  child: pw.Text(
                    ExportService.sanitizePdfText('${e.key + 1}. ${e.value}'),
                    style: const pw.TextStyle(fontSize: 9.5),
                  ),
                ),
              ),
          pw.SizedBox(height: 12),
          pw.Text(
            '2. Panduan per Fitur',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#1B5E20'),
            ),
          ),
          pw.SizedBox(height: 6),
          ...bundle.screens.values.expand(
            (s) => [
              pw.Text(
                ExportService.sanitizePdfText(s.title),
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                ExportService.sanitizePdfText(s.purpose),
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800),
              ),
              ...s.steps.asMap().entries.map(
                    (st) => pw.Padding(
                      padding: const pw.EdgeInsets.only(left: 10, top: 2),
                      child: pw.Text(
                        ExportService.sanitizePdfText(
                          '${st.key + 1}) ${st.value}',
                        ),
                        style: const pw.TextStyle(fontSize: 8.8),
                      ),
                    ),
                  ),
              pw.SizedBox(height: 8),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            '3. Tanya Jawab (FAQ)',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#1B5E20'),
            ),
          ),
          pw.SizedBox(height: 6),
          ...bundle.faq.expand(
            (f) => [
              pw.Text(
                ExportService.sanitizePdfText('T: ${f.question}'),
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 8, bottom: 6, top: 2),
                child: pw.Text(
                  ExportService.sanitizePdfText('J: ${f.answer}'),
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return doc.save();
  }
}
