/// Test the caption along the bottom of the slideshow.
///
// Time-stamp: <>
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

import 'package:photopod/models/media_item.dart';
import 'package:photopod/widgets/slideshow_caption.dart';

MediaItem _item({DateTime? modified}) => MediaItem(
  name: 'beach.jpg',
  rawName: 'beach.jpg',
  path: 'photopod/data/beach.jpg',
  url: 'https://pod.example/photopod/data/beach.jpg',
  isFolder: false,
  modified: modified,
);

void main() {
  test('the caption names the album, the file and the date', () {
    expect(
      SlideshowCaption.textOf(
        _item(modified: DateTime(2026, 9, 22, 14, 5)),
        'Holiday',
      ),
      'Holiday  ·  beach.jpg  ·  2026-09-22 14:05',
    );
  });

  test('the caption ends with the place, when it is known', () {
    expect(
      SlideshowCaption.textOf(_item(), 'Holiday', place: 'Canberra'),
      'Holiday  ·  beach.jpg  ·  Canberra',
    );
  });

  test('a photo that does not say where it was taken has no place', () {
    expect(SlideshowCaption.placeOf(_item()), isNull);
  });

  test('the caption leaves out what is not known', () {
    expect(SlideshowCaption.textOf(_item(), null), 'beach.jpg');
    expect(SlideshowCaption.textOf(_item(), ''), 'beach.jpg');
  });
}
