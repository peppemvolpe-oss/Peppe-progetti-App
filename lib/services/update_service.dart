import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/fox_worker_animation.dart';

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
  static const _channel = MethodChannel('peppe_progetti/updater');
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
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 5);
      try {
        final request = await client
            .getUrl(versionUri())
            .timeout(const Duration(seconds: 5));
        noCacheHeaders.forEach(request.headers.set);
        final response =
            await request.close().timeout(const Duration(seconds: 5));
        if (response.statusCode != 200) {
          throw HttpException('HTTP ${response.statusCode}');
        }
        final body = await response
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 5));
        final data = jsonDecode(body) as Map<String, dynamic>;
        final latest = data['latestVersion'] as String? ?? '';
        if (latest.isEmpty) throw const FormatException('latestVersion');
        _lastSuccessfulCheck = DateTime.now();
        if (!isNewerVersion(latest, info.version)) {
          if (manual && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Hai già l\'ultima versione: ${info.version}.',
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
            title: const Text('Nuovo aggiornamento disponibile'),
            content: Text(
              'È uscita la versione $latest.'
              '${(data['changelog'] as String? ?? '').isEmpty ? '' : '\n\n${data['changelog']}'}'
              '\n\nScaricala qui, senza uscire dall\'app. Alla fine Android ti chiederà solo la conferma di installazione.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Dopo'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  _downloadAndInstall(context, data, info);
                },
                child: const Text('Aggiorna ora'),
              ),
            ],
          ),
        );
        return UpdateCheckResult.updateAvailable;
      } finally {
        client.close();
      }
    } catch (_) {
      // Controllo automatico non riuscito: l'app continua senza avviso.
      if (manual && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Controllo aggiornamenti non riuscito. Riprova tra poco.',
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
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _UpdateDialog(data: data, info: info),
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

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.data, required this.info});

  final Map<String, dynamic> data;
  final PackageInfo info;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? _progress;
  int _received = 0;
  int _total = 0;
  String _status = 'Download in corso…';
  String? _error;
  bool _done = false;
  bool _needsPermission = false;
  HttpClient? _client;
  File? _file;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _client?.close(force: true);
    super.dispose();
  }

  String _mb(int bytes) => (bytes / 1024 / 1024).toStringAsFixed(1);

  Future<void> _start() async {
    setState(() {
      _error = null;
      _done = false;
      _needsPermission = false;
      _progress = null;
      _received = 0;
      _total = 0;
      _status = 'Download in corso…';
    });
    try {
      final dir =
          await UpdateService._channel.invokeMethod<String>('downloadDir');
      if (dir == null || dir.isEmpty) throw const FormatException('dir');
      final file = File('$dir/peppe-progetti.apk');
      _file = file;
      if (await file.exists()) await file.delete();

      final client = HttpClient();
      _client = client;
      // Cache-buster anche sul download: l'indirizzo "latest" può
      // puntare alla copia precedente finché la cache non scade, e
      // la verifica di dimensione e impronta lo rifiuterebbe.
      final apkUri = Uri.parse(widget.data['apkUrl'] as String).replace(
        queryParameters: {
          't': '${DateTime.now().millisecondsSinceEpoch}',
        },
      );
      final request = await client.getUrl(apkUri);
      UpdateService.noCacheHeaders.forEach(request.headers.set);
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      _total = response.contentLength;
      final sink = file.openWrite();
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          _received += chunk.length;
          if (mounted) {
            setState(() {
              _progress = _total > 0 ? _received / _total : null;
            });
          }
        }
      } finally {
        await sink.close();
      }
      client.close();
      _client = null;

      if (mounted) setState(() => _status = 'Verifico il file…');
      final expectedSize = (widget.data['sizeBytes'] as num?)?.toInt() ?? 0;
      final actualSize = await file.length();
      if (expectedSize <= 0 || actualSize != expectedSize) {
        await file.delete();
        throw const FormatException('dimensione');
      }
      final expectedSha = (widget.data['sha256'] as String? ?? '').trim();
      if (expectedSha.length != 64) {
        await file.delete();
        throw const FormatException('sha256');
      }
      final digest = await sha256.bind(file.openRead()).first;
      if (digest.toString().toLowerCase() != expectedSha.toLowerCase()) {
        await file.delete();
        throw const FormatException('sha256');
      }
      final verified = await UpdateService._channel
          .invokeMethod<Map<dynamic, dynamic>>(
              'verifyApk', {'path': file.path});
      final packageName = verified?['packageName'] as String? ?? '';
      final versionCode = (verified?['versionCode'] as num?)?.toInt() ?? 0;
      final currentCode = int.tryParse(widget.info.buildNumber) ?? 0;
      if (packageName != 'com.peppemvolpe.progetti' ||
          versionCode <= currentCode) {
        await file.delete();
        throw const FormatException('pacchetto');
      }

      final canInstall =
          await UpdateService._channel.invokeMethod<bool>('canInstall') ??
              false;
      if (!canInstall) {
        if (mounted) {
          setState(() {
            _needsPermission = true;
            _status =
                'Per installare serve un permesso, una volta sola: consenti «Installa app sconosciute» per Fox\'n Games, poi torna qui e tocca Installa.';
          });
        }
        return;
      }
      await _install();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            'Download o verifica non riusciti. Controlla connessione e spazio libero, poi riprova.';
      });
    }
  }

  Future<void> _install() async {
    final file = _file;
    if (file == null) return;
    final canInstall =
        await UpdateService._channel.invokeMethod<bool>('canInstall') ?? false;
    if (!canInstall) {
      setState(() {
        _needsPermission = true;
        _status =
            'Consenti «Installa app sconosciute» per Fox\'n Games, poi torna qui e tocca Installa.';
      });
      return;
    }
    if (mounted) {
      setState(() {
        _done = true;
        _status =
            'Fatto. Android ti chiede solo la conferma finale: tocca Aggiorna o Installa.';
      });
    }
    await UpdateService._channel
        .invokeMethod<bool>('installApk', {'path': file.path});
  }

  @override
  Widget build(BuildContext context) {
    final fallback = widget.data['downloadUrl'] as String? ?? '';
    return AlertDialog(
      title: const Text('Aggiornamento'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: FoxWorkerAnimation(
              size: 140,
              error: _error != null,
              message: _error ?? _status,
            ),
          ),
          const SizedBox(height: 14),
          if (_error == null && !_done && !_needsPermission) ...[
            LinearProgressIndicator(value: _progress),
            const SizedBox(height: 8),
            Text(_total > 0
                ? '${((_progress ?? 0) * 100).toStringAsFixed(0)}% · ${_mb(_received)} / ${_mb(_total)} MB'
                : '${_mb(_received)} MB scaricati'),
          ],
        ],
      ),
      actions: [
        if (_error != null) ...[
          if (fallback
              .startsWith('https://peppemvolpe-oss.github.io/I-miei-progetti/'))
            TextButton(
              onPressed: () => launchUrl(Uri.parse(fallback),
                  mode: LaunchMode.externalApplication),
              child: const Text('Apri Le mie app'),
            ),
          TextButton(onPressed: _start, child: const Text('Riprova')),
        ],
        if (_needsPermission) ...[
          TextButton(
            onPressed: () => UpdateService._channel
                .invokeMethod<bool>('openInstallSettings'),
            child: const Text('Apri impostazioni'),
          ),
          FilledButton(onPressed: _install, child: const Text('Installa')),
        ],
        TextButton(
          onPressed: () {
            _client?.close(force: true);
            Navigator.of(context).pop();
          },
          child: Text(_done ? 'Chiudi' : 'Annulla'),
        ),
      ],
    );
  }
}
