/// Tests for exporting the album to a folder and importing it back.
///
// Time-stamp: <Tuesday 2026-12-08 10:29:18 +1100 Graham Williams>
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

import 'package:photopod/models/catalog_entry.dart';
import 'package:photopod/services/media_backup.dart';

void main() {
  test('the folder is named for the minute it was made', () {
    expect(
      backupFolderName(DateTime(2026, 3, 7, 9, 5)),
      'photopod_backup_20260307_0905',
    );
  });

  test('two photos of the same name are both kept, whatever the case', () {
    final taken = <String>{};
    expect(uniqueFileName('beach.jpg', taken), 'beach.jpg');
    expect(uniqueFileName('Beach.JPG', taken), 'Beach_2.JPG');
    expect(uniqueFileName('beach.jpg', taken), 'beach_3.jpg');
    expect(uniqueFileName('a:b.png', taken), 'a_b.png');
  });

  final mather = CatalogEntry(
    'mather.jpg',
    name: 'mather.jpg',
    title: const PhotoTitle('At the telescope'),
    place: const PhotoPlace('Houston', latitude: 29.76, longitude: -95.37),
    taken: '2017-04-01T10:00:00.000',
    tags: const [PhotoTag('Portrait', source: 'analyser', confidence: 0.9)],
    faces: const [
      PhotoFace('John Mather', box: [0.1, 0.1, 0.3, 0.4]),
    ],
    hash: 'a' * 64,
  );

  test('the manifest keeps everything known about each photo', () {
    final manifest = BackupManifest(
      files: {'mather.jpg': mather},
      albums: {
        'Laureates': ['mather.jpg'],
      },
      favourites: ['mather.jpg'],
      exported: DateTime.utc(2026, 12, 8),
    );
    final back = BackupManifest.decode(manifest.encode())!;
    final entry = back.files['mather.jpg']!;

    expect(entry.toJson(), mather.toJson());
    expect(back.albums, {
      'Laureates': ['mather.jpg'],
    });
    expect(back.favourites, ['mather.jpg']);
    expect(back.exported, DateTime.utc(2026, 12, 8));
  });

  test('anything that is not a manifest is refused', () {
    expect(BackupManifest.decode('not json'), isNull);
    expect(BackupManifest.decode('{"format": "other"}'), isNull);
    expect(BackupManifest.decode('[]'), isNull);
  });

  test('each photo is found again in the Pod by its digest', () {
    final manifest = BackupManifest(
      files: {
        'mather.jpg': mather,
        'missing.jpg': CatalogEntry('missing.jpg', hash: 'b' * 64),
        'unhashed.jpg': const CatalogEntry('unhashed.jpg'),
      },
    );
    final places = manifest.placesIn([
      CatalogEntry('photopod/data/media/x1.jpg.enc', hash: 'a' * 64),
      const CatalogEntry('photopod/data/media/x2.jpg.enc'),
    ]);
    expect(places, {'mather.jpg': 'photopod/data/media/x1.jpg.enc'});
  });

  group('BackupFolder', () {
    late Directory temp;
    setUp(() async => temp = await Directory.systemTemp.createTemp('backup'));
    tearDown(() async => temp.delete(recursive: true));

    test('writes photos dated when taken, and reads them back', () async {
      final folder = BackupFolder.join(temp.path, 'photopod_backup');
      expect(await BackupFolder.prepare(folder), isEmpty);

      final taken = DateTime(2020, 5, 6, 7, 8);
      await BackupFolder.write(
        folder,
        'a.jpg',
        Uint8List.fromList([1, 2, 3]),
        modified: taken,
      );
      await BackupFolder.writeText(folder, backupManifestName, '{}');
      expect(await BackupFolder.prepare(folder), {'a.jpg', backupManifestName});
      expect(await BackupFolder.readText(folder, backupManifestName), '{}');
      expect(await BackupFolder.readText(folder, 'none.json'), isNull);

      final found = await BackupFolder.mediaIn(folder);
      expect(found.map((f) => f.name), ['a.jpg']);
      expect(await found.single.read(), [1, 2, 3]);
      expect(await found.single.modified(), taken);
    });

    test('finds photos in folders within, but nothing hidden', () async {
      final root = temp.path;
      Future<void> make(String path) async {
        final file = File(BackupFolder.join(root, path));
        await file.parent.create(recursive: true);
        await file.writeAsBytes([0]);
      }

      await make('b.png');
      await make('trip/c.MOV');
      await make('notes.txt');
      await make('.DS_Store');
      await make('.thumbnails/d.jpg');
      await make('trip/.e.jpg');

      final found = await BackupFolder.mediaIn(root);
      expect(found.map((f) => f.name), ['b.png', 'c.MOV']);
    });
  });
}
