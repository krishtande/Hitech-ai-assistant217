/// Time-of-day friendly greeting helper personalized with the user's name.
class GreetingHelper {
  const GreetingHelper._();

  static String timeOfDay({DateTime? now}) {
    final hour = (now ?? DateTime.now()).hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static String greetingFor({String? userName, DateTime? now}) {
    final base = timeOfDay(now: now);
    final clean = (userName ?? '').trim();
    if (clean.isEmpty) return base;
    return '$base, $clean';
  }
}
