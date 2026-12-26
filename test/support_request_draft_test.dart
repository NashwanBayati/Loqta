import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/features/support/services/support_chat_service.dart';

void main() {
  test('support draft trims input and preserves category', () {
    final draft = SupportRequestDraft(
      category: SupportCategory.complaint,
      subject: ' شكوى ',
      details: '  التفاصيل  ',
    );
    expect(draft.subject, 'شكوى');
    expect(draft.details, 'التفاصيل');
    expect(draft.category.name, 'complaint');
  });

  test('support draft rejects whitespace and oversized content', () {
    SupportRequestDraft draft(String subject, String details) =>
        SupportRequestDraft(
          category: SupportCategory.support,
          subject: subject,
          details: details,
        );
    expect(() => draft(' ', 'details'), throwsArgumentError);
    expect(() => draft('subject', ' '), throwsArgumentError);
    expect(
      () => draft(List.filled(121, 'x').join(), 'details'),
      throwsArgumentError,
    );
    expect(
      () => draft('subject', List.filled(2001, 'x').join()),
      throwsArgumentError,
    );
    expect(
      draft(
        List.filled(120, 'x').join(),
        List.filled(2000, 'x').join(),
      ).details.length,
      2000,
    );
  });
}
