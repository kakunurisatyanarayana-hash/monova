/// A finding from the user's own records. Every insight says why it was raised.
enum InsightSeverity { urgent, watch, info }

class Insight {
  const Insight({
    required this.severity,
    required this.title,
    required this.why,
    required this.verified,
    this.nextStep,
    this.route,
  });

  final InsightSeverity severity;
  final String title;

  /// Plain-language reason, quoting the numbers that produced it.
  final String why;

  /// True only when every number comes from recorded entries and dates.
  /// False when an estimate (for example, average daily spending) was used.
  final bool verified;

  /// What the user can do now, if anything.
  final String? nextStep;

  /// The screen where the user can act on it.
  final String? route;
}
