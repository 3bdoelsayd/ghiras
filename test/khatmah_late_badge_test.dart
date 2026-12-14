import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/khatmah/data/khatmah_model.dart';

/// شارة «متأخر X يوم»: ختمة جديدة اتعملت النهاردة ما تتعلّمش متأخرة، والتأخير
/// بيتحسب على الأيام الكاملة اللي فاتت بس.
void main() {
  KhatmahModel make({required int startedDaysAgo, required int read}) =>
      KhatmahModel(
        id: 'k1',
        title: 'ختمة',
        startDate: DateTime.now().subtract(Duration(days: startedDaysAgo)),
        durationDays: 30,
        initialPage: 1,
        lastReadPage: read == 0 ? 1 : read,
        readPages: [for (var i = 1; i <= read; i++) i],
      );

  test('ختمة جديدة اتعملت النهاردة: مش متأخرة', () {
    final m = make(startedDaysAgo: 0, read: 1);
    expect(m.pagesPerDay, 21);
    expect(m.pagesBehind, 0);
    expect(m.daysBehind, 0);
    expect(m.isLagging, isFalse);
  });

  test('ختمة جديدة بلسه مفيش صفحات مسجلة: مش متأخرة', () {
    final m = make(startedDaysAgo: 0, read: 0);
    expect(m.isLagging, isFalse);
    expect(m.daysBehind, 0);
  });

  test('يوم كامل فات والورد ما اتقراش: متأخر يوم واحد', () {
    final m = make(startedDaysAgo: 1, read: 1);
    expect(m.daysBehind, 1);
    expect(m.isLagging, isTrue);
  });

  test('١٣ يوم فاتوا و٤١ صفحة متسجلة: متأخر ١٢ يوم مش ١٣', () {
    final m = make(startedDaysAgo: 13, read: 41);
    expect(m.daysBehind, 12);
  });

  test('ماشي في المعاد: مفيش تأخير', () {
    final m = make(startedDaysAgo: 13, read: 273);
    expect(m.pagesBehind, 0);
    expect(m.isLagging, isFalse);
  });
}
