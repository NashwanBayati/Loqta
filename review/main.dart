/// An isolated UI review of actual LOQTA Flutter components.
/// This entrypoint never initializes Firebase, signs in or writes remote data.
/// The production entrypoint remains lib/main.dart.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:nba_markt/core/models/discovery_filter.dart';
import 'package:nba_markt/core/services/discovery_repository.dart';
import 'package:nba_markt/core/services/listing_links.dart';
import 'package:nba_markt/core/theme/app_theme.dart';
import 'package:nba_markt/core/widgets/guided_listing_scaffold.dart';
import 'package:nba_markt/core/widgets/listing_detail_presentation.dart';
import 'package:nba_markt/core/widgets/startup_artwork.dart';
import 'package:nba_markt/features/home/presentation/pages/discover_feed_page.dart';

void main() => runApp(const ReviewApp());

const demoOrigin = 'https://loqta-site.pages.dev';

class DemoSource implements DiscoverySource {
  final records = <String, Map<String, dynamic>>{
    'demo-product': {
      'id':'demo-product','interactionVersion':2,'name':'سماعة لاسلكية',
      'description':'سماعة بحالة ممتازة، مثال توضيحي لتجربة التصفح والمشاركة.',
      'city':'Baghdad','currency':'IQD','price':45000,'category':'electronics',
      'imageUrl':'$demoOrigin/p/demo-product/image','condition':'used',
      'isInStock':true,'createdAt':'2026-12-26','attributes':{'listingMode':'sell','negotiable':true},
    },
    'demo-service': {
      'id':'demo-service','interactionVersion':2,'title':'صيانة أجهزة منزلية',
      'description':'خدمة صيانة للمنازل، مثال تجريبي على قسم الخدمات.',
      'city':'Erbil','salary':'حسب الاتفاق','categoryId':'الكهرباء',
      'images':['$demoOrigin/s/demo-service/image'],'postedAt':'2026-12-25',
      'experienceYears':5,'hasTeam':true,
    },
  };
  final saved = <String>{};
  DiscoveryListing? item(String id) {
    final raw=records[id];if(raw==null)return null;
    return DiscoveryListing.decode(raw.containsKey('name')?DiscoveryKind.products:DiscoveryKind.services,
      id,raw,memberId:'review-only',selfSaved:saved.contains(id));
  }
  List<DiscoveryListing> get all => records.keys.map(item).whereType<DiscoveryListing>().toList();
  @override
  Future<DiscoveryBatch> page(DiscoveryFilter filters,DiscoveryCursor cursor,{String? memberId}) async =>
    DiscoveryBatch(all.where(filters.matches).toList(),const DiscoveryCursor(productsDone:true,servicesDone:true));
  @override
  Future<void> setSaved(DiscoveryListing listing,bool active,{required String memberId}) async {
    if(active){saved.add(listing.id);}else{saved.remove(listing.id);}
  }
  @override
  Future<void> recordView(DiscoveryListing listing,{required String memberId}) async {}
  @override
  Future<DiscoveryListing?> getListing(DiscoveryListing listing,{String? memberId}) async => item(listing.id);
  @override
  Future<List<DiscoveryNotification>> notifications(String memberId) async => const [];
  @override
  Future<void> markRead(String memberId,String id) async {}
}

class ReviewApp extends StatefulWidget {
  const ReviewApp({super.key});
  @override State<ReviewApp> createState()=>_ReviewAppState();
}
class _ReviewAppState extends State<ReviewApp> {
  final source=DemoSource();
  bool dark=false;
  @override Widget build(BuildContext context)=>MaterialApp(
    title:'LOQTA – معاينة',
    debugShowCheckedModeBanner:false,
    locale:const Locale('ar'),supportedLocales:const [Locale('ar'),Locale('en')],
    localizationsDelegates:GlobalMaterialLocalizations.delegates,
    theme:AppTheme.lightTheme(),darkTheme:AppTheme.darkTheme(),
    themeMode:dark?ThemeMode.dark:ThemeMode.light,
    home:ReviewHome(source:source,onTheme:()=>setState(()=>dark=!dark)),
    routes:{'/auth':(_)=>const Scaffold(body:Center(child:Text('هذه نسخة مراجعة، لا تحتاج إلى تسجيل الدخول الحقيقي.')))},
  );
}

