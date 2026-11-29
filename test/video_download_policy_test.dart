import 'package:flutter_test/flutter_test.dart';
import 'package:arabic_dub_ai/services/video_download_policy.dart';

void main() {
  group('video download policy', () {
    test('accepts a direct HTTPS video URL without a file extension', () {
      expect(VideoDownloadPolicy.validateUri(Uri.parse('https://cdn.example.org/watch?id=7')), isNull);
    });

    test('rejects YouTube page links with an actionable message', () {
      expect(VideoDownloadPolicy.validateUri(Uri.parse('https://www.youtube.com/shorts/abc')),
          contains('رابط صفحة'));
    });

    test('rejects non-HTTPS sources', () {
      expect(VideoDownloadPolicy.validateUri(Uri.parse('http://cdn.example.org/movie.mp4')),
          contains('HTTPS'));
    });

    test('accepts any video MIME type without requiring MP4', () {
      expect(VideoDownloadPolicy.isVideoResponse('video/x-matroska', ''), isTrue);
      expect(VideoDownloadPolicy.extensionFor('video/x-matroska', ''), '.mkv');
    });

    test('requires a known extension for generic binary responses', () {
      expect(VideoDownloadPolicy.isVideoResponse('application/octet-stream', '.mov'), isTrue);
      expect(VideoDownloadPolicy.isVideoResponse('application/octet-stream', '.zip'), isFalse);
    });
  });
}
