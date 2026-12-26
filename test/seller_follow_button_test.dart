import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/theme/app_theme.dart';
import 'package:nba_markt/features/account/presentation/widgets/seller_follow_button.dart';

Widget app(Widget button, {bool dark = false}) => MaterialApp(
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: Scaffold(body: Center(child: button)),
    );

void main() {
  testWidgets(
      'follow waits for server, confirms, then unfollows without duplicate writes',
      (tester) async {
    final stream = StreamController<bool>();
    addTearDown(stream.close);
    var pending = Completer<bool>();
    final sent = <bool>[];
    await tester.pumpWidget(app(SellerFollowButton(
      signedIn: true,
      watchFollowing: () => stream.stream,
      setFollowing: (value) {
        sent.add(value);
        return pending.future;
      },
    )));
    stream.add(false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Follow'));
    await tester.pump();
    await tester.tap(find.text('Follow'));
    await tester.pump();
    expect(sent, [true]);
    pending.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('Unfollow'), findsOneWidget);
    stream.add(true);
    await tester.pumpAndSettle();
    pending = Completer<bool>();
    await tester.tap(find.text('Unfollow'));
    await tester.pump();
    expect(sent, [true, false]);
    pending.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('Follow'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed request keeps the existing relation and displays error',
      (tester) async {
    await tester.pumpWidget(app(SellerFollowButton(
      signedIn: true,
      watchFollowing: () => Stream.value(true),
      setFollowing: (_) async => throw StateError('offline'),
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unfollow'));
    await tester.pumpAndSettle();
    expect(find.text('Unfollow'), findsOneWidget);
    expect(find.text('Could not update following. Try again.'), findsOneWidget);
  });

  testWidgets(
      'guest receives sign-in prompt and never accesses private relation',
      (tester) async {
    await tester.pumpWidget(app(SellerFollowButton(
      signedIn: false,
      watchFollowing: () => throw StateError('unexpected read'),
      setFollowing: (_) async => throw StateError('unexpected write'),
    )));
    await tester.tap(find.text('Follow'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to follow this seller'), findsOneWidget);
  });

  testWidgets('failed relation load offers retry without guessing follow state',
      (tester) async {
    var reads = 0;
    await tester.pumpWidget(app(SellerFollowButton(
      signedIn: true,
      watchFollowing: () => ++reads == 1
          ? Stream.error(StateError('offline'))
          : Stream.value(true),
      setFollowing: (_) async => throw StateError('unexpected write'),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(reads, 2);
    expect(find.text('Unfollow'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets(
        'uses current orange palette in ${dark ? 'dark' : 'light'} mode',
        (tester) async {
      await tester.pumpWidget(app(
          SellerFollowButton(
            signedIn: false,
            watchFollowing: () => const Stream.empty(),
            setFollowing: (_) async => false,
          ),
          dark: dark));
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(
          button.style?.backgroundColor?.resolve({}), const Color(0xFFF97316));
    });
  }
}
