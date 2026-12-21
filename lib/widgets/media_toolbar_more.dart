/// The occasional actions the toolbar keeps in its More menu.
///
// Time-stamp: <Monday 2026-12-21 10:00:00 +1100 Graham Williams>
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

/// The entries of the **More** menu: Duplicate, Rename, Get Info and Name
/// Places, moving files between the Pod and this device, Export and Import,
/// and Refresh, each shown only when it can be done right now.

extension _MoreItems on MediaToolbar {
  List<Widget> _moreItems({
    required bool hasSelection,
    required bool hasFiles,
    required bool canChange,
    required bool single,
  }) => [
    if (hasFiles && !hasShared)
      _menuItem(
        icon: Icons.content_copy,
        label: 'Duplicate',
        onPressed: actions.onDuplicate,
        tooltip: '''

          **Duplicate**

          Make a copy of each selected photo and video beside the
          original, called `name_copy`, or `name_copy_1`, `name_copy_2`
          and so on when that is taken. A copy starts with no heart and
          in no album.

          ''',
      ),
    if (canChange && single)
      _menuItem(
        icon: Icons.drive_file_rename_outline,
        label: 'Rename',
        onPressed: actions.onRename,
        tooltip: '''

          **Rename**

          Give the selected item a new name. It keeps its heart and its
          place in every album.

          ''',
      ),
    if (hasFiles && single)
      _menuItem(
        icon: Icons.info_outline,
        label: 'Get Info',
        onPressed: actions.onGetInfo,
        tooltip: '''

          **Get Info**

          Show everything known about the selected item: its size, when
          it was added, how big the picture is, which camera took it and
          where.

          ''',
      ),
    if (hasFiles && !hasShared)
      _menuItem(
        icon: Icons.travel_explore,
        label: 'Name Places',
        onPressed: actions.onNamePlaces,
        tooltip: '''

          **Name Places**

          Give each selected photo that carries its GPS location, and
          has no place yet, the name of the suburb or town it was taken
          in, looked up with OpenStreetMap. Only the coordinates are
          sent, about one photo a second, so a large selection takes a
          while; it carries on in the background. The names show in Get
          Info, can be searched for, and go with the photos to anyone
          they are shared with.

          ''',
      ),
    if ((hasFiles && !hasShared) || (single && (hasFiles || canChange)))
      const Divider(height: 1),
    if (onDeviceCount > 0 || (!hasSelection && deviceTotal > 0)) ...[
      _menuItem(
        icon: Icons.cloud_upload_outlined,
        label: hasSelection ? 'Move to Pod' : 'Move all to Pod',
        onPressed: actions.onMoveToPod,
        tooltip:
            '''

          **Move to Pod**

          Move ${hasSelection ? 'the selected photos and videos kept on this device' : 'every photo and video kept on this device'}
          into your Pod, encrypted with your security key. In your Pod
          they can be shared, and looked at by an analyser to find the
          people in them and tag them. They keep their names, hearts and
          albums.

          ''',
      ),
      const Divider(height: 1),
    ],
    if (canKeepOnDevice && inPodCount > 0) ...[
      _menuItem(
        icon: Icons.devices_outlined,
        label: 'Move to this device',
        onPressed: actions.onMoveToDevice,
        tooltip: '''

          **Move to this device**

          Move the selected photos and videos out of your Pod and keep
          them on this device only. They keep their names, hearts,
          albums, and the people and tags already found in them, but
          anyone they were shared with loses them, and no more can be
          found in them until they are moved back.

          ''',
      ),
      const Divider(height: 1),
    ],
    if (section.acceptsUploads && !kIsWeb) ...[
      _menuItem(
        icon: Icons.drive_folder_upload_outlined,
        label: 'Export',
        onPressed: actions.onExport,
        tooltip: '''

          **Export**

          Save every photo and video in your album, at full size, into
          a new folder on this device, called
          `photopod_backup_yyyymmdd_hhmm` unless you name it otherwise.
          Their titles, places, tags, people, albums and hearts are
          saved with them, in `photopod_backup.json`, and, unless you
          leave it out, the faces found in them, in
          `photopod_faces.json`. The folder is not encrypted.

          ''',
      ),
      _menuItem(
        icon: Icons.create_new_folder_outlined,
        label: 'Import',
        onPressed: actions.onImport,
        tooltip: '''

          **Import**

          Add every photo and video in a folder on this device to your
          album. When the folder is a PhotoPod export, their titles,
          places, tags, people, albums and hearts come back too, and
          the faces found in them when the export kept them.

          ''',
      ),
      const Divider(height: 1),
    ],
    _menuItem(
      icon: Icons.refresh,
      label: 'Refresh',
      onPressed: actions.onRefresh,
      tooltip: '''

        **Refresh**

        Read the album, your favourites and your albums from your Pod
        again.

        ''',
    ),
  ];
}
