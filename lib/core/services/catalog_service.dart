import 'package:cloud_firestore/cloud_firestore.dart';
import 'secure_interactions.dart';

/// Bounded Firestore query; a new filter always starts a new cursor chain.
class CatalogQuery {
  const CatalogQuery({required this.collection,this.city,this.currency,this.category,this.minPrice,this.maxPrice,this.pageSize=30});
  final String collection;
  final String? city,currency,category;
  final num? minPrice,maxPrice;
  final int pageSize;
  bool get hasPriceRange => minPrice!=null||maxPrice!=null;
  String get key => [collection,city,currency,category,minPrice,maxPrice,pageSize].join('|');
  void validate(){
    if(!SecureInteractions.validCollection(collection)||pageSize<1||pageSize>50)throw ArgumentError('Invalid catalog page');
    if(currency!=null&&!const ['IQD','USD'].contains(currency))throw ArgumentError('Select IQD or USD');
    if(collection=='services'&&(currency!=null||hasPriceRange))throw ArgumentError('Service prices are unstructured');
    if(hasPriceRange&&currency==null)throw ArgumentError('Select one currency for price filtering');
    if((minPrice!=null&&(!minPrice!.isFinite||minPrice!<0))||(maxPrice!=null&&(!maxPrice!.isFinite||maxPrice!<0))||(minPrice!=null&&maxPrice!=null&&minPrice!>maxPrice!))throw ArgumentError('Invalid price range');
  }
}
class CatalogPage {
  const CatalogPage({required this.records,required this.nextCursor,required this.hasMore,required this.queryKey});
  final List<Map<String,dynamic>> records;
  final DocumentSnapshot<Map<String,dynamic>>? nextCursor;
  final bool hasMore;
  final String queryKey;
}
class CatalogService {
  CatalogService({FirebaseFirestore? firestore}):_firestore=firestore??FirebaseFirestore.instance;
  final FirebaseFirestore _firestore;
  Query<Map<String,dynamic>> build(CatalogQuery filter){
    filter.validate();Query<Map<String,dynamic>> q=_firestore.collection(filter.collection).where('interactionVersion',isEqualTo:2);
    if(filter.city!=null&&filter.city!.isNotEmpty)q=q.where('city',isEqualTo:filter.city);
    if(filter.currency!=null)q=q.where('currency',isEqualTo:filter.currency);
    if(filter.category!=null&&filter.category!.isNotEmpty)q=q.where(filter.collection=='products'?'category':'categoryId',isEqualTo:filter.category);
    if(filter.minPrice!=null)q=q.where('price',isGreaterThanOrEqualTo:filter.minPrice);
    if(filter.maxPrice!=null)q=q.where('price',isLessThanOrEqualTo:filter.maxPrice);
    if(filter.hasPriceRange){q=q.orderBy('price');}
    else{q=q.orderBy(filter.collection=='products'?'createdAt':'postedAt',descending:true);}
    return q.orderBy(FieldPath.documentId).limit(filter.pageSize);
  }
  Future<CatalogPage> fetchPage(CatalogQuery filter,{DocumentSnapshot<Map<String,dynamic>>? cursor}) async {
    Query<Map<String,dynamic>> q=build(filter);
    if(cursor!=null){if(cursor.reference.parent.id!=filter.collection)throw ArgumentError('Cursor belongs to another catalog');q=q.startAfterDocument(cursor);}
    final uid=SecureInteractions.memberUid,page=await q.get();
    final states=await SecureInteractions.states(filter.collection,page.docs.map((d)=>d.id).toList());
    if(uid!=SecureInteractions.memberUid)throw StateError('Authentication changed');
    return CatalogPage(records:page.docs.map((d)=>SecureInteractions.hydrate({...d.data(),'id':d.id},states[d.id]??const ListingInteractionState(),uid)).toList(),nextCursor:page.docs.isEmpty?null:page.docs.last,hasMore:page.docs.length==filter.pageSize,queryKey:filter.key);
  }
}
