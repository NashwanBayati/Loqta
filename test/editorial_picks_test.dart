import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/models/product.dart';
import 'package:nba_markt/core/models/service.dart';
import 'package:nba_markt/core/services/editorial_picks_service.dart';
import 'package:nba_markt/core/widgets/editorial_picks_section.dart';
import 'package:nba_markt/core/widgets/paid_boost_confirmation.dart';

final now = DateTime.utc(2026, 12, 26, 12);
Product product(String id, {DateTime? expiry, bool inStock=true, bool boosted=false}) =>
    Product(id: id, name:'Product $id', description:'Synthetic', price:50,
      imageUrl:'',images:const [],category:'other',brand:'',city:'Baghdad',
      sizes:const [],colors:const [],rating:0,reviewCount:0,
      isInStock:inStock,isFavorite:false,tags:const [],
      expiresAt:expiry,isBoosted:boosted,boostUntil:boosted?now.add(const Duration(days:1)):null);
Service service(String id) => Service(id:id,ownerId:'owner',images:const [],
    title:'Service $id', description:'Synthetic',name:'Test',city:'Baghdad',
    age:0,experienceYears:0,contact:'',hasTeam:false,hasCar:false,
    salary:'حسب الاتفاق',postedAt:now);
EditorialPick pick(String id, {EditorialListingKind kind=EditorialListingKind.product,
    Duration start=const Duration(hours:-1),Duration end=const Duration(hours:1)}) =>
    EditorialPick(kind:kind,listingId:id,
      startsAt:now.add(start),expiresAt:now.add(end));

void main() {
  test('strict four-field metadata and deterministic typed identity',(){
    final p=pick('x');
    expect(EditorialPick.decode(p.key,p.toFirestore())?.listingId,'x');
    expect(EditorialPick.decode('service_x',p.toFirestore()),isNull);
    expect(EditorialPick.decode(p.key,{...p.toFirestore(),'phone':'secret'}),isNull);
    expect(EditorialPick.decode(p.key,{...p.toFirestore(),'startsAt':'bad'}),isNull);
    expect(EditorialPick.decode(p.key,{...p.toFirestore(),
      'expiresAt':Timestamp.fromDate(now.add(const Duration(days:31)))}),isNull);
    expect(EditorialPick.validId('../x'),isFalse);
  });
  test('selection respects type, filter, active window, listing availability; boosts alone do not count',(){
    final p=product('same'),s=service('same'),paid=product('paid',boosted:true);
    final items=[p,s,paid,product('expired',expiry:now),product('out',inStock:false)];
    final picks=[pick('same'),pick('same',kind:EditorialListingKind.service),
      pick('expired'),pick('out'),pick('missing'),pick('paid',start:const Duration(hours:1),end:const Duration(hours:2))];
    final selected=EditorialPick.select(picks,items,now);
    expect(selected,containsAll([p,s]));
    expect(selected.length,2);
    expect(EditorialPick.select(picks,[s],now),[s]);
    expect(EditorialPick.select([pick('same',end:Duration.zero)],[p],now),isEmpty);
    expect(EditorialPick.select([],items,now),isEmpty);
    expect(items.length,5);
  });
  testWidgets('future start and expiration update the idle carousel', (tester) async {
    final stream=StreamController<List<EditorialPick>>();
    var current=now;
    final p=product('p');
    final List<Object> listings=[p];
    Widget screen()=>MaterialApp(home:Scaffold(body:EditorialPicksSection(
      items:listings,picks:stream.stream,clock:()=>current,
      sourceStatus:(_)=>Stream.value(const EditorialSourceStatus(available:true)),
      itemBuilder:(context,item)=>Text((item as Product).name),
    )));
    // The timer changes membership without any new Firestore snapshot.
    await tester.pumpWidget(screen());
    stream.add([pick('p',start:const Duration(seconds:2),end:const Duration(seconds:5))]);
    await tester.pump();
    expect(find.text('Posts worth seeing'),findsNothing);
    current=now.add(const Duration(seconds:2)); await tester.pump(const Duration(seconds:2));
    expect(find.text('Posts worth seeing'),findsOneWidget);
    expect(find.text('Product p'),findsOneWidget);
    current=now.add(const Duration(seconds:5)); await tester.pump(const Duration(seconds:3));
    expect(find.text('Posts worth seeing'),findsNothing);
    await tester.pumpWidget(const SizedBox());
    unawaited(stream.close());
    await tester.pump();
  });
  testWidgets('deleted or changed source immediately hides cached product',
    (tester) async {
      final picks=StreamController<List<EditorialPick>>();
      final source=StreamController<EditorialSourceStatus>();
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:EditorialPicksSection(
        items:[product('p')], picks:picks.stream, clock:()=>now,
        sourceStatus:(_)=>source.stream,
        itemBuilder:(context,item)=>Text((item as Product).name),
      ))));
      picks.add([pick('p')]);
      await tester.pumpAndSettle();
      expect(find.text('Product p'),findsNothing);
      source.add(const EditorialSourceStatus(available:true));
      await tester.pumpAndSettle();
      expect(find.text('Product p'),findsOneWidget);
      source.add(const EditorialSourceStatus(available:false));
      await tester.pumpAndSettle();
      expect(find.text('Product p'),findsNothing);
      await tester.pumpWidget(const SizedBox());
      unawaited(picks.close());
      unawaited(source.close());
      await tester.pump();
    });
  test('source status fails closed for deletion, expiry and malformed dates',(){
    expect(EditorialSourceStatus.decode(EditorialListingKind.product,null).visibleAt(now),isFalse);
    expect(EditorialSourceStatus.decode(EditorialListingKind.product,{'name':'Original','isInStock':false}).visibleAt(now),isFalse);
    expect(EditorialSourceStatus.decode(EditorialListingKind.service,{'title':'Original','expiresAt':'bad'}).visibleAt(now),isFalse);
    expect(EditorialSourceStatus.decode(EditorialListingKind.service,{'title':'Original','expiresAt':Timestamp.fromDate(now)}).visibleAt(now),isFalse);
    expect(EditorialSourceStatus.decode(EditorialListingKind.product,{'name':'Original','isInStock':true}).visibleAt(now),isTrue);
  });
  testWidgets('paid promotion confirmation displays duration/price and supports cancellation',
    (tester) async {
      bool? confirmed;
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(
        builder:(context)=>TextButton(onPressed:() async {
          confirmed=await confirmPaidBoost(context,balance:50);
        },child:const Text('Boost')),
      ))));
      await tester.tap(find.text('Boost'));await tester.pumpAndSettle();
      expect(find.textContaining('30 coins will be deducted'),findsOneWidget);
      expect(find.textContaining('24 hours'),findsOneWidget);
      expect(find.textContaining('50'),findsOneWidget);
      await tester.tap(find.text('Cancel'));await tester.pumpAndSettle();
      expect(confirmed,isFalse);
      await tester.tap(find.text('Boost'));await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm 30 coins'));await tester.pumpAndSettle();
      expect(confirmed,isTrue);
    });
}
