import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:provider/provider.dart';
import 'package:app_links/app_links.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../../l10n/app_localizations.dart';
import 'core/constants/app_constants.dart';
import 'core/providers/firebase_provider.dart';
import 'core/providers/language_provider.dart';
import 'core/providers/theme_provider.dart';
import 'core/services/enhanced_auth_service.dart';
import 'core/services/firebase_database_service.dart';
import 'core/services/product_service.dart';
import 'core/services/listing_links.dart';
import 'core/services/listing_link_router.dart';
import 'core/widgets/external_listing_page.dart';
import 'core/services/product_cleanup_service.dart';
import 'core/services/coin_service.dart';
import 'core/services/chat_presence_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/pages/simple_auth_page.dart';
import 'features/auth/presentation/pages/enhanced_auth_page.dart';
import 'features/chat/presentation/pages/chat_detail_page.dart';
import 'features/home/presentation/pages/home_page.dart';
import 'features/onboarding/presentation/pages/onboarding_page.dart';
import 'features/product/presentation/pages/product_upload_page.dart';
import 'features/admin/presentation/pages/admin_dashboard_page.dart';
import 'firebase_options.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  _showNotification(message);
}

void _showNotification(RemoteMessage message) async {
  final notification = message.notification;
  final title = notification?.title ?? message.data['title']?.toString();
  final body = notification?.body ?? message.data['body']?.toString();
  if (title == null && body == null) return;

  const AndroidNotificationDetails androidPlatformChannelSpecifics =
      AndroidNotificationDetails(
    'default_channel',
    'الإشعارات',
    channelDescription: 'إشعارات التطبيق العامة',
    importance: Importance.max,
    priority: Priority.high,
    showWhen: true,
    largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
  );
  const NotificationDetails platformChannelSpecifics =
      NotificationDetails(android: androidPlatformChannelSpecifics);
  await flutterLocalNotificationsPlugin.show(
    message.messageId.hashCode,
    title,
    body,
    platformChannelSpecifics,
  );
}

bool _shouldSuppressForegroundNotification(RemoteMessage message) {
  final type = (message.data['type'] ?? '').toString();
  final chatId = (message.data['chatId'] ?? '').toString();

  if (type == 'chat_message' &&
      chatId.isNotEmpty &&
      ChatPresenceService.activeChatId == chatId) {
    return true;
  }
  return false;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Local Notifications initialisieren
  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');
  const InitializationSettings initializationSettings =
      InitializationSettings(android: initializationSettingsAndroid);
  if (!kIsWeb) {
    await flutterLocalNotificationsPlugin.initialize(initializationSettings);
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  }

  runApp(const AppBootstrap());
}

class AppBootstrap extends StatefulWidget {
  const AppBootstrap({super.key});

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  late final Future<void> _initializationFuture;

  @override
  void initState() {
    super.initState();
    _initializationFuture = _initializeApp();
  }

  Future<void> _initializeApp() async {
    try {
      // Firebase ist bereits in main() initialisiert
      // Prefer local cached reads first, then sync updates from network.
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );

      if (!kIsWeb) {
        await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();

      // Foreground Notification Handler
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        if (_shouldSuppressForegroundNotification(message)) {
          return;
        }
          _showNotification(message);
        });
      }
    } catch (e) {
      debugPrint('Firebase Initialization Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initializationFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const MaterialApp(
            debugShowCheckedModeBanner: false,
            home: _StartupFullscreen(),
          );
        }

        return MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (context) => ThemeProvider()),
            ChangeNotifierProvider(create: (context) => LanguageProvider()),
            ChangeNotifierProvider(create: (context) => EnhancedAuthService()),
            ChangeNotifierProvider(
                create: (context) => FirebaseDatabaseService()),
            ChangeNotifierProvider(create: (context) => ProductService()),
            ChangeNotifierProvider(
                create: (context) => ProductCleanupService()),
            ChangeNotifierProvider(create: (context) => CoinService()),
            ChangeNotifierProxyProvider2<EnhancedAuthService,
                FirebaseDatabaseService, FirebaseProvider>(
              create: (context) => FirebaseProvider(
                authService: context.read<EnhancedAuthService>(),
                databaseService: context.read<FirebaseDatabaseService>(),
              ),
              update: (context, authService, databaseService, previous) =>
                  previous ??
                  FirebaseProvider(
                    authService: authService,
                    databaseService: databaseService,
                  ),
            ),
          ],
          child: const LoqtaApp(),
        );
      },
    );
  }
}

class _StartupFullscreen extends StatelessWidget {
  const _StartupFullscreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0B),
      body: SizedBox.expand(
        child: Image.asset(
          'assets/StartLOQTA.jpeg',
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<EnhancedAuthService>(
      builder: (context, authService, child) {
        // Keep user on a neutral loading screen while auth state updates.
        // Do not use SplashPage here because it auto-navigates to onboarding.
        if (authService.isLoading) {
          return const _StartupFullscreen();
        }

        // If user is authenticated, go to home
        if (authService.isAuthenticated) {
          print(
              '[AUTH] AuthWrapper: User authenticated - ${authService.appUser?.name ?? authService.user?.email}');
          return const HomePage();
        }

        // If user is not authenticated, go to simple auth
        print('[AUTH] AuthWrapper: No user - showing EnhancedAuthPage');
        return EnhancedAuthPage();
      },
    );
  }
}

