/// Test the details of each photo a shared album carries for its recipients.
///
// Time-stamp: <Wednesday 2026-12-16 14:00:00 +1100 Graham Williams>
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

import 'package:flutter_test/flutter_test.dart';

import 'package:photopod/models/albums.dart';
import 'package:photopod/models/catalog_entry.dart';
import 'package:photopod/models/favourites.dart';
import 'package:photopod/services/shared_details.dart';

void main() {
  const path = 'photopod/data/media/2/abc.jpg.enc.ttl';
  const root = 'https://pods.example/kt/';

  final entry = const CatalogEntry(
    path,
    name: 'Beach.jpg',
    taken: '2026-01-05T10:00:00.000',
    tags: [PhotoTag('Beach', source: 'analyser', confidence: 0.9)],
    hash: 'ignored',
  );
  final details = <String, Object>{
    path: entry.toJson()
      ..remove('path')
      ..remove('sha256'),
  };

  group('SharedDetails', () {
    test('an album carries no details unless given some', () {
      final text = encodeAlbum([path], name: 'Holiday');
      expect(SharedDetails.rawOf(text), isNull);
      expect(SharedDetails.digestOf(SharedDetails.rawOf(text)), '');
    });

    test('a shared album carries each photo as its catalog has it', () {
      final text = encodeAlbum([path], name: 'Holiday', details: details);
      expect(decodeAlbum(text), {path});
      expect(decodeAlbumName(text), 'Holiday');

      final found = SharedDetails.decode(text, (p) => '$root$p');
      final shared = found['$root$path']!;
      expect(shared.path, '$root$path');
      expect(shared.name, 'Beach.jpg');
      expect(shared.taken, '2026-01-05T10:00:00.000');
      expect(shared.tags.single.label, 'Beach');
      expect(shared.hash, isNull);
    });

    test('what a file carries reads back as what was written', () {
      final text = encodeAlbum([path], name: 'Holiday', details: details);
      expect(
        SharedDetails.digestOf(SharedDetails.rawOf(text)),
        SharedDetails.digestOf(details),
      );
    });

    test('Favourites carries details as an album does', () {
      final text = encodeFavourites([path], details: details);
      expect(decodeFavourites(text), {path});
      expect(SharedDetails.decode(text, (p) => '$root$p').keys, ['$root$path']);
    });

    test('an album that is not shared is given no details', () {
      SharedDetails.shared = const [];
      expect(SharedDetails.of('Holiday', [path]), isNull);
    });
  });
}
