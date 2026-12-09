/// Tests for grouping the faces found in the album into people.
///
// Time-stamp: <Tuesday 2026-12-08 16:05:51 +1100 Graham Williams>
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
/// Authors: Tony Chen

library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:photopod/models/catalog_entry.dart';
import 'package:photopod/models/face_book.dart';

/// A unit-length embedding pointing mostly along [axis], nudged by [jitter]
/// along the next one, so that two calls with the same axis are one person.

Float32List _face(int axis, [double jitter = 0]) {
  final values = Float32List(512);
  values[axis] = 1;
  values[(axis + 1) % 512] = jitter;
  final norm = math.sqrt(1 + jitter * jitter);
  for (var i = 0; i < values.length; i++) {
    values[i] /= norm;
  }
  return values;
}

FoundFace _found(
  Float32List embedding, {
  double size = 0.2,
  double left = 0.1,
  bool withImage = true,
}) => (
  box: [left, 0.1, size, size],
  score: 0.95,
  embedding: embedding,
  image: withImage ? Uint8List.fromList([0xff, 0xd8, 1, 2]) : null,
);

void main() {
  group('movePhotos', () {
    test('keeps the faces and the people of a photo that moved', () {
      final book = FaceBook()
        ..addPhoto('pod/x1', [_found(_face(0))], url: 'https://example.org/x1')
        ..addPhoto('pod/x2', [_found(_face(0, 0.2)), _found(_face(10))])
        ..addPhoto('pod/x3', const []);
      final people = book.people.keys.toSet();

      book.movePhotos({
        'pod/x2': 'device:media/a/a.jpg',
        'pod/x3': 'device:media/b/b.jpg',
      });

      expect(book.scanned, {
        'pod/x1',
        'device:media/a/a.jpg',
        'device:media/b/b.jpg',
      });
      expect(book.hasScanned('pod/x2'), isFalse);
      expect(book.faces.values.map((face) => face.path).toList()..sort(), [
        'device:media/a/a.jpg',
        'device:media/a/a.jpg',
        'pod/x1',
      ]);
      for (final face in book.faces.entries) {
        expect(face.key, startsWith(face.value.path));
      }
      expect(book.people.keys.toSet(), people);

      // And back again, as when the photo returns to the Pod.

      book.movePhotos({'device:media/a/a.jpg': 'pod/y2'});
      expect(
        book.faces.values.where((face) => face.path == 'pod/y2'),
        hasLength(2),
      );
    });
  });

  group('export and import', () {
    // The album exported: Alice in two photos, Bob in one, and a photo of
    // no one, saved under the names they have in the folder.

    FaceBook exported() {
      final book = FaceBook()
        ..addPhoto('pod/x1', [_found(_face(0))])
        ..addPhoto('pod/x2', [_found(_face(0, 0.2)), _found(_face(10))])
        ..addPhoto('pod/x3', const [])
        ..addPhoto('pod/not-exported', [_found(_face(20))]);
      book.people[book.faces['pod/x1#0']!.person]!.name = 'Alice';
      return book.renamed({
        'pod/x1': 'a.jpg',
        'pod/x2': 'b.jpg',
        'pod/x3': 'c.jpg',
      });
    }

    test('only the photos exported go, under their names in the folder', () {
      final book = FaceBook.fromJson(exported().toJson());
      expect(book.scanned, {'a.jpg', 'b.jpg', 'c.jpg'});
      expect(
        book.faces.keys,
        unorderedEquals(['a.jpg#0', 'b.jpg#0', 'b.jpg#1']),
      );
      expect(book.people, hasLength(2));
      expect(book.people.values.map((p) => p.name), contains('Alice'));
      expect(book.faces.values.every((f) => f.url == null), isTrue);
    });

    test('into an empty Pod, everyone comes back as they were', () {
      final book = FaceBook();
      final taken = book.absorb(exported(), {
        'a.jpg': 'new/1',
        'b.jpg': 'new/2',
        'c.jpg': 'new/3',
      });
      expect(taken, {'new/1', 'new/2', 'new/3'});
      expect(book.scanned, {'new/1', 'new/2', 'new/3'});
      final alice = book.faces['new/1#0']!.person;
      expect(book.people[alice]!.name, 'Alice');
      expect(book.faces['new/2#0']!.person, alice);
      expect(book.faces['new/2#1']!.person, isNot(alice));
      expect(book.faces['new/1#0']!.image, isNotNull);
    });

    test('someone already here is joined, by name or by face', () {
      final book = FaceBook()
        ..addPhoto('old/1', [_found(_face(0, 0.1))])
        ..addPhoto('old/2', [_found(_face(10, 0.1))]);
      final alice = book.faces['old/1#0']!.person;
      final bob = book.faces['old/2#0']!.person;
      book.people[alice]!.name = 'Alice';

      book.absorb(exported(), {'a.jpg': 'new/1', 'b.jpg': 'new/2'});

      expect(book.people, hasLength(2));
      expect(book.faces['new/1#0']!.person, alice);
      expect(book.faces['new/2#1']!.person, bob);
    });

    test('two people of different names are never joined', () {
      final book = FaceBook()..addPhoto('old/1', [_found(_face(0, 0.1))]);
      final carol = book.faces['old/1#0']!.person;
      book.people[carol]!.name = 'Carol';

      book.absorb(exported(), {'a.jpg': 'new/1'});

      final alice = book.faces['new/1#0']!.person;
      expect(alice, isNot(carol));
      expect(book.people[alice]!.name, 'Alice');
    });

    test('a photo already looked at here keeps its own faces', () {
      final book = FaceBook()..addPhoto('new/1', [_found(_face(30))]);
      final taken = book.absorb(exported(), {'a.jpg': 'new/1'});
      expect(taken, isEmpty);
      expect(book.faces.keys, ['new/1#0']);
      expect(book.people, hasLength(1));
    });
  });

  test('the same face in two photos is one person, a stranger another', () {
    final book = FaceBook()
      ..addPhoto('a.jpg', [_found(_face(0)), _found(_face(10))])
      ..addPhoto('b.jpg', [_found(_face(0, 0.3))]);

    expect(book.people, hasLength(2));
    final alice = book.faces['a.jpg#0']!.person;
    expect(book.faces['b.jpg#0']!.person, alice);
    expect(book.faces['a.jpg#1']!.person, isNot(alice));
    expect(book.facesOf(alice), hasLength(2));
  });

  test('a photo with no faces is still remembered as looked at', () {
    final book = FaceBook()..addPhoto('empty.jpg', const []);
    expect(book.hasScanned('empty.jpg'), isTrue);
    expect(book.people, isEmpty);
  });

  test('forgetting a deleted photo drops anyone only it held', () {
    final book = FaceBook()
      ..addPhoto('a.jpg', [_found(_face(0))])
      ..addPhoto('b.jpg', [_found(_face(10))]);

    expect(book.retainOnly({'a.jpg'}), isTrue);
    expect(book.hasScanned('b.jpg'), isFalse);
    expect(book.people, hasLength(1));
    expect(book.retainOnly({'a.jpg'}), isFalse);
  });

  test('merging keeps the target and takes the name when it has none', () {
    final book = FaceBook()
      ..addPhoto('a.jpg', [_found(_face(0))])
      ..addPhoto('b.jpg', [_found(_face(10))]);
    final from = book.faces['a.jpg#0']!.person;
    final into = book.faces['b.jpg#0']!.person;
    book.people[from]!.name = 'Alice';

    book.merge(from, into);

    expect(book.people.keys, [into]);
    expect(book.people[into]!.name, 'Alice');
    expect(book.facesOf(into), hasLength(2));
  });

  test('the portrait is the largest, surest face', () {
    final book = FaceBook()
      ..addPhoto('far.jpg', [_found(_face(0), size: 0.05)])
      ..addPhoto('near.jpg', [_found(_face(0, 0.2), size: 0.4)]);
    final person = book.faces['far.jpg#0']!.person;
    expect(book.portraitOf(person)!.path, 'near.jpg');
  });

  test('the book survives a round trip through JSON', () {
    final book = FaceBook()
      ..addPhoto('a.jpg', [_found(_face(0)), _found(_face(10))])
      ..addPhoto('none.jpg', const []);
    final alice = book.faces['a.jpg#0']!.person;
    book.people[alice]!.name = 'Alice';

    final copy = FaceBook.fromJson(book.toJson());

    expect(copy.scanned, {'a.jpg', 'none.jpg'});
    expect(copy.people[alice]!.name, 'Alice');
    expect(copy.faces['a.jpg#0']!.embedding, book.faces['a.jpg#0']!.embedding);

    // New faces keep matching the people read back, and new people do not
    // reuse an existing identifier.

    copy.addPhoto('b.jpg', [_found(_face(0, 0.1)), _found(_face(40))]);
    expect(copy.faces['b.jpg#0']!.person, alice);
    expect(copy.people, hasLength(3));
  });

  test('the file lists each person with their portrait and photos', () {
    final book = FaceBook()
      ..addPhoto('a.jpg', [_found(_face(0))], url: 'https://pod.example/a.jpg')
      ..addPhoto('b.jpg', [
        _found(_face(0, 0.2)),
      ], url: 'https://pod.example/b.jpg');
    final alice = book.faces['a.jpg#0']!.person;
    book.people[alice]!.name = 'Alice';

    final data = jsonDecode(book.toJson()) as Map<String, dynamic>;
    final person = (data['people'] as Map)[alice] as Map;

    expect(data['version'], faceBookVersion);
    expect(person['name'], 'Alice');
    expect(person['portrait'], isNotNull);
    expect(person['photos'], [
      {'path': 'a.jpg', 'url': 'https://pod.example/a.jpg'},
      {'path': 'b.jpg', 'url': 'https://pod.example/b.jpg'},
    ]);
    final face = (data['faces'] as Map)['a.jpg#0'] as Map;
    expect(face['url'], 'https://pod.example/a.jpg');
    expect(base64Decode(face['image'] as String), [0xff, 0xd8, 1, 2]);
  });

  test('looking at a photo again keeps its faces with their people', () {
    final book = FaceBook()
      ..addPhoto('a.jpg', [_found(_face(0))])
      ..addPhoto('b.jpg', [_found(_face(10))]);
    final alice = book.faces['a.jpg#0']!.person;
    final bob = book.faces['b.jpg#0']!.person;
    book.people[alice]!.name = 'Alice';
    book.merge(bob, alice);

    // Bob's face is now filed under Alice by hand; finding it again in the
    // same place must not move it back, even though it looks like Bob.

    book.addPhoto('b.jpg', [_found(_face(10), left: 0.12)]);
    expect(book.faces['b.jpg#0']!.person, alice);
    expect(book.people[alice]!.name, 'Alice');
  });

  test('a version 1 book keeps its people and is looked at again', () {
    final old = FaceBook()
      ..addPhoto('a.jpg', [_found(_face(0), withImage: false)])
      ..addPhoto('empty.jpg', const []);
    final alice = old.faces['a.jpg#0']!.person;
    old.people[alice]!.name = 'Alice';

    final book = FaceBook.fromJson(old.toJson());
    expect(book.hasScanned('a.jpg'), isFalse);
    expect(book.hasScanned('empty.jpg'), isTrue);

    book.addPhoto('a.jpg', [
      _found(_face(0, 0.05)),
    ], url: 'https://pod.example/a');
    expect(book.faces['a.jpg#0']!.person, alice);
    expect(book.faces['a.jpg#0']!.image, isNotNull);
    expect(book.people[alice]!.name, 'Alice');
  });

  test('a book written by other models is started afresh', () {
    final json = FaceBook().toJson().replaceAll(faceModelId, 'buffalo_l');
    final book = FaceBook.fromJson(
      json.replaceFirst('"scanned":[]', '"scanned":["a.jpg"]'),
    );
    expect(book.scanned, isEmpty);
  });

  group('someone not yet named', () {
    test('goes by Unknown and a code of their own', () {
      final book = FaceBook()
        ..addPhoto('a.jpg', [_found(_face(0)), _found(_face(10), left: 0.6)]);
      final people = book.people.values.toList();

      for (final person in people) {
        expect(person.label, matches(RegExp(r'^Unknown [A-Z2-9]{4}$')));
      }
      expect(people[0].alias, isNot(people[1].alias));

      people[0].name = 'Alice';
      expect(people[0].label, 'Alice');
    });

    test('keeps their code, so they stay the same group', () {
      final old = FaceBook()
        ..addPhoto('a.jpg', [_found(_face(0))])
        ..addPhoto('b.jpg', [_found(_face(0, 0.2))]);
      final person = old.faces['a.jpg#0']!.person;
      final alias = old.people[person]!.alias;

      final book = FaceBook.fromJson(old.toJson());
      expect(book.people[person]!.alias, alias);

      // Found again, their faces stay with them, code and all.

      book.addPhoto('c.jpg', [_found(_face(0, 0.1))]);
      expect(book.faces['c.jpg#0']!.person, person);
      expect(book.people, hasLength(1));
    });

    test('given a name, is that name in every photo', () {
      final book = FaceBook()
        ..addPhoto('a.jpg', [_found(_face(0))])
        ..addPhoto('b.jpg', [_found(_face(0, 0.2))]);
      final person = book.faces['a.jpg#0']!.person;

      book.people[person]!.name = 'Alice';
      final found = book.namedFaces(['a.jpg', 'b.jpg'], 's');
      expect(
        [for (final face in found.values) face.single.name],
        ['Alice', 'Alice'],
      );
    });
  });

  group('names from Get Info', () {
    test('a name boxed where a face is names its person', () {
      final book = FaceBook()
        ..addPhoto('a.jpg', [_found(_face(0)), _found(_face(10), left: 0.6)])
        ..addPhoto('b.jpg', [_found(_face(0, 0.3))]);
      final alice = book.faces['a.jpg#0']!.person;

      final named = book.nameFrom({
        'a.jpg': [
          const PhotoFace('Alice', box: [0.1, 0.1, 0.2, 0.2]),
        ],
      });

      expect(named, {alice});
      expect(book.people[alice]!.name, 'Alice');
      expect(book.people[book.faces['a.jpg#1']!.person]!.name, isNull);
    });

    test('a name without a box names the only face in its photo', () {
      final book = FaceBook()
        ..addPhoto('a.jpg', [_found(_face(0))])
        ..addPhoto('b.jpg', [_found(_face(10)), _found(_face(20), left: 0.6)]);

      book.nameFrom({
        'a.jpg': [const PhotoFace('Alice')],
        'b.jpg': [const PhotoFace('Bob')],
      });

      expect(book.people[book.faces['a.jpg#0']!.person]!.name, 'Alice');
      expect(book.people[book.faces['b.jpg#0']!.person]!.name, isNull);
      expect(book.people[book.faces['b.jpg#1']!.person]!.name, isNull);
    });

    test('a person already named, or a name already taken, is left', () {
      final book = FaceBook()
        ..addPhoto('a.jpg', [_found(_face(0))])
        ..addPhoto('b.jpg', [_found(_face(10))]);
      final alice = book.faces['a.jpg#0']!.person;
      book.people[alice]!.name = 'Alice';

      final named = book.nameFrom({
        'a.jpg': [const PhotoFace('Carol')],
        'b.jpg': [const PhotoFace('alice')],
      });

      expect(named, isEmpty);
      expect(book.people[alice]!.name, 'Alice');
      expect(book.people[book.faces['b.jpg#0']!.person]!.name, isNull);
    });

    test('the named people are listed for the catalog, by photo', () {
      final book = FaceBook()
        ..addPhoto('a.jpg', [_found(_face(0)), _found(_face(10), left: 0.6)])
        ..addPhoto('b.jpg', [_found(_face(10))]);
      final alice = book.faces['a.jpg#0']!.person;
      book.people[alice]!.name = 'Alice';

      final found = book.namedFaces(['a.jpg', 'b.jpg'], 'test:faces');

      expect(found['a.jpg'], hasLength(1));
      expect(found['a.jpg']!.single.name, 'Alice');
      expect(found['a.jpg']!.single.box, [0.1, 0.1, 0.2, 0.2]);
      expect(found['a.jpg']!.single.source, 'test:faces');
      expect(found['b.jpg'], isEmpty);
      expect(book.photosOf([alice]), {'a.jpg'});
    });
  });

  group('faces found, in the catalog', () {
    const user = PhotoFace('Alice', box: [0.1, 0.1, 0.2, 0.2]);
    const old = PhotoFace('Bob', box: [0.6, 0.1, 0.2, 0.2], source: 's');

    test('replace what the same service found before', () {
      final faces = withFoundFaces(
        [user, old],
        's',
        const [
          PhotoFace('Robert', box: [0.6, 0.1, 0.2, 0.2], source: 's'),
        ],
      );
      expect([for (final face in faces) face.name], ['Alice', 'Robert']);
    });

    test('never repeat or overrule the user, by name or by place', () {
      final faces = withFoundFaces(
        [user],
        's',
        const [
          PhotoFace('Alicia', box: [0.11, 0.1, 0.2, 0.2], source: 's'),
          PhotoFace('alice', box: [0.6, 0.1, 0.2, 0.2], source: 's'),
        ],
      );
      expect(faces, [user]);
    });

    test('found to be no one, take back what was found', () {
      expect(withFoundFaces([user, old], 's', const []), [user]);
    });
  });
}
