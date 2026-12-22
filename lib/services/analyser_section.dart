/// What People and Tags share: a section fed by an inbox the Analyser answers.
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

import 'package:flutter/foundation.dart';

import 'package:solidpod/solidpod.dart' show isUserLoggedIn;

import 'package:photopod/constants/analyser.dart';
import 'package:photopod/constants/teepod.dart';
import 'package:photopod/models/analyser_choice.dart';
import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/analyser_inbox.dart';
import 'package:photopod/services/media_renditions.dart';
import 'package:photopod/services/teepod/teepod.dart';
import 'package:photopod/services/thumbnail_cache.dart';

part 'analyser_section_scan.dart';
part 'analyser_section_teepod.dart';

/// A section of the album whose contents the Analyser works out: People,
/// from the faces in the photos, and Tags, from what they show.
///
/// What has been worked out already is kept in an encrypted file in the
/// Pod, read first, as soon as the security key is to hand: it is the record
/// of every photo already looked at.
///
/// Photos are looked at only when the user asks ([analyse]), with Identify
/// People or Tag Photos, by whichever of two analysers running the same
/// models the user has chosen ([AnalyserBackend]):
///
/// - TeePod ([TeePod]), in a trusted execution environment, which PhotoPod
///   sends the photos to directly once it has proved what it is. Only the
///   native builds that carry its client certificate can reach it.
/// - The Pod Analyser ([Analyser]) on the Solid Community server, which any
///   build can use: the photos are left in the section's inbox, a folder of
///   the user's Pod shared with the Analyser for just as long as it takes,
///   and the Analyser writes what it found back into the same folder.
///
/// Either way, each answer is filed here, in the same form, and saved to the
/// file. Opening the section sends nothing ([refresh]).
///
/// Deleting a photo deletes what was found in it from the file too
/// ([forget]), and takes it out of the inbox if it is still waiting there.

abstract class AnalyserSection extends ChangeNotifier {
  AnalyserSection(this.inbox);

  /// The inbox this section's photos are left in.

  final AnalyserInbox inbox;

  bool _loaded = false;
  Future<void>? _loading;

  // The photos chosen to be looked at and not yet left in the inbox. More
  // can be chosen while a look is under way, and join it.

  final List<MediaItem> _queue = [];

  // Whether nobody is logged in, so there is no Pod to read or write.

  bool _loggedOut = false;
  bool _scanning = false;
  bool _cancelled = false;

  // The photos deleted while a look is under way, which it must not file
  // again if their answers arrive afterwards.

  final Set<String> _forgotten = {};

  // The path of each photo by its key in the inbox and in the answers, for
  // the photos this session knows of.

  final Map<String, String> _pathOf = {};
  final Map<String, String> _urlOf = {};

  int _done = 0;
  int _toDo = 0;
  int _failed = 0;
  int _waiting = 0;

  // How many photos the last look had answered, and how many it left
  // unanswered, for [outcome].

  int _answered = 0;
  int _unread = 0;
  String? _status;
  String? _error;

  // -- What each section supplies -----------------------------------------

  /// What the Analyser looks for, for messages: "faces", "tags".

  @protected
  String get lookingFor;

  /// Read the section's file from the Pod, or start afresh when there is
  /// none. Throws [SecurityKeyNeeded] without the security key.

  @protected
  Future<void> readFile();

  /// Write the section's file to the Pod.

  @protected
  Future<void> writeFile();

  /// Forget everything held in memory.

  @protected
  void clear();

  /// Whether the photo at [path] has been looked at.

  @protected
  bool hasLookedAt(String path);

  /// Every photo path the section holds anything for.

  @protected
  Iterable<String> get knownPaths;

  /// Whether anything has been found, or looked for, in the photo at [path].

  bool holdsAnythingFor(String path) => knownPaths.contains(path);

  /// Forget the photos not in [paths], returning whether any went.

  @protected
  bool retainOnly(Set<String> paths);

  /// Forget the photo at [path].

  @protected
  void removePhoto(String path);

  /// File what was found in each photo in [moves], keyed by its old path,
  /// under its new one.

  @protected
  void movePhotos(Map<String, String> moves);

  /// File the Analyser's answer [content] for the photo at [path], returning
  /// whether the Analyser could not read the photo. An answer this app
  /// cannot use is passed over, and the photo can be asked about again.

  @protected
  bool fileAnswer(String path, String content, {String? url});

  /// What TeePod is asked to do for this section.

  @protected
  TeePodService get teePodService;

