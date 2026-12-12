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

  /// بيقلب لـtrue لحظة الخروج (تخطي/ابدأ) عشان الصورة تدوب قبل ما الشاشة
  /// تتقفل، بدل ما تتقطع فجأة.
  bool _leaving = false;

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
    if (_leaving) return;
    setState(() => _leaving = true);
    // الصورة بتدوب في ~٢٤٠ مللي، وبعدها بننادي اللي فوق. التنقل نفسه مش
    // بيتأخر أكتر من كده، فالإحساس إن الشاشة دابت في اللي بعدها.
    Future<void>.delayed(const Duration(milliseconds: 240), () {
      if (!mounted) return;
      final done = widget.onFinish;
      if (done != null) {
        done();
      } else {
        Navigator.of(context).maybePop();
      }
    });
  }

  Future<void> _share() async {
    try {
      await Share.share(onboardingShareText);
    } catch (_) {
      // لو المشاركة مش متاحة على الجهاز، ما نعملش حاجة.
    }
  }

  /// ارتفاع الشخصية: رقم واحد لكل الشاشات، محسوب من ارتفاع الشاشة.
  /// المستخدم (١١ ديسمبر): «وحّد الطول، متتقلبش من شاشة لشاشة».
  static double characterHeight(BuildContext context) =>
      (MediaQuery.of(context).size.height * 0.40).clamp(150.0, 400.0);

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
        child: AnimatedOpacity(
          opacity: _leaving ? 0 : 1,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
          child: SafeArea(
          child: Column(
            children: <Widget>[
              _topBar(),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: onboardingPages.length,
                  onPageChanged: (int i) => setState(() => _index = i),
                  itemBuilder: (BuildContext context, int i) => AnimatedBuilder(
                    animation: _controller,
                    builder: (BuildContext context, Widget? child) => _page(
                      onboardingPages[i],
                      imageOpacity: _imageOpacityAt(i),
                    ),
                  ),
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

  /// شفافية صورة الصفحة [i] بالنسبة لموضع السحب الحالي: الصفحة اللي في النص
  /// ١، واللي جنبها ٠، وأي حاجة بينهم بتتداخل مع حركة الصباع.
  double _imageOpacityAt(int i) {
    if (!_controller.hasClients || !_controller.position.haveDimensions) {
      return i == _index ? 1 : 0;
    }
    final double at = _controller.page ?? _index.toDouble();
    final double d = (at - i).abs();
    return (1 - d).clamp(0.0, 1.0);
  }

  Widget _page(OnboardingPage page, {double imageOpacity = 1}) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        if (page.layout == OnboardingLayout.hero) {
          return _heroPage(page, c, imageOpacity: imageOpacity);
        }
        return _textPage(page, c, imageOpacity: imageOpacity);
      },
    );
  }

  /// صورة كبيرة أعلى الشاشة، بتدوب في الخلفية الخضرا من تحت.
  Widget _heroPage(OnboardingPage page, BoxConstraints c,
      {double imageOpacity = 1}) {
    // نسبة الصورة ٢:١، فالارتفاع بيتحسب من العرض عشان الشخصيات التلاتة
    // تبان كاملة وما تتقصّش من الجناب.
    final double h = (c.maxWidth / 2).clamp(140.0, 260.0);
    return Column(
      children: <Widget>[
        SizedBox(
          height: h,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Opacity(
                opacity: imageOpacity,
                child: Image.asset(
                  page.image!,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  errorBuilder: (BuildContext c2, Object e, StackTrace? s) =>
                      const SizedBox.shrink(),
                ),
              ),
              // تدريج من لون الشاشة عشان الصورة تندمج في الخلفية.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Color(0x000E3A2C), Color(0xFF0E3A2C)],
                    stops: <double>[0.45, 1.0],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(child: _text(page, top: 0)),
        ),
      ],
    );
  }

  /// شخصية في نص الشاشة، والنص تحتها.
  Widget _textPage(OnboardingPage page, BoxConstraints c,
      {double imageOpacity = 1}) {
    // ارتفاع واحد لكل الشاشات، مش نسبة من المساحة الفاضلة، عشان الشخصية
    // تبان بنفس الحجم من شاشة لشاشة.
    final double base = characterHeight(context);
    final double charHeight = page.image == null
        ? 0
        : base;
    return SingleChildScrollView(
      clipBehavior: Clip.hardEdge,
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: c.maxHeight - 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (page.image != null) ...<Widget>[
              const SizedBox(height: 8),
              Center(
                // الدعاء صورة جماعية عريضة (تلاتة جنب بعض)، فبتاخد عرضها
                // الطبيعي من غير ما نحشرها في نفس ارتفاع الشخصية الواحدة.
                child: Opacity(
                  opacity: imageOpacity,
                  child: page.fullBody
                      ? _FullBodyCharacter(
                          image: page.image!,
                          available: c.maxHeight,
                        )
                      : page.layout == OnboardingLayout.plain
                    ? ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: c.maxWidth - 52 > 380
                              ? 380
                              : c.maxWidth - 52,
                          maxHeight: base,
                        ),
                        child: Image.asset(page.image!, fit: BoxFit.contain),
                      )
                    : page.floating
                        ? _FloatingCharacter(
                            image: page.image!, height: charHeight)
                        : _CircleCharacter(
                            image: page.image!, size: charHeight * 0.92),
                ),
              ),
            ],
            _text(page, top: page.image == null ? 0 : 16),
          ],
        ),
      ),
    );
  }

  Widget _text(OnboardingPage page, {required double top}) {
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Column(
        children: <Widget>[
          Text(
            page.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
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
            style: const TextStyle(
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
                color: const Color(0xFFD9B65E).withOpacity(0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD9B65E).withOpacity(0.45)),
              ),
              child: Text(
                page.highlight!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  color: Color(0xFFD9B65E),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.6,
                ),
              ),
            ),
          ],
          if (page.bullets.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            for (final String b in page.bullets)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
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
                        style: const TextStyle(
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
        ],
      ),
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

