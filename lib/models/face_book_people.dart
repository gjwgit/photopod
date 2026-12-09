/// The faces found in photos and the people they are filed under.
///
// Time-stamp: <Thursday 2026-12-10 05:24:58 +1100 Graham Williams>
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

part of 'face_book.dart';

/// A face as the engine hands it over: where it is, as fractions of the
/// photo's size, how sure the detector is, its unit-length embedding, and a
/// small square JPEG of it.

typedef FoundFace = ({
  List<double> box,
  double score,
  Float32List embedding,
  Uint8List? image,
});

/// One face found in one photo.

class FaceRecord {
  /// Unique within the book: the photo's path and the face's place in it.

  final String id;

  /// The Pod-relative path of the photo the face is in, which is what the
  /// album index knows it by.

  final String path;

  /// The photo's URL, so that the file says on its own which photo each
  /// face came from.

  final String? url;

  /// Where the face is, as fractions of the photo's width and height: left,
  /// top, width, height. Fractions, so that the box fits any rendition.

  final List<double> box;

  /// How sure the detector was that this is a face, from 0 to 1.

  final double score;

  /// The ArcFace embedding, scaled to unit length.

  final Float32List embedding;

  /// A small square JPEG of the face, or null for a face recorded before
  /// these were kept.

  final Uint8List? image;

  /// The [Person.id] the face is filed under.

  String person;

  FaceRecord({
    required this.id,
    required this.path,
    this.url,
    required this.box,
    required this.score,
    required this.embedding,
    this.image,
    required this.person,
  });

  /// How much of the photo the face takes up, used to pick the clearest
  /// face of a person for their portrait.

  double get area => box[2] * box[3];

  Map<String, dynamic> toJson() => {
    'path': path,
    if (url != null) 'url': url,
    'box': [for (final v in box) double.parse(v.toStringAsFixed(4))],
    'score': double.parse(score.toStringAsFixed(3)),
    'embedding': base64Encode(embedding.buffer.asUint8List()),
    if (image != null) 'image': base64Encode(image!),
    'person': person,
  };

  static FaceRecord fromJson(String id, Map<String, dynamic> json) =>
      FaceRecord(
        id: id,
        path: json['path'] as String,
        url: json['url'] as String?,
        box: [for (final v in json['box'] as List) (v as num).toDouble()],
        score: (json['score'] as num).toDouble(),
        embedding: Float32List.view(
          Uint8List.fromList(base64Decode(json['embedding'] as String)).buffer,
        ),
        image: json['image'] == null
            ? null
            : base64Decode(json['image'] as String),
        person: json['person'] as String,
      );
}

/// Someone whose face turns up in the album.

class Person {
  /// Unique within the book, and stable: names hang off it.

  final String id;

  /// What the user called them, or null until they are named.

  String? name;

  /// What they go by until named: a short code chosen at random when they
  /// are first found, and kept with them, so that an unknown person is the
  /// same group every time and can be named all at once.

  final String alias;

  /// What People calls them: their name, or [unknownPerson] and their alias.

  String get label => name ?? '$unknownPerson $alias';

  /// The running sum of the person's embeddings. Its direction is the
  /// centre of their faces, which is what a new face is compared with.

  final Float64List _sum;

  Person(this.id, this.alias, {this.name}) : _sum = Float64List(_dimensions);

  void _add(Float32List embedding) {
    for (var i = 0; i < _sum.length; i++) {
      _sum[i] += embedding[i];
    }
  }

  void _remove(Float32List embedding) {
    for (var i = 0; i < _sum.length; i++) {
      _sum[i] -= embedding[i];
    }
  }

  /// The cosine similarity between [embedding] and the centre of this
  /// person's faces.

  double similarity(Float32List embedding) {
    var dot = 0.0;
    var norm = 0.0;
    for (var i = 0; i < _sum.length; i++) {
      dot += _sum[i] * embedding[i];
      norm += _sum[i] * _sum[i];
    }
    return norm == 0 ? 0 : dot / math.sqrt(norm);
  }
}

/// What a person not yet named is called, before their alias.

const String unknownPerson = 'Unknown';

/// ArcFace embeddings have 512 values.

const int _dimensions = 512;
