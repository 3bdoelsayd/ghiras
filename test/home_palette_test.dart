import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ghiras/core/constants/app_colors.dart';
import 'package:ghiras/features/home/home_screen.dart';

void main() {
  group('الوضع الفاتح في الرئيسية زي ما هو بالحرف', () {
    setUp(() => AppColors.setDark(false));

    test('كل قيمة بترجع نفس قيمة اللوحة العامة', () {
      const light = AppPalette.light;
      expect(HomePalette.bg, light.background);
      expect(HomePalette.card, light.surface);
      expect(HomePalette.cardGrad1, light.prayerCardGrad1);
      expect(HomePalette.cardGrad2, light.prayerCardGrad2);
      expect(HomePalette.sunken, light.background);
      expect(HomePalette.text, light.textPrimary);
      expect(HomePalette.textMuted, light.textSecondary);
      expect(HomePalette.accent, light.primary);
    });
  });

  group('الوضع الداكن: رمادي غامق وأخضر غامق هادي', () {
    setUp(() => AppColors.setDark(true));

    test('الخلفية رمادي غامق مش أسود', () {
      expect(HomePalette.bg, const Color(0xFF212524));
      // luminance فوق الأسود بواضح
      expect(HomePalette.bg.computeLuminance(), greaterThan(0.010));
    });

    test('الكروت أخضر غامق هادي', () {
      expect(HomePalette.card, const Color(0xFF2B4438));
      expect(HomePalette.cardGrad1, const Color(0xFF2F4C40));
      expect(HomePalette.cardGrad2, const Color(0xFF21362C));
      // أخضر: القناة الخضراء هي الأعلى
      final c = HomePalette.card;
      expect(c.g, greaterThan(c.r));
      expect(c.g, greaterThan(c.b));
    });

    test('النص أبيض على الكارت الغامق وواضح', () {
      expect(HomePalette.text, Colors.white);
      final ratio = _contrast(HomePalette.text, HomePalette.card);
      expect(ratio, greaterThan(4.5));
    });

    test('النص الثانوي مقروء على الكارت الغامق', () {
      final ratio = _contrast(HomePalette.textMuted, HomePalette.card);
      expect(ratio, greaterThan(4.5));
    });

    test('النص الأبيض مقروء على خلفية الشاشة', () {
      expect(_contrast(HomePalette.text, HomePalette.bg), greaterThan(4.5));
    });
  });
}

/// نسبة التباين حسب WCAG.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
