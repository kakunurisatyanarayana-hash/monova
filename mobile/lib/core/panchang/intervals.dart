import 'astro/time_scale.dart';

/// A stretch of time during which an element keeps one value.
class ElementSpan {
  const ElementSpan({required this.index, required this.start, required this.end});

  /// The element's index (for example tithi 1–30, or nakshatra 0–26). Its name comes from [Elements].
  final int index;

  /// Start, in UTC. For the first span this may be earlier than the window that was asked for.
  final DateTime start;

  /// End, in UTC.
  final DateTime end;
}

/// Converts a JDE (TT) to a UTC [DateTime].
DateTime utcFromJde(double jde) {
  final deltaT = deltaTSeconds(decimalYearFromJd(jde)) / 86400.0;
  return dateTimeFromJulianDayUt(jde - deltaT);
}

/// Finds every stretch between [jdeStart] and [jdeEnd] during which [indexOf] is constant, and the exact
/// instants where it changes (to about a second, by bisection).
///
/// Sampling is every 30 minutes. The Panchang elements change at most once in that time (the slowest is a
/// karana, which lasts several hours), so no change is missed.
List<ElementSpan> spansBetween(int Function(double jde) indexOf, double jdeStart, double jdeEnd) {
  const step = 30.0 / (24 * 60);
  const tolerance = 1.0 / 86400.0;
  final spans = <ElementSpan>[];

  var current = indexOf(jdeStart);
  var spanStart = jdeStart;
  var t = jdeStart;
  while (t < jdeEnd) {
    final next = (t + step) < jdeEnd ? t + step : jdeEnd;
    final value = indexOf(next);
    if (value != current) {
      // Bisect for the first instant at which the value is no longer [current].
      var lo = t, hi = next;
      while (hi - lo > tolerance) {
        final mid = 0.5 * (lo + hi);
        if (indexOf(mid) == current) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      final boundary = hi;
      spans.add(ElementSpan(index: current, start: utcFromJde(spanStart), end: utcFromJde(boundary)));
      current = value;
      spanStart = boundary;
    }
    t = next;
  }
  spans.add(ElementSpan(index: current, start: utcFromJde(spanStart), end: utcFromJde(jdeEnd)));
  return spans;
}
