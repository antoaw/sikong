import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';

/// Halaman penampil foto layar penuh (bisa cubit/zoom & geser antar foto).
class PhotoViewerScreen extends StatefulWidget {
  final List<PhotoAttachment> photos;
  final int initialIndex;
  final String title;

  const PhotoViewerScreen({
    super.key,
    required this.photos,
    this.initialIndex = 0,
    this.title = 'Dokumentasi Foto',
  });

  static Future<void> open(
    BuildContext context, {
    required List<PhotoAttachment> photos,
    int initialIndex = 0,
    String title = 'Dokumentasi Foto',
  }) async {
    if (photos.isEmpty) return;
    final safeIdx = initialIndex.clamp(0, photos.length - 1);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewerScreen(
          photos: photos,
          initialIndex: safeIdx,
          title: title,
        ),
      ),
    );
  }

  static Future<void> openSingle(
    BuildContext context, {
    required String path,
    String title = 'Foto',
    String caption = '',
    DateTime? takenAt,
  }) {
    return open(
      context,
      photos: [
        PhotoAttachment(
          path: path,
          caption: caption,
          takenAt: takenAt ?? DateTime.now(),
        ),
      ],
      title: title,
    );
  }

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.photos.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.photos[_currentIndex];
    final dateStr = DateFormat('dd MMM yyyy, HH:mm').format(current.takenAt);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black87,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Foto ${_currentIndex + 1} dari ${widget.photos.length} • Cubit untuk zoom',
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: widget.photos.length,
            onPageChanged: (idx) => setState(() => _currentIndex = idx),
            itemBuilder: (_, idx) {
              final item = widget.photos[idx];
              final exists = !kIsWeb && File(item.path).existsSync();
              if (!exists) {
                return const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 56,
                      ),
                      SizedBox(height: 8),
                      Text(
                        'File foto tidak ditemukan di perangkat.',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                );
              }
              return InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.5,
                child: Center(
                  child: Image.file(
                    File(item.path),
                    fit: BoxFit.contain,
                  ),
                ),
              );
            },
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Colors.black87, Colors.transparent],
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (current.caption.trim().isNotEmpty)
                      Text(
                        current.caption,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      'Diambil: $dateStr',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Strip thumbnail horizontal yang dapat diketuk untuk membuka tampilan layar penuh.
class PhotoThumbnailStrip extends StatelessWidget {
  final List<PhotoAttachment> photos;
  final String title;
  final double size;
  final bool showHeader;

  const PhotoThumbnailStrip({
    super.key,
    required this.photos,
    required this.title,
    this.size = 78,
    this.showHeader = true,
  });

  @override
  Widget build(BuildContext context) {
    final validPhotos = kIsWeb
        ? photos
        : photos.where((p) => File(p.path).existsSync()).toList();
    if (validPhotos.isEmpty) return const SizedBox.shrink();

    final shortDate = DateFormat('dd/MM/yy');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) ...[
          Row(
            children: [
              Icon(
                Icons.photo_library_outlined,
                size: 14,
                color: Colors.green.shade800,
              ),
              const SizedBox(width: 4),
              Text(
                'Dokumentasi (${validPhotos.length} foto) • ketuk untuk full screen',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.green.shade900,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        SizedBox(
          height: size,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: validPhotos.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (ctx, idx) {
              final item = validPhotos[idx];
              final label = item.caption.trim().isNotEmpty
                  ? item.caption.trim()
                  : shortDate.format(item.takenAt);
              return GestureDetector(
                onTap: () => PhotoViewerScreen.open(
                  ctx,
                  photos: validPhotos,
                  initialIndex: idx,
                  title: title,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    children: [
                      SizedBox(
                        width: size,
                        height: size,
                        child: kIsWeb
                            ? Container(
                                color: Colors.green.shade100,
                                child: const Icon(Icons.photo),
                              )
                            : Image.file(
                                File(item.path),
                                fit: BoxFit.cover,
                              ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          color: Colors.black54,
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Widget form upload banyak foto (Kamera & Galeri multi-pilih) + keterangan per foto + full-screen preview.
class MultiPhotoEditorField extends StatelessWidget {
  final List<PhotoAttachment> photos;
  final ValueChanged<List<PhotoAttachment>> onChanged;
  final String label;
  final List<String> captionSuggestions;

  const MultiPhotoEditorField({
    super.key,
    required this.photos,
    required this.onChanged,
    this.label = 'Dokumentasi Foto (bisa lebih dari 1)',
    this.captionSuggestions = const [],
  });

  Future<void> _pickFromCamera(BuildContext context) async {
    final picker = ImagePicker();
    try {
      final picked = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1280,
        imageQuality: 80,
      );
      if (picked == null) return;
      final newAttachment = PhotoAttachment(
        path: picked.path,
        takenAt: DateTime.now(),
      );
      final updated = [...photos, newAttachment];
      onChanged(updated);
      if (context.mounted) {
        await _editCaptionDialog(context, updated, updated.length - 1);
      }
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak dapat mengakses kamera pada perangkat ini.'),
        ),
      );
    }
  }

  Future<void> _pickMultipleFromGallery(BuildContext context) async {
    final picker = ImagePicker();
    try {
      final pickedList = await picker.pickMultiImage(
        maxWidth: 1280,
        imageQuality: 80,
      );
      if (pickedList.isEmpty) return;
      final now = DateTime.now();
      final additions = pickedList
          .map((x) => PhotoAttachment(path: x.path, takenAt: now))
          .toList();
      onChanged([...photos, ...additions]);
    } catch (_) {
      // Fallback jika pickMultiImage tidak didukung di platform tertentu
      try {
        final single = await picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1280,
          imageQuality: 80,
        );
        if (single != null) {
          onChanged([
            ...photos,
            PhotoAttachment(path: single.path, takenAt: DateTime.now()),
          ]);
        }
      } catch (_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat membuka galeri pada perangkat ini.'),
          ),
        );
      }
    }
  }

  Future<void> _editCaptionDialog(
    BuildContext context,
    List<PhotoAttachment> currentList,
    int index,
  ) async {
    if (index < 0 || index >= currentList.length) return;
    final item = currentList[index];
    final ctrl = TextEditingController(text: item.caption);

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keterangan Foto'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tanggal foto: ${DateFormat('dd MMM yyyy, HH:mm').format(item.takenAt)}',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ctrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Keterangan singkat (opsional)',
                  hintText: 'mis. Baru tanam / Umur 3 bln / Nota pupuk',
                  border: OutlineInputBorder(),
                ),
              ),
              if (captionSuggestions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: captionSuggestions
                      .map(
                        (s) => ActionChip(
                          label: Text(s, style: const TextStyle(fontSize: 11)),
                          onPressed: () => ctrl.text = s,
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Lewati'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (result != null) {
      final next = [...currentList];
      next[index] = next[index].copyWith(caption: result);
      onChanged(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shortDate = DateFormat('dd MMM yy');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$label (${photos.length} foto)',
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickFromCamera(context),
                icon: const Icon(Icons.camera_alt_outlined, size: 17),
                label: const Text('Kamera', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickMultipleFromGallery(context),
                icon: const Icon(Icons.photo_library_outlined, size: 17),
                label: const Text('Galeri (+Banyak)', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
        if (photos.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 118,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, idx) {
                final item = photos[idx];
                final exists = !kIsWeb && File(item.path).existsSync();
                return SizedBox(
                  width: 96,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: GestureDetector(
                                onTap: () => PhotoViewerScreen.open(
                                  ctx,
                                  photos: photos,
                                  initialIndex: idx,
                                  title: label,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: exists
                                      ? Image.file(
                                          File(item.path),
                                          fit: BoxFit.cover,
                                        )
                                      : Container(
                                          color: Colors.grey.shade200,
                                          child: const Icon(Icons.image),
                                        ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 3,
                              right: 3,
                              child: GestureDetector(
                                onTap: () {
                                  final next = [...photos]..removeAt(idx);
                                  onChanged(next);
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.close,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 3,
                              right: 3,
                              child: GestureDetector(
                                onTap: () => _editCaptionDialog(ctx, photos, idx),
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade700,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.edit,
                                    size: 12,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      GestureDetector(
                        onTap: () => _editCaptionDialog(ctx, photos, idx),
                        child: Text(
                          item.caption.trim().isNotEmpty
                              ? item.caption.trim()
                              : shortDate.format(item.takenAt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10,
                            color: item.caption.trim().isNotEmpty
                                ? Colors.black87
                                : Colors.black54,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Ketuk foto untuk layar penuh • ketuk ikon pensil hijau untuk isi keterangan.',
            style: TextStyle(fontSize: 10.5, color: Colors.black54),
          ),
        ],
      ],
    );
  }
}
