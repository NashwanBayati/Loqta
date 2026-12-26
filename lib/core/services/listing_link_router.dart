import 'dart:async';

import 'package:flutter/material.dart';

import 'listing_links.dart';

/// One navigation path for cold starts and live app_links events. It keeps
/// the existing root/auth route, does not navigate until the navigator is
/// attached, and does not push a second copy of the current listing when the
/// platform delivers the initial URI twice.
class ListingLinkRouter extends NavigatorObserver {
  ListingLinkRouter(this.navigatorKey);

  final GlobalKey<NavigatorState> navigatorKey;
  StreamSubscription<Uri>? _subscription;
  Route<dynamic>? _top;
  ListingLink? _pending;
  DateTime? _lastNavigation;
  bool _scheduled = false, _disposed = false, _streamReceived = false;

  void start({
    required Future<Uri?> Function() initial,
    required Stream<Uri> events,
  }) {
    _subscription = events.listen((uri) {
      final link = ListingLink.parse(uri);
      if (link == null) return;
      _streamReceived = true;
      _accept(link);
    }, onError: (Object _) {
      debugPrint('External listing link stream unavailable');
    });
    unawaited(_readInitial(initial));
  }

  Future<void> _readInitial(Future<Uri?> Function() initial) async {
    try {
      final uri = await initial();
      if (_disposed || _streamReceived || uri == null) return;
      final link = ListingLink.parse(uri);
      if (link != null) _accept(link);
    } catch (_) {
      debugPrint('Initial listing link unavailable');
    }
  }

  void _accept(ListingLink link) {
    if (_disposed) return;
    _pending = link;
    _schedule();
  }

  void _schedule() {
    if (_disposed || _scheduled || _pending == null) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (_disposed) return;
      final navigator = navigatorKey.currentState;
      if (navigator == null) {
        // didPush/didChangeTop will retry when the app navigator appears.
        return;
      }
      final link = _pending;
      _pending = null;
      if (link == null) return;
      final same = _top?.settings.name == link.routeName &&
          _top?.settings.arguments == link.id;
      final now = DateTime.now();
      if (same &&
          _lastNavigation != null &&
          now.difference(_lastNavigation!) < const Duration(seconds: 2)) {
        // app_links may deliver both the initial intent and stream event.
        return;
      }
      _lastNavigation = now;
      if (same) {
        // A later explicit tap re-checks availability rather than displaying
        // a stale copy; preserve the home/auth route beneath the listing.
        navigator.pushReplacementNamed(link.routeName, arguments: link.id);
      } else {
        navigator.pushNamed(link.routeName, arguments: link.id);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    _top = topRoute;
    _schedule();
  }

  void dispose() {
    _disposed = true;
    _pending = null;
    unawaited(_subscription?.cancel());
  }
}
