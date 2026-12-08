import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass_v2/flutter_compass_v2.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:adhan/adhan.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/app_router.dart';

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  bool _isLoading = true;
  bool _hasFix = false;
  double _qiblaDirection = 0;
  bool _isAligned = false;

  @override
  void initState() {
    super.initState();
    _initQibla();
  }

  Future<void> _initQibla() async {
    try {
      final box = Hive.box('settings');
      double? lat;
      double? lng;

      // ١) الموقع المحفوظ (يدوي أو GPS) لو لسه صالح.
      if (box.get('useManualLocation', defaultValue: false)) {
        lat = box.get('manualLat');
        lng = box.get('manualLng');
      } else {
        lat = box.get('lastLat');
        lng = box.get('lastLng');
        final fixedAt = DateTime.tryParse(
            (box.get('lastFixedAt', defaultValue: '') as String?) ?? '');
        if (LocationService.isStale(fixedAt)) {
          lat = null;
          lng = null;
        }
      }

      // ٢) مفيش موقع صالح: نطلبه مرة واحدة من مكان واحد.
      if (lat == null || lng == null) {
        final outcome = await LocationService.locate();
        if (outcome.ok) {
          lat = outcome.place!.lat;
          lng = outcome.place!.lng;
          box.put('lastLat', lat);
          box.put('lastLng', lng);
          box.put('lastCity', outcome.place!.label);
          box.put('lastFixedAt', DateTime.now().toIso8601String());
        }
      }

      if (!mounted) return;
      if (lat == null || lng == null) {
        setState(() {
          _hasFix = false;
          _isLoading = false;
        });
        return;
      }

      final qibla = Qibla(Coordinates(lat, lng));
      setState(() {
        _qiblaDirection = qibla.direction;
        _hasFix = true;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _hasFix = false;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _pickLocation() async {
    await context.push(AppRouter.locationPicker);
    if (!mounted) return;
    setState(() => _isLoading = true);
    await _initQibla();
  }

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.primary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('اتجاه القبلة', 
          style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold, color: AppColors.primary)),
        centerTitle: true,
      ),
      body: _isLoading
        ? Center(child: CircularProgressIndicator(color: AppColors.primary))
        : !_hasFix
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_off_rounded,
                      size: 56, color: AppColors.textMuted),
                  const SizedBox(height: 14),
                  Text(
                    "محتاجين نعرف موقعك الأول عشان نحسب اتجاه القبلة",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 15,
                        color: AppColors.textGrey),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _pickLocation,
                    icon: const Icon(Icons.place_rounded),
                    label: const Text("حدد موقعك",
                        style: TextStyle(
                            fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryFill,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(180, 48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ],
              ),
            ),
          )
        : StreamBuilder<CompassEvent>(
            stream: FlutterCompass.events,
            builder: (context, snapshot) {
              if (snapshot.hasError) return Center(child: Text('خطأ في المستشعر: ${snapshot.error}'));
              
              final double? direction = snapshot.data?.heading;
              if (direction == null) return const Center(child: Text('البوصلة غير مدعومة'));

              // حساب الانحراف
              double currentHeading = direction < 0 ? direction + 360 : direction;
              double qiblaOffset = _qiblaDirection - currentHeading;
              
              // التحقق من المحاذاة (إذا كان الفرق أقل من 10 درجات)
              bool aligned = (qiblaOffset.abs() % 360) < 10 || (qiblaOffset.abs() % 360) > 350;
              
              if (aligned && !_isAligned) {
                HapticFeedback.lightImpact();
                _isAligned = true;
              } else if (!aligned && _isAligned) {
                _isAligned = false;
              }

              return LayoutBuilder(builder: (context, constraints) {
                // البوصلة بتتقاس بالمساحة المتاحة مش بعرض الشاشة، عشان ما
                // تطلعش بره الشاشة على التابلت في الوضع الأفقي.
                final dial = min(
                  constraints.maxWidth * 0.8,
                  constraints.maxHeight * 0.62,
                );
                return Center(
                child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _isAligned ? "الجهاز يشير إلى اتجاه القبلة" : "قم بتدوير الجهاز حتى يتغير السهم للأخضر",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        color: _isAligned ? Colors.green : AppColors.textGrey,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // جسم البوصلة
                    SizedBox(
                      width: dial,
                      height: dial,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // الدائرة الخارجية والاتجاهات
                          AnimatedRotation(
                            turns: -currentHeading / 360,
                            duration: const Duration(milliseconds: 200),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppColors.quranPage,
                                    boxShadow: [BoxShadow(color: AppColors.shadow, blurRadius: 20)],
                                    border: Border.all(color: AppColors.border, width: 10),
                                  ),
                                ),
                                // رسم النقاط البسيطة
                                ...List.generate(36, (i) => Transform.rotate(
                                  angle: i * 10 * (pi / 180),
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    child: Container(
                                      margin: const EdgeInsets.only(top: 15),
                                      width: 2, height: 8,
                                      color: AppColors.border,
                                    ),
                                  ),
                                )),
                                _buildDir('N', 0, Colors.red),
                                _buildDir('E', 90, AppColors.primary),
                                _buildDir('S', 180, AppColors.primary),
                                _buildDir('W', 270, AppColors.primary),
                              ],
                            ),
                          ),

                          // سهم القبلة (مربوط في السنتر بالمللي)
                          AnimatedRotation(
                            turns: qiblaOffset / 360,
                            duration: const Duration(milliseconds: 200),
                            child: SizedBox(
                              height: dial,
                              width: dial,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  // السهم: القاعدة بتاعته في السنتر بالظبط
                                  Transform.translate(
                                    offset: Offset(0, -dial * 0.156), // نصف طول السهم للأعلى
                                    child: SvgPicture.asset(
                                      "assets/images/needle.svg",
                                      height: dial * 0.31,
                                      fit: BoxFit.contain,
                                      colorFilter: ColorFilter.mode(
                                        _isAligned ? Colors.green : const Color(0xFFF39C12),
                                        BlendMode.srcIn,
                                      ),
                                    ),
                                  ),
                                  // أيقونة الكعبة: راكبة فوق رأس السهم بالظبط
                                  Transform.translate(
                                    offset: Offset(0, -dial * 0.31), 
                                    child: Container(
                                      padding: const EdgeInsets.all(5),
                                      decoration: BoxDecoration(
                                        color: _isAligned ? Colors.green : const Color(0xFFF39C12),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 2),
                                        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
                                      ),
                                      child: const Icon(Icons.mosque_rounded, color: Colors.white, size: 18),
                                    ),
                                  ),
                                  // نقطة تثبيت في المركز عشان الشكل يكمل
                                  Container(
                                    width: 10, height: 10,
                                    decoration: const BoxDecoration(color: Color(0xFFF39C12), shape: BoxShape.circle),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // نقطة ارتكاز صغيرة في المركز (اختياري لجمال التصميم)
                          Container(
                            width: 8, height: 8,
                            decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),
                    Text("اتجاه القبلة من الشمال", style: TextStyle(fontFamily: 'Cairo', color: AppColors.textGrey, fontSize: 16)),
                    Text("${_qiblaDirection.toInt()}°", style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: Colors.green)),
                  ],
                ),
                ),
                );
              });
            },
          ),
    );
  }

  Widget _buildDir(String text, double angle, Color color) {
    return Transform.rotate(
      angle: angle * (pi / 180),
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.only(top: 25),
          child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 22)),
        ),
      ),
    );
  }
}
