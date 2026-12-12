import 'dart:convert';
import 'package:flutter/services.dart';

class GlossaryEntry {
  final String term;
  final String category;
  final String definition;
  final String example;

  const GlossaryEntry({
    required this.term,
    required this.category,
    required this.definition,
    required this.example,
  });

  factory GlossaryEntry.fromMap(Map<String, dynamic> map) => GlossaryEntry(
        term: (map['istilah'] as String?) ?? '',
        category: (map['kategori'] as String?) ?? 'Umum',
        definition: (map['arti'] as String?) ?? '',
        example: (map['contoh'] as String?) ?? '',
      );
}

class GlossaryService {
  GlossaryService._();

  static List<GlossaryEntry> _entries = [];
  static bool _loaded = false;

  static const List<String> categories = [
    'Semua',
    'Lahan dan Tanam',
    'Tanah dan Pupuk',
    'Hama dan Penyakit',
    'Bisnis dan Olahan',
    'Istilah Aplikasi',
  ];

  /// Daftar istilah inti yang ditandai otomatis oleh `GlossaryText`.
  static const List<String> autoHighlightTerms = [
    'HST',
    'stek',
    'guludan',
    'bedengan',
    'sulam',
    'dolomit',
    'SP-36',
    'KCl',
    'pH',
    'HCN',
    'PPL',
    'rendemen',
    'silase',
    'HOK',
    'omzet',
    'laba bersih',
  ];

  static Future<List<GlossaryEntry>> ensureLoaded() async {
    if (_loaded && _entries.isNotEmpty) return _entries;
    try {
      final raw = await rootBundle.loadString('assets/glossary/glossary_id.json');
      _entries = parseFromJson(raw);
      _loaded = true;
    } catch (_) {
      // Fallback bila berjalan di lingkungan unit test tanpa asset bundle
      _entries = const [];
    }
    return _entries;
  }

  static void seedForTest(List<GlossaryEntry> entries) {
    _entries = List.of(entries)
      ..sort((a, b) => a.term.toLowerCase().compareTo(b.term.toLowerCase()));
    _loaded = true;
  }

  static List<GlossaryEntry> get entries => _entries;

  static List<GlossaryEntry> parseFromJson(String jsonStr) {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! List) return const [];
    final list = decoded
        .whereType<Map<String, dynamic>>()
        .map(GlossaryEntry.fromMap)
        .where((e) => e.term.isNotEmpty)
        .toList();
    list.sort((a, b) => a.term.toLowerCase().compareTo(b.term.toLowerCase()));
    return list;
  }

  /// Pencarian tidak sensitif huruf besar-kecil & mencocokkan singkatan (mis. "hok", "ph", "hcn").
  static List<GlossaryEntry> search(
    List<GlossaryEntry> source, {
    String query = '',
    String category = 'Semua',
  }) {
    final q = query.trim().toLowerCase();
    return source.where((e) {
      if (category != 'Semua' && e.category != category) return false;
      if (q.isEmpty) return true;
      final t = e.term.toLowerCase();
      final d = e.definition.toLowerCase();
      final ex = e.example.toLowerCase();
      // Cocokkan langsung atau singkatan inisial kata (mis. "hok" -> "Hari Orang Kerja")
      final acronym = e.definition
          .split(RegExp(r'[\s().,/-]+'))
          .where((w) => w.isNotEmpty)
          .take(4)
          .map((w) => w[0].toLowerCase())
          .join();
      return t.contains(q) ||
          d.contains(q) ||
          ex.contains(q) ||
          acronym.contains(q);
    }).toList();
  }

  static GlossaryEntry? findByKeyword(String keyword) {
    final q = keyword.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final e in _entries) {
      final t = e.term.toLowerCase();
      if (t == q || t.startsWith('$q ') || t.startsWith('$q(') || t.contains(q)) {
        return e;
      }
    }
    return null;
  }
}
