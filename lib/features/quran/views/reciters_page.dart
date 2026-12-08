import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/helpers/hive_helper.dart';
import '../../../core/models/reciter.dart';
import '../../../core/models/moshaf.dart';
import '../../../core/utils/app_router.dart';
import '../logic/player_bloc/player_bloc_bloc.dart';
import 'package:ghiras/main.dart';

import 'reciter_surah_list_page.dart';
import '../../../core/constants/app_colors.dart';

// ─── Theme constants ───────────────────────────────────────────────────────────

/// ألوان شاشة القرّاء، نسخة فاتحة ونسخة داكنة.
class _K {
  static Color get darkGreen => AppColors.isDark ? const Color(0xFF3F9B75) : const Color(0xFF1B4332);
  static Color get midGreen => AppColors.isDark ? const Color(0xFF57B78D) : const Color(0xFF40916C);
  static Color get lightGreen => AppColors.isDark ? const Color(0xFF1E3A2E) : const Color(0xFFD8F3DC);
  static Color get accentGreen => const Color(0xFF74C69D);
  static Color get bg => AppColors.background;
  static Color get card => AppColors.surface;
  static Color get border => AppColors.border;
  static Color get textPrimary => AppColors.textDark;
  static Color get textMuted => AppColors.textGrey;
  static Color get playBg => AppColors.isDark ? const Color(0xFF3A2A16) : const Color(0xFFFFF3E0);
  static Color get playIcon => const Color(0xFFE67E22);
  static Color get dlBg => AppColors.isDark ? const Color(0xFF17293A) : const Color(0xFFE8F4FD);
  static Color get dlIcon => AppColors.isDark ? const Color(0xFF5AA9E6) : const Color(0xFF2980B9);
  static Color get favBg => AppColors.isDark ? const Color(0xFF33201F) : const Color(0xFFFFF5F5);
  static Color get favBorder => AppColors.isDark ? const Color(0xFF5A3634) : const Color(0xFFFFD6D6);
  static Color get favIcon => const Color(0xFFE53E3E);
}


class RecitersPage extends StatefulWidget {
  const RecitersPage({super.key, this.jsonData});
  final dynamic jsonData;

  @override
  _RecitersPageState createState() => _RecitersPageState();
}

class _RecitersPageState extends State<RecitersPage> {
  late List<Reciter> reciters;
  bool isLoading = true;
  late Dio dio;
  List<Reciter> favoriteRecitersList = [];
  List<Reciter> filteredReciters = [];
  List<Moshaf> rewayat = [];
  List suwar = [];

  final TextEditingController textEditingController = TextEditingController();
  String selectedMode = "all";

