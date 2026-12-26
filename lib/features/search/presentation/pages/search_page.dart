import 'package:flutter/material.dart';
import '../../../home/presentation/pages/discover_feed_page.dart';

class SearchPage extends StatelessWidget {
  const SearchPage({super.key, this.initialQuery = ''});
  final String initialQuery;
  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(appBar: AppBar(title: Text(isArabic ? 'بحث الإعلانات' : 'Search listings')),
      body: DiscoverFeedPage(searchOnly: true, initialQuery: initialQuery));
  }
}
