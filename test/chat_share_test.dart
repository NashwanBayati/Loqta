import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/core/utils/whatsapp_number.dart';
import 'package:nba_markt/core/utils/public_listing_location.dart';
import 'package:nba_markt/core/widgets/whatsapp_contact_dialog.dart';
import 'package:nba_markt/features/chat/presentation/widgets/chat_quick_actions.dart';
import 'package:nba_markt/features/chat/presentation/widgets/chat_list_item.dart';

void main() {
  test('Iraqi default, Arabic input, international country and digits-only link', () {
    final local = WhatsAppNumber.parse('٠٧٩٠ ١٢٣ ٤٥٦٧');
    expect(local?.e164, '+9647901234567');
    expect(local?.link, 'https://wa.me/9647901234567');
    expect(WhatsAppNumber.parse('00964 7901234567')?.digits, '9647901234567');
    expect(WhatsAppNumber.parse('+49 151 23456789')?.region.iso, 'DE');
    expect(WhatsAppNumber.parse('015123456789', regionIso: 'DE')?.e164, '+4915123456789');
    expect(WhatsAppNumber.parse('abc7901234567'), isNull);
    expect(WhatsAppNumber.parse('123'), isNull);
  });
  test('Approximate public coordinates and privacy-safe inbox previews', () {
    expect(approximatePublicCoordinate(33.3152, latitude:true), 33.3);
    expect(approximatePublicCoordinate(44.3661, latitude:false), 44.35);
    expect(approximatePublicCoordinate(double.nan, latitude:true), isNull);
    expect(chatPreviewText('https://wa.me/9647901234567', isLocation:false, arabic:true), 'رقم واتساب مشترك');
    expect(chatPreviewText('33.11111,44.1234', isLocation:true, arabic:false), '📍 Shared location');
  });
  testWidgets('Saved locations are disabled when absent and direct action works', (tester) async {
    ChatShareLocation? selected;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:ChatQuickActions(
      homeAvailable:true, workAvailable:false,busy:false,whatsappSaved:false,
      onLocation:(value)=>selected=value,onWhatsApp:(){},onImage:(){},
    ))));
    await tester.tap(find.byKey(const Key('chat-share-work')));
    expect(selected,isNull);
    await tester.tap(find.byKey(const Key('chat-share-home')));
    expect(selected,ChatShareLocation.home);
  });
  testWidgets('WhatsApp input defaults to Iraq; save consent defaults off', (tester) async {
    WhatsAppContactChoice? result;
    await tester.pumpWidget(MaterialApp(home:Builder(builder:(context)=>Scaffold(body:TextButton(
      onPressed:() async { result=await showWhatsAppContactDialog(context,recipient:'Test'); },
      child: const Text('open'),
    )))));
    await tester.tap(find.text('open')); await tester.pumpAndSettle();
    expect(find.text('Iraq (+964)'),findsOneWidget);
    expect(tester.widget<CheckboxListTile>(find.byKey(const Key('whatsapp-save-consent'))).value,isFalse);
    await tester.enterText(find.byKey(const Key('whatsapp-input')),'07901234567'); await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('whatsapp-confirm'))); await tester.pumpAndSettle();
    expect(result?.number.e164,'+9647901234567');
    expect(result?.saveToProfile,isFalse);
  });
}