class ReviewHome extends StatefulWidget {
  final DemoSource source; final VoidCallback onTheme;
  const ReviewHome({super.key,required this.source,required this.onTheme});
  @override State<ReviewHome> createState()=>_ReviewHomeState();
}
class _ReviewHomeState extends State<ReviewHome> {
  int tab=0;
  final refresh=ValueNotifier<int>(0);
  @override void dispose(){refresh.dispose();super.dispose();}
  Future<void> open(DiscoveryListing listing) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ReviewDetail(source:widget.source,id:listing.id)));
    if(mounted){refresh.value++;setState((){});}
  }
  Future<void> publish() async {
    final service=await showModalBottomSheet<bool>(context:context,showDragHandle:true,builder:(c)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Padding(padding:EdgeInsets.all(14),child:Text('إنشاء إعلان تجريبي')),
        ListTile(leading:const Icon(Icons.inventory_2_outlined),title:const Text('منتج للبيع أو الإيجار'),onTap:()=>Navigator.pop(c,false)),
        ListTile(leading:const Icon(Icons.handyman_outlined),title:const Text('خدمة'),onTap:()=>Navigator.pop(c,true)),
      ])));
    if(service==null||!mounted)return;
    final created=await Navigator.of(context).push<bool>(MaterialPageRoute(builder:(_)=>ReviewPublish(source:widget.source,service:service)));
    if(created==true&&mounted){setState(()=>tab=0);refresh.value++;}
  }
  Widget body(){
    if(tab==0)return DiscoverFeedPage(source:widget.source,session:const DiscoverySession(memberId:'review-only'),refreshSignal:refresh,onOpenListing:open);
    if(tab==1){final items=widget.source.all.where((x)=>widget.source.saved.contains(x.id)).toList();return Scaffold(appBar:AppBar(title:const Text('المحفوظات')),body:items.isEmpty?const Center(child:Text('لم تحفظ أي إعلان بعد')):ListView(children:[for(final item in items) ListTile(leading:const Icon(Icons.bookmark),title:Text(item.title),subtitle:Text(item.description),onTap:()=>open(item))]));}
    if(tab==3)return Scaffold(appBar:AppBar(title:const Text('الرسائل')),body:const Center(child:Padding(padding:EdgeInsets.all(24),child:Text('المراسلة الحقيقية غير مفعّلة في نسخة المراجعة.',textAlign:TextAlign.center))));
    return Scaffold(appBar:AppBar(title:const Text('حسابي')),body:ListView(children:[
      const ListTile(leading:CircleAvatar(child:Icon(Icons.person)),title:Text('حساب معاينة LOQTA'),subtitle:Text('لا توجد بيانات شخصية أو تسجيل دخول حقيقي')),
      ListTile(leading:const Icon(Icons.dark_mode_outlined),title:const Text('تغيير المظهر'),onTap:widget.onTheme),
      ListTile(leading:const Icon(Icons.image_outlined),title:const Text('عرض صورة البداية الجديدة'),onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>const StartupArtwork()))),
    ]));
  }
  @override Widget build(BuildContext context)=>Scaffold(
    body:SafeArea(child:Column(children:[
      Material(color:Theme.of(context).colorScheme.secondaryContainer,child:const Padding(padding:EdgeInsets.symmetric(vertical:6,horizontal:15),child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.science_outlined,size:16),SizedBox(width:8),Flexible(child:Text('معاينة آمنة · بيانات تجريبية فقط',textAlign:TextAlign.center))]))),
      Expanded(child:body()),
    ])),
    bottomNavigationBar:NavigationBar(height:76,selectedIndex:tab,onDestinationSelected:(x){if(x==2){publish();}else{setState(()=>tab=x);if(x==0)refresh.value++;}},destinations:[
      const NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'اكتشف'),
      const NavigationDestination(icon:Icon(Icons.bookmark_border),selectedIcon:Icon(Icons.bookmark),label:'المحفوظات'),
      NavigationDestination(icon:Container(width:42,height:42,decoration:BoxDecoration(color:const Color(0xFFF97316),borderRadius:BorderRadius.circular(13)),child:const Icon(Icons.add,size:27,color:Colors.black87)),label:'انشر'),
      const NavigationDestination(icon:Icon(Icons.chat_bubble_outline),selectedIcon:Icon(Icons.chat_bubble),label:'الرسائل'),
      const NavigationDestination(icon:Icon(Icons.person_outline),selectedIcon:Icon(Icons.person),label:'حسابي'),
    ]),
  );
}