  /// TeePod's [answer] for [picture], the picture it was sent, as the
  /// content the Pod Analyser would have answered with, for [fileAnswer].

  @protected
  Future<String> teePodAnswer(TeePodAnswer answer, Uint8List picture);

  /// Whether the section holds something not yet saved, such as work a
  /// file from an earlier version still needs, which [refresh] saves.

  @protected
  bool get hasUnsaved => false;

  /// Take on what the user has said in Get Info since, returning the photos
  /// whose entries changed. Called by [refresh] and after answers are filed.

  @protected
  Future<Set<String>> fromCatalog() async => const {};

  /// Tell the catalog what was found in the photos at [paths], once saved.

  @protected
  Future<void> toCatalog(Iterable<String> paths) async {}

  /// Take what the analysers found for this section out of the catalog, for
  /// the photos at [paths], or for every photo when [paths] is null, leaving
  /// what the user said in Get Info. Throws when the catalog cannot be
  /// changed, as without the security key.

  @protected
  Future<void> forgetInCatalog([Set<String>? paths]);

  // -- State ---------------------------------------------------------------

  /// Whether nobody is logged in, so the section has no Pod behind it.

  @protected
  bool get isLoggedOut => _loggedOut;

  /// Whether photos are being looked at, or the file read.

  bool get isScanning => _scanning;

  /// How far the current look has got leaving photos for the Analyser.

  int get done => _done;
  int get toDo => _toDo;

  /// How many photos are waiting in the inbox for the Analyser.

  int get waiting => _waiting;

  /// How many photos the last look could not read.

  int get failed => _failed;

  /// What the look is doing, for the status line.

  String? get status => _status;

  String? get error => _error;

  /// How the last look went, in a sentence, once it is over: what went
  /// wrong, or how many photos were looked at. Null when it looked at none
  /// and nothing went wrong, as when there was nothing to look at.

  String? get outcome {
    if (_error != null) return 'The $lookingFor were not found: $_error';
    if (_unread > 0) {
      return _status ??
          '$_unread ${_unread == 1 ? 'photo was' : 'photos were'} not looked '
              'at, and ${_unread == 1 ? 'stays' : 'stay'} under Unprocessed.';
    }
    if (_answered == 0) {
      if (_failed == 0) return null;
      return '$_failed ${_failed == 1 ? 'photo' : 'photos'} could not be '
          'read, so ${_failed == 1 ? 'it stays' : 'they stay'} under '
          'Unprocessed.';
    }
    final photos = _answered == 1 ? 'one photo' : '$_answered photos';
    final unreadable = _failed == 0
        ? ''
        : ', $_failed of them could not be read';
    return 'Looked for $lookingFor in $photos$unreadable.';
  }

  /// How many of the user's photos have been looked at.

  int get scannedCount;

  /// Whether the analysers have looked at the photo at [path], so that
  /// there is something found in it to delete.

  bool hasResultsFor(String path) => hasLookedAt(path);

  /// The user's own photos among [photos] not yet looked at, newest first.

  /// A photo kept on this device cannot be looked at, so it is never among
  /// them.

  List<MediaItem> unprocessedIn(List<MediaItem> photos) => newestFirst(
    photos.where(
      (item) =>
          item.isPhoto &&
          !item.isShared &&
          !item.isOnDevice &&
          !hasLookedAt(item.path),
    ),
  );

  /// [items] with the most recently taken first.

  static List<MediaItem> newestFirst(Iterable<MediaItem> items) =>
      items.toList()..sort(
        (a, b) => (b.date ?? DateTime(0)).compareTo(a.date ?? DateTime(0)),
      );

  // -- Reading -------------------------------------------------------------

  /// Read the file, once per login.
  ///
  /// Reading needs the security key, and throws [SecurityKeyNeeded] when it
  /// has not been entered; the next call tries again.

  Future<void> load() => _loading ??= _load().whenComplete(() {
    _loading = null;
  });

  /// [load], for a caller that only wants the file in hand early, such as
  /// the album once the security key is entered, and has nothing to do
  /// about a failure: the section reads the file again and reports.

  Future<void> preload() async {
    try {
      await load();
    } on Object catch (e) {
      debugPrint('PhotoPod: could not read the $lookingFor file yet: $e');
    }
  }

  Future<void> _load() async {
    // Logging in or out swaps an empty album for a Pod or back, and what
    // was found in one means nothing in the other.

    final loggedOut = !await isUserLoggedIn();
    if (loggedOut != _loggedOut) {
      clear();
      _loaded = false;
      _loggedOut = loggedOut;
    }
    if (_loaded) return;
    if (_loggedOut) {
      clear();
    } else {
      await readFile();
    }
    _loaded = true;
    notifyListeners();
  }

