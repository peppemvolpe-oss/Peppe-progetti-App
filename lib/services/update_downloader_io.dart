import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/fox_worker_animation.dart';
import '../l10n/app_locale.dart';

/// Download e installazione dell'APK: solo piattaforme con
/// dart:io (Android). Su web questo file non viene compilato:
/// vedi update_downloader_stub.dart. Verifiche fail-closed
/// (dimensione, impronta, pacchetto, versione) invariate.
const _channel = MethodChannel('peppe_progetti/updater');

Future<void> showUpdateDownloadDialog({
  required BuildContext context,
  required Map<String, dynamic> data,
  required PackageInfo info,
  required Map<String, String> noCacheHeaders,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        _UpdateDialog(data: data, info: info, noCacheHeaders: noCacheHeaders),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({
    required this.data,
    required this.info,
    required this.noCacheHeaders,
  });

  final Map<String, dynamic> data;
  final PackageInfo info;
  final Map<String, String> noCacheHeaders;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? _progress;
  int _received = 0;
  int _total = 0;
  String _status = tr('Download in corso…');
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
      _status = tr('Download in corso…');
    });
    try {
      final dir = await _channel.invokeMethod<String>('downloadDir');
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
      widget.noCacheHeaders.forEach(request.headers.set);
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException(tr('HTTP ${response.statusCode}'));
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

      if (mounted) setState(() => _status = tr('Verifico il file…'));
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
      final verified = await _channel.invokeMethod<Map<dynamic, dynamic>>(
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
          await _channel.invokeMethod<bool>('canInstall') ?? false;
      if (!canInstall) {
        if (mounted) {
          setState(() {
            _needsPermission = true;
            _status = tr(
                'Per installare serve un permesso, una volta sola: consenti «Installa app sconosciute» per Fox\'n Games, poi torna qui e tocca Installa.');
          });
        }
        return;
      }
      await _install();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = tr(
            'Download o verifica non riusciti. Controlla connessione e spazio libero, poi riprova.');
      });
    }
  }

  Future<void> _install() async {
    final file = _file;
    if (file == null) return;
    final canInstall = await _channel.invokeMethod<bool>('canInstall') ?? false;
    if (!canInstall) {
      setState(() {
        _needsPermission = true;
        _status = tr(
            'Consenti «Installa app sconosciute» per Fox\'n Games, poi torna qui e tocca Installa.');
      });
      return;
    }
    if (mounted) {
      setState(() {
        _done = true;
        _status = tr(
            'Fatto. Android ti chiede solo la conferma finale: tocca Aggiorna o Installa.');
      });
    }
    await _channel.invokeMethod<bool>('installApk', {'path': file.path});
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final fallback = widget.data['downloadUrl'] as String? ?? '';
    return AlertDialog(
      title: Text(tr('Aggiornamento')),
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
                ? tr(
                    '${((_progress ?? 0) * 100).toStringAsFixed(0)}% · ${_mb(_received)} / ${_mb(_total)} MB')
                : tr('${_mb(_received)} MB scaricati')),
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
              child: Text(tr('Apri Le mie app')),
            ),
          TextButton(onPressed: _start, child: Text(tr('Riprova'))),
        ],
        if (_needsPermission) ...[
          TextButton(
            onPressed: () => _channel.invokeMethod<bool>('openInstallSettings'),
            child: Text(tr('Apri impostazioni')),
          ),
          FilledButton(onPressed: _install, child: Text(tr('Installa'))),
        ],
        TextButton(
          onPressed: () {
            _client?.close(force: true);
            Navigator.of(context).pop();
          },
          child: Text(_done ? tr('Chiudi') : tr('Annulla')),
        ),
      ],
    );
  }
}
