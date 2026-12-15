/// The albums the user has gathered photos and videos into.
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

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:solidpod/solidpod.dart' show getDataDirPath, isUserLoggedIn;

import 'package:photopod/constants/media.dart';
import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/device_store.dart';
import 'package:photopod/services/encrypted_json_file.dart';
import 'package:photopod/services/media_catalog.dart';
import 'package:photopod/services/media_names.dart'
    show isRandomFolderName, randomFolderName;
import 'package:photopod/services/pod_keys.dart';
import 'package:photopod/services/pod_media_service.dart';
import 'package:photopod/services/shared_details.dart';
import 'package:photopod/utils/name_validator.dart';

part 'albums_details.dart';

/// The folder, inside the album root, that holds one JSON file per album.
///
/// The Library hides it, so it never appears among the user's own folders,
/// and it holds nothing but the album files: as many files, as many albums.

const String albumsFolderName = 'albums';

/// The extension every album file carries, before the encryption suffix.
/// An album is stored under a random name, `3f9c…e1.json.enc.ttl`, with its
/// own name inside the file; see [encodeAlbum]. An album from before that is
/// stored under its own name, `Holiday.json.enc.ttl`, until [StorageUpgrade]
/// moves it.

const String albumFileExtension = '.json';

/// The name of the album file [rawName] — as a container listing spells it,
/// the encryption suffix included — is stored under, or null when it is not
/// an album file. An album written by an earlier build is plain JSON and has
/// no suffix. For an album with a random name, this is the random part, and
/// its real name is the one inside the file.

String? albumNameOfFile(String rawName) {
  final file = displayNameOf(PodMediaService.decodeName(rawName));
  if (!file.endsWith(albumFileExtension)) return null;
  final name = file.substring(0, file.length - albumFileExtension.length);
  return name.isEmpty ? null : name;
}

/// The name Favourites goes by when it is shown among the albums. It is a
/// system album, so no album of the user's own may take the same name.

const String favouritesAlbumName = 'Favourites';

/// Render [paths] as the JSON an album file holds, with the album's [name]
/// when it has one: Favourites, whose file is named for what it is, does not
/// need it.
///
/// The same shape as the list of favourites, and for the same reason sorted,
/// so that the same album always produces the same bytes. The name is inside
/// the file, encrypted, rather than in its URL, which is also what lets
/// someone the album is shared with see it.

String encodeAlbum(
  Iterable<String> paths, {
  String? name,
  Map<String, Object>? details,
}) {
  final sorted = paths.toList()..sort();
  return const JsonEncoder.withIndent('  ').convert({
    'version': 1,
    'name': ?name,
    'items': sorted,
    if (details != null && details.isNotEmpty) detailsKey: details,
  });
}

/// The album name [encodeAlbum] wrote into [text], or null when there is
/// none, as in an album written before names were kept inside the file.

String? decodeAlbumName(String text) {
  try {
    final decoded = jsonDecode(text);
    final name = decoded is Map<String, dynamic> ? decoded['name'] : null;
    return name is String && name.trim().isNotEmpty ? name : null;
  } on FormatException {
    return null;
  }
}

/// Read back what [encodeAlbum] wrote.
///
/// A damaged file yields an empty album rather than an error, so one bad file
/// cannot keep the user away from every other album.

Set<String> decodeAlbum(String text) {
  try {
    final decoded = jsonDecode(text);
    final list = decoded is Map<String, dynamic> ? decoded['items'] : decoded;
    if (list is! List) return <String>{};
    return {
      for (final entry in list)
        if (entry is String && entry.isNotEmpty) entry,
    };
  } on FormatException {
    return <String>{};
  }
}

/// The file, on this device, that holds which photos kept on this device
/// are in which album; see [Albums].

const String deviceAlbumsFileName = 'albums.json';

/// Render the albums [albums], each a set of paths, as the JSON the file of
/// albums on this device holds, sorted so that the same albums always
/// produce the same bytes.

