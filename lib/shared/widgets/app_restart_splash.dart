import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// شاشة البداية اللي بتغطي الشاشة وقت تغيير المظهر.
///
/// الألوان هنا قيم ثابتة بتتقرأ وقت بناء الصفحة، فبعض الصفحات كانت بتفضل
/// بلون الوضع القديم لحد ما تتقفل وتتفتح. عشان كده لما الوضع يتغير بنبني
/// التطبيق من أوله، والشاشة دي بتغطي اللحظة دي عشان التحويل ما يبانش كأن
/// التطبيق وقع.
class AppRestartSplash extends StatelessWidget {
  const AppRestartSplash({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.palette;
    return SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [palette.primary, palette.secondary],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_rounded,
                  size: 64, color: palette.onPrimary),
              const SizedBox(height: 18),
              Text(
                'غِراس',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: palette.onPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'بنجهّز الشكل الجديد...',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14,
                  color: palette.onPrimary.withOpacity(0.85),
                ),
              ),
              const SizedBox(height: 26),
              SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: palette.onPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
