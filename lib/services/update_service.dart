import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_locale.dart';
import 'update_downloader_stub.dart'
    if (dart.library.io) 'update_downloader_io.dart' as update_downloader;

enum UpdateCheckResult { updateAvailable, upToDate, failed }

/// Aggiornamento dentro l'app: avviso, download con progresso,
/// verifica del file e avvio dell'installazione Android.
/// Resta solo la conferma finale nella schermata di sistema.
class UpdateService {
  UpdateService._();

  static bool _checking = false;
  static bool _dialogOpen = false;
  static bool _downloadOpen = false;
  static DateTime? _lastSuccessfulCheck;
  static const _automaticCheckInterval = Duration(hours: 6);
  static const _versionUrl =
      'https://raw.githubusercontent.com/peppemvolpe-oss/Peppe-progetti-App/main/version.json';

  /// Indirizzo di version.json con cache-buster: la CDN di GitHub
  /// può servire una copia vecchia del file per alcuni minuti, e
  /// l'app finiva per dire "hai già l'ultima versione" a vuoto.
  /// La query col timestamp rende ogni controllo una richiesta nuova.
  static Uri versionUri([DateTime? now]) {
    final stamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return Uri.parse(_versionUrl).replace(
      queryParameters: {'t': '$stamp'},
    );
  }

  /// Header per chiedere sempre la copia più recente, niente cache.
  static const noCacheHeaders = <String, String>{
    'Cache-Control': 'no-cache',
    'Pragma': 'no-cache',
  };

  static Future<UpdateCheckResult> checkForUpdate(
    BuildContext context, {
    bool manual = false,
  }) async {
    if (kIsWeb) {
      // Sul web non c'è nessun APK: la pagina si aggiorna da
      // sola a ogni ricarica, niente controllo da fare.
      if (manual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr('Stai usando la versione web: si aggiorna da sola.'),
            ),
          ),
        );
      }
      return UpdateCheckResult.upToDate;
    }
    if (_checking || _dialogOpen || _downloadOpen) {
      return UpdateCheckResult.failed;
    }
    final now = DateTime.now();
    final last = _lastSuccessfulCheck;
    if (!manual &&
        last != null &&
        now.difference(last) < _automaticCheckInterval) {
      return UpdateCheckResult.upToDate;
    }
    _checking = true;
    try {
      final info = await PackageInfo.fromPlatform();
      final response = await http
          .get(versionUri(), headers: noCacheHeaders)
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        throw Exception(tr('HTTP ${response.statusCode}'));
      }
      final body = response.body;
      final data = jsonDecode(body) as Map<String, dynamic>;
      final latest = data['latestVersion'] as String? ?? '';
      if (latest.isEmpty) throw const FormatException('latestVersion');
      _lastSuccessfulCheck = DateTime.now();
      if (!isNewerVersion(latest, info.version)) {
        if (manual && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                tr('Hai già l\'ultima versione: ${info.version}.'),
              ),
            ),
          );
        }
        return UpdateCheckResult.upToDate;
      }
      if (!context.mounted) return UpdateCheckResult.failed;
      _dialogOpen = true;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr('Nuovo aggiornamento disponibile')),
          content: Text(
            tr('È uscita la versione $latest.'
                '${(data['changelog'] as String? ?? '').isEmpty ? '' : '\n\n${data['changelog']}'}'
                '\n\nScaricala qui, senza uscire dall\'app. Alla fine Android ti chiederà solo la conferma di installazione.'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(tr('Dopo')),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _downloadAndInstall(context, data, info);
              },
              child: Text(tr('Aggiorna ora')),
            ),
          ],
        ),
      );
      return UpdateCheckResult.updateAvailable;
    } catch (_) {
      // Controllo automatico non riuscito: l'app continua senza avviso.
      if (manual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr('Controllo aggiornamenti non riuscito. Riprova tra poco.'),
            ),
          ),
        );
      }
      return UpdateCheckResult.failed;
    } finally {
      _checking = false;
      _dialogOpen = false;
    }
  }

  static Future<void> _downloadAndInstall(
    BuildContext context,
    Map<String, dynamic> data,
    PackageInfo info,
  ) async {
    final apkUrl = data['apkUrl'] as String? ?? '';
    final fallback = data['downloadUrl'] as String? ?? '';
    // Solo file ufficiale e verifica completa: senza dimensione e
    // impronta reali non si installa dall'app, si passa dal sito.
    final sha = (data['sha256'] as String? ?? '').trim();
    final size = (data['sizeBytes'] as num?)?.toInt() ?? 0;
    const officialPrefix =
        'https://github.com/peppemvolpe-oss/Peppe-progetti-App/releases/';
    if (!apkUrl.startsWith(officialPrefix) || sha.length != 64 || size <= 0) {
      if (fallback
          .startsWith('https://peppemvolpe-oss.github.io/I-miei-progetti/')) {
        await launchUrl(Uri.parse(fallback),
            mode: LaunchMode.externalApplication);
      }
      return;
    }
    if (!context.mounted) return;
    _downloadOpen = true;
    try {
      // Solo non-web: su web checkForUpdate è già ritornato.
      await update_downloader.showUpdateDownloadDialog(
        context: context,
        data: data,
        info: info,
        noCacheHeaders: noCacheHeaders,
      );
    } finally {
      _downloadOpen = false;
    }
  }

  static bool isNewerVersion(String latest, String current) {
    List<int> parse(String version) =>
        version.split('.').map((part) => int.tryParse(part) ?? 0).toList();
    final a = parse(latest);
    final b = parse(current);
    for (var i = 0; i < a.length || i < b.length; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }
}
