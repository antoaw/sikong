import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import '../data/database_helper.dart';

class CloudSyncResult {
  final bool success;
  final int syncedCount;
  final int conflictCount;
  final int uploadedPhotosCount;
  final String message;

  const CloudSyncResult({
    required this.success,
    required this.syncedCount,
    this.conflictCount = 0,
    this.uploadedPhotosCount = 0,
    required this.message,
  });
}

enum ConflictWinner { local, remote }

/// Sinkronisasi offline-first ke Supabase Cloud via REST API (PostgREST + Storage).
/// - Antrean pending hanya dikirim saat ada koneksi internet
/// - Coba ulang otomatis dengan jeda bertahap (exponential backoff)
/// - Resolusi konflik per baris berbasis `updated_at` terbaru menang + log konflik lokal
/// - Kompresi foto sebelum unggah (menghormati opsi Wi-Fi / data seluler)
class CloudSyncService {
  CloudSyncService._();

  static String _normalizeUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Menentukan pemenang konflik per baris menggunakan aturan `updated_at` terbaru menang.
  static ConflictWinner resolveRowConflict({
    required Map<String, dynamic> localRow,
    required Map<String, dynamic> remoteRow,
  }) {
    final localStr = (localRow['updated_at'] as String?) ?? '';
    final remoteStr = (remoteRow['updated_at'] as String?) ?? '';
    final localDt = DateTime.tryParse(localStr);
    final remoteDt = DateTime.tryParse(remoteStr);

    if (localDt == null && remoteDt != null) return ConflictWinner.remote;
    if (localDt != null && remoteDt == null) return ConflictWinner.local;
    if (localDt != null && remoteDt != null) {
      return remoteDt.isAfter(localDt)
          ? ConflictWinner.remote
          : ConflictWinner.local;
    }
    return remoteStr.compareTo(localStr) > 0
        ? ConflictWinner.remote
        : ConflictWinner.local;
  }

  /// Memeriksa keterjangkauan internet ringan tanpa memblokir penggunaan offline.
  static Future<bool> hasInternetConnection() async {
    if (kIsWeb) return true;
    try {
      final result = await InternetAddress.lookup('example.com')
          .timeout(const Duration(seconds: 4));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Menjalankan aksi HTTP dengan jeda bertahap (exponential backoff: 1s, 2s, 4s).
  static Future<http.Response> _sendWithBackoff(
    Future<http.Response> Function() requestFn, {
    int maxAttempts = 3,
  }) async {
    var delayMs = 800;
    Object? lastError;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final res = await requestFn().timeout(const Duration(seconds: 18));
        if (res.statusCode < 500 && res.statusCode != 429) {
          return res;
        }
        lastError = 'HTTP ${res.statusCode}';
      } catch (e) {
        lastError = e;
      }
      if (attempt < maxAttempts) {
        await Future<void>.delayed(Duration(milliseconds: delayMs));
        delayMs *= 2;
      }
    }
    throw Exception('Gagal setelah $maxAttempts percobaan: $lastError');
  }

  static Future<Uint8List?> _compressPhotoForUpload(String path) async {
    if (kIsWeb || path.trim().isEmpty) return null;
    try {
      final file = File(path);
      if (!file.existsSync()) return null;
      final raw = await file.readAsBytes();
      if (raw.isEmpty) return null;
      final decoded = img.decodeImage(raw);
      if (decoded == null) return raw;
      final resized =
          decoded.width > 960 ? img.copyResize(decoded, width: 960) : decoded;
      return Uint8List.fromList(img.encodeJpg(resized, quality: 72));
    } catch (_) {
      return null;
    }
  }

  /// Kompatibilitas pemanggilan lama
  static Future<CloudSyncResult> pushPendingToSupabase({
    required String supabaseUrl,
    required String anonKey,
    http.Client? client,
  }) =>
      syncWithSupabase(
        supabaseUrl: supabaseUrl,
        anonKey: anonKey,
        client: client,
      );

