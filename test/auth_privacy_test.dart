import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:nba_markt/features/chat/presentation/widgets/private_chat_image.dart';

void main() {
  testWidgets(
    'password reset page validates email and requests a link, never a fake code',
    (tester) async {
      final sent = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: ForgotPasswordPage(
            sendReset: (email) async {
              sent.add(email);
            },
          ),
        ),
      );
      await tester.tap(find.text('Send reset link'));
      await tester.pump();
      expect(sent, isEmpty);
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('reset-email')),
        'example@example.invalid',
      );
      await tester.tap(find.text('Send reset link'));
      await tester.pumpAndSettle();
      expect(sent, ['example@example.invalid']);
      expect(
        find.textContaining('If this address is registered'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'failed request does not report a password reset email was sent',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ForgotPasswordPage(
            initialEmail: 'example@example.invalid',
            sendReset: (_) async => throw StateError('offline'),
          ),
        ),
      );
      await tester.tap(find.text('Send reset link'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Could not request a reset link'),
        findsOneWidget,
      );
      expect(
        find.textContaining('If this address is registered'),
        findsNothing,
      );
    },
  );

  test(
    'private attachment path bound to chat and sender; deny arbitrary paths',
    () {
      const file = '0123456789abcdef0123456789abcdef';
      expect(
        validChatImagePath('chat_images/chat/sender/$file', 'chat', 'sender'),
        isTrue,
      );
      expect(
        validChatImagePath('chat_images/other/sender/$file', 'chat', 'sender'),
        isFalse,
      );
      expect(
        validChatImagePath('chat_images/chat/other/$file', 'chat', 'sender'),
        isFalse,
      );
      expect(validChatImagePath('/tmp/private', 'chat', 'sender'), isFalse);
      expect(isLegacyChatImageUrl('https://example.invalid/chat.jpg'), isFalse);
      expect(
        isLegacyChatImageUrl(
          'https://firebasestorage.googleapis.com/v0/b/nashwanapp-8c598.appspot.com/o/chat_images%2Fold.jpg?alt=media&token=old',
        ),
        isTrue,
      );
      expect(
        isLegacyChatImageUrl(
          'https://firebasestorage.googleapis.com/v0/b/nashwanapp-8c598.appspot.com/o/private%2Ffile?alt=media',
        ),
        isFalse,
      );
    },
  );
}
