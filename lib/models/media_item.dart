/// A single photo, video or folder held in the Pod.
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
/// Authors: Tony Chen

library;

import 'package:photopod/constants/media.dart';

/// What the path of a photo or video kept on this device, rather than in a
/// Pod, starts with: `device:media/3/3f9c…e1.jpg`. No Pod-relative path can
/// start this way, so a path alone says where its photo is.

const String devicePathPrefix = 'device:';

/// Whether [path] is that of a photo or video kept on this device.

bool isDevicePath(String path) => path.startsWith(devicePathPrefix);

/// One entry in a Pod container: either a folder or a media file.
///
/// Both a Pod-relative [path] (such as `photopod/data/holiday/beach.jpg`) and
/// an absolute [url] are kept. The path is what solidpod's permission and
/// container helpers expect, while the URL is what the REST calls need, and
/// deriving one from the other costs a round trip we can avoid.

class MediaItem {
  /// Display name, including the extension for files.
  ///
  /// For a file this is the name the user gave it, in any script, which
  /// `MediaCatalog` keeps apart from the random name it is stored under. A file
  /// with no recorded name, such as one added before names were kept, shows
  /// its stored name with the escapes decoded and the encryption suffix
  /// removed, so `my%20photo.jpg.enc.ttl` reads as `my photo.jpg`.

  final String name;

  /// The name exactly as the server spells it, still percent-encoded: for a
  /// file PhotoPod added, the random name it is stored under.
  ///
  /// Paths and URLs are always built from this rather than from [name],
  /// because solidpod's URL helpers join path segments verbatim: handing them
  /// a decoded name would produce a URL with a raw space in it.

  final String rawName;

  /// Path relative to the Pod root, with no trailing slash even for a
  /// folder, which is the shape solidpod's path helpers expect.

  final String path;

  /// Absolute resource URL on the Solid server. Folder URLs keep their
  /// trailing slash, as a Solid container requires.

  final String url;

  /// Whether this entry is a container rather than a file.

  final bool isFolder;

  /// Whether the file is stored in solidpod's encrypted Turtle envelope, and
  /// so has to be decrypted before its bytes can be used.
  ///
  /// Everything PhotoPod writes is encrypted. The flag exists because a file
  /// put into the album by something else, or by an earlier build of this
  /// app, may be a plain resource, and those stay readable.

  final bool isEncrypted;

  /// Server-reported modification time, absent when the server does not
  /// publish one in its container listing.

  final DateTime? modified;

  /// When the photo or video was taken, from its EXIF block, or failing that
  /// when the file itself was last changed before it was added to the Pod.
  /// Absent for folders, for files added before PhotoPod kept this, and for
  /// files shared by someone else.

  final DateTime? taken;

  /// Size in bytes, absent for folders and for servers that do not publish it.

  final int? size;

  /// The WebID of the person who shared this file with the user, or null for
  /// the user's own files.
  ///
  /// A shared file lives in someone else's Pod, so both its [path] and its
  /// [url] are the full resource URL: a Pod-relative path would mean nothing
  /// against the user's own Pod, and the URL keeps it distinct from any file
  /// of the user's that happens to share its name.

  final String? sharedBy;

  const MediaItem({
    required this.name,
    required this.rawName,
    required this.path,
    required this.url,
    required this.isFolder,
    this.isEncrypted = false,
    this.modified,
    this.taken,
    this.size,
    this.sharedBy,
  });

  /// Whether someone else shared this file with the user, rather than it
  /// being one of the user's own.

  bool get isShared => sharedBy != null;

  /// Whether this is kept on this device rather than in a Pod. Such an item
  /// can be browsed, favourited, put into albums and exported without
  /// logging in, but it is moved into the Pod before it can be shared or
  /// looked at by an analyser.

  bool get isOnDevice => isDevicePath(path);

  /// The kind of media this file holds, or null for folders and for formats
  /// PhotoPod does not display.

  MediaKind? get kind => isFolder ? null : kindOf(name);

  /// Whether this file is a still image PhotoPod can render.

  bool get isPhoto => kind == MediaKind.photo;

  /// Whether this file is a video PhotoPod can play.

  bool get isVideo => kind == MediaKind.video;

  /// The date the item belongs under: when it was [taken] where that is
  /// known, and otherwise when the server says it was [modified].

  DateTime? get date => taken ?? modified;

  /// This item with [taken] recorded, or the item itself when there is
  /// nothing new to record.

  MediaItem withTaken(DateTime? taken) => taken == null || taken == this.taken
      ? this
      : MediaItem(
          name: name,
          rawName: rawName,
          path: path,
          url: url,
          isFolder: isFolder,
          isEncrypted: isEncrypted,
          modified: modified,
          taken: taken,
          size: size,
          sharedBy: sharedBy,
        );

  /// A stable identity for selection tracking. The URL is unique within a Pod
  /// and survives re-sorting and re-listing.

  String get id => url;

  /// The Pod-relative path of the containing folder.

  String get parentPath {
    final slash = path.lastIndexOf('/');
    return slash < 0 ? '' : path.substring(0, slash);
  }
}