  @override
  void initState() {
    super.initState();
    reciters = [];
    dio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
      headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.124 Safari/537.36',
      },
    ));
    getFavoriteList();
    fetchReciters();
  }

  void getFavoriteList() {
    var jsonData = getValue("favoriteRecitersList");
    if (jsonData != null) {
      final List<dynamic> data = json.decode(jsonData);
      setState(() {
        favoriteRecitersList = reciters.where((r) => data.contains(r.id)).toList();
      });
    }
  }

  Future<void> getAndStoreRecitersData() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    try {
      const lang = "ar";
      
      // جلب البيانات بالتوازي لتسريع العملية (Parallel Fetching)
      final results = await Future.wait([
        dio.get('https://www.mp3quran.net/api/v3/reciters?language=$lang'),
        dio.get('https://www.mp3quran.net/api/v3/riwayat?language=$lang'),
        dio.get('https://www.mp3quran.net/api/v3/suwar?language=$lang'),
      ]);

      final r1 = results[0];
      final r2 = results[1];
      final r3 = results[2];
      
      if (r1.data != null && r1.data['reciters'] != null) {
        await prefs.setString("reciters-$lang", json.encode(r1.data['reciters']));
      }
      if (r2.data != null && r2.data['riwayat'] != null) {
        await prefs.setString("moshaf-$lang",json.encode(r2.data));
      }
      if (r3.data != null && r3.data['suwar'] != null) {
        await prefs.setString("suwar-$lang",json.encode(r3.data['suwar']));
      }
    } catch (e) {
      debugPrint('Error storing data: $e');
    }
  }

  Future<void> fetchReciters() async {
    if (!mounted) return;
    setState(() => isLoading = true);
    
    try {
      final prefs = await SharedPreferences.getInstance();
      const lang  = "ar";
      
      String? d1 = prefs.getString("reciters-$lang");
      String? d2 = prefs.getString("moshaf-$lang");
      String? d3 = prefs.getString("suwar-$lang");

      if (d1 == null || d2 == null || d3 == null) {
        await getAndStoreRecitersData();
        d1 = prefs.getString("reciters-$lang");
        d2 = prefs.getString("moshaf-$lang");
        d3 = prefs.getString("suwar-$lang");
      }

      if (d1 != null) {
        final List<dynamic> data1 = json.decode(d1);
        final dynamic data2Raw = d2 != null ? json.decode(d2) : null;
        final List<dynamic> data2 = data2Raw is Map ? (data2Raw["riwayat"] ?? []) : (data2Raw ?? []);
        final List<dynamic> data3 = d3 != null ? json.decode(d3) : [];
        
        final List<Reciter> loadedReciters = data1.map((r) => Reciter.fromJson(r)).toList();
        loadedReciters.sort((a, b) => a.name.toString().compareTo(b.name.toString()));

        // جلب المفضلة بناءً على البيانات الجديدة قبل عمل setState
        var favJson = getValue("favoriteRecitersList");
        List<Reciter> favList = [];
        if (favJson != null) {
          final List<dynamic> favIds = json.decode(favJson);
          favList = loadedReciters.where((r) => favIds.contains(r.id)).toList();
        }

        if (mounted) {
          setState(() {
            reciters = loadedReciters;
            filteredReciters = List.from(loadedReciters);
            favoriteRecitersList = favList;
            rewayat = data2.map((m) => Moshaf.fromJson(m)).toList();
            suwar = data3;
            isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() => isLoading = false);
        }
      }
    } catch (e) {
      debugPrint('Error fetching reciters: $e');
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  void filterReciters(String query) {
    setState(() {
      filteredReciters = reciters
          .where((r) => r.name.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  List<Reciter> get _displayList {
    if (selectedMode == "favorite") return favoriteRecitersList;
    if (selectedMode != "all") {
      return filteredReciters
          .where((r) => r.moshaf.any((m) => m.id.toString() == selectedMode))
          .toList();
    }
    return filteredReciters;
  }

  void _toggleFavorite(Reciter reciter) {
    setState(() {
      if (favoriteRecitersList.any((r) => r.id == reciter.id)) {
        favoriteRecitersList.removeWhere((r) => r.id == reciter.id);
      } else {
        favoriteRecitersList.add(reciter);
      }
      updateValue(
        "favoriteRecitersList",
        json.encode(favoriteRecitersList.map((r) => r.id).toList()),
      );
    });
  }

  void _startPlaying(Reciter reciter, Moshaf moshaf) {
    playerPageBloc.add(StartPlaying(
      moshaf: moshaf,
      reciter: reciter,
      suraNumber: -1,
      initialIndex: 0,
      buildContext: context,
      jsonData: suwar,
    ));
  }

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 32.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40.w, height: 4.h,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0D8CE),
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Text("تصفية القراء",
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Cairo',
                    color: _K.textPrimary,
                  )),
              SizedBox(height: 12.h),
              _filterOption("الكل","all",Icons.all_inclusive_rounded),
              _filterOption("المفضلة","favorite", Icons.favorite_rounded),
               Divider(height: 20, color: _K.border),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: rewayat.map((r) => _filterOption(r.name, r.id.toString(), Icons.menu_book_rounded)).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterOption(String title, String mode, IconData icon) {
    final bool active = selectedMode == mode;
    return InkWell(
      onTap: () {
        setState(() => selectedMode = mode);
        Navigator.pop(context);
      },
      borderRadius: BorderRadius.circular(12.r),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 8.w),
        child: Row(
          children: [
            Container(
              width: 36.w, height: 36.h,
              decoration: BoxDecoration(
                color: active ? _K.lightGreen : const Color(0xFFF5F0EA),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Icon(icon,
                color: active ? _K.darkGreen : _K.textMuted,
                size: 18.sp,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Text(title,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14.sp,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                    color: active ? _K.darkGreen : _K.textPrimary,
                  )),
            ),
            if (active)
              Icon(Icons.check_circle_rounded, color: _K.darkGreen, size: 20.sp),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    // التابلت بيتقاس بالعرض: نفس الشكل على الموبايل زي ما هو، ومقاسات ثابتة
    // على التابلت بدل ما تتكبّر مع العرض وتطلع ضخمة.
    final bool wide = MediaQuery.sizeOf(context).width >= 700;
    return Scaffold(
      backgroundColor: _K.bg,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            expandedHeight: wide ? 172.0 : 200.h,
            pinned: true,
            floating: true,
            snap: true,
            backgroundColor: _K.darkGreen,
            automaticallyImplyLeading: false,
            elevation: 0,
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.pin,
              background: _buildHeaderContent(wide),
            ),
            bottom: PreferredSize(
              preferredSize: Size.fromHeight(wide ? 46 : 48.h),
              child: _buildTabsRow(wide),
            ),
          ),
        ],
        body: _buildBody(),
      ),
    );
  }

  Widget _buildHeaderContent(bool wide) {
    return Stack(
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
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 700 : double.infinity),
              child: Column(
            children: [
              Padding(
                padding: wide
                    ? const EdgeInsets.fromLTRB(20, 12, 20, 0)
                    : EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("جميع القراء",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: wide ? 19 : 18.sp,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                              )),
                          Text(
                              "${reciters.isNotEmpty ? reciters.length : '—'} قارئاً من حول العالم",
                              style: TextStyle(
                                color: _K.accentGreen,
                                fontSize: wide ? 11.5 : 11.sp,
                                fontFamily: 'Cairo',
                              )),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Padding(
                padding: wide
                    ? const EdgeInsets.fromLTRB(16, 0, 16, 8)
                    : EdgeInsets.fromLTRB(16.w, 0, 16.w, 6.h),
                child: Container(
                  height: wide ? 42 : 40.h,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.13),
                    borderRadius: wide ? BorderRadius.circular(12) : BorderRadius.circular(12.r),
                    border: Border.all(color: Colors.white.withOpacity(0.18)),
                  ),
                  child: TextField(
                    controller: textEditingController,
                    onChanged: filterReciters,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: wide ? 13 : 13.sp,
                        fontFamily: 'Cairo'),
                    decoration: InputDecoration(
                      hintText: "ابحث عن قارئ...",
                      hintStyle: TextStyle(
                          color: Colors.white54,
                          fontSize: wide ? 13 : 13.sp,
                          fontFamily: 'Cairo'),
                      prefixIcon: Icon(Icons.search_rounded,
                          color: Colors.white54, size: wide ? 18 : 18.sp),
                      suffixIcon: textEditingController.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear_rounded,
                                  color: Colors.white54, size: wide ? 16 : 15.sp),
                              onPressed: () {
                                textEditingController.clear();
                                filterReciters('');
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
              SizedBox(height: wide ? 46 : 48.h),
            ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabsRow(bool wide) {
    return Container(
      color: _K.darkGreen,
      padding: wide
          ? const EdgeInsets.fromLTRB(16, 0, 16, 10)
          : EdgeInsets.fromLTRB(16.w, 0, 16.w, 10.h),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 700 : double.infinity),
          child: Row(
        children: [
          _buildTab("الكل", "all", wide),
          SizedBox(width: wide ? 8 : 8.w),
          _buildTab("المفضلة", "favorite", wide),
          const Spacer(),
          GestureDetector(
            onTap: () => context.push(AppRouter.radio),
            child: Container(
              padding: wide
                  ? const EdgeInsets.symmetric(horizontal: 12, vertical: 5)
                  : EdgeInsets.symmetric(horizontal: 12.w, vertical: 5.h),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: Colors.white.withOpacity(0.2)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.radio_rounded,
                      color: _K.accentGreen, size: wide ? 16 : 14.sp),
                  SizedBox(width: wide ? 6 : 6.w),
                  Text(
                    "الإذاعة",
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: wide ? 12 : 10.sp,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
          ),
        ),
      ),
    );
  }

  Widget _buildTab(String label, String mode, bool wide) {
    final bool active = selectedMode == mode;
    return GestureDetector(
      onTap: () {
        setState(() => selectedMode = mode);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: wide
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 6)
            : EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
        decoration: BoxDecoration(
          color: active ? _K.lightGreen : Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Text(label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: wide ? 13 : 10.sp,
              fontWeight: FontWeight.w700,
              color: active ? _K.darkGreen : Colors.white.withOpacity(0.75),
            )),
      ),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return  Center(child: CircularProgressIndicator(color: _K.darkGreen));
    }

    try {
      final list = _displayList;

      if (list.isEmpty) {
        return _buildEmptyState();
      }

      final screenWidth = MediaQuery.of(context).size.width;
      final isTablet = screenWidth > 600;

      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isTablet ? 700 : double.infinity),
          child: ListView.builder(
            // شريط التنقّل تحت عايم فوق القايمة (extendBody)، فلازم مساحة
            // زيادة على التابلت عشان آخر صف ما يتغطاش.
            padding: EdgeInsets.only(
              top: 10.h,
              bottom: 20.h + (isTablet ? 104 : 0),
            ),
            itemCount: list.length,
            itemBuilder: (context, index) {
              try {
                return _buildReciterCard(list[index], isTablet);
              } catch (e) {
                debugPrint("Error building reciter card at $index: $e");
                return const SizedBox.shrink();
              }
            },
          ),
        ),
      );
    } catch (e) {
      debugPrint("Error building reciters body: $e");
      return _buildErrorState();
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 40.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_rounded, size: 64.sp, color: _K.textMuted.withOpacity(0.5)),
            SizedBox(height: 16.h),
            Text(
              "لم نتمكن من العثور على نتائج",
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Cairo', color: _K.textPrimary, fontSize: 16.sp, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 40.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 64.sp, color: _K.textMuted.withOpacity(0.5)),
            SizedBox(height: 16.h),
            Text(
              "حدث خطأ غير متوقع",
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Cairo', color: _K.textPrimary, fontSize: 16.sp, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 24.h),
            ElevatedButton(
              onPressed: fetchReciters,
              style: ElevatedButton.styleFrom(backgroundColor: _K.darkGreen),
              child: const Text("إعادة المحاولة", style: TextStyle(color: Colors.white, fontFamily: 'Cairo')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReciterCard(Reciter reciter, bool isTablet) {
    try {
      final bool isFav = favoriteRecitersList.any((r) => r.id == reciter.id);
      final double avatarSize = isTablet ? 42.0 : 46.w;
      final double fontSize = isTablet ? 13.0 : 14.sp;
      final double subtitleSize = isTablet ? 10.5 : 11.sp;
      final double iconSize = isTablet ? 18.0 : 20.sp;
      final double favBoxSize = isTablet ? 30.0 : 32.w;

      return Container(
        margin: EdgeInsets.fromLTRB(
          isTablet ? 24 : 16.w, 
          0, 
          isTablet ? 24 : 16.w, 
          isTablet ? 8 : 10.h,
        ),
        decoration: BoxDecoration(
          color: _K.card,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: _K.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16.r),
          child: Material(
            color: Colors.transparent, // إصلاح مشكلة ListTile background
            child: Stack(
              children: [
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.05,
                    child: Image.asset(
                      'assets/images/zikrback.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Theme(
                  data: Theme.of(context).copyWith(
                    dividerColor: Colors.transparent,
                    splashColor: _K.darkGreen.withOpacity(0.1),
                  ),
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.symmetric(
                      horizontal: isTablet ? 16 : 14.w, 
                      vertical: isTablet ? 6 : 8.h,
                    ),
                    iconColor: _K.darkGreen,
                    collapsedIconColor: _K.textMuted,
                    leading: Container(
                      width: avatarSize, height: avatarSize,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [_K.darkGreen, _K.midGreen],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        reciter.name.isNotEmpty ? reciter.name[0] : "؟",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: iconSize,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    title: Row(
                      children: [
                        // على التابلت الاسم ياخد عرضه الطبيعي بدل ما يتشد
                        // لآخر السطر ويسيب فراغ ميّت في النص.
                        Flexible(
                          fit: isTablet ? FlexFit.loose : FlexFit.tight,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(reciter.name,
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: fontSize,
                                    fontWeight: FontWeight.w700,
                                    color: _K.textPrimary,
                                  )),
                              Text(
                                  reciter.moshaf.isNotEmpty
                                      ? "${reciter.moshaf.length} ${reciter.moshaf.length == 1 ? 'رواية' : 'روايات'}"
                                      : "",
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: subtitleSize,
                                    color: _K.textMuted,
                                  )),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () => _toggleFavorite(reciter),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: favBoxSize, height: favBoxSize,
                            decoration: BoxDecoration(
                              color: isFav ? const Color(0xFFFFE4E4) : _K.favBg,
                              borderRadius: BorderRadius.circular(9.r),
                              border: Border.all(color: _K.favBorder),
                            ),
                            child: Icon(
                              isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                              color: _K.favIcon,
                              size: isTablet ? 15.0 : 16.sp,
                            ),
                          ),
                        ),
                        SizedBox(width: 8.w),
                      ],
                    ),
                    children: reciter.moshaf.map((m) => _buildMoshafRow(reciter, m, isTablet)).toList(),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      return const SizedBox.shrink();
    }
  }

  Widget _buildMoshafRow(Reciter reciter, Moshaf moshaf, bool isTablet) {
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RecitersSurahListPage(
            reciter: reciter,
            mushaf: moshaf,
            jsonData: suwar,
          ),
        ),
      ),
      borderRadius: BorderRadius.only(
        bottomRight: Radius.circular(16.r),
        bottomLeft:Radius.circular(16.r),
      ),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isTablet ? 16 : 14.w, 
          vertical: isTablet ? 8 : 10.h,
        ),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: _K.border)),
        ),
        child: Row(
          children: [
            Container(
              width: isTablet ? 26.0 : 30.w, 
              height: isTablet ? 26.0 : 30.h,
              decoration: BoxDecoration(
                color: _K.lightGreen,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: const Color(0xFFC3E6CB)),
              ),
              child: Icon(Icons.menu_book_rounded, color: _K.darkGreen, size: isTablet ? 13.0 : 15.sp),
            ),
            SizedBox(width: isTablet ? 10.0 : 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(moshaf.name,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: isTablet ? 13.0 : 12.sp,
                        fontWeight: FontWeight.w600,
                        color: _K.textPrimary,
                      )),
                  Text(
                    "${moshaf.surahTotal} سورة ${moshaf.surahTotal == 114 ? '(مصحف كامل)' : ''}",
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: isTablet ? 9.5 : 10.sp,
                      color: moshaf.surahTotal == 114 ? _K.darkGreen : Colors.orange,
                    ),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _actionButton(
                  bg: _K.playBg,
                  icon: Icons.play_circle_outline_rounded,
                  iconColor: _K.playIcon,
                  tooltip: "تشغيل",
                  isTablet: isTablet,
                  onTap: () => _startPlaying(reciter, moshaf),
                ),
                SizedBox(width: isTablet ? 8.0 : 6.w),
                _actionButton(
                  bg: _K.dlBg,
                  icon: Icons.download_for_offline_outlined,
                  iconColor: _K.dlIcon,
                  tooltip: "تنزيل",
                  isTablet: isTablet,
                  onTap: () => playerPageBloc.add(
                    DownloadAllSurahs(moshaf: moshaf, reciter: reciter),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton({
    required Color bg,
    required IconData icon,
    required Color iconColor,
    required String tooltip,
    required VoidCallback onTap,
    bool isTablet = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: isTablet ? 32.0 : 32.w,
          height: isTablet ? 32.0 : 32.h,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9.r),
          ),
          child: Icon(icon, color: iconColor, size: isTablet ? 18.0 : 17.sp),
        ),
      ),
    );
  }
}
