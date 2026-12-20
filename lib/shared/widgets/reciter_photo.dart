import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// Displays an existing reciter photo without fetching or refreshing its URL.
class ReciterPhoto extends StatefulWidget {
  const ReciterPhoto({
    super.key,
    required this.cachedUrl,
    required this.placeholder,
    this.readCachedImage = _readCachedImage,
  });

  final Object? cachedUrl;
  final Widget placeholder;
  final Future<ImageProvider?> Function(String key) readCachedImage;

  static Future<ImageProvider?> _readCachedImage(String key) async {
    final entry = await DefaultCacheManager().getFileFromCache(key);
    if (entry == null) return null;
    return FileImage(File(entry.file.path));
  }

  @override
  State<ReciterPhoto> createState() => _ReciterPhotoState();
}

class _ReciterPhotoState extends State<ReciterPhoto> {
  Future<ImageProvider?>? _photo;

  @override
  void initState() {
    super.initState();
    _lookup();
  }

  @override
  void didUpdateWidget(covariant ReciterPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cachedUrl != widget.cachedUrl ||
        oldWidget.readCachedImage != widget.readCachedImage) {
      _lookup();
    }
  }

  void _lookup() {
    final key = widget.cachedUrl;
    _photo = key is String && key.trim().isNotEmpty
        ? widget.readCachedImage(key)
        : null;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ImageProvider?>(
        future: _photo,
        builder: (context, snapshot) {
          final image = snapshot.data;
          if (snapshot.connectionState != ConnectionState.done ||
              image == null) {
            return widget.placeholder;
          }
          return Image(
            image: image,
            width: double.infinity,
            height: double.infinity,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) => widget.placeholder,
          );
        },
      );
}

/// A neutral bundled silhouette that needs neither a network nor an icon font.
class ReciterPhotoPlaceholder extends StatelessWidget {
  const ReciterPhotoPlaceholder(
      {super.key, required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Center(
        child: CustomPaint(
          size: Size.square(size),
          painter: _Silhouette(color),
        ),
      );
}

class _Silhouette extends CustomPainter {
  const _Silhouette(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final unit = size.shortestSide;
    canvas.drawCircle(Offset(unit * .5, unit * .31), unit * .19, paint);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(unit * .14, unit * .56, unit * .72, unit * .33),
        topLeft: Radius.circular(unit * .23),
        topRight: Radius.circular(unit * .23),
        bottomLeft: Radius.circular(unit * .06),
        bottomRight: Radius.circular(unit * .06),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _Silhouette oldDelegate) =>
      color != oldDelegate.color;
}