/// الشخصية في دايرة بحدود ذهبية (الوضع القديم، لحد ما توصل وضعيات PNG
/// مقصوصة الخلفية من الفنان).
class _CircleCharacter extends StatelessWidget {
  const _CircleCharacter({required this.image, required this.size});

  final String image;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFD9B65E), width: 2),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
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
      ),
    );
  }
}

/// الشخصية: صورة مقصوصة الخلفية، عايمة على خلفية الشاشة من غير أي دايرة.
///
/// المستخدم (١١ ديسمبر): «ميكونوش جوا دايره، يكونوا شخصيه عايمه كده ومقصوص
/// الخلفيه منها». عشان كده مفيش ClipOval ولا إطار — بس ظل خفيف تحت الرجلين
/// عشان الشخصية تبان واقفة على حاجة.
/// شخصية واقفة بكامل جسمها (من الكوفية للرجلين).
///
/// بتحسب أطول ارتفاع ينفع من غير ما تلمس العنوان ولا القايمة: بتاخد المساحة
/// الفاضية فوق النص ناقص هامش صغير، وعرضها = الارتفاع / ٢.٣ (نسبة الصورة
/// الأصلية) — مفيش قص ولا تمديد. لو الشاشة قصيرة الارتفاع بيصغر تلقائي.
class _FullBodyCharacter extends StatelessWidget {
  const _FullBodyCharacter({required this.image, required this.available});

  final String image;

  /// ارتفاع المساحة المتاحة للصفحة كلها (الصورة + النص).
  final double available;

  /// نسبة الصورة: ١٦٠٠ / ٦٩٥ = ٢.٣.
  static const double aspect = 1600 / 695;

  @override
  Widget build(BuildContext context) {
    // سقف الارتفاع: أغلب المساحة (٦٤٪) والنص بياخد الباقي، وبحد أقصى ٥٢٠
    // عشان على التابلت ما تبقاش ضخمة، وبحد أدنى ١٦٠ عشان ما تختفيش.
    final double h = (available * 0.64).clamp(160.0, 520.0);
    final double w = h / aspect;
    return SizedBox(
      height: h,
      width: w,
      child: Image.asset(
        image,
        fit: BoxFit.contain,
        alignment: Alignment.topCenter,
        errorBuilder: (BuildContext c, Object e, StackTrace? s) => SizedBox(
          height: h,
          child: const Icon(Icons.person_rounded,
              color: Colors.white24, size: 64),
        ),
      ),
    );
  }
}

class _FloatingCharacter extends StatelessWidget {
  const _FloatingCharacter({required this.image, required this.height});

  final String image;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          height: height,
          child: Image.asset(
            image,
            fit: BoxFit.contain,
            alignment: Alignment.bottomCenter,
            errorBuilder: (BuildContext c, Object e, StackTrace? s) => SizedBox(
              height: height,
              child: const Icon(Icons.person_rounded,
                  color: Colors.white24, size: 64),
            ),
          ),
        ),
        // ظل بيضاوي خفيف تحت الشخصية.
        Container(
          width: height * 0.42,
          height: height * 0.045,
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.22),
            borderRadius: BorderRadius.circular(height),
          ),
        ),
      ],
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