String encodeDeviceAlbums(Map<String, Set<String>> albums) {
  final names = albums.keys.toList()..sort();
  return const JsonEncoder.withIndent('  ').convert({
    'version': 1,
    'albums': {
      for (final name in names) name: (albums[name]!.toList()..sort()),
    },
  });
}

/// Read back what [encodeDeviceAlbums] wrote. Anything that is not the
/// expected shape is passed over.

Map<String, Set<String>> decodeDeviceAlbums(String text) {
  try {
    final decoded = jsonDecode(text);
    final albums = decoded is Map<String, dynamic> ? decoded['albums'] : null;
    if (albums is! Map<String, dynamic>) return {};
    return {
      for (final entry in albums.entries)
        if (entry.key.trim().isNotEmpty && entry.value is List)
          entry.key: {
            for (final path in entry.value as List)
              if (path is String && isDevicePath(path)) path,
          },
    };
  } on FormatException {
    return {};
  }
}

/// Check [name] as the name of a new album, returning why it cannot be used,
/// or null when it is fine.
///
/// The name follows the same rules as a folder name. It must also differ, ignoring case, from every
/// album already there — [existing] — and from Favourites. [current] is the
/// album being renamed, which may keep its own name in a different case.

String? validateAlbumName(
  String name, {
  Iterable<String> existing = const [],
  String? current,
}) {
  final problem = validateName(name, isFolder: true);
  if (problem != null) return problem;

  final lower = name.toLowerCase();
  if (lower == favouritesAlbumName.toLowerCase()) {
    return 'Favourites is the album your favourites go into, so no other '
        'album can be called that.';
  }
  for (final other in existing) {
    if (other == current) continue;
    if (other.toLowerCase() == lower) {
      return 'There is already an album called "$other".';
    }
  }
  return null;
}

/// Every album the user has made, each a set of Pod-relative paths, held in
/// the Pod so that the albums follow the user from one device to the next.
///
/// Each album is a file of its own in [albumsFolderName], under a random
/// name, with the album's name inside it. Items are identified exactly as favourites are, by their
/// Pod-relative path, and a path that no longer resolves to anything is simply
/// never matched.
///
/// The photos kept on this device rather than in a Pod are put into albums
/// on this device: one file, [deviceAlbumsFileName], beside them, says which
/// of them is in which album, logged in or not. An album may hold photos of
/// both kinds, and shows them all; only those in the Pod are in the album
/// file there, and so only they are shared when the album is. Without a
/// login, every album is on this device.

class Albums extends ChangeNotifier {
  final Map<String, Set<String>> _albums = <String, Set<String>>{};

  // The file each album is kept in, by the album's name: its path within the
  // data folder, without the encryption suffix, as [EncryptedJsonFile] takes
  // it.

  final Map<String, String> _files = <String, String>{};

  bool _loaded = false;
  String? _error;

  // Whether the albums have actually been read from the Pod. Until they
  // have, none is written, or an album already there could be overwritten.

  bool _fromPod = false;

  // Whether nobody is logged in, so the albums are those on this device
  // alone: there is no Pod to read or write.

  bool _loggedOut = false;

  /// Writes are chained rather than issued in parallel, so that two changes
  /// in quick succession cannot race and leave the older one on the Pod.

  Future<void> _writes = Future<void>.value();

  /// Whether the albums have been read from the Pod yet.

  bool get isLoaded => _loaded;

  /// What went wrong the last time the Pod was read or written, if anything.

  String? get error => _error;

  /// The names of every album, in alphabetical order, ignoring case.

  List<String> get names =>
      _albums.keys.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  /// Whether an album called [name] exists.

  bool exists(String name) => _albums.containsKey(name);

  /// The Pod-relative paths of everything in the album called [name].

  Set<String> pathsOf(String name) =>
      Set.unmodifiable(_albums[name] ?? const <String>{});

  /// Whether the album called [name] holds [item].

  bool contains(String name, MediaItem item) =>
      _albums[name]?.contains(item.path) ?? false;

