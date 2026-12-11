import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_colors.dart';
import '../data/onboarding_content.dart';

/// شاشات الترحيب: بتظهر مرة واحدة أول ما المستخدم يفتح التطبيق.
///
/// التصميم بهوية غِراس: أخضر وذهبي، والصور لقطات حقيقية من شاشات التطبيق جوه
/// موبايل. النصوص كلها في `onboarding_content.dart`.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.onFinish});

  /// بيتنده لما المستخدم يخلص أو يتخطى. الافتراضي إن الشاشة نفسها بتسجّل
  /// إنها اتشافت وبتنادي اللي فوق.
  final VoidCallback? onFinish;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _index = 0;

  static const Color _deepGreen = Color(0xFF0E3A2C);
  static const Color _softGreen = Color(0xFF1A5F4A);

  bool get _isLast => _index == onboardingPages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_isLast) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  void _finish() {
    OnboardingSeen.mark();
    final done = widget.onFinish;
    if (done != null) {
      done();
    } else if (mounted) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _share() async {
    try {
      await Share.share(onboardingShareText);
    } catch (_) {
      // لو المشاركة مش متاحة على الجهاز، ما نعملش حاجة.
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    return Scaffold(
      backgroundColor: _deepGreen,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[_deepGreen, Color(0xFF071F18)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              _topBar(),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: onboardingPages.length,
                  onPageChanged: (int i) => setState(() => _index = i),
                  itemBuilder: (BuildContext context, int i) => _page(onboardingPages[i]),
                ),
              ),
              _dots(),
              const SizedBox(height: 14),
              _bottom(),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Row(
        children: <Widget>[
          Text(
            '${_index + 1} / ${onboardingPages.length}',
            style: TextStyle(
              fontFamily: 'Cairo',
              color: Colors.white38,
              fontSize: 12,
            ),
          ),
          const Spacer(),
          TextButton(
            onPressed: _finish,
            child: Text(
              _isLast ? '' : 'تخطي',
              style: TextStyle(
                fontFamily: 'Cairo',
                color: AppColors.gold,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _page(OnboardingPage page) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        // الموبايل بياخد اللي فاضل بعد الكلام، مش نسبة من الشاشة، عشان
        // الكلام ما يركبش على المؤشر في الشاشات القصيرة.
        final mockWidth = ((c.maxHeight - 300) / 2.03).clamp(120.0, 215.0);
        return SingleChildScrollView(
          clipBehavior: Clip.hardEdge,
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              const SizedBox(height: 6),
              _PhoneMockup(image: page.image, width: mockWidth),
              const SizedBox(height: 22),
              Text(
                page.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                page.body,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.8,
                ),
              ),
              if (page.highlight != null) ...<Widget>[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.gold.withOpacity(0.45)),
                  ),
                  child: Text(
                    page.highlight!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      color: AppColors.gold,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
              if (page.bullets.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                for (final String b in page.bullets)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: Color(0xFFD9B65E),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            b,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              color: Colors.white70,
                              fontSize: 13,
                              height: 1.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Widget _dots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int i = 0; i < onboardingPages.length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            height: 7,
            width: i == _index ? 20 : 7,
            decoration: BoxDecoration(
              color: i == _index ? AppColors.gold : Colors.white24,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
      ],
    );
  }

  Widget _bottom() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: <Widget>[
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _next,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: _deepGreen,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                _isLast ? 'ابدأ' : 'التالي',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          if (_isLast) ...<Widget>[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton(
                onPressed: _share,
                child: const Text(
                  'شارك التطبيق مع أصحابك',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: AppColors.gold.withOpacity(0.6)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// موبايل مرسوم بالكود، وجواه لقطة حقيقية من شاشة في التطبيق.
class _PhoneMockup extends StatelessWidget {
  const _PhoneMockup({required this.image, required this.width});

  final String image;
  final double width;

  @override
  Widget build(BuildContext context) {
    final double height = width * 2.03;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFF0B1A15),
        borderRadius: BorderRadius.circular(width * 0.16),
        border: Border.all(color: const Color(0xFF2A4A3E), width: 2),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withOpacity(0.45),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      padding: EdgeInsets.all(width * 0.035),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(width * 0.13),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.asset(
              image,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (BuildContext c, Object e, StackTrace? s) => Container(
                color: const Color(0xFF123A2C),
                alignment: Alignment.center,
                child: const Icon(Icons.menu_book_rounded,
                    color: Colors.white24, size: 42),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                margin: EdgeInsets.only(top: width * 0.02),
                width: width * 0.3,
                height: width * 0.045,
                decoration: BoxDecoration(
                  color: const Color(0xFF0B1A15),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// علامة «شاشات الترحيب اتشافت» محفوظة على الجهاز.
///
/// في صندوق الإعدادات نفسه اللي التطبيق بيستخدمه، عشان تفضل بعد قفل التطبيق.
class OnboardingSeen {
  OnboardingSeen._();

  static const String boxName = 'settings';
  static const String key = 'onboardingDone';

  static bool get value {
    try {
      return Hive.box(boxName).get(key) == true;
    } catch (_) {
      // الصندوق لسه ما اتفتحش (اختبار أو أول إطار): ما نظهرش الشاشات مرتين.
      return false;
    }
  }

  static void mark() {
    try {
      Hive.box(boxName).put(key, true);
    } catch (_) {
      // لو مفيش صندوق، الشاشات هتظهر تاني المرة الجاية — مش خطأ يوقف التطبيق.
    }
  }
}
