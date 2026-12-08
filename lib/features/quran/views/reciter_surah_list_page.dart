import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:quran/quran.dart' as quran;

import '../../../core/helpers/hive_helper.dart';
import '../../../core/models/reciter.dart';
import '../../../core/models/moshaf.dart';
import '../logic/player_bloc/player_bloc_bloc.dart';
import '../logic/quran_page_player/quran_page_player_bloc.dart';
import '../logic/quran_download_controller.dart';
import 'package:ghiras/main.dart';
import '../../../core/constants/app_colors.dart';

// ─── Theme constants ───────────────────────────────────────────────────────────

/// ألوان قائمة سور القارئ، نسخة فاتحة ونسخة داكنة.
class _K {
  static Color get darkGreen => AppColors.isDark ? const Color(0xFF3F9B75) : const Color(0xFF1B4332);
  static Color get lightGreen => AppColors.isDark ? const Color(0xFF1E3A2E) : const Color(0xFFD8F3DC);
  static Color get accent => const Color(0xFF74C69D);
  static Color get bg => AppColors.background;
  static Color get card => AppColors.surface;
  static Color get border => AppColors.border;
  static Color get innerBorder => AppColors.isDark ? const Color(0xFF243029) : const Color(0xFFF0EBE3);
  static Color get textMain => AppColors.textDark;
  static Color get textMuted => AppColors.textGrey;
  static Color get makkahText => AppColors.isDark ? const Color(0xFFE0A960) : const Color(0xFFC07A25);
  static Color get makkahBg => AppColors.isDark ? const Color(0xFF2A2117) : const Color(0xFFFFFAF3);
  static Color get makkahBdr => AppColors.isDark ? const Color(0xFF5A4526) : const Color(0xFFFDDBA5);
  static Color get madinahBg => AppColors.isDark ? const Color(0xFF16251B) : const Color(0xFFF0FAF3);
  static Color get madinahBdr => AppColors.isDark ? const Color(0xFF2F5138) : const Color(0xFFC3E6CB);
  static Color get playBg => AppColors.isDark ? const Color(0xFF1E6B52) : const Color(0xFF1B4332);
  static Color get playIcon => const Color(0xFFD8F3DC);
  static Color get dlBg => AppColors.isDark ? const Color(0xFF17293A) : const Color(0xFFE8F4FD);
  static Color get dlIcon => AppColors.isDark ? const Color(0xFF5AA9E6) : const Color(0xFF2980B9);
  static Color get dlDoneBg => AppColors.isDark ? const Color(0xFF14291D) : const Color(0xFFEAFAF1);
  static Color get dlDoneIcon => const Color(0xFF27AE60);
  static Color get favOff => AppColors.isDark ? const Color(0xFF3A4742) : const Color(0xFFE0E0E0);
  static Color get favOn => const Color(0xFFE53E3E);
  static Color get favBg => AppColors.isDark ? const Color(0xFF33201F) : const Color(0xFFFFF5F5);
}


class RecitersSurahListPage extends StatefulWidget {
  final Reciter reciter;
  final Moshaf mushaf;
  final dynamic jsonData;

  const RecitersSurahListPage({
    super.key,
    required this.reciter,
    required this.mushaf,
    required this.jsonData,
  });

  @override
  State<RecitersSurahListPage> createState() => _RecitersSurahListPageState();
}

class _RecitersSurahListPageState extends State<RecitersSurahListPage> {

  /// التابلت بيتقاس بالعرض: الموبايل بيفضل زي ما هو بالظبط، والتابلت بياخد
  /// مقاسات ثابتة بدل ما تتكبّر مع عرض الشاشة وتطلع ضخمة وتعمل overflow.
  bool get _wide => MediaQuery.sizeOf(context).width >= 700;
  List surahs = [];
  List filteredSurahs = [];
  List favoriteSurahList = [];
  List favoriteSurahs = [];
  List downloadedSurahs = [];
  String selectedMode = "all";
  String? appDirPath;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initPath();
    _loadFavorites();
    _initSurahNames();
    _storePhotoUrl();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _initPath() async {
    final dir = await getApplicationDocumentsDirectory();
    setState(() => appDirPath = "${dir.path}/skoon/");
  }