class LoqtaApp extends StatefulWidget {
  const LoqtaApp({super.key});

  @override
  State<LoqtaApp> createState() => _LoqtaAppState();
}

class _LoqtaAppState extends State<LoqtaApp> {
  final appLinks = AppLinks();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final ListingLinkRouter _listingRouter = ListingLinkRouter(_navigatorKey);

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _listingRouter.start(
        initial: () async =>
            await appLinks.getLatestAppLink() ?? await appLinks.getInitialAppLink(),
        events: appLinks.uriLinkStream,
      );
      _initPushOpenHandlers();
    }
  }

  Future<void> _initPushOpenHandlers() async {
    FirebaseMessaging.onMessageOpenedApp.listen(_handlePushOpen);

    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      _handlePushOpen(initialMessage);
    }
  }

  Future<void> _handlePushOpen(RemoteMessage message) async {
    final type = (message.data['type'] ?? '').toString();

    // Expiring products notification → open Account tab (index 4)
    if (type == 'expiring_products') {
      HomePage.switchTab.value = 4;
      return;
    }

    final chatId = (message.data['chatId'] ?? '').toString();
    if (chatId.isEmpty) return;
    await _openChatFromNotification(chatId);
  }

  Future<void> _openChatFromNotification(String chatId) async {
    final nav = _navigatorKey.currentState;
    if (nav == null) return;

    final currentUser = FirebaseAuth.instance.currentUser;
    final currentUserId = currentUser?.uid ?? '';
    if (currentUserId.isEmpty) return;

    DocumentSnapshot<Map<String, dynamic>> chatDoc;
    try {
      chatDoc = await FirebaseFirestore.instance.collection('chats').doc(chatId)
          .get(const GetOptions(source: Source.server));
    } catch (_) {
      // Deleted, blocked, offline, or otherwise unavailable. Never navigate
      // using an unverified cached conversation after an account switch.
      return;
    }
    if (!chatDoc.exists || FirebaseAuth.instance.currentUser?.uid != currentUserId) return;

    final data = chatDoc.data() ?? <String, dynamic>{};
    final participantId1 = (data['participant_id_1'] ?? '').toString();
    final participantName1 =
        (data['participant_name_1'] ?? 'Unknown').toString();
    final participantAvatar1 = data['participant_avatar_1']?.toString();
    final participantId2 = (data['participant_id_2'] ?? '').toString();
    final participantName2 =
        (data['participant_name_2'] ?? 'Unknown').toString();
    final participantAvatar2 = data['participant_avatar_2']?.toString();

    if (participantId1.isEmpty || participantId2.isEmpty ||
        participantId1 == participantId2 ||
        (participantId1 != currentUserId && participantId2 != currentUserId)) return;
    final isFirst = participantId1 == currentUserId;
    final otherUserId = isFirst ? participantId2 : participantId1;
    final otherUserName = isFirst ? participantName2 : participantName1;
    final otherUserAvatar = isFirst ? participantAvatar2 : participantAvatar1;

    nav.push(
      MaterialPageRoute(
        builder: (_) => ChatDetailPage(
          chatId: chatId,
          otherUserId: otherUserId,
          otherUserName: otherUserName,
          otherUserAvatar: otherUserAvatar,
          currentUserId: currentUserId,
          currentUserName: currentUser?.displayName ?? 'User',
          currentUserAvatar: currentUser?.photoURL,
          productId: data['product_id']?.toString(),
          productTitle: data['product_title']?.toString(),
          productImageUrl: data['product_image_url']?.toString(),
          supportCategory: data['chat_type'] == 'support' ? data['support_category']?.toString() : null,
          supportSubject: data['chat_type'] == 'support' ? data['support_subject']?.toString() : null,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _listingRouter.dispose();
    super.dispose();
  }

  Widget _listingRoute(BuildContext context, String collection) {
    final id = ModalRoute.of(context)?.settings.arguments;
    final link = id is String ? ListingLink.fromCollection(collection, id) : null;
    if (link == null) return const UnavailableListingPage(invalidLink: true);
    return ExternalListingPage(link: link);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<ThemeProvider, LanguageProvider>(
      builder: (context, themeProvider, languageProvider, child) {
        return MaterialApp(
          navigatorKey: _navigatorKey,
          navigatorObservers: [_listingRouter],
          title: AppConstants.appName,
          theme: AppTheme.lightTheme(),
          darkTheme: AppTheme.darkTheme(),
          themeMode: themeProvider.themeMode,
          locale: languageProvider.locale,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('en', ''), // English
            Locale('ar', ''), // Arabic
          ],
          home: const AuthWrapper(),
          debugShowCheckedModeBanner: false,
          routes: {
            '/onboarding': (context) => const OnboardingPage(),
            '/auth': (context) => EnhancedAuthPage(),
            '/simple-auth': (context) => EnhancedAuthPage(),
            '/home': (context) => const HomePage(),
            '/product-upload': (context) => const ProductUploadPage(),
            '/product': (context) => _listingRoute(context, 'products'),
            '/service': (context) => _listingRoute(context, 'services'),
            '/admin-dashboard': (context) => const AdminDashboardPage(),
          },
        );
      },
    );
  }
}