  static Future<CloudSyncResult> syncWithSupabase({
    required String supabaseUrl,
    required String anonKey,
    bool allowCellularPhotos = false,
    bool skipConnectivityCheck = false,
    http.Client? client,
  }) async {
    final baseUrl = _normalizeUrl(supabaseUrl);
    final key = anonKey.trim();

    if (baseUrl.isEmpty || key.isEmpty) {
      return const CloudSyncResult(
        success: false,
        syncedCount: 0,
        message: 'Isi Supabase Project URL dan Anon Key terlebih dahulu.',
      );
    }

    if (!skipConnectivityCheck && client == null) {
      final online = await hasInternetConnection();
      if (!online) {
        return const CloudSyncResult(
          success: false,
          syncedCount: 0,
          message:
              'Tidak ada koneksi internet. Data tetap tersimpan aman secara offline dan akan dikirim saat online.',
        );
      }
    }

    final httpClient = client ?? http.Client();
    final db = DatabaseHelper.instance;
    var totalSynced = 0;
    var totalConflicts = 0;
    var uploadedPhotos = 0;
    final conflictNotes = <String>[];

    final headers = {
      'apikey': key,
      'Authorization': 'Bearer $key',
      'Content-Type': 'application/json',
    };

    try {
      for (final table in DatabaseHelper.syncableTables) {
        final pending = await db.getPendingRows(table);
        if (pending.isEmpty) continue;

        final idsToPush = <Map<String, dynamic>>[];

        // Cek kemungkinan konflik di server berdasarkan updated_at terbaru menang
        for (final localRow in pending) {
          final id = localRow['id'] as String;
          Map<String, dynamic>? remoteRow;
          try {
            final checkUri = Uri.parse(
              '$baseUrl/rest/v1/$table?id=eq.${Uri.encodeComponent(id)}&limit=1',
            );
            final checkRes = await _sendWithBackoff(
              () => httpClient.get(checkUri, headers: headers),
              maxAttempts: 2,
            );
            if (checkRes.statusCode >= 200 && checkRes.statusCode < 300) {
              final decoded = jsonDecode(checkRes.body);
              if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
                remoteRow = Map<String, dynamic>.from(decoded.first as Map);
              }
            }
          } catch (_) {
            // Jika cek konflik gagal sementara, lanjutkan upsert lokal
          }

          if (remoteRow != null) {
            final winner = resolveRowConflict(
              localRow: localRow,
              remoteRow: remoteRow,
            );
            if (winner == ConflictWinner.remote) {
              totalConflicts++;
              final resolved = Map<String, dynamic>.from(remoteRow)
                ..['sync_status'] = 'synced';
              await db.upsertRawRow(table, resolved);
              conflictNotes.add(
                '${DateTime.now().toIso8601String()} | $table ($id): versi server lebih baru, data lokal diperbarui.',
              );
              continue;
            }
          }

          final copy = Map<String, dynamic>.from(localRow)
            ..['sync_status'] = 'synced';
          idsToPush.add(copy);

          // Unggah foto terkompresi ke Supabase Storage jika diizinkan
          if (allowCellularPhotos && !kIsWeb) {
            final pPath = localRow['photo_path'] as String?;
            if (pPath != null && pPath.isNotEmpty && File(pPath).existsSync()) {
              final compressed = await _compressPhotoForUpload(pPath);
              if (compressed != null) {
                try {
                  final objName = '${table}_${id}_${p.basename(pPath)}';
                  final storageUri = Uri.parse(
                    '$baseUrl/storage/v1/object/sikong-photos/$objName',
                  );
                  final uploadRes = await httpClient
                      .post(
                        storageUri,
                        headers: {
                          'apikey': key,
                          'Authorization': 'Bearer $key',
                          'Content-Type': 'image/jpeg',
                          'x-upsert': 'true',
                        },
                        body: compressed,
                      )
                      .timeout(const Duration(seconds: 20));
                  if (uploadRes.statusCode >= 200 &&
                      uploadRes.statusCode < 300) {
                    uploadedPhotos++;
                  }
                } catch (_) {
                  // Foto gagal unggah tidak menggagalkan sinkronisasi data utama
                }
              }
            }
          }
        }

        if (idsToPush.isEmpty) continue;

        final uri = Uri.parse('$baseUrl/rest/v1/$table');
        final response = await _sendWithBackoff(
          () => httpClient.post(
            uri,
            headers: {
              ...headers,
              'Prefer': 'resolution=merge-duplicates,return=minimal',
            },
            body: jsonEncode(idsToPush),
          ),
        );

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final syncedIds = idsToPush.map((r) => r['id'] as String).toList();
          await db.markRowsSynced(table, syncedIds);
          totalSynced += syncedIds.length;
        } else {
          return CloudSyncResult(
            success: false,
            syncedCount: totalSynced,
            conflictCount: totalConflicts,
            uploadedPhotosCount: uploadedPhotos,
            message:
                'Gagal sync tabel "$table" (HTTP ${response.statusCode}). '
                'Pastikan skrip docs/supabase_schema.sql sudah dijalankan di Supabase.',
          );
        }
      }

      if (conflictNotes.isNotEmpty) {
        final existingRaw = await db.getSetting('sync_conflict_log');
        final existing = <String>[];
        if (existingRaw.isNotEmpty) {
          try {
            existing.addAll(List<String>.from(jsonDecode(existingRaw) as List));
          } catch (_) {}
        }
        final merged = [...conflictNotes, ...existing].take(30).toList();
        await db.setSetting('sync_conflict_log', jsonEncode(merged));
      }

      final nowIso = DateTime.now().toIso8601String();
      await db.setSetting('last_synced_at', nowIso);

      final conflictMsg = totalConflicts > 0
          ? ' ($totalConflicts konflik diselesaikan otomatis dengan data terbaru)'
          : '';
      final photoMsg =
          uploadedPhotos > 0 ? ', $uploadedPhotos foto diunggah' : '';

      return CloudSyncResult(
        success: true,
        syncedCount: totalSynced,
        conflictCount: totalConflicts,
        uploadedPhotosCount: uploadedPhotos,
        message: totalSynced == 0 && totalConflicts == 0
            ? 'Semua data sudah sinkron dengan Supabase Cloud.'
            : 'Berhasil menyinkronkan $totalSynced data$photoMsg$conflictMsg.',
      );
    } catch (e) {
      return CloudSyncResult(
        success: false,
        syncedCount: totalSynced,
        conflictCount: totalConflicts,
        uploadedPhotosCount: uploadedPhotos,
        message:
            'Tidak dapat terhubung ke cloud (data tetap aman offline): $e',
      );
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }
}
