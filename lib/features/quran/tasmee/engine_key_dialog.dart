import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import 'quran_lab_service.dart';

/// نافذة «مفتاح المحرك»: بتاخد مفتاح محرك التسميع مرة واحدة، بتحفظه في
/// صندوق الإعدادات، وبتقول للمستخدم بصراحة المحرك شغال ولا لأ.
///
/// المفتاح المحفوظ ما بيترجعش يتعرض على الشاشة، وما بيتكتبش في أي لوج.
Future<void> showEngineKeyDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _EngineKeyDialog(),
  );
}

class _EngineKeyDialog extends StatefulWidget {
  const _EngineKeyDialog();

  @override
  State<_EngineKeyDialog> createState() => _EngineKeyDialogState();
}

class _EngineKeyDialogState extends State<_EngineKeyDialog> {
  final TextEditingController _field = TextEditingController();
  bool _busy = false;
  String? _status;
  bool _active = false;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _field.text.trim();
    if (value.isEmpty) {
      setState(() {
        _active = false;
        _status = 'اكتب المفتاح الأول';
      });
      return;
    }
    setState(() {
      _busy = true;
      _status = 'بنتأكد من المفتاح...';
    });

    final saved = await QuranLabService.saveKey(value);
    // المفتاح ما يفضلش مكتوب في الخانة بعد الحفظ.
    _field.clear();
    if (!mounted) return;
    if (!saved) {
      setState(() {
        _busy = false;
        _active = false;
        _status = 'مش قادرين نحفظ المفتاح، جرب تاني';
      });
      return;
    }

    final error = await QuranLabService().checkKey();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _active = error == null;
      _status = error ?? 'المحرك شغال ✓';
    });
  }

  Future<void> _clear() async {
    await QuranLabService.saveKey('');
    if (!mounted) return;
    setState(() {
      _active = false;
      _status = 'اتشال المفتاح، والمحرك مش متفعل';
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasStored = QuranLabService().hasKey;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        'مفتاح المحرك',
        style: TextStyle(
          fontFamily: 'Cairo',
          fontWeight: FontWeight.w900,
          color: AppColors.textDark,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'التسميع بيشتغل بمحرك Quran Lab. الصق مفتاح المحرك مرة واحدة '
            'وهيتحفظ في التطبيق، ومش هتحتاج أي أمر خاص في البناء.',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              height: 1.6,
              color: AppColors.textGrey,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _field,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: hasStored ? 'المفتاح محفوظ — الصق مفتاح جديد لو حبيت' : 'qlk_v1_...',
              hintStyle: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                color: AppColors.textMuted,
              ),
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (_status != null) ...[
            const SizedBox(height: 10),
            Text(
              _status!,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: _active ? AppColors.primary : Colors.redAccent,
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (hasStored)
          TextButton(
            onPressed: _busy ? null : _clear,
            child: Text(
              'امسح المفتاح',
              style: TextStyle(fontFamily: 'Cairo', color: AppColors.textGrey),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'إغلاق',
            style: TextStyle(fontFamily: 'Cairo', color: AppColors.textGrey),
          ),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
          child: Text(
            _busy ? '...' : 'حفظ',
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
