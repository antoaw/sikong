import 'dart:convert';
import 'package:http/http.dart' as http;
import '../data/database_helper.dart';

class CloudSyncResult {
  final bool success;
  final int syncedCount;
  final String message;

  const CloudSyncResult({
    required this.success,
    required this.syncedCount,
    required this.message,
  });
}

/// Sinkronisasi offline-first ke Supabase Cloud melalui REST API (PostgREST).
/// Tidak menarik SDK native berat sehingga ringan dan tetap bekerja 100% offline
/// saat internet belum tersedia.
class CloudSyncService {
  CloudSyncService._();

  static String _normalizeUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static Future<CloudSyncResult> pushPendingToSupabase({
    required String supabaseUrl,
    required String anonKey,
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

    final httpClient = client ?? http.Client();
    final db = DatabaseHelper.instance;
    var totalSynced = 0;

    try {
      for (final table in DatabaseHelper.syncableTables) {
        final pending = await db.getPendingRows(table);
        if (pending.isEmpty) continue;

        final payload = pending.map((row) {
          final copy = Map<String, dynamic>.from(row);
          copy['sync_status'] = 'synced';
          return copy;
        }).toList();

        final uri = Uri.parse('$baseUrl/rest/v1/$table');
        final response = await httpClient
            .post(
              uri,
              headers: {
                'apikey': key,
                'Authorization': 'Bearer $key',
                'Content-Type': 'application/json',
                'Prefer': 'resolution=merge-duplicates,return=minimal',
              },
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 20));

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final ids = pending.map((r) => r['id'] as String).toList();
          await db.markRowsSynced(table, ids);
          totalSynced += ids.length;
        } else {
          return CloudSyncResult(
            success: false,
            syncedCount: totalSynced,
            message:
                'Gagal sync tabel "$table" (HTTP ${response.statusCode}). '
                'Pastikan skrip supabase/schema.sql sudah dijalankan di Supabase.',
          );
        }
      }

      final nowIso = DateTime.now().toIso8601String();
      await db.setSetting('last_synced_at', nowIso);

      return CloudSyncResult(
        success: true,
        syncedCount: totalSynced,
        message: totalSynced == 0
            ? 'Semua data sudah sinkron dengan Supabase Cloud.'
            : 'Berhasil menyinkronkan $totalSynced data ke Supabase Cloud!',
      );
    } catch (e) {
      return CloudSyncResult(
        success: false,
        syncedCount: totalSynced,
        message:
            'Tidak dapat terhubung ke cloud (cek koneksi internet & URL Supabase): $e',
      );
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }
}
