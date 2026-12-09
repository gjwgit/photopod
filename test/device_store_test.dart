/// Tests for keeping photos and videos on this device rather than in a Pod.
///
// Time-stamp: <Tuesday 2026-12-08 14:59:22 +1100 Graham Williams>
///
/// Copyright (C) 2026, Togaware Pty Ltd.
///
/// Licensed under the GNU General Public License, Version 3 (the "License").
///
/// License: https://opensource.org/license/gpl-3-0
//
// This program is free software: you can redistribute it and/or modify it under
// the terms of the GNU General Public License as published by the Free Software
// Foundation, either version 3 of the License, or (at your option) any later
// version.
//
// This program is distributed in the hope that it will be useful, but WITHOUT
// ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
// FOR A PARTICULAR PURPOSE. See the GNU General Public License for more
// details.
//
// You should have received a copy of the GNU General Public License along with
// this program. If not, see <https://opensource.org/license/gpl-3-0>.
///
/// Authors: Graham Williams

library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:photopod/models/albums.dart';
import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/device_store.dart';
import 'package:photopod/services/media_catalog.dart';

void main() {
  group('DeviceStore.newPath', () {
    test('files a photo by the first digit of its random name', () {
      final path = DeviceStore.newPath('beach.JPG');
      expect(isDevicePath(path), isTrue);
      expect(
        path,
        matches(RegExp(r'^device:media/([0-9a-f])/\1[0-9a-f]{31}\.jpg$')),
      );
    });

    test('is never taken for a path in the Pod', () {
      expect(isDevicePath('photopod/data/media/3/3f9c.jpg.enc.ttl'), isFalse);
    });

    test('is catalogued under its own path', () {
      final path = DeviceStore.newPath('beach.jpg');
      expect(catalogKeyOf(path), path);
    });
  });

  group('DeviceStore files', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('photopod_device_');
      DeviceFiles.rootOverride = dir.path;
    });

    tearDown(() async {
      DeviceFiles.rootOverride = null;
      await dir.delete(recursive: true);
    });

    test('keeps a photo, reads it back and removes it', () async {
      final path = DeviceStore.newPath('beach.jpg');
      final bytes = Uint8List.fromList([1, 2, 3, 4]);

      expect(await DeviceStore.exists(path), isFalse);
      await DeviceStore.write(path, bytes);
      expect(await DeviceStore.exists(path), isTrue);
      expect(await DeviceStore.read(path), bytes);

      final shard = path.substring(
        devicePathPrefix.length,
        path.lastIndexOf('/'),
      );
      final listed = await DeviceFiles.list(shard);
      expect(listed.map((file) => file.name), [path.split('/').last]);
      expect(listed.single.size, 4);

      await DeviceStore.delete(path);
      expect(await DeviceStore.exists(path), isFalse);
      await DeviceStore.delete(path);
    });

    test('keeps PhotoPod\'s own files beside the photos', () async {
      expect(await DeviceStore.readJson('catalog.json'), isNull);
      await DeviceStore.writeJson('catalog.json', '{"version":2}');
      expect(await DeviceStore.readJson('catalog.json'), '{"version":2}');
    });

    test('lists nothing for a folder that is not there', () async {
      expect(await DeviceFiles.list('media/0'), isEmpty);
    });

    test('refuses a path in the Pod', () {
      expect(
        () => DeviceStore.read('photopod/data/media/3/3f9c.jpg.enc.ttl'),
        throwsArgumentError,
      );
    });
  });

  group('albums on this device', () {
    test('round trip, sorted, keeping empty albums', () {
      final albums = {
        'Holiday': {'device:media/b/b.jpg', 'device:media/a/a.jpg'},
        'Empty': <String>{},
      };
      final text = encodeDeviceAlbums(albums);
      expect(decodeDeviceAlbums(text), albums);
      expect(text.indexOf('Empty'), lessThan(text.indexOf('Holiday')));
      expect(
        text.indexOf('device:media/a'),
        lessThan(text.indexOf('device:media/b')),
      );
    });

    test('keep only what is on this device', () {
      final text = encodeDeviceAlbums({
        'Mixed': {'device:media/a/a.jpg', 'photopod/data/media/3/3f.jpg'},
      });
      expect(decodeDeviceAlbums(text), {
        'Mixed': {'device:media/a/a.jpg'},
      });
    });

    test('a damaged file holds no albums', () {
      expect(decodeDeviceAlbums('not json'), isEmpty);
      expect(decodeDeviceAlbums('{"albums": []}'), isEmpty);
    });
  });
}
