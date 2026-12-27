import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/utils/map_destination.dart';
import 'package:nba_markt/core/widgets/map_app_picker.dart';
import 'package:nba_markt/features/chat/models/chat_message.dart';
import 'package:nba_markt/features/chat/presentation/widgets/message_bubble.dart';

void main() {
  test('exact coordinates generate universal map links', () {
    final point = MapDestination.fromCoordinates(33.3152, 44.3661)!;
    expect(point.link(MapProvider.waze).host, 'waze.com');
    expect(point.link(MapProvider.waze).queryParameters,
        {'ll': '33.3152,44.3661', 'navigate': 'yes'});
    expect(point.link(MapProvider.google).queryParameters,
        {'api': '1', 'query': '33.3152,44.3661'});
    expect(
        point.link(MapProvider.apple).queryParameters['ll'], '33.3152,44.3661');
  });
  test(
      'legacy map messages resolve coordinates; unsafe or invalid text does not',
      () {
    for (final text in [
      '33.3152, 44.3661',
      'geo:33.3152,44.3661',
      'https://www.google.com/maps/search/?api=1&query=33.3152%2C44.3661',
      'https://maps.apple.com/?ll=33.3152,44.3661',
      'https://waze.com/ul?ll=33.3152,44.3661',
    ]) {
      expect(MapDestination.fromText(text)?.latitude, 33.3152);
    }
    for (final text in [
      'https://evil.example/google.com/maps?query=33.3152,44.3661',
      'https://waze.com.evil.example/ul?ll=33.3152,44.3661',
      '91,44',
      '33,181',
      'hello 33,44',
      'javascript:alert(1)',
    ]) {
      expect(MapDestination.fromText(text), isNull);
    }
    expect(MapDestination.fromCoordinates(double.nan, 44), isNull);
  });
  testWidgets('Waze choice hands off only on tap; Apple on iOS',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    Uri? opened;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () => showMapAppPicker(context,
                              MapDestination.fromCoordinates(33.3152, 44.3661)!,
                              launcher: (uri) async {
                            opened = uri;
                            return true;
                          }),
                      child: const Text('open')),
                ))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Google Maps'), findsOneWidget);
    expect(find.text('Apple Maps'), findsOneWidget);
    expect(opened, isNull);
    await tester.tap(find.text('Waze'));
    await tester.pumpAndSettle();
    expect(opened?.queryParameters['ll'], '33.3152,44.3661');
    expect(find.text('Waze'), findsNothing);
  });
  testWidgets('shared location message opens the real chooser', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MessageBubble(
      message: ChatMessage(
          id: 'test',
          chatId: 'demo',
          senderId: 'sender',
          senderName: 'Test',
          text: '33.3152,44.3661',
          timestamp: DateTime(2026),
          latitude: 33.3152,
          longitude: 44.3661,
          isLocation: true),
      isCurrentUser: true,
      showAvatar: false,
    ))));
    await tester.tap(find.text('Open in maps'));
    await tester.pumpAndSettle();
    expect(find.text('Waze'), findsOneWidget);
    expect(find.text('Google Maps'), findsOneWidget);
  });
  testWidgets('legacy Google map text opens the provider chooser', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MessageBubble(
      message: ChatMessage(
          id: 'm149',
          chatId: 'demo',
          senderId: 'sender',
          senderName: 'Test',
          text: 'https://www.google.com/maps/search/?api=1&query=33.3152,44.3661',
          timestamp: DateTime(2026)),
      isCurrentUser: true,
      showAvatar: false,
    ))));
    await tester.tap(find.text('Open location on map'));
    await tester.pumpAndSettle();
    expect(find.text('Waze'), findsOneWidget);
    expect(find.text('Google Maps'), findsOneWidget);
  });
  testWidgets('public listing offers approximate area only', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: PublicListingMapButton(
                latitude: 33.3152, longitude: 44.3661))));
    await tester.tap(find.byKey(const Key('public-listing-map')));
    await tester.pumpAndSettle();
    expect(
        find.text('Approximate location. Ask the seller for the exact point.'),
        findsOneWidget);
    expect(find.text('Waze'), findsOneWidget);
    expect(find.text('Apple Maps'), findsNothing);
  });
}