  void _initSurahNames() {
    setState(() {
      surahs = widget.mushaf.surahList.split(',').map((e) {
        final info = (widget.jsonData as List).firstWhere(
          (el) => el["id"].toString() == e.toString(),
          orElse: () => {"name": "سورة غير معروفة"},
        );
        return {"surahNumber": e, "suraName": info["name"]};
      }).toList();
    });
  }

  void _loadFavorites() {
    final d = getValue("favoriteSurahList");
    favoriteSurahList = d != null ? json.decode(d) : [];
  }

  String _favKey(int n) =>
      "${widget.reciter.name}${widget.mushaf.name}$n".trim();

  bool _isDownloaded(int surahNum) {
    if (appDirPath == null) return false;
    final fn = "reciter_${widget.reciter.id}_mushaf_${widget.mushaf.id}_surah_$surahNum.mp3";
    return File("$appDirPath$fn").existsSync();
  }

  void _filterFavoritesOnly() {
    setState(() {
      favoriteSurahs = surahs.where((s) =>
          favoriteSurahList.contains(_favKey(int.parse(s["surahNumber"])))).toList();
    });
  }

  void _filterDownloadsOnly() {
    if (appDirPath == null) return;
    setState(() {
      favoriteSurahs = surahs
          .where((s) => _isDownloaded(int.parse(s["surahNumber"])))
          .toList();
    });
  }

  void _filterSurahs(String value) {
    setState(() {
      filteredSurahs = value.isEmpty
          ? []
          : surahs
              .where((s) => _normalise(s["suraName"]).contains(_normalise(value)))
              .toList();
    });
  }

  String _normalise(String input) => input
      .replaceAll(RegExp(r'[\u064B-\u0652]'), '')
      .replaceAll('\u0622', '\u0627')
      .replaceAll('\u0623', '\u0627')
      .replaceAll('\u0625', '\u0627')
      .replaceAll('\u0649', '\u064A')
      .replaceAll('\u0629', '\u0647');

  Future<void> _storePhotoUrl() async {
    if (getValue("${widget.reciter.name} photo url") != null) return;
    try {
      final url =
          'https://www.googleapis.com/customsearch/v1?key=AIzaSyCR7ttKFGB4dG5MDJI3ygqiESjpWmKePrY&cx=f7b7aaf5b2f0e47e0&q=القارئ ${widget.reciter.name}&searchType=image';
      final res = await Dio().get(url);
      if (res.statusCode == 200 && res.data["items"] != null) {
        updateValue("${widget.reciter.name} photo url", res.data["items"][0]['link']);
        if (mounted) setState(() {});
      }
    } catch (_) {}
  }

  List get _displayList {
    if (filteredSurahs.isNotEmpty) return filteredSurahs;
    if (selectedMode == "all") return surahs;
    return favoriteSurahs;
  }

  int get _downloadedCount =>
      surahs.where((s) => _isDownloaded(int.parse(s["surahNumber"]))).length;

