import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/models/product.dart';
import '../../../../core/models/service.dart';
import '../../../../core/services/enhanced_auth_service.dart';
import '../../../../core/services/secure_interactions.dart';
import '../../../home/presentation/widgets/discover_post_card.dart';
import '../../../product/presentation/pages/product_details_page.dart';
import '../../../services/presentation/pages/service_details_page.dart';

class SavedItemsPage extends StatelessWidget {
  const SavedItemsPage({super.key});
  @override
  Widget build(BuildContext context){
    final auth=context.watch<EnhancedAuthService>();final uid=auth.user?.uid;
    if(uid==null||auth.isGuest)return const Center(child:Text('سجّل الدخول لعرض محفوظاتك / Sign in to view saved items'));
    return DefaultTabController(length:2,child:Column(children:[
      const TabBar(tabs:[Tab(text:'المنتجات'),Tab(text:'الخدمات')]),
      Expanded(child:TabBarView(children:[_SavedGrid(key:ValueKey('$uid-products'),collection:'products'),_SavedGrid(key:ValueKey('$uid-services'),collection:'services')]))
    ]));
  }
}
class _SavedGrid extends StatefulWidget {
  const _SavedGrid({super.key,required this.collection});final String collection;
  @override State<_SavedGrid> createState()=>_SavedGridState();
}
class _SavedGridState extends State<_SavedGrid>{
 final _records=<Map<String,dynamic>>[];DocumentSnapshot<Map<String,dynamic>>? _cursor;bool _hasMore=true,_busy=false;String? _error;int _generation=0;
 @override void initState(){super.initState();WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)_load(reset:true);});}
 Future<void> _load({bool reset=false}) async {
  if(_busy||(!reset&&!_hasMore))return;final generation=++_generation;
  setState((){_busy=true;_error=null;if(reset){_records.clear();_cursor=null;_hasMore=true;}});
  try{final page=await SecureInteractions.savedListings(widget.collection,cursor:_cursor);if(!mounted||generation!=_generation)return;
   setState((){_records.addAll(page.records);_cursor=page.nextCursor;_hasMore=page.hasMore;});
  }catch(_){if(mounted&&generation==_generation)setState(()=>_error='تعذر تحميل العناصر المحفوظة / Unable to load saved items');}
  finally{if(mounted&&generation==_generation)setState(()=>_busy=false);}
 }
 Future<bool> _save(String id,bool desired) async {
  try{await SecureInteractions.listing(widget.collection,id,'save',active:desired);
   if(mounted&&!desired)setState(()=>_records.removeWhere((row)=>row['id']==id));return true;
  }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر حفظ التغيير / Could not save change')));return false;}
 }
 @override Widget build(BuildContext context){
  final items=<Widget>[];
  for(final row in _records){try{
   final id=row['id'] as String;
   if(widget.collection=='products'){final p=Product.fromJson(row);items.add(DiscoverPostCard(key:ValueKey(id),product:p,onFavoriteTap:(desired)=>_save(id,desired),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ProductDetailsPage(product:p)))));}
   else{final s=Service.fromJson(row);items.add(DiscoverPostCard(key:ValueKey(id),service:s,onFavoriteTap:(desired)=>_save(id,desired),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ServiceDetailsPage(service:s)))));}
  }catch(_){/* malformed legacy record is not rendered */}}
  return RefreshIndicator(onRefresh:()=>_load(reset:true),child:CustomScrollView(physics:const AlwaysScrollableScrollPhysics(),slivers:[
   if(items.isEmpty&&!_busy&&!_hasMore&&_error==null)const SliverToBoxAdapter(child:Padding(padding:EdgeInsets.all(32),child:Center(child:Text('لا توجد عناصر محفوظة / No saved listings')))),
   SliverPadding(padding:const EdgeInsets.all(12),sliver:SliverGrid.count(crossAxisCount:MediaQuery.sizeOf(context).width>700?3:2,crossAxisSpacing:12,mainAxisSpacing:12,childAspectRatio:.72,children:items)),
   if(_error!=null)SliverToBoxAdapter(child:TextButton(onPressed:()=>_load(),child:Text(_error!))),
   if(_busy)const SliverToBoxAdapter(child:Padding(padding:EdgeInsets.all(16),child:Center(child:CircularProgressIndicator()))),
   if(_hasMore&&!_busy)SliverToBoxAdapter(child:TextButton(onPressed:()=>_load(),child:const Text('المزيد / Load more'))),
  ]));
 }
}
