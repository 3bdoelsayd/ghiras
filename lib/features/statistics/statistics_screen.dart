import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'models/quran_statistics.dart';

/// شاشة الإحصائيات الشاملة
class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // بيانات تجريبية - يجب استبدالها ببيانات حقيقية من قاعدة البيانات
    final stats = QuranStatistics(
      totalPagesRead: 150,
      totalAyahsRead: 2500,
      totalReadingHours: 25.5,
      totalPagesTasmee: 50,
      totalMistakes: 120,
      tasmeeAccuracy: 85.5,
      totalListeningHours: 15.0,
      currentStreak: 7,
      longestStreak: 15,
      completedKhatmahs: 2,
      currentKhatmahProgress: 45,
    );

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
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // بطاقة السلاسل
            _buildStreakCard(stats),
            SizedBox(height: 16.h),

            // بطاقات الإحصائيات الرئيسية
            _buildMainStatsGrid(stats),
            SizedBox(height: 16.h),

            // إحصائيات القراءة
            _buildSectionTitle('📖 إحصائيات القراءة'),
            SizedBox(height: 12.h),
            _buildReadingStats(stats),
            SizedBox(height: 16.h),

            // إحصائيات التسميع
            _buildSectionTitle('🎯 إحصائيات التسميع'),
            SizedBox(height: 12.h),
            _buildTasmeeStats(stats),
            SizedBox(height: 16.h),

            // إحصائيات الاستماع
            _buildSectionTitle('🎧 إحصائيات الاستماع'),
            SizedBox(height: 12.h),
            _buildListeningStats(stats),
            SizedBox(height: 16.h),

            // الإنجازات
            _buildSectionTitle('🏆 الإنجازات'),
            SizedBox(height: 12.h),
            _buildAchievements(),
          ],
        ),
      ),
    );
  }

  Widget _buildStreakCard(QuranStatistics stats) {
    return Container(
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A5F4A), Color(0xFF2ECC71)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStreakItem('🔥', 'السلسلة الحالية', '${stats.currentStreak} يوم'),
          Container(width: 1, height: 50.h, color: Colors.white30),
          _buildStreakItem('💎', 'أطول سلسلة', '${stats.longestStreak} يوم'),
        ],
      ),
    );
  }

  Widget _buildStreakItem(String icon, String label, String value) {
    return Column(
      children: [
        Text(icon, style: TextStyle(fontSize: 32.sp)),
        SizedBox(height: 8.h),
        Text(
          label,
          style: TextStyle(
            color: Colors.white70,
            fontSize: 12.sp,
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          value,
          style: TextStyle(
            color: Colors.white,
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildMainStatsGrid(QuranStatistics stats) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12.h,
      crossAxisSpacing: 12.w,
      childAspectRatio: 1.5,
      children: [
        _buildStatCard(
          '📚',
          'ختمات مكتملة',
          '${stats.completedKhatmahs}',
          const Color(0xFF3498DB),
        ),
        _buildStatCard(
          '📖',
          'صفحات مقروءة',
          '${stats.totalPagesRead}',
          const Color(0xFF9B59B6),
        ),
        _buildStatCard(
          '🎯',
          'صفحات تسميع',
          '${stats.totalPagesTasmee}',
          const Color(0xFFE67E22),
        ),
        _buildStatCard(
          '⏰',
          'ساعات قراءة',
          '${stats.totalReadingHours.toStringAsFixed(1)}',
          const Color(0xFF1ABC9C),
        ),
      ],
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
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.grey[600],
            ),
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

  Widget _buildReadingStats(QuranStatistics stats) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        children: [
          _buildStatRow('صفحات مقروءة', '${stats.totalPagesRead} صفحة'),
          Divider(height: 24.h),
          _buildStatRow('آيات مقروءة', '${stats.totalAyahsRead} آية'),
          Divider(height: 24.h),
          _buildStatRow('ساعات القراءة', '${stats.totalReadingHours.toStringAsFixed(1)} ساعة'),
          Divider(height: 24.h),
          _buildProgressRow(
            'الختمة الحالية',
            stats.currentKhatmahProgress / 100,
            '${stats.currentKhatmahProgress}%',
          ),
        ],
      ),
    );
  }

  Widget _buildTasmeeStats(QuranStatistics stats) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        children: [
          _buildStatRow('صفحات تسميع', '${stats.totalPagesTasmee} صفحة'),
          Divider(height: 24.h),
          _buildStatRow('إجمالي الأخطاء', '${stats.totalMistakes} خطأ'),
          Divider(height: 24.h),
          _buildProgressRow(
            'دقة التسميع',
            stats.tasmeeAccuracy / 100,
            '${stats.tasmeeAccuracy.toStringAsFixed(1)}%',
            color: stats.tasmeeAccuracy >= 80
              ? const Color(0xFF2ECC71)
              : const Color(0xFFE74C3C),
          ),
          Divider(height: 24.h),
          _buildStatRow(
            'متوسط الأخطاء لكل صفحة',
            stats.totalPagesTasmee > 0
                ? '${(stats.totalMistakes / stats.totalPagesTasmee).toStringAsFixed(1)} خطأ'
                : '0 خطأ',
          ),
        ],
      ),
    );
  }

  Widget _buildListeningStats(QuranStatistics stats) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        children: [
          _buildStatRow(
            'ساعات الاستماع',
            '${stats.totalListeningHours.toStringAsFixed(1)} ساعة',
          ),
          Divider(height: 24.h),
          _buildStatRow(
            'متوسط الاستماع اليومي',
            '${(stats.totalListeningHours / 30).toStringAsFixed(1)} ساعة',
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[700],
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF2C3E50),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressRow(String label, double progress, String text, {Color? color}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[700],
              ),
            ),
            Text(
              text,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.bold,
                color: color ?? const Color(0xFF1A5F4A),
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        ClipRRect(
          borderRadius: BorderRadius.circular(10.r),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8.h,
            backgroundColor: Colors.grey[200],
            valueColor: AlwaysStoppedAnimation<Color>(
              color ?? const Color(0xFF1A5F4A),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAchievements() {
    final achievements = [
      ('🏆', 'ختمة كاملة', 'أتممت قراءة القرآن الكريم'),
      ('⭐', 'حافظ متقن', 'سمّعت 50 صفحة بدقة 90%+'),
      ('🔥', 'المثابر', 'قرأت لمدة 7 أيام متواصلة'),
      ('📚', 'قارئ نشيط', 'قرأت 100 صفحة'),
    ];

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        children: achievements.map((achievement) {
          return Padding(
            padding: EdgeInsets.only(bottom: 16.h),
            child: Row(
              children: [
                Container(
                  width: 50.w,
                  height: 50.w,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F9FF),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Center(
                    child: Text(
                      achievement.$1,
                      style: TextStyle(fontSize: 24.sp),
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        achievement.$2,
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF2C3E50),
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        achievement.$3,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
