import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/service.dart';

import 'package:firebase_storage/firebase_storage.dart';

import 'discover_ranking_service.dart';
import 'image_compression_service.dart';
import 'secure_interactions.dart';

class ServiceService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _servicesRef =>
      _firestore.collection('services');

  Stream<List<Service>> streamServices() {
    return _servicesRef
        .where('interactionVersion', isEqualTo: 2)
        .orderBy('postedAt', descending: true)
        .limit(30)
        .snapshots()
        .asyncMap((snapshot) async {
          final uid = SecureInteractions.memberUid;
          final states = await SecureInteractions.states(
            'services',
            snapshot.docs.map((d) => d.id).toList(),
          );
          if (uid != SecureInteractions.memberUid)
            throw StateError('Authentication changed');
          return snapshot.docs.map((doc) {
            final data = SecureInteractions.hydrate(
              doc.data(),
              states[doc.id] ?? const ListingInteractionState(),
              uid,
            );
            final rawPostedAt = data['postedAt'];

            DateTime postedAt = DateTime.now();
            if (rawPostedAt is Timestamp) {
              postedAt = rawPostedAt.toDate();
            } else if (rawPostedAt is String) {
              postedAt = DateTime.tryParse(rawPostedAt) ?? DateTime.now();
            }

            final rawBoostUntil = data['boostUntil'];
            DateTime? boostUntil;
            if (rawBoostUntil is Timestamp) {
              boostUntil = rawBoostUntil.toDate();
            } else if (rawBoostUntil is String) {
              boostUntil = DateTime.tryParse(rawBoostUntil);
            }

            return Service(
              id: (data['id'] as String?) ?? doc.id,
              categoryId: data['categoryId'] as String?,
              ownerId: (data['ownerId'] as String?) ?? '',
              images: (data['images'] as List<dynamic>?)?.cast<String>() ?? [],
              title: (data['title'] as String?) ?? '',
              description: (data['description'] as String?) ?? '',
              name: (data['name'] as String?) ?? '',
              city: (data['city'] as String?) ?? '',
              age: (data['age'] as num?)?.toInt() ?? 0,
              experienceYears: (data['experienceYears'] as num?)?.toInt() ?? 0,
              contact: (data['contact'] as String?) ?? '',
              hasTeam: (data['hasTeam'] as bool?) ?? false,
              hasCar: (data['hasCar'] as bool?) ?? false,
              salary: (data['salary'] as String?) ?? '',
              locationSource: (data['locationSource'] as String?),
              locationLat: (data['locationLat'] as num?)?.toDouble(),
              locationLng: (data['locationLng'] as num?)?.toDouble(),
              discoverThumbUrl: (data['discoverThumbUrl'] as String?),
              postedAt: postedAt,
              isFavorite: (data['isFavorite'] as bool?) ?? false,
              isLiked: (data['isLiked'] as bool?) ?? false,
              savedBy:
                  (data['savedBy'] as List<dynamic>?)?.cast<String>() ??
                  (data['likedBy'] as List<dynamic>?)?.cast<String>() ??
                  const [],
              likedBy:
                  (data['likedBy'] as List<dynamic>?)?.cast<String>() ??
                  const [],
              likeCount:
                  (data['likeCount'] as num?)?.toInt() ??
                  ((data['likedBy'] as List<dynamic>?)?.length ?? 0),
              viewCount: (data['viewCount'] as num?)?.toInt() ?? 0,
              relevanceScore:
                  (data['relevanceScore'] as num?)?.toDouble() ?? 50,
              freshnessScore:
                  (data['freshnessScore'] as num?)?.toDouble() ?? 100,
              qualityScore: (data['qualityScore'] as num?)?.toDouble() ?? 0,
              engagementScore:
                  (data['engagementScore'] as num?)?.toDouble() ?? 0,
              ratingScore: (data['ratingScore'] as num?)?.toDouble() ?? 0,
              discoverScore: (data['discoverScore'] as num?)?.toDouble() ?? 0,
              isBoosted: (data['isBoosted'] as bool?) ?? false,
              boostUntil: boostUntil,
            );
          }).toList();
        });
  }

  String newListingDraftId() => _servicesRef.doc().id;

  Future<void> createService(Service service) async {
    if (!RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(service.id))
      throw Exception('Invalid draft ID');
    final doc = _servicesRef.doc(service.id);
    final existing = await doc.get(const GetOptions(source: Source.server));
    if (existing.exists) {
      final data = existing.data()!;
      if (data['ownerId'] == service.ownerId &&
          data['title'] == service.title &&
          data['description'] == service.description &&
          data['name'] == service.name &&
          data['city'] == service.city &&
          data['salary'] == service.salary &&
          data['categoryId'] == service.categoryId &&
          data['images'] is List &&
          (data['images'] as List).length == service.images.length)
        return;
      throw Exception(
        'Review the previously submitted listing before trying again',
      );
    }
    final now = DateTime.now();
    final relevanceScore = 50.0;
    final freshnessScore = DiscoverRankingService.freshnessScore(now);
    final qualityScore = DiscoverRankingService.qualityScore(
      imageCount: service.images.length,
      description: service.description,
      hasCity: service.city.trim().isNotEmpty,
      hasBrandOrName: service.name.trim().isNotEmpty,
    );
    final engagementScore = DiscoverRankingService.engagementScore(
      viewCount: 0,
      likeCount: 0,
      savedCount: 0,
    );
    final ratingScore = DiscoverRankingService.ratingScore(
      ratingAvg: 0,
      reviewCount: 0,
    );
    final discoverScore = DiscoverRankingService.discoverScore(
      relevance: relevanceScore,
      freshness: freshnessScore,
      quality: qualityScore,
      engagement: engagementScore,
      rating: ratingScore,
    );

    // --- NEU: Upload Bilder zu Firebase Storage und speichere Download-URLs ---
    List<String> uploadedImageUrls = [];
    String discoverThumbUrl = '';
    if (service.images.isNotEmpty && service.ownerId.isNotEmpty) {
      for (int i = 0; i < service.images.length; i++) {
        final localPath = service.images[i];
        if (localPath.startsWith('http')) {
          uploadedImageUrls.add(localPath);
          if (i == 0 && discoverThumbUrl.isEmpty) {
            discoverThumbUrl = localPath;
          }
        } else if (localPath.isNotEmpty) {
          final fileName = 'service_${doc.id}_$i.jpg';
          final downloadUrl = await _uploadImageToStorage(
            localPath: localPath,
            storagePath: 'services/${service.ownerId}/${doc.id}/$fileName',
            tempTag: 'service_${doc.id}_$i',
          );
          uploadedImageUrls.add(downloadUrl);

          if (i == 0) {
            discoverThumbUrl = await _uploadDiscoverThumbnailToStorage(
              localPath: localPath,
              storagePath:
                  'services/${service.ownerId}/${doc.id}/service_${doc.id}_thumb.jpg',
              tempTag: 'service_${doc.id}_thumb',
            );
          }
        }
      }
    }

    await doc.set({
      'id': doc.id,
      'categoryId': service.categoryId,
      'ownerId': service.ownerId,
      'images': uploadedImageUrls,
      'title': service.title,
      'description': service.description,
      'name': service.name,
      'city': service.city,
      'age': 0,
      'experienceYears': service.experienceYears,
      'contact': '',
      'hasTeam': service.hasTeam,
      'hasCar': service.hasCar,
      'salary': service.salary,
      'locationSource': null,
      'locationLat': null,
      'locationLng': null,
      'discoverThumbUrl': discoverThumbUrl,
      'interactionVersion': 2,
      'saveCount': 0,
      'likeCount': 0,
      'viewCount': 0,
      'relevanceScore': relevanceScore,
      'freshnessScore': freshnessScore,
      'qualityScore': qualityScore,
      'engagementScore': engagementScore,
      'ratingScore': ratingScore,
      'discoverScore': discoverScore,
      'isBoosted': false,
      'boostUntil': null,
      'hasNewLikesForSeller': false,
      'postedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateService(Service service) async {
    final doc = _servicesRef.doc(service.id);

    final List<String> imageUrls = [];
    String discoverThumbUrl = '';
    for (int i = 0; i < service.images.length; i++) {
      final path = service.images[i];
      if (path.startsWith('http')) {
        imageUrls.add(path);
        if (i == 0 && discoverThumbUrl.isEmpty) {
          discoverThumbUrl = path;
        }
        continue;
      }

      if (path.isNotEmpty) {
        final fileName = 'service_${service.id}_$i.jpg';
        final downloadUrl = await _uploadImageToStorage(
          localPath: path,
          storagePath: 'services/${service.ownerId}/${service.id}/$fileName',
          tempTag: 'service_${service.id}_$i',
        );
        imageUrls.add(downloadUrl);

        if (i == 0) {
          discoverThumbUrl = await _uploadDiscoverThumbnailToStorage(
            localPath: path,
            storagePath:
                'services/${service.ownerId}/${service.id}/service_${service.id}_thumb.jpg',
            tempTag: 'service_${service.id}_thumb',
          );
        }
      }
    }

    await doc.update({
      'categoryId': service.categoryId,
      'images': imageUrls,
      'title': service.title,
      'description': service.description,
      'name': service.name,
      'city': service.city,
      'age': 0,
      'experienceYears': service.experienceYears,
      'contact': '',
      'hasTeam': service.hasTeam,
      'hasCar': service.hasCar,
      'salary': service.salary,
      'locationSource': null,
      'locationLat': null,
      'locationLng': null,
      'discoverThumbUrl': discoverThumbUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<String> _uploadImageToStorage({
    required String localPath,
    required String storagePath,
    required String tempTag,
  }) async {
    try {
      final prepared = await ImageCompressionService.prepareForUpload(
        localPath,
        tempTag: tempTag,
      );

      final ref = FirebaseStorage.instance.ref().child(storagePath);
      await ref.putData(
        prepared.bytes,
        SettableMetadata(contentType: prepared.contentType),
      );
      return await ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw Exception(_mapStorageExceptionToMessage(e));
    }
  }

  Future<String> _uploadDiscoverThumbnailToStorage({
    required String localPath,
    required String storagePath,
    required String tempTag,
  }) async {
    try {
      final prepared =
          await ImageCompressionService.prepareForDiscoverThumbnail(
            localPath,
            tempTag: tempTag,
          );

      final ref = FirebaseStorage.instance.ref().child(storagePath);
      await ref.putData(
        prepared.bytes,
        SettableMetadata(contentType: prepared.contentType),
      );
      return await ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw Exception(_mapStorageExceptionToMessage(e));
    }
  }

  String _mapStorageExceptionToMessage(FirebaseException e) {
    final code = e.code;
    final lowerMessage = (e.message ?? '').toLowerCase();
    final lowerDetails = e.toString().toLowerCase();

    final isBillingDisabled =
        lowerMessage.contains('billing account') ||
        lowerMessage.contains('state closed') ||
        lowerDetails.contains('billing account') ||
        lowerDetails.contains('httpresult: 402');
    final isUnknownStorageFailure =
        code == 'unknown' || lowerMessage.contains('unknown error');

    if (isBillingDisabled) {
      return 'خطأ في رفع الصورة: تم إيقاف الفوترة (Billing) لمشروع Firebase. فعّل الفوترة ثم أعد المحاولة.';
    }

    if (isUnknownStorageFailure) {
      return 'خطأ في رفع الصورة: تعذّر الرفع إلى Firebase Storage. غالباً السبب هو إيقاف Billing أو إعدادات المشروع. تحقّق من تفعيل Billing ثم أعد المحاولة.';
    }

    return 'خطأ في رفع الصورة: [$code] ${e.message ?? 'unknown error'}';
  }

  Future<void> deleteService(
    String serviceId, {
    required String ownerId,
  }) async {
    try {
      // Delete all images from Firebase Storage
      final storageRef = FirebaseStorage.instance.ref().child(
        'services/$ownerId/$serviceId/',
      );
      try {
        final items = await storageRef.listAll();
        for (var item in items.items) {
          await item.delete();
        }
      } catch (e) {
        print('Error deleting storage items: $e');
      }

      // Delete Firestore document
      await _servicesRef.doc(serviceId).delete();
    } catch (e) {
      print('Error deleting service: $e');
      rethrow;
    }
  }
}
