import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/backup_service.dart';
import '../services/help_service.dart';
import 'glossary_screen.dart';

/// Tur pertama (5 layar singkat, bisa dilewati) saat pertama kali membuka UbiTrack
/// atau saat pengguna memilih "Ulangi Tur" di Panduan Penggunaan.
class OnboardingTourScreen extends StatefulWidget {
  final VoidCallback onFinish;

  const OnboardingTourScreen({super.key, required this.onFinish});

  @override
  State<OnboardingTourScreen> createState() => _OnboardingTourScreenState();
}

class _OnboardingTourScreenState extends State<OnboardingTourScreen> {
  final PageController _pageCtrl = PageController();
  int _pageIndex = 0;
  List<TourSlideData> _slides = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bundle = await HelpService.load();
    if (!mounted) return;
    setState(() {
      _slides = bundle.tour;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  IconData _iconForName(String name) {
    switch (name) {
      case 'camera':
        return Icons.document_scanner_outlined;
      case 'wallet':
        return Icons.account_balance_wallet_outlined;
      case 'donut':
        return Icons.donut_large_outlined;
      case 'backup':
        return Icons.backup_outlined;
      default:
        return Icons.eco_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isLast = _slides.isEmpty || _pageIndex >= _slides.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 12, top: 8),
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: widget.onFinish,
                  child: const Text(
                    'Lewati',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageCtrl,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _pageIndex = i),
                itemBuilder: (_, i) {
                  final slide = _slides[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 112,
                          height: 112,
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.green.shade300,
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            _iconForName(slide.icon),
                            size: 56,
                            color: Colors.green.shade800,
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          slide.body,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.5,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _slides.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: _pageIndex == i ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _pageIndex == i
                        ? Colors.green.shade700
                        : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Row(
                children: [
                  if (_pageIndex > 0)
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 50),
                        ),
                        onPressed: () {
                          _pageCtrl.previousPage(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                          );
                        },
                        child: const Text(
                          'Kembali',
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
                    ),
                  if (_pageIndex > 0) const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 50),
                      ),
                      onPressed: () {
                        if (isLast) {
                          widget.onFinish();
                        } else {
                          _pageCtrl.nextPage(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                          );
                        }
                      },
                      child: Text(
                        isLast ? 'Mulai Pakai UbiTrack' : 'Lanjut',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pusat Bantuan offline: pencarian, Mulai dari Awal, Panduan per Fitur,
/// Tanya Jawab (FAQ), Ulangi Tur, dan Unduh Panduan PDF.
class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  HelpBundle? _bundle;
  bool _loading = true;
  bool _exportingPdf = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final b = await HelpService.load();
    if (!mounted) return;
    setState(() {
      _bundle = b;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _downloadGuidePdf() async {
    final bundle = _bundle;
    if (bundle == null || _exportingPdf) return;
    setState(() => _exportingPdf = true);
    try {
      final bytes = await HelpService.generateHelpGuidePdf(bundle);
      final stamp = DateFormat('yyyyMMdd').format(DateTime.now());
      await BackupService.shareBinaryFile(
        filename: 'Panduan_UbiTrack_$stamp.pdf',
        bytes: bytes,
        message: 'Panduan Penggunaan UbiTrack (Offline) untuk Kelompok Tani.',
        mimeType: 'application/pdf',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuat PDF panduan: $e')),
      );
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  void _openFeatureDetail(ScreenHelpData data) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => _FeatureGuideDetailScreen(data: data),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bundle = _bundle;
    final q = _searchCtrl.text.trim().toLowerCase();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Panduan Penggunaan'),
      ),
      body: _loading || bundle == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                TextField(
                  controller: _searchCtrl,
                  style: const TextStyle(fontSize: 16),
                  decoration: InputDecoration(
                    hintText: 'Cari panduan atau pertanyaan (mis. backup, panen)...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchCtrl.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: _exportingPdf ? null : _downloadGuidePdf,
                      icon: _exportingPdf
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text(
                        'Unduh Panduan PDF',
                        style: TextStyle(fontSize: 15),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (ctx) => OnboardingTourScreen(
                              onFinish: () => Navigator.pop(ctx),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text(
                        'Ulangi Tur',
                        style: TextStyle(fontSize: 15),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 1. Mulai dari Awal
                if (q.isEmpty ||
                    bundle.startFromScratch
                        .any((s) => s.toLowerCase().contains(q)) ||
                    'mulai dari awal'.contains(q))
                  Card(
                    child: ExpansionTile(
                      initiallyExpanded: q.isEmpty,
                      leading: Icon(Icons.flag_outlined,
                          color: Colors.green.shade800),
                      title: const Text(
                        'Mulai dari Awal (Langkah Berurutan)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: const Text(
                        'Urutan lengkap dari isi profil sampai panen',
                      ),
                      childrenPadding:
                          const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: bundle.startFromScratch
                          .asMap()
                          .entries
                          .map(
                            (e) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 13,
                                    backgroundColor: Colors.green.shade100,
                                    child: Text(
                                      '${e.key + 1}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green.shade900,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      e.value,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),

                const SizedBox(height: 16),
                const Text(
                  'Panduan per Fitur',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ...bundle.screens.values
                    .where((s) =>
                        q.isEmpty ||
                        s.title.toLowerCase().contains(q) ||
                        s.purpose.toLowerCase().contains(q) ||
                        s.steps.any((st) => st.toLowerCase().contains(q)))
                    .map(
                      (s) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          minVerticalPadding: 12,
                          leading: Icon(Icons.menu_book_outlined,
                              color: Colors.green.shade800),
                          title: Text(
                            s.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            s.purpose,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _openFeatureDetail(s),
                        ),
                      ),
                    ),

                const SizedBox(height: 16),
                const Text(
                  'Tanya Jawab (FAQ)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ...bundle.faq
                    .where((f) =>
                        q.isEmpty ||
                        f.question.toLowerCase().contains(q) ||
                        f.answer.toLowerCase().contains(q))
                    .map(
                      (f) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ExpansionTile(
                          title: Text(
                            f.question,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          childrenPadding:
                              const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                f.answer,
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.45,
                                ),
                              ),
                            ),
                            if (f.terms.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: f.terms
                                      .map(
                                        (term) => ActionChip(
                                          avatar: const Icon(
                                            Icons.menu_book,
                                            size: 15,
                                          ),
                                          label: Text(
                                              'Istilah "$term" di Glosarium'),
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute<void>(
                                                builder: (_) => GlossaryScreen(
                                                  initialQuery: term,
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
              ],
            ),
    );
  }
}

class _FeatureGuideDetailScreen extends StatelessWidget {
  final ScreenHelpData data;

  const _FeatureGuideDetailScreen({required this.data});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(data.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text(
            data.purpose,
            style: const TextStyle(fontSize: 16, height: 1.45),
          ),
          const SizedBox(height: 16),
          const Text(
            'Langkah Pemakaian:',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          ...data.steps.asMap().entries.map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: Colors.green.shade100,
                        child: Text(
                          '${e.key + 1}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          e.value,
                          style: const TextStyle(fontSize: 15.5, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          if (data.tips.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline, color: Colors.orange.shade800),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tips: ${data.tips}',
                      style: const TextStyle(fontSize: 15, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (data.glossaryTerms.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Istilah ini ada di Glosarium:',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: data.glossaryTerms
                  .map(
                    (term) => ActionChip(
                      avatar: const Icon(Icons.menu_book, size: 16),
                      label: Text(term),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => GlossaryScreen(initialQuery: term),
                          ),
                        );
                      },
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