  // -- Asking --------------------------------------------------------------

  /// Bring the section up to date with the album, [photos], as when it is
  /// opened: read the file, take on what was said in Get Info since, and
  /// finish a look at some photos that was cut short, as by the app being
  /// closed. Nothing new is sent to the Analyser; see [analyse].
  ///
  /// With [prune], photos no longer in [photos] are forgotten, which is how
  /// photos deleted elsewhere leave the section; it is left off when the
  /// album index is incomplete, so that a truncated walk forgets nothing.

  Future<void> refresh(List<MediaItem> photos, {bool prune = true}) async {
    if (_scanning) return;
    _begin();

    try {
      await load();

      // What was found in a photo kept on this device stays with it, so it
      // is counted among the user's own here, and not forgotten.

      final own = photos
          .where((item) => item.isPhoto && !item.isShared)
          .toList();
      _know(own);
      final changed = prune && retainOnly({for (final i in own) i.path});

      final named = await fromCatalog();
      if (changed || named.isNotEmpty || (hasUnsaved && !_loggedOut)) {
        await save();
      }
      await toCatalog(named);

      if (!_loggedOut && await inbox.exists()) await _finishEarlier();
    } on Object catch (e) {
      _error = '$e';
      debugPrint('PhotoPod: $lookingFor could not be brought up to date: $e');
    } finally {
      _end();
    }
  }

  /// Have [backend], the analyser the user chose, look at [photos], the
  /// user's own photos among them, whether or not they have been looked at
  /// before. For the Pod Analyser the inbox is shared for the look and no
  /// longer. Photos chosen while a look is under way join it, with the
  /// analyser it is using.
  ///
  /// When TeePod is chosen and cannot be reached, nothing is sent to the
  /// Pod Analyser in its place: the user chose TeePod for its privacy, so
  /// the failure is reported instead.

  Future<void> analyse(
    Iterable<MediaItem> photos, {
    required AnalyserBackend backend,
  }) async {
    // Only what is in the Pod is ever sent to an analyser: what is kept on
    // this device stays on it.

    final own = [
      for (final item in photos)
        if (item.isPhoto && !item.isShared && !item.isOnDevice) item,
    ];
    if (own.isEmpty) return;
    _know(own);

    if (_scanning) {
      _queue.addAll(own);
      _toDo += own.length;
      notifyListeners();
      return;
    }

    _begin();
    _queue.addAll(own);
    _toDo = own.length;
    try {
      await load();
      if (_loggedOut) {
        _queue.clear();
      } else {
        switch (backend) {
          case AnalyserBackend.teePod:
            final teePod = TeePod.isSupported
                ? await TeePodConfig.load()
                : null;
            if (teePod == null) {
              _queue.clear();
              throw StateError(
                '${TeePodConfig.displayName} cannot be reached from this '
                'version of PhotoPod. Choose another analyser to continue.',
              );
            }
            await _runTeePod(teePod);
          case AnalyserBackend.solidCommunity:
            await _runAnalyser();
        }
      }
    } on Object catch (e) {
      _error = '$e';
      debugPrint('PhotoPod: the $lookingFor were not found: $e');
    } finally {
      _end();
    }
  }

  // Remember which photo each key in the inbox stands for.

  void _know(List<MediaItem> photos) {
    for (final item in photos) {
      _pathOf[inboxKeyOf(item.path)] = item.path;
      _urlOf[item.path] = item.url;
    }
  }

  void _begin() {
    _scanning = true;
    _cancelled = false;
    _forgotten.clear();
    _error = null;
    _status = null;
    _failed = 0;
    _answered = 0;
    _unread = 0;
    _done = 0;
    _toDo = 0;
    notifyListeners();
  }

  void _end() {
    _queue.clear();
    _scanning = false;
    notifyListeners();
  }

  // -- Moving --------------------------------------------------------------

  /// Keep what was found in photos that have moved, between this device and
  /// the Pod, filed under where they now are: [moves] maps each photo's old
  /// path to its new one. A photo kept on this device cannot be looked at,
  /// but what was found in it while it was in the Pod stays with it, and
  /// comes back with it.
  ///
  /// The file is read first if it has not been yet. When it cannot be, as
  /// when the security key has not been entered, nothing is moved, and the
  /// next refresh finds the photos looked at no longer where they were.

