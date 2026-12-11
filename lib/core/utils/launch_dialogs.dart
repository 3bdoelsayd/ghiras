/// قرار النوافذ اللي بتظهر مع فتح التطبيق.
///
/// - نافذة الدعم كل [supportEvery] فتحات.
/// - كارت الدعاء كل [duaEvery] فتحات.
/// - لو الاتنين مستحقين في نفس الفتحة: الدعم بيظهر، والكارت بيتأجل للفتحة
///   اللي بعدها. ما ينفعش يظهروا ورا بعض في نفس الفتحة.
class LaunchDialogs {
  const LaunchDialogs({
    required this.support,
    required this.dua,
    required this.duaPending,
  });

  /// نافذة الدعم مستحقة في الفتحة دي.
  final bool support;

  /// كارت الدعاء مستحق في الفتحة دي.
  final bool dua;

  /// الكارت اتأجل: لازم نخزّن إنه مستحق للفتحة الجاية.
  final bool duaPending;

  static const int supportEvery = 5;
  static const int duaEvery = 10;

  /// [openCount] عدد فتحات التطبيق بعد ما حسبنا الفتحة دي (يبدأ من ١)،
  /// و[pending] يعني إن الكارت كان اتأجل من فتحة فاتت.
  factory LaunchDialogs.forOpen({required int openCount, required bool pending}) {
    final support = openCount % supportEvery == 0;
    final due = openCount % duaEvery == 0 || pending;
    if (support && due) {
      return const LaunchDialogs(support: true, dua: false, duaPending: true);
    }
    return LaunchDialogs(support: support, dua: due, duaPending: false);
  }
}
