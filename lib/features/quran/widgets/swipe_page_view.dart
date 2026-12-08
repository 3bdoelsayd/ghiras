import 'package:flutter/material.dart';

/// قرار القلب من سحب واحد: 1 = الصفحة اللي بعدها، -1 = اللي قبلها، 0 = ما فيش قلب.
///
/// سحب لليسار (dx سالب) بيكمّل، ولليمين بيرجع — زي المصحف.
int swipeTurn(double dx, double velocity,
    {double distance = 80, double speed = 300}) {
  if (dx < -distance || velocity < -speed) return 1;
  if (dx > distance || velocity > speed) return -1;
  return 0;
}

/// PageView بيتقلب بالسحب، لكن السحب بيتقرا هنا في الشاشة نفسها.
///
/// السبب: الـ PageView بتاع Flutter بيعتمد على إن الإيماءة توصل له من غير ما
/// widget تاني جواها ياخدها. لو أي حاجة جوه الصفحة دخلت الـ gesture arena
/// (سكرول، لمس مطوّل على كلمة…)، السحب بيضيع والصفحة ما بتتقلبش. هنا الـ
/// PageView نفسها مش بتسحب (NeverScrollableScrollPhysics)، والسحب بيتقاس
/// بالمسافة أو بالسرعة وبنقلب إحنا.
class SwipePageView extends StatefulWidget {
  final PageController controller;
  final int currentIndex;
  final int itemCount;
  final ValueChanged<int> onPageChanged;
  final IndexedWidgetBuilder itemBuilder;

  const SwipePageView({
    super.key,
    required this.controller,
    required this.currentIndex,
    required this.itemCount,
    required this.onPageChanged,
    required this.itemBuilder,
  });

  @override
  State<SwipePageView> createState() => _SwipePageViewState();
}

class _SwipePageViewState extends State<SwipePageView> {
  double _dx = 0;

  void _turn(int step) {
    final target = widget.currentIndex + step;
    if (target < 0 || target >= widget.itemCount) return;
    widget.controller.animateToPage(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => _dx = 0,
      onHorizontalDragUpdate: (d) => _dx += d.delta.dx,
      onHorizontalDragEnd: (d) {
        final step = swipeTurn(_dx, d.primaryVelocity ?? 0);
        _dx = 0;
        if (step != 0) _turn(step);
      },
      child: PageView.builder(
        controller: widget.controller,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: widget.itemCount,
        onPageChanged: widget.onPageChanged,
        itemBuilder: widget.itemBuilder,
      ),
    );
  }
}
