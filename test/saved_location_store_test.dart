import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/services/saved_location_store.dart';

void main() {
  test('two exact independently saved points round-trip without centroids', () {
    const home = SavedLocation(
      governorate: 'بغداد', latitude: 33.315901, longitude: 44.385112,
    );
    const work = SavedLocation(
      governorate: 'بغداد', latitude: 33.321415, longitude: 44.419264,
    );
    final points = SavedLocations.fromJson({
      'home': home.toJson(), 'work': work.toJson(),
    });
    expect(points.home?.latitude, home.latitude);
    expect(points.work?.longitude, work.longitude);
    expect(points.home?.longitude, isNot(points.work?.longitude));
    expect(points.forSlot(1)?.latitude, home.latitude);
    expect(points.forSlot(2)?.latitude, work.latitude);
    final cleared = SavedLocations.fromJson({
      'home': null, 'work': work.toJson(),
    }, localOnly: true);
    expect(cleared.home, isNull);
    expect(cleared.work?.latitude, work.latitude);
    expect(cleared.localOnly, isTrue);
  });

  test('supports decimal coordinates, Arabic digits and explicit map pin URLs', () {
    expect(SavedLocation.parseCoordinates('33.123456, 44.123456'),
      (33.123456, 44.123456));
    expect(SavedLocation.parseCoordinates('٣٣٫١٢٣٤٥٦، ٤٤٫١٢٣٤٥٦'),
      (33.123456, 44.123456));
    expect(SavedLocation.parseCoordinates('https://www.google.com/maps/search/?api=1&query=33.123456%2C44.123456'),
      (33.123456, 44.123456));
    expect(SavedLocation.parseCoordinates('https://www.google.com/maps/place/test/@34.1,45.1,12z/data=!3d33.123456!4d44.123456'),
      (33.123456, 44.123456));
  });

  test('rejects short links, missing pins, invalid coordinates and non-finite points', () {
    for (final input in [
      'https://maps.app.goo.gl/example',
      'بغداد', '91, 44', '33,181', 'NaN,44', '33', '33,44,55',
    ]) {
      expect(SavedLocation.parseCoordinates(input), isNull, reason: input);
    }
    expect(SavedLocation.fromJson({'latitude': 33, 'longitude': 44}), isNull);
    expect(const SavedLocation(governorate:'بغداد', latitude: double.infinity, longitude:44).isValid, isFalse);
  });
}
