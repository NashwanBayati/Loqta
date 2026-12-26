import 'package:cloud_functions/cloud_functions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ListingInteractionState {
  const ListingInteractionState({this.saved = false, this.liked = false});
  final bool saved;
  final bool liked;
  factory ListingInteractionState.fromMap(Map<String, dynamic>? map) =>
      ListingInteractionState(saved: map?['saved'] == true, liked: map?['liked'] == true);
}

class SavedListingPage {
  const SavedListingPage(this.records, this.nextCursor, this.hasMore);
  final List<Map<String,dynamic>> records;
  final DocumentSnapshot<Map<String,dynamic>>? nextCursor;
  final bool hasMore;
}

/// Secure endpoint derives identity from Firebase Auth; no caller-provided uid.
class SecureInteractions {
  static String? get memberUid {
    final user=FirebaseAuth.instance.currentUser;
    return user == null || user.isAnonymous ? null : user.uid;
  }
  static bool validCollection(String collection) => const ['products','services'].contains(collection);
  static String _key(String collection,String id) {
    if (!validCollection(collection) || !RegExp(r'^[A-Za-z0-9_-]{1,180}$').hasMatch(id)) throw ArgumentError('Invalid listing');
    return '${collection}_$id';
  }
  static CollectionReference<Map<String,dynamic>> _states(String uid) => FirebaseFirestore.instance.collection('users').doc(uid).collection('listing_interactions');
  static Future<ListingInteractionState> savedState(String collection, String id) async {
    final uid=memberUid;if(uid==null)return const ListingInteractionState();
    final snap=await _states(uid).doc(_key(collection,id)).get();
    if(uid!=memberUid)throw StateError('Authentication changed');
    return ListingInteractionState.fromMap(snap.data());
  }
  static Future<Map<String,ListingInteractionState>> states(String collection,List<String> ids) async {
    final uid=memberUid;if(uid==null||ids.isEmpty)return {};
    if(ids.length>50)throw ArgumentError('Use a bounded page');
    final result=<String,ListingInteractionState>{};
    for(int i=0;i<ids.length;i+=20){final chunk=ids.skip(i).take(20).map((id)=>_key(collection,id)).toList();
      final docs=await _states(uid).where(FieldPath.documentId,whereIn:chunk).limit(20).get();
      if(uid!=memberUid)throw StateError('Authentication changed');
      for(final doc in docs.docs){final d=doc.data();if(d['collection']==collection&&d['listingId'] is String)result[d['listingId'] as String]=ListingInteractionState.fromMap(d);}
    }return result;
  }
  /// Only in-memory self flags are injected into the model, never written publicly.
  static Map<String,dynamic> hydrate(Map<String,dynamic> publicRecord, ListingInteractionState state, String? uid) => {
    ...publicRecord, 'isFavorite':state.saved,'isLiked':state.liked,
    'savedBy':state.saved&&uid!=null?[uid]:<String>[], 'likedBy':state.liked&&uid!=null?[uid]:<String>[],
  };
  static Future<SavedListingPage> savedListings(String collection,{DocumentSnapshot<Map<String,dynamic>>? cursor,int limit=30}) async {
    if(!validCollection(collection)||limit<1||limit>50)throw ArgumentError('Invalid saved listing page');
    final uid=memberUid;if(uid==null)return const SavedListingPage([],null,false);
    Query<Map<String,dynamic>> q=_states(uid).where('collection',isEqualTo:collection).where('saved',isEqualTo:true).orderBy(FieldPath.documentId).limit(limit);
    if(cursor!=null)q=q.startAfterDocument(cursor);
    final page=await q.get();final records=<Map<String,dynamic>>[];
    for(final item in page.docs){final d=item.data(),id=d['listingId'];if(id is! String)continue;
      try{final listing=await FirebaseFirestore.instance.collection(collection).doc(id).get();
        if(listing.exists)records.add(hydrate({...listing.data()!,'id':listing.id},ListingInteractionState.fromMap(d),uid));
      }on FirebaseException catch(e){if(e.code!='permission-denied'&&e.code!='not-found')rethrow;}
    }
    if(uid!=memberUid)throw StateError('Authentication changed');
    return SavedListingPage(records,page.docs.isEmpty?null:page.docs.last,page.docs.length==limit);
  }
  static Future<Map<String, dynamic>> listing(String collection, String id,
      String action, {bool? active}) async {
    final result = await FirebaseFunctions.instance.httpsCallable('listingInteraction').call({
      'collection': collection, 'id': id, 'action': action,
      if (active != null) 'active': active,
    });
    return Map<String, dynamic>.from(result.data as Map);
  }
  static Future<void> seller(String sellerId, String action, {bool? active, double? rating}) async {
    await FirebaseFunctions.instance.httpsCallable('sellerInteraction').call({
      'sellerId': sellerId, 'action': action,
      if (active != null) 'active': active,
      if (rating != null) 'rating': rating.round(),
    });
  }
  static Future<bool> isBlocked(String target) async {
    final uid=memberUid;if(uid==null)return false;
    final snap=await FirebaseFirestore.instance.collection('users').doc(uid).collection('blocked').doc(target).get();
    return uid==memberUid&&snap.exists;
  }
  static Future<void> blockUser(String targetUserId,bool active) async {
    await FirebaseFunctions.instance.httpsCallable('setUserBlock').call({'targetUserId':targetUserId,'active':active});
  }
  static Future<Map<String,dynamic>> _report(String kind,String id,String reason,{String? collection,String? note}) async {
    final result=await FirebaseFunctions.instance.httpsCallable('submitModerationReport').call({'kind':kind,'id':id,'reason':reason,if(collection!=null)'collection':collection,if(note!=null)'note':note});
    return Map<String,dynamic>.from(result.data as Map);
  }
  static Future<Map<String,dynamic>> reportListing(String collection,String id,String reason,{String? note}) => _report('listing',id,reason,collection:collection,note:note);
  static Future<Map<String,dynamic>> reportUser(String uid,String reason,{String? note}) => _report('user',uid,reason,note:note);
  static Future<Map<String,dynamic>> reportChat(String chatId,String reason,{String? note}) => _report('chat',chatId,reason,note:note);
  static Future<void> reviewReport(String reportId,String status) async {await FirebaseFunctions.instance.httpsCallable('reviewModerationReport').call({'reportId':reportId,'status':status});}
}
