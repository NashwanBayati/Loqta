import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/service.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'image_compression_service.dart';
import 'listing_photo_upload.dart';

class ServiceService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _servicesRef =>
      _firestore.collection('services');

  Stream<List<Service>> streamServices() {
    return _servicesRef
        .orderBy('postedAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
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
          savedBy: (data['savedBy'] as List<dynamic>?)?.cast<String>() ??
              (data['likedBy'] as List<dynamic>?)?.cast<String>() ??
              const [],
          likedBy:
              (data['likedBy'] as List<dynamic>?)?.cast<String>() ?? const [],
          likeCount: (data['likeCount'] as num?)?.toInt() ??
              ((data['likedBy'] as List<dynamic>?)?.length ?? 0),
          viewCount: (data['viewCount'] as num?)?.toInt() ?? 0,
          relevanceScore: (data['relevanceScore'] as num?)?.toDouble() ?? 50,
          freshnessScore: (data['freshnessScore'] as num?)?.toDouble() ?? 100,
          qualityScore: (data['qualityScore'] as num?)?.toDouble() ?? 0,
          engagementScore: (data['engagementScore'] as num?)?.toDouble() ?? 0,
          ratingScore: (data['ratingScore'] as num?)?.toDouble() ?? 0,
          discoverScore: (data['discoverScore'] as num?)?.toDouble() ?? 0,
          isBoosted: (data['isBoosted'] as bool?) ?? false,
          boostUntil: boostUntil,
        );
      }).toList();
    });
  }

  Future<void> createService(Service service) async {
    final doc = _servicesRef.doc();
    if (service.ownerId.isEmpty) throw StateError('Missing service owner');
    final photos = await uploadListingPhotos(
      paths: service.images,
      reuseCoverForThumbnail: false,
      uploadOriginal: (path, i) => _uploadImageToStorage(
        localPath: path,
        storagePath: 'services/${service.ownerId}/${doc.id}/service_${doc.id}_$i.jpg',
        tempTag: 'service_${doc.id}_$i',
      ),
      uploadThumbnail: (path) => _uploadDiscoverThumbnailToStorage(
        localPath: path,
        storagePath: 'services/${service.ownerId}/${doc.id}/service_${doc.id}_thumb.jpg',
        tempTag: 'service_${doc.id}_thumb',
      ),
    );
    final uploadedImageUrls = photos.urls;
    final discoverThumbUrl = photos.thumbnailUrl;

    await doc.set({
      'id': doc.id,
      'categoryId': service.categoryId,
      'ownerId': service.ownerId,
      'images': uploadedImageUrls,
      'title': service.title,
      'description': service.description,
      'name': service.name,
      'city': service.city,
      'age': service.age,
      'experienceYears': service.experienceYears,
      'contact': service.contact,
      'hasTeam': service.hasTeam,
      'hasCar': service.hasCar,
      'salary': service.salary,
      'locationSource': service.locationSource,
      'locationLat': service.locationLat,
      'locationLng': service.locationLng,
      'discoverThumbUrl': discoverThumbUrl,
      'savedBy': const <String>[],
      'likedBy': const <String>[],
      'likeCount': 0,
      'viewCount': 0,
      'relevanceScore': 50,
      'freshnessScore': 0,
      'qualityScore': 0,
      'engagementScore': 0,
      'ratingScore': 0,
      'discoverScore': 0,
      'isBoosted': false,
      'boostUntil': null,
      'hasNewLikesForSeller': false,
      'postedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateService(Service service) async {
    final doc = _servicesRef.doc(service.id);

    final List<String> imageUrls = [];
    String discoverThumbUrl = service.discoverThumbUrl ?? '';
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
          discoverThumbUrl = downloadUrl;
          try {
            discoverThumbUrl = await _uploadDiscoverThumbnailToStorage(
              localPath: path,
              storagePath:
                  'services/${service.ownerId}/${service.id}/service_${service.id}_thumb.jpg',
              tempTag: 'service_${service.id}_thumb',
            );
          } catch (_) {
            // Reuse the already uploaded, compressed cover if optional thumbnail fails.
          }
        }
      }
    }

    await doc.update({
      'images': imageUrls,
      'title': service.title,
      'description': service.description,
      'name': service.name,
      'city': service.city,
      'age': service.age,
      'experienceYears': service.experienceYears,
      'contact': service.contact,
      'hasTeam': service.hasTeam,
      'hasCar': service.hasCar,
      'salary': service.salary,
      'locationSource': service.locationSource,
      'locationLat': service.locationLat,
      'locationLng': service.locationLng,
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
      final prepared = await ImageCompressionService.prepareForDiscoverThumbnail(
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

    final isBillingDisabled = lowerMessage.contains('billing account') ||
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

  Future<void> deleteService(String serviceId,
      {required String ownerId}) async {
    try {
      // Delete all images from Firebase Storage
      final storageRef =
          FirebaseStorage.instance.ref().child('services/$ownerId/$serviceId/');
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
