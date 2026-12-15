import 'dart:convert';
import 'dart:io';

import '../youtube_config.dart';

/// Un risultato della ricerca video YouTube.
class YouTubeSearchResult {
  const YouTubeSearchResult({
    required this.videoId,
    required this.title,
    required this.channelTitle,
    required this.thumbnailUrl,
  });

  final String videoId;
  final String title;
  final String channelTitle;
  final String thumbnailUrl;

  String get url => 'https://www.youtube.com/watch?v=$videoId';
}

/// Ricerca video tramite YouTube Data API v3, per aggiungere
/// video alla playlist delle Stanze video senza incollare link.
///
/// Ogni ricerca consuma quota giornaliera: la UI la lancia solo
/// su invio o pulsante, mai a ogni lettera digitata. Se la
/// ricerca fallisce (rete, quota esaurita, chiave non valida)
/// ritorna null e la UI invita a incollare il link.
class YouTubeSearchService {
  YouTubeSearchService._();
  static final YouTubeSearchService instance = YouTubeSearchService._();

  static const int maxResults = 15;

  /// Indirizzo della ricerca: solo video incorporabili, così
  /// tutto ciò che si aggiunge può partire nel player interno.
  static Uri buildSearchUri(String query) {
    return Uri.https('www.googleapis.com', '/youtube/v3/search', {
      'part': 'snippet',
      'type': 'video',
      'videoEmbeddable': 'true',
      'maxResults': '$maxResults',
      'q': query.trim(),
      'key': YouTubeConfig.apiKey,
    });
  }

  /// Cerca video; null se la ricerca non è disponibile.
  Future<List<YouTubeSearchResult>?> search(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return const [];
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(buildSearchUri(clean));
      final response =
          await request.close().timeout(const Duration(seconds: 15));
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) return null;
      return parseSearchResponse(jsonDecode(body));
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Converte la risposta dell'API in risultati. Funzione pura,
  /// testabile: voci senza id video valido vengono saltate.
  static List<YouTubeSearchResult> parseSearchResponse(Object? raw) {
    if (raw is! Map) return const [];
    final items = raw['items'];
    if (items is! List) return const [];
    final results = <YouTubeSearchResult>[];
    for (final item in items) {
      if (item is! Map) continue;
      final id = item['id'];
      final videoId = id is Map ? id['videoId'] as String? ?? '' : '';
      if (!RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId)) continue;
      final snippet = item['snippet'];
      var title = '';
      var channel = '';
      var thumbnail = '';
      if (snippet is Map) {
        title = decodeHtmlEntities(snippet['title'] as String? ?? '').trim();
        channel =
            decodeHtmlEntities(snippet['channelTitle'] as String? ?? '').trim();
        final thumbnails = snippet['thumbnails'];
        if (thumbnails is Map) {
          for (final size in ['medium', 'default', 'high']) {
            final thumb = thumbnails[size];
            if (thumb is Map && thumb['url'] is String) {
              thumbnail = thumb['url'] as String;
              break;
            }
          }
        }
      }
      if (thumbnail.isEmpty) {
        thumbnail = 'https://img.youtube.com/vi/$videoId/hqdefault.jpg';
      }
      results.add(YouTubeSearchResult(
        videoId: videoId,
        title: title.isEmpty ? 'Video YouTube' : title,
        channelTitle: channel,
        thumbnailUrl: thumbnail,
      ));
    }
    return results;
  }

  /// L'API restituisce titoli con entità HTML (&amp;, &#39;...):
  /// qui tornano testo normale da mostrare in lista e in coda.
  static String decodeHtmlEntities(String text) {
    var out = text
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
    out = out.replaceAllMapped(
      RegExp(r'&#(\d+);'),
      (m) {
        final code = int.tryParse(m.group(1) ?? '');
        return code == null ? m.group(0)! : String.fromCharCode(code);
      },
    );
    return out.replaceAll('&amp;', '&');
  }
}
