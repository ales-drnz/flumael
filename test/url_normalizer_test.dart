import 'package:flumael/infrastructure/music_service_controller/utils/url_normalizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a bare address gets http and the port of its server type', () {
    expect(normalizeServerUrl('192.168.1.5'), 'http://192.168.1.5:8096');
    expect(
      normalizeServerUrl(' nas.lan/ ', type: 'plex'),
      'http://nas.lan:32400',
    );
    expect(normalizeServerUrl('http://nas.lan/jf'), 'http://nas.lan:8096/jf');
  });

  test('a domain on https keeps its own port', () {
    expect(
      normalizeServerUrl('https://music.example.com/'),
      'https://music.example.com',
    );
    expect(
      normalizeServerUrl('https://example.com/jellyfin'),
      'https://example.com/jellyfin',
    );
  });

  test('a port that was typed stays, the scheme\'s own included', () {
    expect(normalizeServerUrl('nas.lan:9000'), 'http://nas.lan:9000');
    expect(normalizeServerUrl('http://nas.lan:80'), 'http://nas.lan:80');
    expect(
      normalizeServerUrl('https://nas.lan:32400', type: 'plex'),
      'https://nas.lan:32400',
    );
    expect(normalizeServerUrl('http://[fe80::1]'), 'http://[fe80::1]:8096');
  });
}