  /// Read every album from the Pod.
  ///
  /// The album files are encrypted. Without the security key they stay
  /// unread, and are read as soon as the key is entered.

  Future<void> load() async {
    try {
      _loggedOut = !await isUserLoggedIn();
      final onDevice = await _readDevice();
      if (_loggedOut) {
        _files.clear();
        _albums
          ..clear()
          ..addAll(onDevice);
        _fromPod = false;
        _error = null;
        return;
      }
      final folder = await _folderPath();
      await PodMediaService.ensureFolder(
        await PodMediaService.folderUrl(folder),
      );

      // An album may be there both as the plain file an earlier build wrote
      // and as its encrypted copy, and is read once.

      final files = <String>{};
      for (final entry in await PodMediaService.listFolder(folder)) {
        if (entry.isFolder) continue;
        final stem = albumNameOfFile(entry.rawName);
        if (stem != null) files.add(stem);
      }

      final found = <String, Set<String>>{};
      final where = <String, String>{};
      _carried.clear();
      for (final stem in files) {
        final file = '$albumsFolderName/$stem$albumFileExtension';
        final content = await _fileAt(file).read();
        final name =
            (content == null ? null : decodeAlbumName(content)) ??
            PodMediaService.decodeName(stem);

        // Favourites has a file of its own elsewhere, so a stray album file
        // of the same name, made outside PhotoPod, is passed over rather
        // than shown as a second Favourites.

        if (name.toLowerCase() == favouritesAlbumName.toLowerCase()) continue;
        found[name] = content == null ? <String>{} : decodeAlbum(content);
        where[name] = file;
        if (content != null) {
          _carried[name] = SharedDetails.digestOf(SharedDetails.rawOf(content));
        }
      }

      for (final entry in onDevice.entries) {
        (found[entry.key] ??= <String>{}).addAll(entry.value);
      }

      _files
        ..clear()
        ..addAll(where);
      _albums
        ..clear()
        ..addAll(found);
      _fromPod = true;
      _error = null;
    } on SecurityKeyNeeded {
      unawaited(PodKeys.unlocked().then((_) => load()));
    } on Object catch (e) {
      _error = '$e';
      debugPrint('PhotoPod: could not read the albums: $e');
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  /// Make a new, empty album called [name]. Returns false when the Pod
  /// refused, in which case no album appears.

  Future<bool> create(String name) async {
    if (_albums.containsKey(name)) return true;
    _albums[name] = <String>{};
    _files[name] = _newFile();
    notifyListeners();

    final ok = await _chain(() => _write(name, const <String>{}));
    if (!ok) {
      _albums.remove(name);
      _files.remove(name);
      notifyListeners();
    }
    return ok;
  }

  /// Give the album called [from] the name [to].
  ///
  /// The name is inside the album's file, so the file is written again in
  /// place and keeps its URL, its key and everyone it is shared with.

  Future<bool> rename(String from, String to) async {
    final paths = _albums[from];
    final file = _files[from];
    if (paths == null || from == to) return true;

    // The album takes its new name at once, so that the photos on this
    // device are filed under it, and back again if the Pod refuses it.

    void name(String was, String now) {
      _albums[now] = _albums.remove(was)!;
      if (file != null) _files[now] = _files.remove(was)!;
    }

    name(from, to);
    final ok = await _chain(() async {
      if (file != null) await _write(to, paths);
    });
    if (!ok) name(to, from);
    notifyListeners();
    return ok;
  }

  /// Move every album still stored under its own name to a random one,
  /// returning what went wrong, album by album.
  ///
  /// The new file is written first, then [carry] is called with the album's
  /// name and the new file's URL, to share it with everyone the old one was
  /// shared with, and only then is the old file removed, which tells its
  /// recipients it has gone.

  Future<List<String>> moveToRandomNames(
    Future<List<String>> Function(String name, String url) carry,
  ) async {
    final failed = <String>[];
    for (final name in names) {
      final old = _files[name];
      if (old == null || _isRandomFile(old)) continue;

      final moved = _newFile();
      final ok = await _chain(() async {
        await _fileAt(moved).write(encodeAlbum(_albums[name]!, name: name));
        failed.addAll(await carry(name, await _fileAt(moved).url()));
        await _fileAt(old).delete();
      });
      if (ok) {
        _files[name] = moved;
      } else {
        failed.add('$name: ${_error ?? 'could not be moved'}');
      }
    }
    if (failed.isEmpty) notifyListeners();
    return failed;
  }

  /// Remove the album called [name]. The photos and videos in it stay where
  /// they are; only the album goes.

  Future<bool> delete(String name) async {
    final paths = _albums.remove(name);
    final file = _files.remove(name);
    if (paths == null) return true;

    final ok = await _chain(() async {
      if (file != null) await _fileAt(file).delete();
    });
    if (!ok) {
      _albums[name] = paths;
      if (file != null) _files[name] = file;
    }
    notifyListeners();
    return ok;
  }

  /// Put [items] into the album called [name]. Folders are left out, and an
  /// item already there is not added twice.

  Future<bool> add(String name, Iterable<MediaItem> items) => addPaths(name, [
    for (final item in items)
      if (!item.isFolder) item.path,
  ]);

  /// Put the items at the Pod-relative [added] paths into the album called
  /// [name]. An item already there is not added twice.

  Future<bool> addPaths(String name, Iterable<String> added) async {
    final paths = _albums[name];
    if (paths == null) return false;

    final before = Set<String>.from(paths);
    paths.addAll(added);
    if (paths.length == before.length) return true;
    notifyListeners();
    return _save({name: before});
  }

  /// Take [items] out of the album called [name]. The files themselves stay
  /// in the Pod.

  Future<bool> remove(String name, Iterable<MediaItem> items) async {
    final paths = _albums[name];
    if (paths == null) return true;

    final before = Set<String>.from(paths);
    paths.removeAll(items.map((item) => item.path));
    if (paths.length == before.length) return true;
    notifyListeners();
    return _save({name: before});
  }

  /// Forget [paths] and anything filed beneath them in every album, for
  /// items that have just been deleted from the Pod.

  Future<bool> forget(Iterable<String> paths) async {
    final gone = paths.toList();
    final before = <String, Set<String>>{};

    for (final entry in _albums.entries) {
      final copy = Set<String>.from(entry.value);
      for (final path in gone) {
        entry.value.removeWhere(
          (each) => each == path || each.startsWith('$path/'),
        );
      }
      if (entry.value.length != copy.length) before[entry.key] = copy;
    }

    if (before.isEmpty) return true;
    notifyListeners();
    return _save(before);
  }

  /// Follow items that have been renamed, so that they stay in every album
  /// they were in. [moves] maps the old Pod-relative path to the new one.

  Future<bool> retarget(Map<String, String> moves) async {
    if (moves.isEmpty) return true;
    final before = <String, Set<String>>{};

    for (final entry in _albums.entries) {
      final updated = <String>{};
      for (final path in entry.value) {
        var moved = path;
        for (final move in moves.entries) {
          if (path == move.key) {
            moved = move.value;
            break;
          }
          if (path.startsWith('${move.key}/')) {
            moved = '${move.value}${path.substring(move.key.length)}';
            break;
          }
        }
        updated.add(moved);
      }
      if (!setEquals(updated, entry.value)) {
        before[entry.key] = Set<String>.from(entry.value);
        entry.value
          ..clear()
          ..addAll(updated);
      }
    }

    if (before.isEmpty) return true;
    notifyListeners();
    return _save(before);
  }

  // Write every album named in [before] to the Pod, putting all of them back
  // as they were if any write is refused, so that the screen never claims
  // more than the Pod holds.

  Future<bool> _save(Map<String, Set<String>> before) async {
    final ok = await _chain(() async {
      for (final name in before.keys) {
        final paths = _albums[name];
        if (paths != null) await _write(name, paths);
      }
    });
    if (!ok) {
      for (final entry in before.entries) {
        _albums[entry.key] = entry.value;
      }
      notifyListeners();
    }
    return ok;
  }

  // Run [action] after every write already queued, recording what went
  // wrong. The chain itself never carries a failure forward, or one refused
  // write would poison every write after it.

  Future<bool> _chain(Future<void> Function() action) {
    // Without a Pod, only the albums on this device are written. With one,
    // the Pod is written first, and the albums on this device only once it
    // has taken the change.

    final write = _writes.then((_) async {
      try {
        if (!_loggedOut) {
          if (!_fromPod) await load();
          if (!_fromPod) throw SecurityKeyNeeded(albumsFolderName);
          await action();
        }
        await _writeDevice();
        _error = null;
        return true;
      } on Object catch (e) {
        _error = '$e';
        return false;
      }
    });
    _writes = write.then((_) {});
    return write;
  }

  // Each album is encrypted with a key of its own, and has an access list of
  // its own, so that sharing one album shares nothing of the others.

  static EncryptedJsonFile _fileAt(String file) =>
      EncryptedJsonFile(file, createAcl: true);

  static String _newFile() =>
      '$albumsFolderName/${randomFolderName()}$albumFileExtension';

  static bool _isRandomFile(String file) => isRandomFolderName(
    file.substring(
      albumsFolderName.length + 1,
      file.length - albumFileExtension.length,
    ),
  );

  Future<void> _write(String name, Set<String> paths) async {
    await PodMediaService.ensureFolder(
      await PodMediaService.folderUrl(await _folderPath()),
    );
    final details = SharedDetails.of(name, _inPod(paths));
    await _fileAt(
      _files[name] ??= _newFile(),
    ).write(encodeAlbum(_inPod(paths), name: name, details: details));
    _carried[name] = SharedDetails.digestOf(details);
  }

  // What each album file in the Pod carries of the details of its photos,
  // as [SharedDetails.digestOf] puts it, by album name.

  final Map<String, String> _carried = {};

  // The paths among [paths] of photos in the Pod, which are all an album
  // file in the Pod holds.

  static Set<String> _inPod(Set<String> paths) =>
      paths.where((path) => !isDevicePath(path)).toSet();

  // Write which photos kept on this device are in which album, beside them.
  // Without a login every album is kept, empty or not, since there is
  // nowhere else to keep it; with one, only those holding such a photo.

  Future<void> _writeDevice() async {
    if (!DeviceStore.isSupported) return;
    final onDevice = {
      for (final entry in _albums.entries)
        if (_loggedOut || entry.value.any(isDevicePath))
          entry.key: entry.value.where(isDevicePath).toSet(),
    };
    final text = encodeDeviceAlbums(onDevice);
    if (text == _deviceWritten) return;
    await DeviceStore.writeJson(deviceAlbumsFileName, text);
    _deviceWritten = text;
  }

  // What was last read from, or written to, the file of albums on this
  // device, so that it is not written again unchanged.

  String? _deviceWritten;

  Future<Map<String, Set<String>>> _readDevice() async {
    final text = await DeviceStore.readJson(deviceAlbumsFileName);
    _deviceWritten = text;
    return text == null ? {} : decodeDeviceAlbums(text);
  }

  /// The URL of the file that holds the album called [name], which is what
  /// is shared when the album is.

  ///
  /// An album made on this device before logging in has no file in the Pod
  /// until something needs one, such as sharing it, and is given one then.

  Future<String> fileUrlOf(String name) async {
    final paths = _albums[name];
    if (paths == null) {
      throw PodMediaException('There is no album called "$name".');
    }
    if (_files[name] == null) {
      if (_loggedOut || !await _chain(() => _write(name, paths))) {
        throw PodMediaException(
          _error ?? 'The album "$name" is not in your Pod.',
        );
      }
    }
    return _fileAt(_files[name]!).url();
  }

  static Future<String> _folderPath() async =>
      '${await getDataDirPath()}/$albumsFolderName';
}
