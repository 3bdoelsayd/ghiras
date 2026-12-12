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
    var pages = 0;
    var progress = 0;
    var title = '';
    var bookmarks = 0;

    try {
      final box = await Hive.openBox('khatmah_box');
      final data = box.get('khatmat_list', defaultValue: []);
      if (data is List) {
        final allPages = <int>{};
        for (final raw in data) {
          if (raw is! Map) continue;
          final map = Map<String, dynamic>.from(raw);
          final read = <int>{
            for (final p in (map['readPages'] as List? ?? const []))
              if (p is num) p.toInt(),
          };
          allPages.addAll(read);
          if (read.length >= 604) completed++;
        }
        pages = allPages.length;

        // الختمة الجارية: اللي لسه ما خلصتش وأحدث واحدة.
        Map<String, dynamic>? active;
        for (final raw in data) {
          if (raw is! Map) continue;
          final map = Map<String, dynamic>.from(raw);
          final read = (map['readPages'] as List? ?? const []).length;
          if (read >= 604) continue;
          active ??= map;
        }
        if (active != null) {
          final read = (active['readPages'] as List? ?? const []).length;
          progress = ((read / 604) * 100).round().clamp(0, 100);
          title = (active['title'] ?? '').toString();
        }
      }
    } catch (_) {
      // الصندوق لسه ما اتفتحش أو البيانات قديمة: بنعرض أصفار.
    }

    try {
      final settings = Hive.box('settings');
      final list = settings.get('ayah_bookmarks', defaultValue: []);
      if (list is List) bookmarks = list.length;
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _completedKhatmahs = completed;
      _pagesRead = pages;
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
                    'الأرقام دي بتتحدّث لما تقرا صفحة في المصحف وتعلّمها في ختمة، '
                    'ولما تعلّم على آية.',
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
          Text(icon, style: TextStyle(fontSize: 28.sp)),
          SizedBox(height: 8.h),
          Text(
            value,
            style: TextStyle(
              fontSize: 24.sp,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            label,
            style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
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
