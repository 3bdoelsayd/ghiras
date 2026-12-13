import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:hive/hive.dart';

/// شاشة الإحصائيات: كل رقم هنا جاي من بيانات محفوظة فعلًا على الجهاز.
///
/// المصدر الوحيد اللي التطبيق بيحفظه دلوقتي:
/// - صندوق `khatmah_box` مفتاح `khatmat_list`: قائمة الختمات، وكل ختمة فيها
///   `readPages` (الصفحات اللي اتقرت) و`lastReadPage`.
/// - صندوق `settings` مفتاح `ayah_bookmarks`: الآيات المعلّم عليها.
///
/// مفيش أي تخزين لصفحات التسميع ولا الأخطاء ولا ساعات الاستماع ولا السلاسل
/// اليومية، فالبطاقات دي اتشالت بدل ما تتعرض بأرقام وهمية.
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({Key? key}) : super(key: key);

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  bool _loading = true;
  int _completedKhatmahs = 0;
  int _pagesRead = 0;
  int _currentProgress = 0;
  String _currentTitle = '';
  int _bookmarks = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var completed = 0;
    final pages = <int>{};
    var progress = 0;
    var title = '';
    var bookmarks = 0;

    try {
      final box = await Hive.openBox('khatmah_box');
      final data = box.get('khatmat_list', defaultValue: []);
      if (data is List) {
        // الختمة الجارية: أول ختمة لسه ما خلصتش.
        Map<String, dynamic>? active;
        for (final raw in data) {
          if (raw is! Map) continue;
          final map = Map<String, dynamic>.from(raw);
          final read = <int>{
            // أرقام الصفحات بتتقص على ١..٦٠٤: بيانات قديمة ممكن يكون فيها
            // ٦٠٥ من العداد القديم، وما ينفعش تتحسب صفحة زيادة.
            for (final p in (map['readPages'] as List? ?? const []))
              if (p is num) p.toInt().clamp(1, 604),
          };
          pages.addAll(read);
          // ختمة قديمة ممكن يكون آخر وقوف فيها ٦٠٤ وبعض الصفحات مش مسجلة
          // (زي الحالة اللي كانت بتوقع على صفحة ٦٠٥). نفس قاعدة
          // `KhatmahModel.isComplete`: ٦٠٤ صفحة مسجلة أو وقوف على ٦٠٤.
          final lastRead = (map['lastReadPage'] is num)
              ? (map['lastReadPage'] as num).toInt()
              : 0;
          if (read.length >= 604 || lastRead >= 604) {
            completed++;
            continue;
          }
          active ??= map;
        }
        if (active != null) {
          // التقدم بيتحرك بزرار «أتممت القراءة» بس — الصفحات اللي هو سجّلها
          // بنفسه. آخر صفحة وقف عليها بتتحفظ للموضع بس، مش محسوبة كإنجاز.
          final read = <int>{
            for (final p in (active['readPages'] as List? ?? const []))
              if (p is num) p.toInt().clamp(1, 604),
          };
          progress = ((read.length / 604) * 100).round().clamp(0, 100);
          title = (active['title'] ?? '').toString();
        }
      }
    } catch (_) {
      // الصندوق لسه ما اتفتحش أو البيانات قديمة: بنعرض أصفار.
    }

    try {
      final settings = Hive.box('settings');
      // الآيات المعلّم عليها: دي حاجة بيعملها بنفسه، فبتتحسب.
      final list = settings.get('ayah_bookmarks', defaultValue: []);
      if (list is List) bookmarks = list.length;

      // الختمات اللي خلصت بتتشال من `khatmat_list` عند الإتمام، والعدّاد
      // بيتحفظ في `total_completed_khatmat`. من غير السطر ده الشاشة كانت
      // بتقول صفر ختمة مكتملة حتى بعد ما يختم.
      final savedCompleted =
          settings.get('total_completed_khatmat', defaultValue: 0);
      if (savedCompleted is int) completed += savedCompleted;

      // الصفحات اللي قراها بره الختمة (المصحف العادي) بتتحفظ يوم بيوم في
      // `wird_pages_yyyy-MM-dd`، فبتتضاف لنفس المجموع من غير تكرار.
      for (final key in settings.keys) {
        if (key is! String || !key.startsWith('wird_pages_')) continue;
        final val = settings.get(key);
        if (val is List) {
          for (final p in val) {
            if (p is num) pages.add(p.toInt().clamp(1, 604));
          }
        }
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _completedKhatmahs = completed;
      _pagesRead = pages.length;
      _currentProgress = progress;
      _currentTitle = title;
      _bookmarks = bookmarks;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text(
          'الإحصائيات',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFF1A5F4A),
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProgressCard(),
                  SizedBox(height: 16.h),
                  _buildSectionTitle('📖 إحصائيات القراءة'),
                  SizedBox(height: 12.h),
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard('📚', 'ختمات مكتملة',
                            '$_completedKhatmahs', const Color(0xFF1A5F4A)),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: _buildStatCard('📖', 'صفحات مقروءة',
                            '$_pagesRead', const Color(0xFF3498DB)),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.h),
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard('🔖', 'آيات معلّم عليها',
                            '$_bookmarks', const Color(0xFFD9B65E)),
                      ),
                      SizedBox(width: 12.w),
                      const Expanded(child: SizedBox.shrink()),
                    ],
                  ),
                  SizedBox(height: 24.h),
                  Text(
                    'الأرقام دي بتتحدّث لما تقرا صفحة وتدوس «أتممت القراءة»، '
                    'ولما تخلّص ختمة، ولما تعلّم على آية.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildProgressCard() {
    return Container(
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A5F4A), Color(0xFF0E3A2C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _currentTitle.isEmpty ? 'مفيش ختمة جارية' : 'الختمة الجارية: $_currentTitle',
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.white70,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              Text(
                '$_currentProgress%',
                style: TextStyle(
                  fontSize: 32.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              Text(
                'من ٦٠٤ صفحة',
                style: TextStyle(fontSize: 12.sp, color: Colors.white54),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(8.r),
            child: LinearProgressIndicator(
              value: _currentProgress / 100,
              minHeight: 8.h,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFD9B65E)),
            ),
          ),
        ],
      ),
    );
  }

  /// `.sp` بتكبر مع شاشة التابلت لحد ما الكارت نفسه يبقى ضخم. بنسقّف
  /// الحجم عند حد معقول عشان الأيقونة والنص يفضلوا متوازنين.
  static double _capped(double size, double max) => size > max ? max : size;

  Widget _buildStatCard(String icon, String label, String value, Color color) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // الأيقونة بحجم منطقي ثابت: `.sp` بتتكبّر مع شاشة التابلت فكانت
          // بتطلع أكبر من الكارت نفسه.
          SizedBox(
            height: 36,
            child: Center(
              child: Text(
                icon,
                style: const TextStyle(fontSize: 30),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            value,
            style: TextStyle(
              fontSize: _capped(24.sp, 34),
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            label,
            style: TextStyle(
                fontSize: _capped(12.sp, 15), color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 18.sp,
        fontWeight: FontWeight.bold,
        color: const Color(0xFF2C3E50),
      ),
    );
  }
}
