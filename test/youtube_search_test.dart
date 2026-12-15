import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/services/youtube_search_service.dart';

void main() {
  group('ricerca video YouTube', () {
    test('parsa la risposta con titoli veri e canale', () {
      final results = YouTubeSearchService.parseSearchResponse({
        'items': [
          {
            'id': {'kind': 'youtube#video', 'videoId': 'dQw4w9WgXcQ'},
            'snippet': {
              'title': 'Rick Astley - Never Gonna Give You Up',
              'channelTitle': 'Rick Astley',
              'thumbnails': {
                'default': {'url': 'https://i.ytimg.com/vi/x/default.jpg'},
                'medium': {'url': 'https://i.ytimg.com/vi/x/mqdefault.jpg'},
              },
            },
          },
          {
            'id': {'kind': 'youtube#video', 'videoId': 'abcDEF123_-'},
            'snippet': {
              'title': 'Rock &amp; Roll &#39;live&#39;',
              'channelTitle': 'Canale &amp; Co',
            },
          },
        ],
      });
      expect(results.length, 2);
      expect(results.first.videoId, 'dQw4w9WgXcQ');
      expect(results.first.title, 'Rick Astley - Never Gonna Give You Up');
      expect(results.first.channelTitle, 'Rick Astley');
      expect(results.first.thumbnailUrl,
          'https://i.ytimg.com/vi/x/mqdefault.jpg');
      expect(results.first.url,
          'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
      // Entità HTML nei titoli tornano testo normale; senza
      // thumbnail si usa quella standard del video.
      expect(results[1].title, "Rock & Roll 'live'");
      expect(results[1].channelTitle, 'Canale & Co');
      expect(results[1].thumbnailUrl,
          'https://img.youtube.com/vi/abcDEF123_-/hqdefault.jpg');
    });

    test('salta voci rotte e risposte vuote', () {
      expect(YouTubeSearchService.parseSearchResponse(null), isEmpty);
      expect(YouTubeSearchService.parseSearchResponse({}), isEmpty);
      expect(
        YouTubeSearchService.parseSearchResponse({
          'items': [
            {'id': {'kind': 'youtube#channel', 'channelId': 'UC123'}},
            {
              'id': {'videoId': 'corto'},
              'snippet': {'title': 'Id non valido'},
            },
            'spazzatura',
            {
              'id': {'videoId': 'dQw4w9WgXcQ'},
            },
          ],
        }).length,
        1,
      );
    });

    test('indirizzo di ricerca: solo video incorporabili', () {
      final uri = YouTubeSearchService.buildSearchUri('  musica live  ');
      expect(uri.host, 'www.googleapis.com');
      expect(uri.path, '/youtube/v3/search');
      expect(uri.queryParameters['part'], 'snippet');
      expect(uri.queryParameters['type'], 'video');
      expect(uri.queryParameters['videoEmbeddable'], 'true');
      expect(uri.queryParameters['maxResults'], '15');
      expect(uri.queryParameters['q'], 'musica live');
      expect(uri.queryParameters.containsKey('key'), isTrue);
    });
  });
}
