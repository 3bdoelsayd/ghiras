import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/shared/widgets/reciter_photo.dart';

const _url = 'https://example.invalid/reciter.png';
const _placeholder = ReciterPhotoPlaceholder(color: Colors.black, size: 18);

void main() {
  Future<void> pumpPhoto(
    WidgetTester tester,
    Object? key,
    Future<ImageProvider?> Function(String) read,
  ) async {
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: SizedBox.square(
          dimension: 40,
          child: ReciterPhoto(
            cachedUrl: key,
            placeholder: _placeholder,
            readCachedImage: read,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('missing, blank or malformed values never look up a photo',
      (tester) async {
    var calls = 0;
    Future<ImageProvider?> read(String key) async {
      calls++;
      return null;
    }

    for (final invalid in [null, '', '  ', 7]) {
      await pumpPhoto(tester, invalid, read);
      expect(find.byType(ReciterPhotoPlaceholder), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    }
    expect(calls, 0);
  });

  testWidgets('a legacy key with no bytes or a cache error uses placeholder',
      (tester) async {
    Future<ImageProvider?> miss(String key) async {
      expect(key, _url);
      return null;
    }

    await pumpPhoto(tester, _url, miss);
    expect(find.byType(ReciterPhotoPlaceholder), findsOneWidget);
    Future<ImageProvider?> cacheError(String key) async {
      throw StateError('cache unavailable');
    }

    await pumpPhoto(tester, _url, cacheError);
    expect(find.byType(ReciterPhotoPlaceholder), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('existing bytes are used, without flashing on unchanged rebuild',
      (tester) async {
    final photo = MemoryImage(base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jpZkAAAAASUVORK5CYII='));
    var calls = 0;
    Future<ImageProvider?> hit(String key) async {
      expect(key, _url);
      calls++;
      return photo;
    }

    await pumpPhoto(tester, _url, hit);
    await pumpPhoto(tester, _url, hit);
    expect(tester.widget<Image>(find.byType(Image)).image, same(photo));
    expect(calls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new cache key never shows the previous reciter photo',
      (tester) async {
    final photo = MemoryImage(base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jpZkAAAAASUVORK5CYII='));
    Future<ImageProvider?> read(String key) async => key == _url ? photo : null;
    await pumpPhoto(tester, _url, read);
    expect(find.byType(Image), findsOneWidget);
    await pumpPhoto(tester, 'https://example.invalid/another.png', read);
    expect(find.byType(Image), findsNothing);
    expect(find.byType(ReciterPhotoPlaceholder), findsOneWidget);
  });
}
