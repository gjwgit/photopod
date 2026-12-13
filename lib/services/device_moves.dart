/// Moving photos and videos between this device and the Pod.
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

import 'package:photopod/models/catalog_entry.dart';
import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/device_store.dart';
import 'package:photopod/services/media_catalog.dart';
import 'package:photopod/services/media_duplicates.dart';
import 'package:photopod/services/media_renditions.dart';
import 'package:photopod/services/media_store.dart';
import 'package:photopod/services/pod_media_ops.dart';
import 'package:photopod/services/pod_media_service.dart';

/// What a move made: the new path of each item that moved, keyed by its old
/// one, and what went wrong with each that did not. Those [merged], by their
/// old paths, were already where they were going, as an exact copy, so were
/// folded into that copy rather than put there a second time; their new
/// path is that copy's.

typedef DeviceMoveResult = ({
  Map<String, String> moves,
  Map<MediaItem, String> failed,
  Set<String> merged,
});

/// Where a move put one item: its new [path], and whether it was [merged]
/// into an exact copy that was already there.

typedef _Moved = ({String path, bool merged});

/// Every photo or video is either on this device or in the Pod, and can be
/// moved from one to the other: into the Pod to share it, or to have an
/// analyser look at it, and back to this device to keep it off the server.
///
/// A move is a copy followed by the removal of the original, once the copy
/// is safely stored, so that nothing is lost to a move cut short. What the
/// catalog says about the item, and its renditions, go with it. The caller
/// retargets the hearts and the albums with the moves returned.
///
/// 20261213 gjw An item whose exact copy, by its SHA-256 digest, is already
/// where it is going is not put there a second time. What the catalog says
/// about it is folded into that copy, as a merged duplicate is when adding
/// files, and the item itself removed. Without this, a photo added on this
/// device while logged out, when the Pod's catalog cannot be read to find
/// it there already, became a second copy in the Pod once it was moved.

class DeviceMoves {
  const DeviceMoves._();

  /// Move [items], each kept on this device, into the store in the Pod,
  /// encrypted there as everything in it is. The caller must have secured
  /// the security key first. [progress] is told of each item before it
  /// goes, and [cancelled] is asked between items whether to stop.

  static Future<DeviceMoveResult> toPod(
    List<MediaItem> items, {
    void Function(int done, int total)? progress,
    bool Function()? cancelled,
  }) => _each(items, progress, cancelled, (item) async {
    final bytes = await DeviceStore.read(item.path);
    final hash = await hashContent(bytes);
    final there = await MediaDuplicates.copyOf(
      hash,
      onDevice: false,
      except: item.path,
    );
    if (there != null) await _mergeInto(there, item);

    final path = there?.path ?? await MediaStore.newPath(item.name);
    if (there == null) {
      await MediaCatalog.set(
        path,
        item.name,
        taken: item.taken,
        from: item.path,
        hash: hash,
      );
      await PodMediaService.writeMedia(
        path: path,
        bytes: bytes,
        name: item.name,
      );
      await MediaRenditions.copy(item.path, path);
    }
    final failed = await PodMediaOps.deleteFromDevice([item]);
    if (failed.isNotEmpty) {
      throw PodMediaException(
        '${there == null ? 'It was copied into your Pod' : 'It is already in your Pod'}, '
        'but could not be removed from this device: ${failed.values.first}',
      );
    }
    return (path: path, merged: there != null);
  });

  /// Move [items], each the user's own in the Pod, to this device. Anyone
  /// they were shared with loses them, as they would were they deleted.

  static Future<DeviceMoveResult> toDevice(
    List<MediaItem> items, {
    void Function(int done, int total)? progress,
    bool Function()? cancelled,
  }) => _each(items, progress, cancelled, (item) async {
    final bytes = await PodMediaService.readBytes(item);
    final hash = await hashContent(bytes);
    final there = await MediaDuplicates.copyOf(
      hash,
      onDevice: true,
      except: item.path,
    );
    if (there != null) await _mergeInto(there, item);

    final path = there?.path ?? DeviceStore.newPath(item.name);
    if (there == null) {
      await MediaCatalog.set(
        path,
        item.name,
        taken: item.taken,
        from: item.path,
        hash: hash,
      );
      await DeviceStore.write(path, bytes);
      await MediaRenditions.copy(item.path, path);
    }
    final result = await PodMediaOps.deleteAll(item.parentPath, [item]);
    if (result.hasFailures) {
      // A copy made for the move is taken away again, so the photo is left
      // in one place. One that was there already stays.

      if (there == null) {
        await PodMediaOps.deleteFromDevice([DeviceStore.itemAt(path)]);
      }
      throw PodMediaException(
        'It could not be removed from your Pod, so it was left there: '
        '${result.failed.values.first}',
      );
    }
    return (path: path, merged: there != null);
  });

  // Fold what the catalog says about [item] into [there], its exact copy
  // where it is going, as merging a duplicate does when adding files.

  static Future<void> _mergeInto(CatalogEntry there, MediaItem item) =>
      MediaCatalog.mergeInto(
        there.path,
        MediaCatalog.entryOf(item.path) ??
            CatalogEntry(item.path, name: item.name),
      );

  static Future<DeviceMoveResult> _each(
    List<MediaItem> items,
    void Function(int done, int total)? progress,
    bool Function()? cancelled,
    Future<_Moved> Function(MediaItem item) move,
  ) async {
    final moves = <String, String>{};
    final failed = <MediaItem, String>{};
    final merged = <String>{};
    for (final (done, item) in items.indexed) {
      if (cancelled?.call() ?? false) break;
      progress?.call(done, items.length);
      try {
        final moved = await move(item);
        moves[item.path] = moved.path;
        if (moved.merged) merged.add(item.path);
      } on Object catch (e) {
        failed[item] = '$e';
      }
    }
    return (moves: moves, failed: failed, merged: merged);
  }
}