  int get _favCount => favoriteSurahList
      .where((k) => surahs.any((s) => _favKey(int.parse(s["surahNumber"])) == k))
      .length;

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _K.bg,
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverAppBar(
              expandedHeight: _wide ? 250.0 : 310.h,
              pinned: true,
              floating: true,
              backgroundColor: _K.darkGreen,
              automaticallyImplyLeading: false,
              elevation: 0,
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.pin,
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/images/zikrback.png',
                      fit: BoxFit.cover,
                      opacity: const AlwaysStoppedAnimation(0.4),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.black.withOpacity(0.3), _K.darkGreen],
                        ),
                      ),
                    ),
                    _buildHeaderContent(),
                  ],
                ),
              ),
            ),
          ],
          body: _buildList(),
        ),
      ),
    );
  }

  Widget _buildHeaderContent() {
    return SafeArea(
      child: Padding(
        padding: _wide
            ? const EdgeInsets.fromLTRB(18, 6, 18, 0)
            : EdgeInsets.fromLTRB(18.w, 6.h, 18.w, 0),
        child: Column(
          children: [
            // Title row
            Row(
              children: [
                _iconBtn(Icons.arrow_back_ios_new_rounded,
                    onTap: () => Navigator.pop(context)),
                SizedBox(width: _wide ? 12 : 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.reciter.name,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: _wide ? 18 : 15.sp,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'Cairo',
                          )),
                      Text(widget.mushaf.name,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _K.accent,
                            fontSize: _wide ? 13 : 11.sp,
                            fontFamily: 'Cairo',
                          )),
                    ],
                  ),
                ),
                CircleAvatar(
                  radius: _wide ? 20 : 18.r,
                  backgroundColor: Colors.white24,
                  backgroundImage: CachedNetworkImageProvider(
                    getValue("${widget.reciter.name} photo url") ??
                        "https://ghiras.app/logo.png",
                  ),
                ),
              ],
            ),
            SizedBox(height: _wide ? 10 : 8.h),
            // Stats
            Row(
              children: [
                _statBox("${surahs.length}", "سورة"),
                SizedBox(width: _wide ? 10 : 8.w),
                _statBox("$_downloadedCount", "محملة"),
                SizedBox(width: _wide ? 10 : 8.w),
                _statBox("$_favCount", "مفضلة"),
              ],
            ),
            SizedBox(height: 8.h),
            // Search
            Container(
              height: _wide ? 40.0 : 36.h,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(11.r),
                border: Border.all(color: Colors.white.withOpacity(0.15)),
              ),
              child: TextField(
                controller: _searchCtrl,
                onChanged: _filterSurahs,
                style: TextStyle(
                    color: Colors.white,
                    fontSize: _wide ? 14 : 13.sp,
                    fontFamily: 'Cairo'),
                decoration: InputDecoration(
                  hintText: "ابحث باسم السورة...",
                  hintStyle: TextStyle(
                      color: Colors.white38,
                      fontSize: _wide ? 14 : 13.sp,
                      fontFamily: 'Cairo'),
                  prefixIcon: Icon(Icons.search_rounded, color: Colors.white38, size: 18.sp),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            SizedBox(height: _wide ? 10 : 8.h),
            // Tabs
            Row(
              children: [
                _tab("الكل", "all"),
                SizedBox(width: _wide ? 8 : 7.w),
                _tab("المفضلة", "favorite"),
                SizedBox(width: _wide ? 8 : 7.w),
                _tab("المحملة", "downloads"),
              ],
            ),
            SizedBox(height: _wide ? 10 : 8.h),
          ],
        ),
      ),
    );
  }

  Widget _statBox(String num, String label) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: _wide ? 9 : 8.h),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: Colors.white.withOpacity(0.13)),
        ),
        child: Column(
          children: [
            Text(num,
                style: TextStyle(
                  fontSize: _wide ? 18 : 16.sp,
                  fontWeight: FontWeight.w900,
                  color: _K.lightGreen,
                  fontFamily: 'Cairo',
                )),
            Text(label,
                style: TextStyle(
                  fontSize: _wide ? 12 : 9.sp,
                  color: Colors.white70,
                  fontFamily: 'Cairo',
                )),
          ],
        ),
      ),
    );
  }

  Widget _tab(String label, String mode) {
    final active = selectedMode == mode;
    return GestureDetector(
      onTap: () {
        setState(() => selectedMode = mode);
        if (mode == "favorite") _filterFavoritesOnly();
        if (mode == "downloads") _filterDownloadsOnly();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: _wide
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 7)
            : EdgeInsets.symmetric(horizontal: 13.w, vertical: 5.h),
        decoration: BoxDecoration(
          color: active ? _K.lightGreen : Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Text(label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: _wide ? 13 : 11.sp,
              fontWeight: FontWeight.w700,
              color: active ? _K.darkGreen : Colors.white60,
            )),
      ),
    );
  }

  Widget _iconBtn(IconData icon, {required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: _wide ? 36 : 34.w,
        height: _wide ? 36 : 34.h,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(9.r),
          border: Border.all(color: Colors.white.withOpacity(0.15)),
        ),
        child: Icon(icon, color: Colors.white, size: _wide ? 18 : 16.sp),
      ),
    );
  }

  // ─── List ────────────────────────────────────────────────────────────────────
  Widget _buildList() {
    final list = _displayList;

    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_rounded, size: 48.sp, color: AppColors.textMuted),
            SizedBox(height: 10.h),
            Text("لا توجد نتائج",
                style: TextStyle(fontFamily: 'Cairo', color: AppColors.textMuted, fontSize: 14.sp)),
          ],
        ),
      );
    }

    // على التابلت القايمة بتتقيّد بعرض معقول في النص بدل ما تتمدد على العرض
    // كله وتسيّب فراغ ميّت بين اسم السورة وأزرارها. الموبايل زي ما هو.
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: _wide ? 900 : double.infinity),
        child: ListView(
      physics: const BouncingScrollPhysics(),
      padding: _wide
          ? const EdgeInsets.fromLTRB(20, 16, 20, 30)
          : EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 30.h),
      children: [
        // Play all + Download all
        Row(
          children: [
            Expanded(
              child: _bigBtn(
                label: "تشغيل الكل",
                icon: Icons.play_arrow_rounded,
                bg: _K.darkGreen,
                labelColor: Colors.white,
                iconColor: _K.lightGreen,
                onTap: () => playerPageBloc.add(StartPlaying(
                  moshaf: widget.mushaf,
                  reciter: widget.reciter,
                  suraNumber: -1,
                  initialIndex: 0,
                  buildContext: context,
                  jsonData: widget.jsonData,
                )),
              ),
            ),
            SizedBox(width: 8.w),
            Obx(() {
              final downloadController = Get.find<QuranDownloadController>();
              final isDownloadingAll = downloadController.isDownloadingAll.value;
              return _bigBtn(
                label: isDownloadingAll ? "إيقاف التحميل" : "تنزيل الكل",
                icon: isDownloadingAll ? Icons.stop_circle_rounded : Icons.download_rounded,
                bg: isDownloadingAll ? Colors.red[50]! : _K.card,
                labelColor: isDownloadingAll ? Colors.red : const Color(0xFF555555),
                iconColor: isDownloadingAll ? Colors.red : _K.dlIcon,
                border: isDownloadingAll ? Colors.red[200] : _K.border,
                onTap: () => downloadController.downloadAllSurahs(
                  reciter: widget.reciter,
                  moshaf: widget.mushaf,
                ),
              );
            }),
          ],
        ),
        SizedBox(height: 10.h),

        // Legend
        Row(
          children: [
            _legendDot(const Color(0xFF1B4332), "مدنية"),
            SizedBox(width: 12.w),
            _legendDot(const Color(0xFFE67E22), "مكية"),
          ],
        ),
        SizedBox(height: 10.h),

        // Surah rows
        ...list.map((surah) {
          final n = int.parse(surah["surahNumber"]);
          return _buildSurahRow(surah, n);
        }),
      ],
        ),
      ),
    );
  }

  Widget _bigBtn({
    required String label,
    required IconData icon,
    required Color bg,
    required Color labelColor,
    required Color iconColor,
    Color? border,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: _wide
            ? const EdgeInsets.symmetric(vertical: 12, horizontal: 16)
            : EdgeInsets.symmetric(vertical: 11.h, horizontal: 14.w),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(11.r),
          border: border != null ? Border.all(color: border) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: iconColor, size: _wide ? 18 : 16.sp),
            SizedBox(width: _wide ? 8 : 6.w),
            Text(label,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: _wide ? 14 : 12.sp,
                  fontWeight: FontWeight.w900,
                  color: labelColor,
                )),
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      children: [
        Container(
            width: _wide ? 8 : 7.w,
            height: _wide ? 8 : 7.h,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        SizedBox(width: _wide ? 5 : 4.w),
        Text(label,
            style: TextStyle(
                fontSize: _wide ? 12 : 10.sp,
                color: AppColors.textMuted,
                fontFamily: 'Cairo')),
      ],
    );
  }

  // ─── Compact surah row ────────────────────────────────────────────────────────
  Widget _buildSurahRow(dynamic surah, int n) {
    final isMakkah = quran.getPlaceOfRevelation(n).toLowerCase() == "makkah";
    final isFav    = favoriteSurahList.contains(_favKey(n));
    final isDl     = _isDownloaded(n);
    
    final downloadController = Get.find<QuranDownloadController>();
    final fileKey = "${widget.reciter.id}-${widget.mushaf.id}-$n";

    return Container(
      margin: EdgeInsets.only(bottom: _wide ? 10 : 8.h),
      decoration: BoxDecoration(
        color: _K.card,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: _K.border),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Number badge
              Container(
                width: _wide ? 52 : 44.w,
                height: _wide ? 56 : 52.h,
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: _K.innerBorder)),
                ),
                alignment: Alignment.center,
                child: Container(
                  width: _wide ? 32 : 28.w,
                  height: _wide ? 32 : 28.h,
                  decoration: BoxDecoration(
                    color: isMakkah ? _K.makkahBg : _K.madinahBg,
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(
                      color: isMakkah ? _K.makkahBdr : _K.madinahBdr,
                      width: 1.5,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _toArabic(n),
                    style: TextStyle(
                      fontSize: _wide ? 11 : (n > 99 ? 8.sp : 10.sp),
                      fontWeight: FontWeight.w700,
                      color: isMakkah ? _K.makkahText : _K.darkGreen,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ),

              // Name + ayat count
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: _wide ? 12 : 10.w),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(surah["suraName"],
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: _wide ? 17 : 15.sp,
                            fontWeight: FontWeight.w700,
                            color: _K.textMain,
                            fontFamily: 'AmiriQuran',
                          )),
                      ),
                      SizedBox(width: _wide ? 6 : 4.w),
                      Text(
                        "${_toArabic(quran.getVerseCount(n))} آية",
                        style: TextStyle(
                          fontSize: _wide ? 12 : 10.sp,
                          color: _K.textMuted,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Action buttons
              Padding(
                padding: EdgeInsets.only(left: _wide ? 12 : 10.w),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _actionBtn(
                      bg: _K.playBg,
                      icon: Icons.play_arrow_rounded,
                      color: _K.playIcon,
                      onTap: () => _handlePlay(surah, n),
                    ),
                    SizedBox(width: _wide ? 6 : 4.w),
                    Obx(() {
                      final status = downloadController.downloadStatus[fileKey];
                      final isCurrentlyDl = isDl || status == 'completed';
                      
                      return GestureDetector(
                        onLongPress: isCurrentlyDl ? () => _showDeleteDialog(n) : null,
                        child: _actionBtn(
                          bg: isCurrentlyDl ? _K.dlDoneBg : _K.dlBg,
                          icon: isCurrentlyDl ? Icons.check_rounded : Icons.download_rounded,
                          color: isCurrentlyDl ? _K.dlDoneIcon : _K.dlIcon,
                          onTap: () => _handleDownload(n),
                        ),
                      );
                    }),
                    SizedBox(width: _wide ? 6 : 4.w),
                    _actionBtn(
                      bg: _K.favBg,
                      icon: isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: isFav ? _K.favOn : _K.favOff,
                      onTap: () => _toggleFavorite(n),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Progress Bar
          Obx(() {
            final status = downloadController.downloadStatus[fileKey];
            final progress = downloadController.downloadProgress[fileKey] ?? 0;
            
            if (status == 'downloading' || status == 'paused') {
              return Padding(
                padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 8.h),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          status == 'paused' ? "تم الإيقاف مؤقتاً" : "جاري التحميل...",
                          style: TextStyle(fontSize: 9.sp, fontFamily: 'Cairo', color: status == 'paused' ? Colors.orange : _K.dlIcon),
                        ),
                        Text(
                          "%${_toArabic(progress)}",
                          style: TextStyle(fontSize: 9.sp, fontWeight: FontWeight.bold, fontFamily: 'Cairo', color: _K.dlIcon),
                        ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10.r),
                      child: LinearProgressIndicator(
                        value: progress / 100,
                        minHeight: 4.h,
                        backgroundColor: _K.dlBg,
                        valueColor: AlwaysStoppedAnimation<Color>(status == 'paused' ? Colors.orange : _K.dlIcon),
                      ),
                    ),
                  ],
                ),
              );
            }
            return const SizedBox.shrink();
          }),
        ],
      ),
    );
  }

  Widget _actionBtn({
    required Color bg,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: _wide ? 32 : 28.w,
        height: _wide ? 32 : 28.h,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8.r)),
        child: Icon(icon, color: color, size: _wide ? 16 : 14.sp),
      ),
    );
  }

  // ─── Actions ─────────────────────────────────────────────────────────────────
  void _handlePlay(dynamic surah, int n) async {
    if (quranPagePlayerBloc.state is QuranPagePlayerPlaying) {
      final close = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
          title: const Text("تنبيه", textAlign: TextAlign.right, style: TextStyle(fontFamily: 'Cairo')),
          content: const Text(
            "هل تريد إغلاق المشغل الحالي لبدء التلاوة الجديدة؟",
            textAlign: TextAlign.right,
            style: TextStyle(fontFamily: 'Cairo'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("إلغاء", style: TextStyle(fontFamily: 'Cairo'))),
            TextButton(onPressed: () => Navigator.pop(ctx, true),child: const Text("نعم",style: TextStyle(fontFamily: 'Cairo', color: Color(0xFF1B4332)))),
          ],
        ),
      );
      if (close != true) return;
      quranPagePlayerBloc.add(KillPlayerEvent());
    }

    playerPageBloc.add(StartPlaying(
      moshaf: widget.mushaf,
      reciter: widget.reciter,
      suraNumber: n,
      initialIndex: surahs.indexOf(surah),
      buildContext: context,
      jsonData: widget.jsonData,
    ));
  }

  void _handleDownload(int n) {
    final downloadController = Get.find<QuranDownloadController>();
    downloadController.downloadSurah(
      reciter: widget.reciter,
      moshaf: widget.mushaf,
      surahNum: n,
    );
    Future.delayed(const Duration(seconds: 1), () {
      if (mounted) setState(() {});
    });
  }

  void _showDeleteDialog(int n) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        title: const Text("حذف السورة", textAlign: TextAlign.right, style: TextStyle(fontFamily: 'Cairo')),
        content: Text(
          "هل تريد حذف سورة ${quran.getSurahNameArabic(n)} لإعادة تحميلها مرة أخرى؟",
          textAlign: TextAlign.right,
          style: TextStyle(fontFamily: 'Cairo'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء", style: TextStyle(fontFamily: 'Cairo'))),
          TextButton(
            onPressed: () {
              Get.find<QuranDownloadController>().deleteDownloadedSurah(n, widget.reciter.id, widget.mushaf.id);
              Navigator.pop(ctx);
              setState(() {});
            },
            child: const Text("حذف", style: TextStyle(fontFamily: 'Cairo', color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _toggleFavorite(int n) {
    final key = _favKey(n);
    setState(() {
      favoriteSurahList.contains(key)
          ? favoriteSurahList.remove(key)
          : favoriteSurahList.add(key);
      updateValue("favoriteSurahList", json.encode(favoriteSurahList));
    });
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────────
  String _toArabic(int n) {
    const e = ['0','1','2','3','4','5','6','7','8','9'];
    const a = ['٠','١','٢','٣','٤','٥','٦','٧','٨','٩'];
    return n.toString().split('').map((d) => a[e.indexOf(d)]).join();
  }
}