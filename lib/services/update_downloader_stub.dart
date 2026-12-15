import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Versione web (e piattaforme senza dart:io): niente APK da
/// scaricare o installare. UpdateService su web ritorna prima
/// di arrivare qui, quindi questa funzione non viene chiamata;
/// esiste solo perché il codice compili anche su web.
Future<void> showUpdateDownloadDialog({
  required BuildContext context,
  required Map<String, dynamic> data,
  required PackageInfo info,
  required Map<String, String> noCacheHeaders,
}) async {}
