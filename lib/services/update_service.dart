import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Controllo non bloccante di nuove versioni: alla prima apertura della
/// Home legge il file version.json del progetto e, se la versione remota
/// è più nuova di quella installata, propone il download.
/// Se il controllo fallisce per qualsiasi motivo, l'app continua
/// normalmente senza mostrare niente.
class UpdateService {
  UpdateService._();

  static bool _checked = false;

  static const _versionUrl =
      'https://raw.githubusercontent.com/peppemvolpe-oss/Peppe-progetti-App/main/version.json';

  static Future<void> checkForUpdate(BuildContext context) async {
    if (_checked) return;
    _checked = true;
    try {
      final info = await PackageInfo.fromPlatform();
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 5);
      try {
        final request = await client
            .getUrl(Uri.parse(_versionUrl))
            .timeout(const Duration(seconds: 5));
        final response =
            await request.close().timeout(const Duration(seconds: 5));
        if (response.statusCode != 200) return;
        final body = await response
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 5));
        final data = jsonDecode(body) as Map<String, dynamic>;
        final latest = data['latestVersion'] as String? ?? '';
        final downloadUrl = data['downloadUrl'] as String? ?? '';
        if (latest.isEmpty || downloadUrl.isEmpty) return;
        if (!_isNewer(latest, info.version)) return;
        if (!context.mounted) return;
        final url = Uri.parse(downloadUrl);
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Nuova versione disponibile'),
            content: Text(
              'È uscita la versione $latest. Scaricala per avere le novità.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Dopo'),
              ),
              FilledButton(
                onPressed: () async {
                  Navigator.of(dialogContext).pop();
                  await launchUrl(url, mode: LaunchMode.externalApplication);
                },
                child: const Text('Scarica'),
              ),
            ],
          ),
        );
      } finally {
        client.close();
      }
    } catch (_) {
      // Controllo non riuscito: l'app continua senza avviso.
    }
  }

  static bool _isNewer(String latest, String current) {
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
