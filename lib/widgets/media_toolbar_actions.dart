/// What the media toolbar can do.
///
// Time-stamp: <Thursday 2026-12-10 05:18:54 +1100 Graham Williams>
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

part of 'media_toolbar.dart';

/// What the toolbar can do, gathered in one place so the browser passes a
/// single object rather than a dozen callbacks.

class MediaActions {
  /// Add files from this device to the current folder.

  final VoidCallback onAddFiles;

  /// Remove the selected items from the Pod.

  final VoidCallback onDelete;

  /// Make a copy of each selected file beside the original.

  final VoidCallback onDuplicate;

  /// Rename the first selected item.

  final VoidCallback onRename;

  /// Grant other Solid users access to the selected items on the Pod.

  final VoidCallback onShare;

  /// Send a copy of the selected files to another application by the route
  /// chosen. The rectangle is the button's, in global coordinates, for the
  /// popover the iPad and macOS hang their share sheet from.

  final void Function(ShareRoute route, Rect? origin) onShareCopy;

  /// Change the layout, the tile size and the page size.

  final VoidCallback onView;

  /// Preview the first selected file.

  final VoidCallback onPreview;

  /// Show the photos on show one after another, filling the screen.

  final VoidCallback onSlideshow;

  /// Show everything known about the first selected file.

  final VoidCallback onGetInfo;

  /// Save the originals of the selected files onto this device.

  final VoidCallback onDownload;

  /// Have the PhotoPod Analyser find the people in the selected photos.

  final VoidCallback onIdentifyPeople;

  /// Have the PhotoPod Analyser tag the selected photos with what they show.

  final VoidCallback onTagPhotos;

  /// Name the places the selected photos were taken, from their GPS.

  final VoidCallback onNamePlaces;

  /// Add a heart to the selected files, or take it away.

  final VoidCallback onToggleFavourite;

  /// Put the selected files into the named album, which may be Favourites.

  final ValueChanged<String> onAddToAlbum;

  /// Take the selected files out of the named album, which may be
  /// Favourites, from the Add to album menu.

  final ValueChanged<String> onTakeOutOfAlbum;

  /// Ask for a name and make a new album.

  final VoidCallback onCreateAlbum;

  /// Take the selected files out of the album they were selected in.

  final VoidCallback onRemoveFromAlbum;

  /// Re-read the album from the Pod.

  final VoidCallback onRefresh;

  /// Change the order items are shown in.

  final ValueChanged<MediaSortOption> onSort;

  /// Save every photo and video, and what is known about each, into a new
  /// folder on this device.

  final VoidCallback onExport;

  /// Add every photo and video in a folder on this device, with what is
  /// known about each when the folder is an export.

  final VoidCallback onImport;

  /// Move the selected files kept on this device into the Pod, or with
  /// nothing selected, everything kept on this device.

  final VoidCallback onMoveToPod;

  /// Move the selected files in the Pod to this device.

  final VoidCallback onMoveToDevice;

  /// Turn selecting several items at once on or off, on a phone or tablet.
  /// Turning it off, with the same button or with Done, clears the
  /// selection.

  final VoidCallback onToggleMultiSelect;

  const MediaActions({
    required this.onAddFiles,
    required this.onDelete,
    required this.onDuplicate,
    required this.onRename,
    required this.onShare,
    required this.onShareCopy,
    required this.onView,
    required this.onPreview,
    required this.onSlideshow,
    required this.onGetInfo,
    required this.onDownload,
    required this.onExport,
    required this.onImport,
    required this.onMoveToPod,
    required this.onMoveToDevice,
    required this.onIdentifyPeople,
    required this.onTagPhotos,
    required this.onNamePlaces,
    required this.onToggleFavourite,
    required this.onAddToAlbum,
    required this.onTakeOutOfAlbum,
    required this.onCreateAlbum,
    required this.onRemoveFromAlbum,
    required this.onRefresh,
    required this.onSort,
    required this.onToggleMultiSelect,
  });
}
