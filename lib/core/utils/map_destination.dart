/// Coordinates are passed only to the map provider explicitly selected by the user.
enum MapProvider { google, waze, apple }

class MapDestination {
  final double latitude;
  final double longitude;
  const MapDestination._(this.latitude, this.longitude);

  static MapDestination? fromCoordinates(double? lat, double? lng) {
    if (lat == null ||
        lng == null ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180) return null;
    return MapDestination._(lat, lng);
  }

  static MapDestination? fromText(String text) {
    final trimmed = text.trim();
    final pair = RegExp(r'^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$');
    MapDestination? parsePair(String? value) {
      final match = pair.firstMatch(value?.trim() ?? '');
      if (match == null) return null;
      return fromCoordinates(
          double.tryParse(match[1]!), double.tryParse(match[2]!));
    }

    final plain = parsePair(trimmed);
    if (plain != null) return plain;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    if (uri.scheme == 'geo') return parsePair(uri.path);
    if (!isTrustedMapLink(uri)) return null;
    final params = uri.queryParameters;
    return parsePair(params['query']) ??
        parsePair(params['q']) ??
        parsePair(params['ll']) ??
        parsePair(params['destination']) ??
        parsePair(params['daddr']);
  }

  static bool isTrustedMapLink(Uri uri) {
    if (uri.scheme != 'https' || uri.userInfo.isNotEmpty || uri.hasPort)
      return false;
    final host = uri.host.toLowerCase();
    return ((host == 'www.google.com' || host == 'google.com') &&
            (uri.path == '/maps' || uri.path.startsWith('/maps/'))) ||
        host == 'maps.google.com' ||
        host == 'maps.app.goo.gl' ||
        host == 'maps.apple.com' ||
        ((host == 'waze.com' || host == 'www.waze.com') && uri.path == '/ul');
  }

  Uri link(MapProvider provider) {
    final point = '$latitude,$longitude';
    return switch (provider) {
      MapProvider.google => Uri.https('www.google.com', '/maps/search/', {
          'api': '1',
          'query': point,
        }),
      MapProvider.waze => Uri.https('waze.com', '/ul', {
          'll': point,
          'navigate': 'yes',
        }),
      MapProvider.apple => Uri.https('maps.apple.com', '/', {
          'll': point,
          'q': point,
        }),
    };
  }
}
