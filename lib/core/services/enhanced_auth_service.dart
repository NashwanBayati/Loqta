import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'dart:math';
import 'dart:async';
import 'package:crypto/crypto.dart';

import '../models/user.dart';

import 'auth_service_base.dart';

class EnhancedAuthService extends ChangeNotifier implements AuthServiceBase {
  /// Gast-Login mit Name wie "Gast lq12345" und Speicherung in Firestore
  Future<String> signInAsCustomGuest() async {
    _setLoading(true);
    _errorMessage = null;
    try {
      // Generiere Gastname
      final random = Random();
      final guestId = 'lq${10000 + random.nextInt(90000)}';
      final guestName = 'زائر $guestId';

      // Firebase anonymous sign-in (für Messaging/Storage)
      UserCredential? credential;
      try {
        credential = await _auth.signInAnonymously();
      } catch (e) {
        // Fallback: kein Firebase, nur lokal
      }

      // AppUser anlegen
      final appUser = AppUser(
        userId: credential?.user?.uid ?? guestId,
        name: guestName,
        authProvider: 'guest',
        createdAt: DateTime.now(),
      );
      _appUser = appUser;
      _firebaseUser = credential?.user;
      _isGuestSession = true;
      notifyListeners();

      // In Firestore speichern (damit Gastname später änderbar ist)
      try {
        await _firestore
            .collection('users')
            .doc(appUser.userId)
            .set(appUser.toFirestore(), SetOptions(merge: true));
      } catch (e) {
        // Ignorieren, falls offline
      }

      _setLoading(false);
      return guestName;
    } catch (e) {
      _setLoading(false);
      _errorMessage = 'Fehler bei Gast-Anmeldung: $e';
      return 'Guest';
    }
  }

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email'],
    // Web OAuth client (type 3) so Android returns an idToken for Firebase.
    serverClientId: '1048552497990-1h2dse455vhm8sqnjbe6geddrb4iee0b.apps.googleusercontent.com',
  );
  final FacebookAuth _facebookAuth = FacebookAuth.instance;

  User? _firebaseUser;
  AppUser? _appUser;
  bool _isGuestSession = false;
  bool _isLoading = false;
  String? _errorMessage;
  StreamSubscription<String>? _fcmTokenRefreshSubscription;

  // Getters
  @override
  User? get user => _firebaseUser; // alias for interface
  AppUser? get appUser => _appUser;
  @override
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  @override
  bool get isAuthenticated =>
      (_firebaseUser != null && _appUser != null) ||
      (_isGuestSession && _appUser != null);
  bool get isGuest {
    final hasGuestId = (_appUser?.userId.startsWith('guest_') ?? false) ||
        _appUser?.userId == 'guest_user';
    final hasGuestProvider = _appUser?.authProvider == 'guest';
    final isAnonymousFirebase = _firebaseUser?.isAnonymous ?? false;

    return _isGuestSession ||
        hasGuestId ||
        hasGuestProvider ||
        isAnonymousFirebase;
  }

  EnhancedAuthService() {
    // Disable reCAPTCHA for native apps to avoid CONFIGURATION_NOT_FOUND errors
    _auth.setSettings(
      appVerificationDisabledForTesting: true,
    );

    _auth.authStateChanges().listen((User? user) {
      _firebaseUser = user;
      if (user != null) {
        _isGuestSession = false;
        _loadAppUser(user.uid);
      } else if (_appUser == null) {
        _fcmTokenRefreshSubscription?.cancel();
        _fcmTokenRefreshSubscription = null;
        // Only load mock guest user if no local user is already set
        // This prevents overwriting locally-created users
        _loadGuestUserWithLocalData();
      }
      notifyListeners();
    });
  }

  Future<void> _loadGuestUserWithLocalData() async {
    final guest = _createMockGuestUser();
    _appUser = await _loadHomeDataFromLocal(guest);
    notifyListeners();
  }

  /// Create mock guest user with test addresses
  AppUser _createMockGuestUser() {
    return AppUser(
      userId: 'guest_user',
      name: 'زائر',
      authProvider: 'guest',
      createdAt: DateTime.now(),
      homeGovernorate1: 'بغداد',
      homeArea1: null,
      homeAddress1Lat: 33.3152,
      homeAddress1Lng: 44.3661,
      homeGovernorate2: 'بغداد',
      homeArea2: null,
      homeAddress2Lat: 33.3806,
      homeAddress2Lng: 44.3403,
    );
  }

  /// Load AppUser from Firestore
  Future<void> _loadAppUser(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (doc.exists) {
        _appUser = AppUser.fromFirestore(doc);
        await _saveHomeDataToLocal(_appUser!);
      } else if (_firebaseUser != null) {
        final baseUser = AppUser(
          userId: userId,
          name: _firebaseUser?.displayName,
          email: _firebaseUser?.email,
          phoneNumber: _firebaseUser?.phoneNumber,
          authProvider: 'email',
          createdAt: DateTime.now(),
        );
        _appUser = await _loadHomeDataFromLocal(baseUser);
      }

      // FCM-Token holen und speichern
      try {
        await _syncFcmToken(userId);
        _listenForFcmTokenRefresh(userId);
      } catch (e) {
        debugPrint('FCM token error: $e');
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Error loading app user: $e');
      if (_firebaseUser != null) {
        final baseUser = AppUser(
          userId: userId,
          name: _firebaseUser?.displayName,
          email: _firebaseUser?.email,
          phoneNumber: _firebaseUser?.phoneNumber,
          authProvider: 'email',
          createdAt: DateTime.now(),
        );
        _appUser = await _loadHomeDataFromLocal(baseUser);
        notifyListeners();
      }
    }
  }

  /// Save or update user in Firestore
  Future<void> _saveUserToFirestore(AppUser user) async {
    try {
      print(
          '[AUTH] _saveUserToFirestore: Setting _appUser to ${user.name} (${user.userId})');
      _appUser = user; // Set immediately so isAuthenticated works
      notifyListeners();

      // Try to save to Firestore but don't fail auth if network is down
      await _firestore
          .collection('users')
          .doc(user.userId)
          .set(user.toFirestore(), SetOptions(merge: true));
      print('[AUTH] Successfully saved to Firestore');
    } catch (e) {
      debugPrint('Firestore save error: $e');
      // User is authenticated locally even if Firestore fails
      // This allows offline-first functionality
    }
  }

  Future<void> _saveAuthenticatedUserToFirestore(AppUser user) async {
    try {
      final doc = await _firestore.collection('users').doc(user.userId).get();
      if (!doc.exists) {
        await _saveUserToFirestore(user);
        return;
      }

      final existingUser = AppUser.fromFirestore(doc);
      final mergedUser = existingUser.copyWith(
        name: user.name ?? existingUser.name,
        email: user.email ?? existingUser.email,
        phoneNumber: user.phoneNumber ?? existingUser.phoneNumber,
        authProvider: user.authProvider,
        profileImageUrl: user.profileImageUrl ?? existingUser.profileImageUrl,
        updatedAt: DateTime.now(),
      );

      await _saveUserToFirestore(mergedUser);
    } catch (e) {
      debugPrint('Authenticated Firestore save error: $e');
      await _saveUserToFirestore(user);
    }
  }

  /// Update user profile (public method)
  Future<void> updateUserProfile(AppUser user) async {
    _appUser = user;
    await _saveHomeDataToLocal(user);
    notifyListeners();
    await _saveUserToFirestore(user);
  }

  Future<void> _saveHomeDataToLocal(AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    final keyPrefix = 'home_${user.userId}_';

    await prefs.setString(
        '${keyPrefix}governorate1', user.homeGovernorate1 ?? '');
    await prefs.setString(
        '${keyPrefix}governorate2', user.homeGovernorate2 ?? '');

    if (user.homeAddress1Lat != null) {
      await prefs.setDouble('${keyPrefix}lat1', user.homeAddress1Lat!);
    } else {
      await prefs.remove('${keyPrefix}lat1');
    }
    if (user.homeAddress1Lng != null) {
      await prefs.setDouble('${keyPrefix}lng1', user.homeAddress1Lng!);
    } else {
      await prefs.remove('${keyPrefix}lng1');
    }
    if (user.homeAddress2Lat != null) {
      await prefs.setDouble('${keyPrefix}lat2', user.homeAddress2Lat!);
    } else {
      await prefs.remove('${keyPrefix}lat2');
    }
    if (user.homeAddress2Lng != null) {
      await prefs.setDouble('${keyPrefix}lng2', user.homeAddress2Lng!);
    } else {
      await prefs.remove('${keyPrefix}lng2');
    }
  }

  Future<AppUser> _loadHomeDataFromLocal(AppUser baseUser) async {
    final prefs = await SharedPreferences.getInstance();
    final keyPrefix = 'home_${baseUser.userId}_';

    final governorate1 = prefs.getString('${keyPrefix}governorate1');
    final governorate2 = prefs.getString('${keyPrefix}governorate2');

    return baseUser.copyWith(
      homeGovernorate1: (governorate1 == null || governorate1.isEmpty)
          ? baseUser.homeGovernorate1
          : governorate1,
      homeGovernorate2: (governorate2 == null || governorate2.isEmpty)
          ? baseUser.homeGovernorate2
          : governorate2,
      homeAddress1Lat:
          prefs.getDouble('${keyPrefix}lat1') ?? baseUser.homeAddress1Lat,
      homeAddress1Lng:
          prefs.getDouble('${keyPrefix}lng1') ?? baseUser.homeAddress1Lng,
      homeAddress2Lat:
          prefs.getDouble('${keyPrefix}lat2') ?? baseUser.homeAddress2Lat,
      homeAddress2Lng:
          prefs.getDouble('${keyPrefix}lng2') ?? baseUser.homeAddress2Lng,
    );
  }

  /// 1. Email & Password Sign Up
  @override
  Future<UserCredential?> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) async {
    // wrapper around internal signUpWithEmail for compatibility
    final credential = await signUpWithEmail(
      email: email,
      password: password,
      displayName: displayName ?? '',
    );
    return credential;
  }

  /// original implementation preserved for internal calls
  Future<UserCredential?> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      // Validate inputs
      if (email.isEmpty || password.isEmpty || displayName.isEmpty) {
        throw Exception('جميع الحقول مطلوبة');
      }
      if (password.length < 6) {
        throw Exception('كلمة المرور يجب أن تكون 6 أحرف على الأقل');
      }

      // Create Firebase user
      final UserCredential credential = await _auth
          .createUserWithEmailAndPassword(email: email, password: password);

      // Update display name
      await credential.user?.updateDisplayName(displayName);

      // Create AppUser and save to Firestore
      final appUser = AppUser(
        userId: credential.user!.uid,
        name: displayName,
        email: email,
        authProvider: 'email',
        createdAt: DateTime.now(),
      );

      await _saveUserToFirestore(appUser);

      // Return the created credential for callers
      return credential;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _handleAuthException(e);
    } catch (e) {
      _errorMessage = 'خطأ غير متوقع: $e';
    } finally {
      _setLoading(false);
    }
    return null;
  }

  /// 2. Email & Password Sign In
  @override
  Future<UserCredential?> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    return await signInWithEmail(email: email, password: password);
  }

  Future<UserCredential?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      if (email.isEmpty || password.isEmpty) {
        throw Exception('البريد الإلكتروني وكلمة المرور مطلوبان');
      }

      final UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (credential.user != null) {
        final appUser = AppUser(
          userId: credential.user!.uid,
          name: credential.user!.displayName,
          email: credential.user!.email,
          phoneNumber: credential.user!.phoneNumber,
          authProvider: 'email',
          createdAt: DateTime.now(),
        );
        await _saveAuthenticatedUserToFirestore(appUser);
      }

      return credential;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _handleAuthException(e);
    } catch (e) {
      _errorMessage = 'خطأ غير متوقع: $e';
    } finally {
      _setLoading(false);
    }
    return null;
  }

  Future<UserCredential?> signInWithEmailOrPhone({
    required String identifier,
    required String password,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      if (identifier.trim().isEmpty || password.isEmpty) {
        throw Exception('البريد الإلكتروني أو رقم الهاتف وكلمة المرور مطلوبة');
      }

      String loginEmail = identifier.trim();

      if (!_isEmail(loginEmail)) {
        final String? resolvedEmail = await _resolveEmailFromPhone(loginEmail);
        if (resolvedEmail == null) {
          throw Exception(
              'لا يوجد حساب مرتبط بهذا الرقم أو الحساب غير مربوط ببريد إلكتروني');
        }
        loginEmail = resolvedEmail;
      }

      final UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: loginEmail,
        password: password,
      );
      return credential;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _handleAuthException(e);
    } catch (e) {
      final message = e.toString();
      _errorMessage = message.startsWith('Exception: ')
          ? message.replaceFirst('Exception: ', '')
          : message;
    } finally {
      _setLoading(false);
    }

    return null;
  }

  bool _isEmail(String value) {
    return value.contains('@');
  }

  String _normalizePhone(String raw) {
    final cleaned = raw
        .replaceAll(' ', '')
        .replaceAll('-', '')
        .replaceAll('(', '')
        .replaceAll(')', '');

    if (cleaned.startsWith('00')) {
      return '+${cleaned.substring(2)}';
    }

    return cleaned;
  }

  Future<String?> _resolveEmailFromPhone(String phoneInput) async {
    final normalized = _normalizePhone(phoneInput);
    final candidates = <String>{normalized};

    if (!normalized.startsWith('+')) {
      candidates.add('+$normalized');
    }

    if (normalized.startsWith('0')) {
      candidates.add('+964${normalized.substring(1)}');
    }

    for (final phone in candidates) {
      final snapshot = await _firestore
          .collection('users')
          .where('phoneNumber', isEqualTo: phone)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final data = snapshot.docs.first.data();
        final email = (data['email'] as String?)?.trim();
        if (email != null && email.isNotEmpty) {
          return email;
        }
      }
    }

    return null;
  }

  /// 3. Google Sign-In
  Future<void> signInWithGoogle() async {
    _setLoading(true);
    _errorMessage = null;

    try {
      if (kIsWeb) {
        // Firebase popup avoids needing a separate Google Web Client ID /
        // Facebook JS SDK setup in web/index.html.
        final provider = GoogleAuthProvider()
          ..addScope('email')
          ..addScope('profile')
          ..setCustomParameters({'prompt': 'select_account'});
        final userCredential = await _auth.signInWithPopup(provider);
        final appUser = AppUser(
          userId: userCredential.user!.uid,
          name: userCredential.user!.displayName,
          email: userCredential.user!.email,
          phoneNumber: userCredential.user!.phoneNumber,
          profileImageUrl: userCredential.user!.photoURL,
          authProvider: 'google',
          createdAt:
              userCredential.user!.metadata.creationTime ?? DateTime.now(),
        );
        await _saveAuthenticatedUserToFirestore(appUser);
        return;
      }

      try {
        await _googleSignIn.signOut();
      } catch (_) {}

      // Trigger Google authentication
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        _errorMessage = 'تم إلغاء عملية تسجيل الدخول';
        _setLoading(false);
        return;
      }

      // Get Google authentication
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      // Create Firebase credential
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Sign in with Firebase
      final UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );

      // Create or update AppUser
      final appUser = AppUser(
        userId: userCredential.user!.uid,
        name: userCredential.user!.displayName,
        email: userCredential.user!.email,
        phoneNumber: userCredential.user!.phoneNumber,
        profileImageUrl: userCredential.user!.photoURL,
        authProvider: 'google',
        createdAt: userCredential.user!.metadata.creationTime ?? DateTime.now(),
      );

      await _saveAuthenticatedUserToFirestore(appUser);
    } on FirebaseAuthException catch (e) {
      _errorMessage =
          '${_handleAuthException(e)} (${e.code})';
    } catch (e) {
      final rawMessage = e.toString();
      debugPrint('Google sign-in failed: $rawMessage');

      if (rawMessage.contains('ApiException: 10') ||
          rawMessage.contains('DEVELOPER_ERROR')) {
        _errorMessage =
            'فشل تسجيل الدخول عبر Google: إعدادات Firebase أو SHA-1/SHA-256 لتطبيق Android غير مكتملة.';
      } else if (rawMessage.contains('network_error') ||
          rawMessage.contains('Network error')) {
        _errorMessage =
            'فشل تسجيل الدخول عبر Google: تحقق من اتصال الإنترنت على الجهاز أو المحاكي.';
      } else if (rawMessage.startsWith('Exception: ')) {
        _errorMessage = rawMessage.replaceFirst('Exception: ', '');
      } else {
        _errorMessage = 'فشل تسجيل الدخول عبر Google: $rawMessage';
      }
    } finally {
      _setLoading(false);
    }
  }

  /// 4. Facebook Sign-In
  Future<void> signInWithFacebook() async {
    _setLoading(true);
    _errorMessage = null;

    try {
      if (kIsWeb) {
        final provider = FacebookAuthProvider()..addScope('public_profile');
        final userCredential = await _auth.signInWithPopup(provider);
        final appUser = AppUser(
          userId: userCredential.user!.uid,
          name: userCredential.user!.displayName,
          email: userCredential.user!.email,
          phoneNumber: userCredential.user!.phoneNumber,
          profileImageUrl: userCredential.user!.photoURL,
          authProvider: 'facebook',
          createdAt:
              userCredential.user!.metadata.creationTime ?? DateTime.now(),
        );
        await _saveAuthenticatedUserToFirestore(appUser);
        return;
      }

      // Trigger Facebook authentication
      // Note: Only 'public_profile' permission is requested since 'email' requires app review in development mode
      // Email will be retrieved from Firebase user data instead
      final LoginResult result = await _facebookAuth.login(
        permissions: const ['public_profile'],
        loginBehavior:
            LoginBehavior.nativeWithFallback, // Immer native bevorzugen
      );

      debugPrint(
          '[AUTH][Facebook] status=${result.status} message=${result.message}');

      if (result.status == LoginStatus.cancelled) {
        _errorMessage = 'تم إلغاء عملية تسجيل الدخول';
        _setLoading(false);
        return;
      }

      if (result.status == LoginStatus.failed) {
        final reason = (result.message != null && result.message!.isNotEmpty)
            ? result.message!
            : 'تحقق من إعدادات Facebook App (Key Hash / Package Name / Test Users)';
        debugPrint(
            '[AUTH][Facebook][FAILED] status=${result.status} message=${result.message}');
        _errorMessage = 'فشل تسجيل الدخول عبر Facebook: $reason';
        _setLoading(false);
        return;
      }

      // Create Firebase credential
      final String? fbToken = result.accessToken?.token;
      if (fbToken == null) {
        _errorMessage = 'فشل الحصول على رمز Facebook';
        _setLoading(false);
        return;
      }
      final AuthCredential credential = FacebookAuthProvider.credential(
        fbToken,
      );

      // Sign in with Firebase
      final UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );

      // Get Facebook user data (email not included since we only request public_profile)
      final userData = await _facebookAuth.getUserData(
        fields: "name,picture.width(400)",
      );

      final Map<String, dynamic>? pictureMap =
          userData['picture'] as Map<String, dynamic>?;
      final Map<String, dynamic>? pictureData =
          pictureMap?['data'] as Map<String, dynamic>?;
      final String? pictureUrl =
          (pictureData?['url'] as String?) ?? userCredential.user?.photoURL;

      // Create or update AppUser
      // Email and phone come from Firebase since we don't request email permission from Facebook
      final appUser = AppUser(
        userId: userCredential.user!.uid,
        name: userData['name'] ?? userCredential.user?.displayName,
        email: userCredential.user?.email, // Get email from Firebase
        phoneNumber: userCredential.user?.phoneNumber,
        profileImageUrl: pictureUrl,
        authProvider: 'facebook',
        createdAt: userCredential.user!.metadata.creationTime ?? DateTime.now(),
      );

      await _saveAuthenticatedUserToFirestore(appUser);
    } on FirebaseAuthException catch (e) {
      debugPrint(
          '[AUTH][Facebook][FirebaseAuthException] code=${e.code} message=${e.message}');
      _errorMessage = '${_handleAuthException(e)} (${e.code})';
    } catch (e, stack) {
      debugPrint('[AUTH][Facebook][Exception] $e\n$stack');
      _errorMessage = 'خطأ في تسجيل الدخول عبر Facebook: $e';
    } finally {
      _setLoading(false);
    }
  }

  /// 5. Phone Number OTP Authentication
  Future<void> signUpWithPhone({
    required String phoneNumber,
    required Function(String) codeSentCallback,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      if (phoneNumber.isEmpty) {
        throw Exception('رقم الهاتف مطلوب');
      }

      // Ensure phone number starts with +
      String formattedPhone = phoneNumber;
      if (!phoneNumber.startsWith('+')) {
        formattedPhone = '+$phoneNumber';
      }

      // Send OTP
      await _auth.verifyPhoneNumber(
        phoneNumber: formattedPhone,
        verificationCompleted: (PhoneAuthCredential credential) async {
          // Auto-sign-in (if available)
          await _auth.signInWithCredential(credential);
        },
        verificationFailed: (FirebaseAuthException e) {
          _errorMessage = 'خطأ في التحقق: ${e.message}';
          notifyListeners();
        },
        codeSent: (String verificationId, int? resendToken) {
          codeSentCallback(verificationId);
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          // Timeout
        },
      );
    } catch (e) {
      _errorMessage = 'خطأ في إرسال رمز التحقق';
    } finally {
      _setLoading(false);
    }
  }

  /// Verify OTP and create user account
  Future<void> verifyPhoneOTP({
    required String verificationId,
    required String otp,
    required String displayName,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      if (otp.isEmpty) {
        throw Exception('رمز التحقق مطلوب');
      }

      // Create credential
      final PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: otp,
      );

      // Sign in with credential
      final UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );

      // Create AppUser
      final appUser = AppUser(
        userId: userCredential.user!.uid,
        name: displayName,
        phoneNumber: userCredential.user!.phoneNumber,
        authProvider: 'phone',
        createdAt: DateTime.now(),
      );

      await _saveAuthenticatedUserToFirestore(appUser);
    } on FirebaseAuthException catch (e) {
      _errorMessage = _handleAuthException(e);
    } catch (e) {
      _errorMessage = 'خطأ في التحقق من الرمز';
    } finally {
      _setLoading(false);
    }
  }

  /// Sign Out
  @override
  Future<void> signOut() async {
    _setLoading(true);
    _errorMessage = null;

    try {
      try {
        await _auth.signOut();
      } catch (e) {
        debugPrint('Firebase signOut warning: $e');
      }

      try {
        await _googleSignIn.signOut();
      } catch (e) {
        debugPrint('Google signOut warning: $e');
      }

      try {
        await _facebookAuth.logOut();
      } catch (e) {
        debugPrint('Facebook signOut warning: $e');
      }
    } catch (e) {
      _errorMessage = 'خطأ في تسجيل الخروج';
    } finally {
      await _fcmTokenRefreshSubscription?.cancel();
      _fcmTokenRefreshSubscription = null;
      _firebaseUser = null;
      _appUser = null;
      _isGuestSession = false;
      _setLoading(false);
      notifyListeners();
    }
  }

  /// Guest / Anonymous sign-in (local only, no Firebase Auth)
  @override
  Future<UserCredential?> signInAnonymously() async {
    _setLoading(true);
    _errorMessage = null;

    try {
      // Generate random guest credentials (local only)
      final random = Random();
      final randomId = random.nextInt(999999).toString().padLeft(6, '0');
      final guestName = 'زائر_$randomId';
      final guestId = 'guest_local_$randomId';

      // Create local AppUser directly (no Firebase Auth upload)
      final appUser = AppUser(
        userId: guestId,
        name: guestName,
        authProvider: 'guest',
        createdAt: DateTime.now(),
        homeGovernorate1: 'بغداد',
        homeAddress1Lat: 33.3152,
        homeAddress1Lng: 44.3661,
        homeGovernorate2: 'بغداد',
        homeAddress2Lat: 33.3806,
        homeAddress2Lng: 44.3403,
      );

      // Set local state immediately
      _appUser = appUser;
      _firebaseUser = null; // Keep null for guests
      _isGuestSession = true;
      notifyListeners();

      // Guests are local-only: Firestore rules require Firebase Auth,
      // so writing a guest profile only produces permission errors.

      // Return a dummy UserCredential-like response
      // Wait to ensure state propagation
      await Future.delayed(const Duration(milliseconds: 100));

      // Return non-null to indicate success (we create a fake credential response)
      return null; // We return null but _appUser is set, so isAuthenticated is true
    } catch (e) {
      _errorMessage = 'خطأ في الدخول كزائر: $e';
    } finally {
      _setLoading(false);
    }

    return null;
  }

  /// Reset Password
  @override
  Future<void> resetPassword(String email) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      if (email.isEmpty) {
        throw Exception('البريد الإلكتروني مطلوب');
      }

      await _auth.sendPasswordResetEmail(email: email);
      _errorMessage = null;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _handleAuthException(e);
    } catch (e) {
      _errorMessage = 'خطأ في إرسال بريد إعادة تعيين كلمة المرور';
    } finally {
      _setLoading(false);
    }
  }

  /// Handle Firebase Auth Exceptions (Arabic messages)
  String _handleAuthException(FirebaseAuthException e) {
    final msg = e.message ?? '';
    if (msg.contains('CONFIGURATION_NOT_FOUND')) {
      return 'إعداد Firebase Auth غير مكتمل لهذا التطبيق (Android SHA-1/SHA-256 أو إعدادات المشروع).';
    }

    switch (e.code) {
      case 'weak-password':
        return 'كلمة المرور ضعيفة جداً';
      case 'email-already-in-use':
        return 'هذا البريد الإلكتروني مسجل بالفعل';
      case 'user-not-found':
        return 'المستخدم غير موجود';
      case 'wrong-password':
        return 'كلمة المرور غير صحيحة';
      case 'invalid-email':
        return 'البريد الإلكتروني غير صحيح';
      case 'user-disabled':
        return 'حسابك معطل';
      case 'too-many-requests':
        return 'محاولات كثيرة جداً - حاول لاحقاً';
      case 'invalid-phone-number':
        return 'رقم الهاتف غير صحيح';
      case 'operation-not-allowed':
        return 'هذه الطريقة غير مفعلة';
      case 'network-request-failed':
        return 'خطأ في الاتصال بالإنترنت';
      default:
        return 'خطأ: ${e.message}';
    }
  }

  // ============== SIMPLE LOCAL AUTHENTICATION ==============
  // No Firebase Auth! Just username + password stored locally

  /// Create guest with name only - auto-generates 6-digit numeric username
  /// Ultra-simple: just name → instant app entry
  /// Now with Firebase Anonymous Auth for Storage uploads!
  Future<void> createGuestWithName(String name) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      if (name.trim().isEmpty) {
        throw Exception('الرجاء إدخال الاسم');
      }

      if (name.length < 2) {
        throw Exception('الاسم قصير جداً');
      }

      // Sign in to Firebase ANONYMOUSLY first (enables Storage uploads)
      print('[AUTH] Signing in to Firebase anonymously...');
      try {
        final credential = await _auth.signInAnonymously();
        print(
            '[AUTH] Firebase anonymous sign-in successful: ${credential.user?.uid}');
      } catch (e) {
        print(
            '[AUTH] Firebase anonymous sign-in error (continuing offline): $e');
        // Continue anyway - user can work locally
      }

      // Generate 6-digit username
      final userId = _generateUsername();
      print('[AUTH] Generated userId: $userId');

      // Create AppUser with just name - no password needed for guest
      final appUser = AppUser(
        userId: userId,
        name: name.trim(),
        authProvider: 'local',
        createdAt: DateTime.now(),
      );

      // Set user IMMEDIATELY - offline first
      _appUser = appUser;
      notifyListeners();
      print('[AUTH] User created locally: ${appUser.name} (${appUser.userId})');

      // Try to save to Firestore but don't fail if network is down
      try {
        await _firestore
            .collection('users')
            .doc(userId)
            .set(appUser.toFirestore(), SetOptions(merge: true));
        print('[AUTH] Successfully saved to Firestore');
      } catch (e) {
        debugPrint('[AUTH] Firestore save error (will continue offline): $e');
        // Continue anyway - user is already set locally
      }

      return;
    } catch (e) {
      print('[AUTH] Error in createGuestWithName: $e');
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _setLoading(false);
    }
  }

  /// Simple sign up: Name + Password → generates 6-digit username
  Future<bool> simpleSignUp({
    required String name,
    required String password,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      if (name.isEmpty || password.isEmpty) {
        throw Exception('جميع الحقول مطلوبة');
      }

      if (password.length < 6) {
        throw Exception('كلمة المرور يجب أن تكون 6 أحرف على الأقل');
      }

      // Generate 6-digit username
      final username = _generateUsername();

      // Hash password
      final hashedPassword = _hashPassword(password);

      // Create AppUser
      final appUser = AppUser(
        userId: username,
        name: name,
        authProvider: 'local',
        createdAt: DateTime.now(),
      );

      // Save to local storage
      await _saveLocalUser(username, hashedPassword, appUser);

      // Set as authenticated user
      _appUser = appUser;
      notifyListeners();

      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _setLoading(false);
    }

    return false;
  }

  /// Simple login: Username + Password
  Future<bool> simpleLogin({
    required String username,
    required String password,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      if (username.isEmpty || password.isEmpty) {
        throw Exception('اسم المستخدم وكلمة المرور مطلوبان');
      }

      final prefs = await SharedPreferences.getInstance();
      final storedUser = prefs.getString('user_$username');

      if (storedUser == null) {
        throw Exception('المستخدم غير موجود');
      }

      final userData = storedUser.split('|');
      if (userData.length < 2) {
        throw Exception('بيانات المستخدم غير صحيحة');
      }

      final storedHashedPassword = userData[0];
      final hashedPassword = _hashPassword(password);

      if (storedHashedPassword != hashedPassword) {
        throw Exception('كلمة المرور غير صحيحة');
      }

      // Load user data
      final userName = userData[1];
      final appUser = AppUser(
        userId: username,
        name: userName,
        authProvider: 'local',
        createdAt: DateTime.now(),
      );

      _appUser = appUser;
      notifyListeners();

      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _setLoading(false);
    }

    return false;
  }

  /// Generate random 6-digit username
  String _generateUsername() {
    final random = Random();
    return (100000 + random.nextInt(900000)).toString();
  }

  /// Hash password using SHA256
  String _hashPassword(String password) {
    return sha256.convert(password.codeUnits).toString();
  }

  /// Save user to SharedPreferences
  Future<void> _saveLocalUser(
    String username,
    String hashedPassword,
    AppUser user,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    // Format: hashedPassword|name|email|phone
    final userData =
        '$hashedPassword|${user.name}|${user.email ?? ''}|${user.phoneNumber ?? ''}';
    await prefs.setString('user_$username', userData);
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  Future<void> _syncFcmToken(String userId) async {
    final fcmToken = await FirebaseMessaging.instance.getToken();
    if (fcmToken == null || userId.isEmpty) return;

    await _firestore.collection('users').doc(userId).set({
      'fcmToken': fcmToken,
      'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  void _listenForFcmTokenRefresh(String userId) {
    _fcmTokenRefreshSubscription?.cancel();
    _fcmTokenRefreshSubscription =
        FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      if (userId.isEmpty || newToken.isEmpty) return;

      try {
        await _firestore.collection('users').doc(userId).set({
          'fcmToken': newToken,
          'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('FCM token refresh sync error: $e');
      }
    });
  }

  @override
  void dispose() {
    _fcmTokenRefreshSubscription?.cancel();
    super.dispose();
  }
}
