import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_colors.dart';
import '../logic/radio_controller.dart';
import '../data/radio_model.dart';

class RadioScreen extends StatelessWidget {
  const RadioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    final controller = Get.put(RadioController());

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(
            'إذاعات القرآن الكريم',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
            ),
          ),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textDark),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Column(
          children: [
            // 1. قسم إذاعة القاهرة (المميزة)
            Obx(() {
              if (controller.cairoRadio.value == null) return const SizedBox.shrink();
              return _buildFeaturedCairoCard(controller);
            }),

            // 2. شريط البحث
            _buildSearchBar(controller),

            // 3. التبويبات
            _buildTabBar(),

            // 4. محتوى التبويبات
            Expanded(
              child: TabBarView(
                children: [
                  _buildRadioList(controller, controller.filteredReciterRadios),
                  _buildRadioList(controller, controller.filteredOtherRadios),
                ],
              ),
            ),

            // 5. المشغل الصغير
            _buildMiniPlayer(controller),
          ],
        ),
      ),
    );
  }

  Widget _buildFeaturedCairoCard(RadioController controller) {
    final radio = controller.cairoRadio.value!;
    return Obx(() {
      final isSelected = controller.currentRadio.value?.id == radio.id;
      final isPlaying = isSelected && controller.isPlaying.value;

      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.prayerCardGrad1, AppColors.prayerCardGrad2],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1A5F4A).withOpacity(0.3),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              Positioned(
                right: -15,
                bottom: -15,
                child: Icon(Icons.mosque_rounded, size: 70, color: Colors.white.withOpacity(0.05)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFC9A84C).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'الإذاعة الأكثر استماعاً',
                              style: TextStyle(color: Color(0xFFC9A84C), fontSize: 9, fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            radio.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'Cairo',
                              height: 1.2,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () => controller.playRadio(radio),
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: const BoxDecoration(
                          color: Color(0xFFC9A84C),
                          shape: BoxShape.circle,
                        ),
                        child: controller.isBuffering.value && isSelected
                            ? const Padding(
                                padding: EdgeInsets.all(14),
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                              )
                            : Icon(
                                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 32,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildSearchBar(RadioController controller) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadow,
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: TextField(
          controller: controller.searchController,
          onChanged: controller.filterRadios,
          style: const TextStyle(fontFamily: 'Cairo', fontSize: 14),
          decoration: InputDecoration(
            hintText: 'ابحث عن إذاعة أو قارئ...',
            hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 13, fontFamily: 'Cairo'),
            prefixIcon: Icon(Icons.search_rounded, color: AppColors.textMuted, size: 20),
            suffixIcon: Obx(() => controller.searchQuery.value.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      controller.searchController.clear();
                      controller.filterRadios('');
                    },
                  )
                : const SizedBox.shrink()),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: TabBar(
        indicator: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(10),
        ),
        labelColor: Colors.white,
        unselectedLabelColor: AppColors.textGrey,
        labelStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold, fontSize: 14),
        unselectedLabelStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w600, fontSize: 13),
        tabs: const [
          Tab(text: 'القراء'),
          Tab(text: 'إذاعات أخرى'),
        ],
      ),
    );
  }

  Widget _buildRadioList(RadioController controller, RxList<QuranRadio> list) {
    return Obx(() {
      if (controller.isLoading.value) {
        return  Center(child: CircularProgressIndicator(color: AppColors.primary));
      }

      if (list.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search_off_rounded, size: 48, color: AppColors.textMuted),
              const SizedBox(height: 12),
               Text(
                'لا توجد نتائج مطابقة لبحثك',
                style: TextStyle(fontFamily: 'Cairo', color: AppColors.textGrey),
              ),
            ],
          ),
        );
      }

      return ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: list.length,
        itemBuilder: (context, index) {
          final radio = list[index];
          return _buildRadioTile(context, radio, controller);
        },
      );
    });
  }

  Widget _buildRadioTile(BuildContext context, QuranRadio radio, RadioController controller) {
    return Obx(() {
      try {
        final isSelected = controller.currentRadio.value?.id == radio.id;
        final isPlaying = isSelected && controller.isPlaying.value;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: isSelected 
                ? Border.all(color: AppColors.primary.withOpacity(0.3), width: 1)
                : BorderSide.none.style == BorderStyle.none ? Border.all(color: AppColors.border) : null,
          ),
          child: Material(
            color: Colors.transparent, // حماية تأثير الضغط
            child: ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary.withOpacity(0.1) : AppColors.surfaceAlt,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.headphones_rounded,
                  color: isSelected ? AppColors.primary : AppColors.textMuted,
                  size: 20,
                ),
              ),
              title: Text(
                radio.name,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  fontSize: 13,
                  color: AppColors.textDark,
                ),
              ),
              trailing: isSelected && controller.isBuffering.value
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    )
                  : Icon(
                      isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
                      color: isSelected ? AppColors.primary : AppColors.primary.withOpacity(0.7),
                      size: 28,
                    ),
              onTap: () => controller.playRadio(radio),
            ),
          ),
        );
      } catch (e) {
        return const SizedBox.shrink();
      }
    });
  }

  Widget _buildMiniPlayer(RadioController controller) {
    return Obx(() {
      if (controller.currentRadio.value == null) return const SizedBox.shrink();

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          boxShadow: [
            BoxShadow(
              color: AppColors.shadow,
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.radio_rounded, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      controller.currentRadio.value!.name,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                     Text(
                      'جاري البث المباشر الآن',
                      style: TextStyle(fontSize: 10, color: AppColors.textGrey, fontFamily: 'Cairo'),
                    ),
                  ],
                ),
              ),
              if (controller.isBuffering.value)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else
                IconButton(
                  icon: Icon(
                    controller.isPlaying.value ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
                    size: 40,
                    color: AppColors.primary,
                  ),
                  onPressed: controller.togglePlay,
                ),
            ],
          ),
        ),
      );
    });
  }
}
