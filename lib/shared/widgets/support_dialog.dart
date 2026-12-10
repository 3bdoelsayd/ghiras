import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';

class SupportDialog extends StatelessWidget {
  const SupportDialog({super.key});

  static void show(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const SupportDialog(),
    );
  }

  /// لينك التقييم للمتجر اللي إحنا عليه، أو فاضي لو مفيش صفحة للمتجر ده.
  String get _rateLink =>
      defaultTargetPlatform == TargetPlatform.iOS
          ? AppStrings.appStoreAppleLink
          : AppStrings.appStoreLink;

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text(
          "دعم التطبيق",
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold)
      ),
      // الصفوف بقت تلاتة، فبنخلي المحتوى يتزحلق بدل ما يطفح على الشاشات
      // القصيرة (زي iPhone SE).
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.check_circle_outline_rounded, color: Colors.green, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "تطبيق غراس خالٍ تماماً من الإعلانات لضمان أفضل تجربة للمستخدم.",
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 12, fontWeight: FontWeight.bold, color: Colors.green),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          const Text(
            "غِراس تطبيق صدقة جارية، دعمك لنا بالتقييم أو المساهمة يساعدنا على الاستمرار في تطويره.",
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Cairo', fontSize: 13),
          ),
          const SizedBox(height: 20),
          
          // خيار التقييم: على أندرويد Google Play، وعلى iOS الـ App Store.
          // ولحد ما يبقى للتطبيق صفحة على App Store، الصف بيختفي على iOS
          // بدل ما يوديه متجر تاني.
          if (_rateLink.isNotEmpty) ...[
            _buildOption(
              icon: Icons.star_rate_rounded,
              title: "تقييم التطبيق",
              subtitle: "قيمنا بـ 5 نجوم على المتجر",
              color: Colors.amber,
              onTap: () async {
                final Uri url = Uri.parse(_rateLink);
                if (await canLaunchUrl(url)) {
                  await launchUrl(url, mode: LaunchMode.externalApplication);
                }
              },
            ),
            const SizedBox(height: 12),
          ],

          // خيار فودافون كاش
          _buildOption(
            icon: Icons.phone_android_rounded,
            title: "فودافون كاش",
            subtitle: "01070753891",
            color: Colors.red,
            isCopyable: true,
            copyValue: "01070753891",
          ),
            const SizedBox(height: 12),

            // خيار انستا باي: العنوان نص وبيتنسخ. مفيش QR دلوقتي — الـ payload
          // بتاعه بيتولّد من تطبيق انستا باي، ولو اتعمل بعدين بيتحط هنا.
            _buildOption(
              icon: Icons.account_balance_wallet_rounded,
              title: "انستا باي",
              subtitle: AppStrings.instaPayAddress,
              color: Colors.deepPurple,
              isCopyable: true,
              copyValue: AppStrings.instaPayAddress,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text("إغلاق", style: TextStyle(fontFamily: 'Cairo', color: AppColors.primary)),
        )
      ],
    );
  }

  Widget _buildOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    VoidCallback? onTap,
    bool isCopyable = false,
    String? copyValue,
  }) {
    return InkWell(
      onTap: isCopyable ? () {
        Clipboard.setData(ClipboardData(text: copyValue!));
        Get.snackbar(
          "تم النسخ",
          "تم نسخ رقم $title",
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.green.withOpacity(0.8),
          colorText: Colors.white,
          margin: const EdgeInsets.all(15),
        );
      } : onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold, fontSize: 14)),
                  // العنوان الطويل (زي انستا باي) بيتصغّر عشان يبان في سطر
                  // واحد بدل ما يتقطع في النص.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(subtitle,
                        maxLines: 1,
                        style: TextStyle(fontSize: 11, color: AppColors.textGrey)),
                  ),
                ],
              ),
            ),
            Icon(isCopyable ? Icons.copy_rounded : Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