class ReviewDetail extends StatefulWidget {
  final DemoSource source;final String id;
  const ReviewDetail({super.key,required this.source,required this.id});
  @override State<ReviewDetail> createState()=>_ReviewDetailState();
}
class _ReviewDetailState extends State<ReviewDetail> {
  @override Widget build(BuildContext context){
    final raw=widget.source.records[widget.id];
    if(raw==null)return Scaffold(appBar:AppBar(),body:Center(child:FilledButton(onPressed:()=>Navigator.pop(context),child:const Text('الإعلان غير متاح · رجوع'))));
    final item=widget.source.item(widget.id)!;
    final model=ListingPresentation.fromData(context,raw,item.kind==DiscoveryKind.services);
    final link=widget.id.startsWith('demo-')?ListingLink.fromCollection(item.collection,item.id):null;
    return Scaffold(appBar:AppBar(title:const Text('تفاصيل الإعلان'),actions:[
      IconButton(tooltip:'حفظ',icon:Icon(widget.source.saved.contains(widget.id)?Icons.bookmark:Icons.bookmark_border),onPressed:() async{await widget.source.setSaved(item,!widget.source.saved.contains(widget.id),memberId:'review-only');if(mounted)setState((){});}),
      if(link!=null)IconButton(tooltip:'مشاركة',icon:const Icon(Icons.share_outlined),onPressed:() async{
        await ListingShare.share(listingShareText(link:link,title:model.title,price:model.price,city:model.city,arabic:true));
        if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم نسخ الرابط للمشاركة')));
      })
    ]),body:ListView(padding:const EdgeInsets.all(14),children:[
      ListingGallery(images:model.images),const SizedBox(height:12),ListingSummary(data:model),
      const SizedBox(height:12),const SellerIdentityCard(seller:PublicSeller(name:'معلن تجريبي'),onOpen:null,status:'بيانات المعلن'),
      const SizedBox(height:12),FilledButton.icon(onPressed:()=>ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('الدردشة غير مفعلة في المعاينة'))),icon:const Icon(Icons.chat_outlined),label:const Text('تواصل مع المعلن'))
    ]));
  }
}
class ReviewPublish extends StatefulWidget{
  final DemoSource source;final bool service;const ReviewPublish({super.key,required this.source,required this.service});
  @override State<ReviewPublish> createState()=>_ReviewPublishState();
}
class _ReviewPublishState extends State<ReviewPublish>{
  final key=GlobalKey<FormState>();final title=TextEditingController();final desc=TextEditingController();final price=TextEditingController();
  String city='Baghdad';
  @override void dispose(){title.dispose();desc.dispose();price.dispose();super.dispose();}
  Map<String,dynamic> get draft=>{
    'interactionVersion':2,'description':desc.text,'city':city,'createdAt':DateTime.now().toIso8601String(),
    if(widget.service)...{'title':title.text,'salary':price.text.isEmpty?'حسب الاتفاق':price.text,'categoryId':'الكهرباء','postedAt':DateTime.now().toIso8601String()}
    else ...{'name':title.text,'price':num.tryParse(price.text)??0,'currency':'IQD','category':'electronics','isInStock':true,'condition':'used'},
  };
  @override Widget build(BuildContext context)=>GuidedListingScaffold(
    title:widget.service?'إضافة خدمة تجريبية':'إضافة منتج تجريبي',
    editor:Form(key:key,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const Text('هذه البيانات تحفظ محلياً للمعاينة فقط.'),
      const SizedBox(height:12),
      TextFormField(controller:title,decoration:const InputDecoration(labelText:'العنوان'),validator:(x)=>x==null||x.trim().isEmpty?'أدخل العنوان':null),const SizedBox(height:12),
      TextFormField(controller:desc,decoration:const InputDecoration(labelText:'وصف الإعلان'),maxLines:3),const SizedBox(height:12),
      TextFormField(controller:price,decoration:InputDecoration(labelText:widget.service?'الأجر أو حسب الاتفاق':'السعر بالدينار'),keyboardType:widget.service?TextInputType.text:TextInputType.number,validator:(x)=>!widget.service&&(num.tryParse(x??'')??0)<=0?'أدخل سعراً صحيحاً':null),const SizedBox(height:12),
      DropdownButtonFormField<String>(value:city,decoration:const InputDecoration(labelText:'المحافظة'),items:const [DropdownMenuItem(value:'Baghdad',child:Text('بغداد')),DropdownMenuItem(value:'Erbil',child:Text('أربيل')),DropdownMenuItem(value:'Basra',child:Text('البصرة'))],onChanged:(x)=>setState(()=>city=x??city)),
    ])),
    reviewBuilder:(c)=>ListingSummary(data:ListingPresentation.fromData(c,draft,widget.service)),
    validate:()=>key.currentState?.validate()??false,
    hasChanges:()=>title.text.isNotEmpty||desc.text.isNotEmpty||price.text.isNotEmpty,
    onPublish:() async{final id='local-${DateTime.now().microsecondsSinceEpoch}';widget.source.records[id]={...draft,'id':id};return true;},
  );
}
