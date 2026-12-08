/// The row of actions above the album.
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

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:markdown_tooltip/markdown_tooltip.dart';
import 'package:material_ui/material_ui.dart';

import 'package:photopod/constants/app.dart' show isTouchPlatform, podShareIcon;
import 'package:photopod/models/albums.dart' show favouritesAlbumName;
import 'package:photopod/models/library_section.dart';
import 'package:photopod/models/share_route.dart';
import 'package:photopod/models/view_prefs.dart';

part 'media_toolbar_buttons.dart';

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

  /// Show everything known about the first selected file.

  final VoidCallback onGetInfo;

  /// Save the originals of the selected files onto this device.

  final VoidCallback onDownload;

  /// Have the PhotoPod Analyser find the people in the selected photos.

  final VoidCallback onIdentifyPeople;

  /// Have the PhotoPod Analyser tag the selected photos with what they show.

  final VoidCallback onTagPhotos;

  /// Add a heart to the selected files, or take it away.

  final VoidCallback onToggleFavourite;

  /// Put the selected files into the named album, which may be Favourites.

  final ValueChanged<String> onAddToAlbum;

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
    required this.onGetInfo,
    required this.onDownload,
    required this.onExport,
    required this.onImport,
    required this.onMoveToPod,
    required this.onMoveToDevice,
    required this.onIdentifyPeople,
    required this.onTagPhotos,
    required this.onToggleFavourite,
    required this.onAddToAlbum,
    required this.onCreateAlbum,
    required this.onRemoveFromAlbum,
    required this.onRefresh,
    required this.onSort,
    required this.onToggleMultiSelect,
  });
}

/// The row of actions at the top right of the main content area.
///
/// Only what can be done right now is shown: an action that needs a
/// selection appears once something is selected, one that needs a file
/// appears once a file is among the selection, and one that changes the item
/// itself stays away while the selection includes something shared with the
/// user, which only its owner can change. Delete is the exception: for a
/// shared item it declines the share instead. The everyday actions sit in the
/// row; the occasional ones (Duplicate, Rename, Get Info and Refresh) wait in
/// the **More** menu at the end, keeping the row short. It wraps onto a second
/// line on a narrow window rather than overflowing. Which buttons appear at
/// all also depends on the section: only the Library browses folders, so only
/// the Library offers to add files to one, and only the Albums section offers
/// to make a new album on its own or to take files out of one. While
/// several items are selected, only what makes sense for all of them
/// together is offered.
///
/// On a phone or tablet ([isTouchPlatform]) a tap previews a photo, so
/// several items can be selected only once **Select several** is on, and
/// **Done** then appears to clear the selection and turn it off again. With
/// a mouse there is no such button: a click selects, and a click with Ctrl
/// or Command held selects several.

class MediaToolbar extends StatelessWidget {
  const MediaToolbar({
    super.key,
    required this.section,
    required this.selectionCount,
    required this.fileCount,
    required this.allFavourite,
    required this.sortOption,
    required this.actions,
    this.sortOptions = MediaSortOption.values,
    this.albumNames = const [],
    this.canRemoveFromAlbum = false,
    this.hasShared = false,
    this.multiSelect = false,
    this.shareRoutes = const [],
    this.onDeviceCount = 0,
    this.inPodCount = 0,
    this.deviceTotal = 0,
    this.canKeepOnDevice = false,
  });

  /// Which section of the app this toolbar sits in.

  final LibrarySection section;

  /// How many items are currently selected, folders included.

  final int selectionCount;

  /// How many of the selected items are files rather than folders. A folder
  /// has nothing to preview, nothing to describe and no heart to give.

  final int fileCount;

  /// Whether every selected file already carries a heart, which decides
  /// whether the heart button offers to add one or to take it away.

  final bool allFavourite;

  /// The order currently in force, ticked in the Sort menu.

  final MediaSortOption sortOption;

  /// The callbacks the buttons invoke.

  final MediaActions actions;

  /// The orders the Sort menu offers. The Library's tiles offer only the
  /// timeline and the grouping by place; with none there is no Sort menu.

  final List<MediaSortOption> sortOptions;

  /// The user's own albums, listed in the Add to album menu beneath
  /// Favourites.

  final List<String> albumNames;

  /// Whether the selection sits in one album it can be taken out of, which
  /// only happens in the Albums section.