  Future<void> retarget(Map<String, String> moves) async {
    if (moves.isEmpty) return;
    try {
      await load();
    } on Object catch (e) {
      debugPrint('PhotoPod: $lookingFor of moved photos not followed: $e');
      return;
    }
    if (!knownPaths.any(moves.containsKey)) return;
    movePhotos(moves);
    for (final entry in _pathOf.entries.toList()) {
      final to = moves[entry.value];
      if (to != null) _pathOf[entry.key] = to;
    }
    notifyListeners();
    await save();
  }

  // -- Forgetting ----------------------------------------------------------

  /// Delete what was found in the photos in [items], and in every photo in
  /// the folders among them, from the file in the Pod, as when they are
  /// deleted, and take them out of the inbox if they are waiting there.
  ///
  /// The file is read first if it has not been yet. When it cannot be, as
  /// when the security key has not been entered, what was found stays until
  /// the next refresh, which forgets every photo no longer in the album.

  Future<void> forget(Iterable<MediaItem> items) async {
    final gone = {
      for (final item in items)
        if (!item.isFolder) item.path,
    };
    final prefixes = [
      for (final item in items)
        if (item.isFolder) '${item.path}/',
    ];
    if (gone.isEmpty && prefixes.isEmpty) return;
    _forgotten.addAll(gone);

    try {
      await load();
    } on Object catch (e) {
      debugPrint('PhotoPod: $lookingFor of deleted photos kept for now: $e');
      return;
    }

    final known = {...knownPaths, ..._pathOf.values};
    final remove = known
        .where(
          (path) =>
              gone.contains(path) || prefixes.any((p) => path.startsWith(p)),
        )
        .toSet();
    if (remove.isEmpty) return;
    _forgotten.addAll(remove);
    if (!_loggedOut) {
      try {
        await inbox.remove(remove);
      } on Object catch (e) {
        debugPrint('PhotoPod: could not empty the ${inbox.label}: $e');
      }
    }
    remove.forEach(removePhoto);
    notifyListeners();
    await save();
  }

  /// Delete what the analysers have found for this section in [photos], the
  /// user's own photos among them, or with [photos] null in every photo.
  ///
  /// What was found is taken out of the section's file and out of the
  /// catalog, where Get Info shows it, and any photo or answer still in the
  /// inbox from a look cut short is thrown away: for every photo, the inbox
  /// is emptied and closed; for some, only theirs is taken out. What the user
  /// said in Get Info stays. The photos are then listed as not yet looked at,
  /// ready for Identify People or Tag Photos to look at them afresh.
  ///
  /// Nothing is done while photos are being looked at, or when [photos]
  /// holds none of the user's own photos. Returns whether the results were
  /// deleted; when they could not be, the section's error says why and what
  /// was found is left as it was.

  Future<bool> deleteResults([Iterable<MediaItem>? photos]) async {
    if (_scanning) return false;
    final paths = photos == null
        ? null
        : {
            for (final item in photos)
              if (item.isPhoto && !item.isShared) item.path,
          };
    if (paths != null && paths.isEmpty) return false;

    _begin();
    try {
      await load();
      if (!_loggedOut) {
        // The catalog goes first: should it refuse, nothing has been lost
        // and the user can try again.

        await forgetInCatalog(paths);
        if (paths == null) {
          if (await inbox.exists()) await inbox.close();
        } else {
          await inbox.remove(paths);
        }
      }
      if (paths == null) {
        clear();
        _waiting = 0;
      } else {
        paths.forEach(removePhoto);
      }
      notifyListeners();
      await save();
      return _error == null;
    } on Object catch (e) {
      _error = 'Could not delete the $lookingFor found: $e';
      debugPrint('PhotoPod: $_error');
      return false;
    } finally {
      _end();
    }
  }

  /// Forget everything, as on logout, so nothing is left for the next user.

  void reset() {
    _cancelled = true;
    _queue.clear();
    clear();
    _loaded = false;
    _error = null;
    _pathOf.clear();
    _urlOf.clear();
    _waiting = 0;
    notifyListeners();
  }

  /// Report [message] as what went wrong, in the section's status.

  @protected
  void reportError(String message) {
    _error = message;
    notifyListeners();
  }

  /// Write the file, unless nobody is logged in, reporting a
  /// failure rather than throwing.

  @protected
  Future<void> save() async {
    if (_loggedOut) return;
    try {
      await writeFile();
    } on Object catch (e) {
      _error = 'Could not save the $lookingFor found: $e';
      debugPrint('PhotoPod: $_error');
    }
  }

  // For the half of this class in analyser_section_scan.dart, which cannot
  // call the protected method itself.

  void _changed() => notifyListeners();
}
