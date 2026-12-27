import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/map_destination.dart';
import '../utils/public_listing_location.dart';

typedef MapLinkLauncher = Future<bool> Function(Uri uri);

Future<bool> _launchMap(Uri uri) => launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );

/// No provider is contacted until its tile is pressed. HTTPS links provide
/// a browser fallback where the corresponding mobile app is not installed.
Future<void> showMapAppPicker(
  BuildContext context,
  MapDestination destination, {
  bool approximate = false,
  MapLinkLauncher launcher = _launchMap,
}) async {
  final ar = Localizations.localeOf(context).languageCode == 'ar';
  final apple = defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(ar ? 'افتح الموقع باستخدام' : 'Open location with',
                  style: Theme.of(sheetContext).textTheme.titleLarge),
              if (approximate)
                Text(ar
                    ? 'الموقع تقريبي، اتفق مع البائع على الموقع الدقيق.'
                    : 'Approximate location. Ask the seller for the exact point.'),
              for (final (provider, label, icon) in [
                (MapProvider.google, 'Google Maps', Icons.map_outlined),
                (MapProvider.waze, 'Waze', Icons.directions_car_outlined),
                if (apple)
                  (MapProvider.apple, 'Apple Maps', Icons.explore_outlined),
              ])
                ListTile(
                  key: ValueKey('map-provider-${provider.name}'),
                  leading: Icon(icon),
                  title: Text(label),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () async {
                    // Launch synchronously from the tap to allow browser popups.
                    bool opened = false;
                    try {
                      opened = await launcher(destination.link(provider));
                    } catch (_) {}
                    if (!sheetContext.mounted) return;
                    if (opened) {
                      Navigator.pop(sheetContext);
                    } else {
                      ScaffoldMessenger.of(sheetContext).showSnackBar(SnackBar(
                        content: Text(ar
                            ? 'تعذر فتح الخريطة. جرّب تطبيقاً آخر.'
                            : 'Could not open the map. Try another app.'),
                      ));
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Public listings may contain historical precise coordinates. Never send
/// those to an external map provider; display the existing approximate grid.
class PublicListingMapButton extends StatelessWidget {
  final double? latitude;
  final double? longitude;
  const PublicListingMapButton({super.key, this.latitude, this.longitude});

  @override
  Widget build(BuildContext context) {
    if (latitude == 0 && longitude == 0) return const SizedBox.shrink();
    final destination = MapDestination.fromCoordinates(
      approximatePublicCoordinate(latitude, latitude: true),
      approximatePublicCoordinate(longitude, latitude: false),
    );
    if (destination == null) return const SizedBox.shrink();
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    return TextButton.icon(
      key: const Key('public-listing-map'),
      onPressed: () =>
          showMapAppPicker(context, destination, approximate: true),
      icon: const Icon(Icons.map_outlined),
      label: Text(ar
          ? 'عرض المنطقة التقريبية على الخريطة'
          : 'View approximate area on map'),
    );
  }
}
