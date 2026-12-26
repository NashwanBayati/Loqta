import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/services/secure_interactions.dart';

/// Restricted queue; decisions update report state, never remove an account or listing automatically.
class ModerationQueuePage extends StatefulWidget {
  const ModerationQueuePage({super.key});
  @override State<ModerationQueuePage> createState()=>_ModerationQueuePageState();
}
class _ModerationQueuePageState extends State<ModerationQueuePage>{
  final _reports=<QueryDocumentSnapshot<Map<String,dynamic>>>[];
  DocumentSnapshot<Map<String,dynamic>>? _cursor;
  bool _busy=false,_hasMore=true;String? _error;String? _reviewing;
  @override void initState(){super.initState();WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)_load(reset:true);});}
  Future<void> _load({bool reset=false}) async{
    if(_busy||(!reset&&!_hasMore))return;
    setState((){_busy=true;_error=null;if(reset){_reports.clear();_cursor=null;_hasMore=true;}});
    try{
      Query<Map<String,dynamic>> q=FirebaseFirestore.instance.collection('moderation_reports').orderBy('createdAt',descending:true).limit(30);
      if(_cursor!=null)q=q.startAfterDocument(_cursor!);
      final snap=await q.get();
      if(mounted)setState((){_reports.addAll(snap.docs);if(snap.docs.isNotEmpty)_cursor=snap.docs.last;_hasMore=snap.docs.length==30;});
    }catch(_){if(mounted)setState(()=>_error='تعذر تحميل البلاغات أو لا توجد صلاحية');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _review(String id,String status) async{
    if(_reviewing!=null)return;
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('تغيير حالة البلاغ'),content:Text('حفظ الحالة: $status؟\nلا يحذف هذا الإجراء الإعلان أو الحساب.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('إلغاء')),TextButton(onPressed:()=>Navigator.pop(c,true),child:const Text('تأكيد'))]));
    if(ok!=true||!mounted)return;
    setState(()=>_reviewing=id);
    try{await SecureInteractions.reviewReport(id,status);if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم حفظ قرار المراجعة')));await _load(reset:true);}}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر حفظ قرار المراجعة')));}
    finally{if(mounted)setState(()=>_reviewing=null);}
  }
  String _text(Object? x)=>x is String?x:'—';
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('مراجعة البلاغات')),body:RefreshIndicator(onRefresh:()=>_load(reset:true),child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(12),children:[
    const Text('البلاغات للمشرفين فقط. تغيير الحالة لا ينفذ حذفا تلقائيا.'),
    if(_reports.isEmpty&&!_busy&&!_hasMore&&_error==null)const Padding(padding:EdgeInsets.all(20),child:Text('لا توجد بلاغات')),
    for(final report in _reports)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('${_text(report.data()['kind'])} · ${_text(report.data()['reason'])}',style:Theme.of(context).textTheme.titleMedium),
      Text('الحالة: ${_text(report.data()['status'])}'),
      Text('المرجع: ${_text(report.data()['id'])}'),
      if(report.data()['note'] is String&&report.data()['note']!='')Text(_text(report.data()['note'])),
      Wrap(spacing:8,children:[for(final entry in const {'in_review':'قيد المراجعة','resolved':'تمت المعالجة','dismissed':'مرفوض'}.entries)TextButton(onPressed:_reviewing!=null||_busy?null:()=>_review(report.id,entry.key),child:Text(entry.value))])
    ]))),
    if(_error!=null)TextButton(onPressed:()=>_load(),child:Text(_error!)),
    if(_busy)const Center(child:CircularProgressIndicator()),
    if(_hasMore&&!_busy)TextButton(onPressed:()=>_load(),child:const Text('المزيد')),
  ])));
}