  final bool canRemoveFromAlbum;

  /// Whether the selection holds anything someone else shared with the user.
  /// Those files belong to their owner, so they cannot be renamed, duplicated
  /// or shared on from here; deleting one declines the share.

  final bool hasShared;

  /// Whether **Select several** is on, on a phone or tablet, so that a tap
  /// selects rather than previews.

  final bool multiSelect;

  /// How a copy of the selected files can be sent to another application on
  /// this platform; see [shareRoutesFor]. With none there is no Share button.

  final List<ShareRoute> shareRoutes;

  /// How many of the selected files are kept on this device, and so can be
  /// moved into the Pod.

  final int onDeviceCount;

  /// How many of the selected files are the user's own in the Pod, and so
  /// can be moved to this device.

  final int inPodCount;

  /// How many photos and videos are kept on this device altogether, which
  /// with nothing selected can all be moved into the Pod at once.

  final int deviceTotal;

  /// Whether photos can be kept on this device at all, which a browser
  /// cannot do.

  final bool canKeepOnDevice;

  @override
  Widget build(BuildContext context) {
    final hasSelection = selectionCount > 0;
    final canChange = hasSelection && !hasShared;
    final hasFiles = fileCount > 0;
    final many = selectionCount > 1;
    final manyFiles = fileCount > 1;

    // What acts on one item at a time — previewing, describing, renaming —
    // stays away while several are selected, rather than quietly acting on
    // the first. Files and folders are shared separately on a Solid Pod, so
    // a selection of both cannot be shared in one go.

    final single = hasSelection && !many;
    final mixed = hasFiles && fileCount < selectionCount;

    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (section.acceptsUploads)
          _button(
            icon: Icons.add,
            label: 'Add photos and videos',
            onPressed: actions.onAddFiles,
            tooltip: '''

          **Add photos and videos**

          Choose photos and videos on this device and add them to your album.
          Logged in to a Pod, they are encrypted with your security key on
          the way into it. Without a login they are kept on this device,
          and can be moved into a Pod later.

          ''',
          ),
        // The Albums section has no folder to add files to, so the place the
        // Library gives to adding photos goes to making a new album instead.

        if (section == LibrarySection.albums)
          _button(
            icon: Icons.create_new_folder_outlined,
            label: 'Create new album',
            onPressed: actions.onCreateAlbum,
            tooltip: '''

          **Create new album**

          Make a new album and give it a name. Any photos and videos selected
          at the time go straight into it; otherwise it starts empty, ready
          for **Add to album**.

          ''',
          ),
        if (hasFiles) ...[
          _FavouriteButton(
            favourite: allFavourite,
            many: manyFiles,
            onPressed: actions.onToggleFavourite,
          ),
          _AddToAlbumButton(
            many: manyFiles,
            albumNames: albumNames,
            onAdd: actions.onAddToAlbum,
            onCreate: actions.onCreateAlbum,
          ),
          if (single)
            _button(
              icon: Icons.visibility_outlined,
              label: 'Preview',
              onPressed: actions.onPreview,
              tooltip:
                  '''

          **Preview**

          Open the selected photo or video full size.
          ${isTouchPlatform ? 'Tapping its tile, while not selecting several, does the same thing.' : 'Double clicking its tile does the same thing.'}

          ''',
            ),
          _button(
            icon: Icons.download_outlined,
            label: 'Download',
            onPressed: actions.onDownload,
            tooltip:
                '''

          **Download**

          Save the original of each selected photo and video onto this
          device, at full size. The tiles and the preview show smaller copies
          kept beside it, which is what keeps browsing quick.
          ${manyFiles ? 'You are asked where to save each one in turn.' : ''}

          ''',
          ),
          if (!hasShared)
            _button(
              icon: Icons.face_outlined,
              label: 'Identify People',
              onPressed: actions.onIdentifyPeople,
              tooltip: '''

          **Identify People**

          Have the analyser you choose find the faces in the selected
          photos: TeePod, for premium privacy protection, or the Solid
          Community analyser, for standard privacy protection. Each face of someone you have named
          comes back named, shown in Get Info and in People; the others are
          listed as Unknown in People, for you to name in Get Info. Only the
          photos selected are sent, without where they were taken, and the
          analyser keeps no copy.

          ''',
            ),
          if (!hasShared)
            _button(
              icon: Icons.sell_outlined,
              label: 'Tag Photos',
              onPressed: actions.onTagPhotos,
              tooltip: '''

          **Tag Photos**

          Have the analyser you choose say what the selected photos show,
          such as Beach, Dog or Receipt: TeePod, for premium privacy
          protection, or the Solid Community analyser, for standard privacy
          protection. The tags show in
          Get Info, where you can keep or remove each one, and in Tags. Only
          the photos selected are sent, without where they were taken, and
          the analyser keeps no copy.

          ''',
            ),
        ],
        if (canChange) ...[
          if (!mixed)
            _button(
              icon: podShareIcon,
              label: 'Pod Share',
              onPressed: actions.onShare,
              tooltip: '''

          **Pod Share**

          Give other Solid users access to the selected items on your Pod, by
          WebID and with the permissions you choose. Nothing is copied: they
          see the items where they are. To share a whole album, use the Pod
          Share button on the album itself. To send a copy to Signal,
          WhatsApp or Teams instead, use Share.

          ''',
            ),
        ],
        if (hasFiles && shareRoutes.isNotEmpty)
          _ShareCopyButton(
            routes: shareRoutes,
            many: manyFiles,
            onShare: actions.onShareCopy,
          ),
        if (hasSelection)
          _button(
            icon: Icons.delete_outline,
            label: 'Delete',
            onPressed: actions.onDelete,
            tooltip: '''

          **Delete**

          Remove the selected items from your Pod, and from every album they
          are in. Folders are removed with everything inside them, and nothing
          can be undone. A photo or video someone else shared with you is not
          theirs to lose: you decline it instead, and it is gone from your
          Library and your albums until they share it again.

          ''',
          ),
        if (section == LibrarySection.albums && canRemoveFromAlbum)
          _button(
            icon: Icons.remove_circle_outline,
            label: 'Remove from album',
            onPressed: actions.onRemoveFromAlbum,
            tooltip: '''

          **Remove from album**

          Take the selected items out of the album they were selected in. The
          photos and videos themselves stay in your Pod, and in any other
          album they belong to.

          ''',
          ),
        if (isTouchPlatform)
          _button(
            icon: multiSelect
                ? Icons.library_add_check
                : Icons.library_add_check_outlined,
            label: multiSelect ? 'Stop selecting several' : 'Select several',
            onPressed: actions.onToggleMultiSelect,
            colour: multiSelect ? Theme.of(context).colorScheme.primary : null,
            tooltip: multiSelect
                ? '''

          **Stop selecting several**

          Clear the selection and go back to tapping a photo or video to
          open it.

          '''
                : '''

          **Select several**

          Select several items at once, each ticked as you tap it, to delete,
          download, share, duplicate, heart or put them into an album
          together. Tap Done, or this button again, when you have finished.

          ''',
          ),
        if (isTouchPlatform && multiSelect)
          MarkdownTooltip(
            message: '''

          **Done**

          Clear the selection and stop selecting several.

          ''',
            child: Semantics(
              label: 'Done',
              button: true,
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FilledButton.tonal(
                  onPressed: actions.onToggleMultiSelect,
                  child: const Text('Done'),
                ),
              ),
            ),
          ),
        if (sortOptions.isNotEmpty)
          _SortButton(
            sortOption: sortOption,
            options: sortOptions,
            onSort: actions.onSort,
          ),
        _button(
          icon: Icons.tune,
          label: 'View',
          onPressed: actions.onView,
          tooltip: '''

          **View**

          Switch between the tiles and the detailed list, choose how big the
          tiles are, and choose how many items appear on a page.

          ''',
        ),
        _MoreButton(
          children: [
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
          ],
        ),
      ],
    );
  }

  static Widget _menuItem({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    required String tooltip,
  }) => MarkdownTooltip(
    message: tooltip,
    child: MenuItemButton(
      leadingIcon: Icon(icon),
      onPressed: onPressed,
      child: Text(label),
    ),
  );

  static Widget _button({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    required String tooltip,
    Color? colour,
  }) => MarkdownTooltip(
    message: tooltip,
    child: _ToolbarIcon(
      icon: icon,
      label: label,
      onPressed: onPressed,
      colour: colour,
    ),
  );
}
