/// Category identifiers are persisted independently of the displayed locale.
enum SupportCategory {
  complaint,
  suggestion,
  support;

  String get title => switch (this) {
    SupportCategory.complaint => 'شكوى',
    SupportCategory.suggestion => 'اقتراح تطوير',
    SupportCategory.support => 'دعم فني',
  };
}

class SupportRequestDraft {
  final SupportCategory category;
  final String subject;
  final String details;

  SupportRequestDraft({
    required this.category,
    required String subject,
    required String details,
  }) : subject = subject.trim(),
       details = details.trim() {
    if (this.subject.isEmpty || this.subject.length > 120) {
      throw ArgumentError('Subject must contain 1–120 characters');
    }
    if (this.details.isEmpty || this.details.length > 2000) {
      throw ArgumentError('Details must contain 1–2000 characters');
    }
  }
}
