/// Tests for the widgets the album is drawn with.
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

import 'package:flutter/gestures.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:markdown_tooltip/markdown_tooltip.dart';
import 'package:material_ui/material_ui.dart';

import 'package:photopod/constants/app.dart' show podShareIcon;
import 'package:photopod/models/library_section.dart';
import 'package:photopod/models/media_item.dart';
import 'package:photopod/models/share_route.dart';
import 'package:photopod/models/view_prefs.dart';
import 'package:photopod/widgets/album_list.dart';
import 'package:photopod/widgets/media_grid.dart';
import 'package:photopod/widgets/media_list.dart';
import 'package:photopod/widgets/media_toolbar.dart';
import 'package:photopod/widgets/pagination_bar.dart';
import 'package:photopod/widgets/person_section.dart';

MediaItem _item(String name, {bool isFolder = false, int? size}) => MediaItem(
  name: name,
  rawName: name,
  path: 'photopod/data/$name',
  url: 'https://pod.example/photopod/data/$name',
  isFolder: isFolder,
  size: size,
  modified: DateTime(2026, 9, 22, 14, 5),
);

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(body: SizedBox(width: 900, child: child)),
);

MediaActions _actions({
  VoidCallback? onDelete,
  VoidCallback? onGetInfo,
  VoidCallback? onToggleFavourite,
  ValueChanged<String>? onAddToAlbum,
  ValueChanged<String>? onTakeOutOfAlbum,
  VoidCallback? onCreateAlbum,
  VoidCallback? onDuplicate,
  VoidCallback? onRename,
  VoidCallback? onRefresh,
  void Function(ShareRoute, Rect?)? onShareCopy,
  VoidCallback? onMoveToPod,
  VoidCallback? onMoveToDevice,
}) => MediaActions(
  onAddFiles: () {},
  onDelete: onDelete ?? () {},
  onDuplicate: onDuplicate ?? () {},
  onRename: onRename ?? () {},
  onShare: () {},
  onShareCopy: onShareCopy ?? (_, _) {},
  onView: () {},
  onPreview: () {},
  onSlideshow: () {},
  onGetInfo: onGetInfo ?? () {},
  onDownload: () {},
  onExport: () {},
  onImport: () {},
  onMoveToPod: onMoveToPod ?? () {},
  onMoveToDevice: onMoveToDevice ?? () {},
  onIdentifyPeople: () {},
  onTagPhotos: () {},
  onNamePlaces: () {},
  onToggleFavourite: onToggleFavourite ?? () {},
  onAddToAlbum: onAddToAlbum ?? (_) {},
  onTakeOutOfAlbum: onTakeOutOfAlbum ?? (_) {},
  onCreateAlbum: onCreateAlbum ?? () {},
  onRemoveFromAlbum: () {},
  onRefresh: onRefresh ?? () {},
  onSort: (_) {},
  onToggleMultiSelect: () {},
);

Widget _grid(
  List<MediaItem> items, {
  bool Function(MediaItem)? isFavourite,
  void Function(MediaItem)? onTap,
  void Function(MediaItem)? onActivate,
  void Function(MediaItem)? onToggleFavourite,
}) => MediaGrid(
  items: items,
  isSelected: (_) => false,
  isFavourite: isFavourite ?? (_) => false,
  onTap: onTap ?? (_) {},
  onActivate: onActivate ?? (_) {},
  onToggleFavourite: onToggleFavourite ?? (_) {},
);

void main() {
  group('MediaGrid', () {
    testWidgets('draws a tile for every item it is given', (tester) async {
      await tester.pumpWidget(
        _wrap(_grid([_item('holiday', isFolder: true), _item('beach.jpg')])),
      );

      expect(find.byType(MediaTile), findsNWidgets(2));
    });

    testWidgets('marks what is shared with the user beside the heart', (
      tester,
    ) async {
      const shared = MediaItem(
        name: 'beach.jpg',
        rawName: 'beach.jpg.enc.ttl',
        path: 'https://pod.example/alice/photopod/data/beach.jpg.enc.ttl',
        url: 'https://pod.example/alice/photopod/data/beach.jpg.enc.ttl',
        isFolder: false,
        isEncrypted: true,
        sharedBy: 'https://pod.example/alice/profile/card#me',
      );

      await tester.pumpWidget(_wrap(_grid([_item('own.jpg'), shared])));

      expect(find.byIcon(Icons.people), findsOneWidget);
      expect(find.bySemanticsLabel('Shared with you by alice'), findsOneWidget);
    });

    testWidgets('names folders but not photos', (tester) async {
      await tester.pumpWidget(
        _wrap(_grid([_item('holiday', isFolder: true), _item('beach.jpg')])),
      );

      // A folder tile with no name would say nothing at all, so folders keep
      // their label. A photo speaks for itself and its name is left to the
      // tooltip and to Get Info.

      expect(find.text('holiday'), findsOneWidget);
      expect(find.text('beach.jpg'), findsNothing);
    });

    testWidgets('reports clicks and double clicks separately with a mouse', (
      tester,
    ) async {
      MediaItem? tapped;
      MediaItem? activated;

      await tester.pumpWidget(
        _wrap(
          _grid(
            [_item('beach.jpg')],
            onTap: (item) => tapped = item,
            onActivate: (item) => activated = item,
          ),
        ),
      );

      await tester.tap(find.byType(MediaTile));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tapped?.name, 'beach.jpg');
      expect(activated, isNull);

      await tester.tap(find.byType(MediaTile));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byType(MediaTile));
      await tester.pump(const Duration(milliseconds: 400));
      expect(activated?.name, 'beach.jpg');
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('reports a tap at once, and no double tap, on a phone', (
      tester,
    ) async {
      final tapped = <String>[];
      MediaItem? activated;

      await tester.pumpWidget(
        _wrap(
          _grid(
            [_item('beach.jpg')],
            onTap: (item) => tapped.add(item.name),
            onActivate: (item) => activated = item,
          ),
        ),
      );

      // With no double tap to wait for, the tap arrives without delay.

      await tester.tap(find.byType(MediaTile));
      await tester.pump();
      expect(tapped, ['beach.jpg']);

      await tester.tap(find.byType(MediaTile));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byType(MediaTile));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tapped, ['beach.jpg', 'beach.jpg', 'beach.jpg']);
      expect(activated, isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('shows a filled heart on a favourite and reports a tap', (
      tester,
    ) async {
      MediaItem? hearted;

      await tester.pumpWidget(
        _wrap(
          _grid(
            [_item('beach.jpg')],
            isFavourite: (_) => true,
            onToggleFavourite: (item) => hearted = item,
          ),
        ),
      );

      expect(find.byIcon(Icons.favorite), findsOneWidget);

      // The tile listens for a double tap too, so the heart's own tap is only
      // settled once the gesture arena has given up waiting for a second one.

      await tester.tap(find.byIcon(Icons.favorite));
      await tester.pump(const Duration(milliseconds: 400));
      expect(hearted?.name, 'beach.jpg');
    });

    testWidgets('keeps the heart off a tile that has none', (tester) async {
      await tester.pumpWidget(_wrap(_grid([_item('beach.jpg')])));

      // The heart appears on hover, when the tile is selected, or when it is
      // already a favourite, so a plain unselected tile stays clean.

      expect(find.byIcon(Icons.favorite), findsNothing);
      expect(find.byIcon(Icons.favorite_border), findsNothing);
    });

    testWidgets('badges a video so it is told apart from a photo', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(_grid([_item('holiday.mp4'), _item('beach.jpg')])),
      );

      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    });
  });

  group('MediaList', () {
    testWidgets('shows the size and date beside the name', (tester) async {
      await tester.pumpWidget(
        _wrap(
          MediaList(
            items: [_item('beach.jpg', size: 204800)],
            isSelected: (_) => false,
            isFavourite: (_) => false,
            onTap: (_) {},
            onActivate: (_) {},
            onToggleFavourite: (_) {},
          ),
        ),
      );

      expect(find.text('beach.jpg'), findsOneWidget);
      expect(find.text('200 KB'), findsOneWidget);
      expect(find.text('2026-09-22 14:05'), findsOneWidget);
      expect(find.text('JPG file'), findsOneWidget);
    });

    testWidgets('offers a heart on every file', (tester) async {
      MediaItem? hearted;

      await tester.pumpWidget(
        _wrap(
          MediaList(
            items: [_item('holiday', isFolder: true), _item('beach.jpg')],
            isSelected: (_) => false,
            isFavourite: (_) => false,
            onTap: (_) {},
            onActivate: (_) {},
            onToggleFavourite: (item) => hearted = item,
          ),
        ),
      );

      // One heart, for the file; a folder cannot be favourited.

      expect(find.byIcon(Icons.favorite_border), findsOneWidget);

      await tester.tap(find.byIcon(Icons.favorite_border));
      await tester.pump();
      expect(hearted?.name, 'beach.jpg');
    });
  });

  group('MediaToolbar', () {
    Widget toolbar({
      required LibrarySection section,
      int selectionCount = 0,
      int fileCount = 0,
      bool allFavourite = false,
      List<String> albumNames = const [],
      int Function(String)? inAlbum,
      MediaActions? actions,
      bool canRemoveFromAlbum = false,
      bool hasShared = false,
      bool multiSelect = false,
      List<ShareRoute> shareRoutes = const [],
      int onDeviceCount = 0,
      int inPodCount = 0,
      int deviceTotal = 0,
      bool canKeepOnDevice = false,
    }) => _wrap(
      MediaToolbar(
        section: section,
        selectionCount: selectionCount,
        fileCount: fileCount,
        allFavourite: allFavourite,
        sortOption: MediaSortOption.nameAscending,
        actions: actions ?? _actions(),
        albumNames: albumNames,
        inAlbum: inAlbum,
        canRemoveFromAlbum: canRemoveFromAlbum,
        hasShared: hasShared,
        multiSelect: multiSelect,
        shareRoutes: shareRoutes,
        onDeviceCount: onDeviceCount,
        inPodCount: inPodCount,
        deviceTotal: deviceTotal,
        canKeepOnDevice: canKeepOnDevice,
      ),
    );

    // The names of the buttons in the row, in order, as a screen reader
    // hears them.

    List<String> rowLabels(WidgetTester tester) => tester
        .widgetList<Semantics>(
          find.descendant(
            of: find.byType(MediaToolbar),
            matching: find.byType(Semantics),
          ),
        )
        .map((each) => each.properties.label)
        .whereType<String>()
        .where((label) => label.isNotEmpty)
        .toList();

    Future<void> openMore(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
    }

    testWidgets('hides the selection actions when nothing is selected', (
      tester,
    ) async {
      await tester.pumpWidget(toolbar(section: LibrarySection.library));

      expect(rowLabels(tester), [
        'Add photos and videos',
        'Select several',
        'Sort',
        'View',
        'More',
      ]);

      await openMore(tester);
      expect(find.text('Refresh'), findsOneWidget);
      for (final label in ['Duplicate', 'Rename', 'Get Info']) {
        expect(find.text(label), findsNothing, reason: label);
      }
    });

    testWidgets('shows only what can be done to something shared', (
      tester,
    ) async {
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 1,
          fileCount: 1,
          hasShared: true,
        ),
      );

      // Looking at it, giving it a heart and putting it in an album are all
      // still the user's to do, and so is deleting it, which declines the
      // share; changing it is for its owner alone.

      expect(rowLabels(tester), [
        'Add photos and videos',
        'Add to Favourites',
        'Add to album',
        'Preview',
        'Download',
        'Delete',
        'Select several',
        'Sort',
        'View',
        'More',
      ]);

      await openMore(tester);
      expect(find.text('Get Info'), findsOneWidget);
      expect(find.text('Duplicate'), findsNothing);
      expect(find.text('Rename'), findsNothing);
    });

    testWidgets('offers Share beside Pod Share for a file', (tester) async {
      final routes = <ShareRoute>[];
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.favourites,
          selectionCount: 1,
          fileCount: 1,
          shareRoutes: const [ShareRoute.sheet],
          actions: _actions(onShareCopy: (route, _) => routes.add(route)),
        ),
      );

      final labels = rowLabels(tester);
      for (final label in [
        'Identify People',
        'Tag Photos',
        'Pod Share',
        'Share',
        'Delete',
        'Add to Favourites',
      ]) {
        expect(labels, contains(label));
      }
      expect(labels.indexOf('Share'), labels.indexOf('Pod Share') + 1);

      await tester.tap(find.byIcon(Icons.adaptive.share));
      await tester.pump();
      expect(routes, [ShareRoute.sheet]);
    });

    testWidgets('a Share menu item passes on where the button is', (
      tester,
    ) async {
      final chosen = <(ShareRoute, Rect?)>[];
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 1,
          fileCount: 1,
          shareRoutes: const [ShareRoute.sheet, ShareRoute.copy],
          actions: _actions(
            onShareCopy: (route, origin) => chosen.add((route, origin)),
          ),
        ),
      );

      // The menu closes before the item's handler runs, so the place the
      // share sheet hangs from must come from the toolbar icon, which is
      // still there, and not from the menu item, which is not.

      await tester.tap(find.byIcon(Icons.adaptive.share));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share...'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(chosen, hasLength(1));
      expect(chosen.single.$1, ShareRoute.sheet);
      expect(chosen.single.$2, isNotNull);
    });

    testWidgets('offers no Share where nothing can be shared as a copy', (
      tester,
    ) async {
      await tester.pumpWidget(
        toolbar(section: LibrarySection.library, selectionCount: 1),
      );
      expect(rowLabels(tester), isNot(contains('Share')));
    });

    testWidgets('a folder alone can be changed but not previewed', (
      tester,
    ) async {
      await tester.pumpWidget(
        toolbar(section: LibrarySection.library, selectionCount: 1),
      );

      expect(rowLabels(tester), [
        'Add photos and videos',
        'Pod Share',
        'Delete',
        'Select several',
        'Sort',
        'View',
        'More',
      ]);

      await openMore(tester);
      expect(find.text('Rename'), findsOneWidget);
      expect(find.text('Duplicate'), findsNothing);
      expect(find.text('Get Info'), findsNothing);
    });

    testWidgets('Delete acts once something is selected', (tester) async {
      var deleted = false;

      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 2,
          fileCount: 2,
          actions: _actions(onDelete: () => deleted = true),
        ),
      );

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pump();
      expect(deleted, isTrue);
    });

    testWidgets('the More menu holds the occasional actions', (tester) async {
      final done = <String>[];

      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.favourites,
          selectionCount: 1,
          fileCount: 1,
          actions: _actions(
            onDuplicate: () => done.add('Duplicate'),
            onRename: () => done.add('Rename'),
            onGetInfo: () => done.add('Get Info'),
            onRefresh: () => done.add('Refresh'),
          ),
        ),
      );

      for (final label in ['Duplicate', 'Rename', 'Get Info', 'Refresh']) {
        expect(find.bySemanticsLabel(label), findsNothing, reason: label);

        await openMore(tester);
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      expect(done, ['Duplicate', 'Rename', 'Get Info', 'Refresh']);
    });

    testWidgets('offers to move what is on this device into the Pod', (
      tester,
    ) async {
      var moved = 0;
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 2,
          fileCount: 2,
          onDeviceCount: 1,
          inPodCount: 1,
          actions: _actions(onMoveToPod: () => moved++),
        ),
      );

      await openMore(tester);
      expect(find.text('Move to Pod'), findsOneWidget);

      // Without a folder on this device to keep them in, nothing in the Pod
      // can be moved out of it.

      expect(find.text('Move to this device'), findsNothing);
      await tester.tap(find.text('Move to Pod'));
      await tester.pumpAndSettle();
      expect(moved, 1);
    });

    testWidgets('offers to move everything on this device with nothing '
        'selected', (tester) async {
      await tester.pumpWidget(
        toolbar(section: LibrarySection.library, deviceTotal: 3),
      );

      await openMore(tester);
      expect(find.text('Move all to Pod'), findsOneWidget);
    });

    testWidgets('offers to move what is in the Pod to this device', (
      tester,
    ) async {
      var moved = 0;
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 1,
          fileCount: 1,
          inPodCount: 1,
          canKeepOnDevice: true,
          actions: _actions(onMoveToDevice: () => moved++),
        ),
      );

      await openMore(tester);
      expect(find.text('Move to Pod'), findsNothing);
      await tester.tap(find.text('Move to this device'));
      await tester.pumpAndSettle();
      expect(moved, 1);
    });

    testWidgets('the heart offers to remove when everything is a favourite', (
      tester,
    ) async {
      var toggled = false;

      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 1,
          fileCount: 1,
          allFavourite: true,
          actions: _actions(onToggleFavourite: () => toggled = true),
        ),
      );

      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(find.byIcon(Icons.favorite_border), findsNothing);

      await tester.tap(find.byIcon(Icons.favorite));
      await tester.pump();
      expect(toggled, isTrue);
    });

    testWidgets('offers Add in the Library only', (tester) async {
      await tester.pumpWidget(toolbar(section: LibrarySection.library));
      expect(find.byIcon(Icons.add), findsOneWidget);

      await tester.pumpWidget(toolbar(section: LibrarySection.favourites));
      expect(find.byIcon(Icons.add), findsNothing);
    });

    testWidgets('draws every icon at the same size', (tester) async {
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.albums,
          selectionCount: 1,
          fileCount: 1,
          canRemoveFromAlbum: true,
        ),
      );

      final buttons = tester.widgetList<IconButton>(find.byType(IconButton));
      expect(buttons, isNotEmpty);
      for (final button in buttons) {
        expect(button.iconSize, toolbarIconSize);
      }

      final sizes = tester
          .widgetList(find.byType(IconButton))
          .map((widget) => tester.getSize(find.byWidget(widget)))
          .toSet();
      expect(sizes, hasLength(1));
    });

    testWidgets('Add to album lists Favourites, every album and a new one', (
      tester,
    ) async {
      String? chosen;
      var created = false;

      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 1,
          fileCount: 1,
          albumNames: const ['Holiday', 'Wedding'],
          actions: _actions(
            onAddToAlbum: (album) => chosen = album,
            onCreateAlbum: () => created = true,
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.drive_file_move_outline));
      await tester.pumpAndSettle();

      expect(find.text('Favourites'), findsOneWidget);
      expect(find.text('Holiday'), findsOneWidget);
      expect(find.text('Wedding'), findsOneWidget);
      expect(find.text('Create new album...'), findsOneWidget);

      await tester.tap(find.text('Wedding'));
      await tester.pumpAndSettle();
      expect(chosen, 'Wedding');

      await tester.tap(find.byIcon(Icons.drive_file_move_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create new album...'));
      await tester.pumpAndSettle();
      expect(created, isTrue);
    });

    testWidgets('Add to album ticks the albums the selection is in, and '
        'takes it out of a ticked one', (tester) async {
      String? added;
      String? takenOut;

      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 2,
          fileCount: 2,
          albumNames: const ['Holiday', 'Wedding'],
          inAlbum: (album) => switch (album) {
            'Holiday' => 2,
            'Wedding' => 1,
            _ => 0,
          },
          actions: _actions(
            onAddToAlbum: (album) => added = album,
            onTakeOutOfAlbum: (album) => takenOut = album,
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.drive_file_move_outline));
      await tester.pumpAndSettle();

      Finder boxOf(String album, IconData icon) => find.descendant(
        of: find.widgetWithText(MenuItemButton, album),
        matching: find.byIcon(icon),
      );
      expect(boxOf('Holiday', Icons.check_box), findsOneWidget);
      expect(
        boxOf('Wedding', Icons.indeterminate_check_box_outlined),
        findsOneWidget,
      );
      expect(
        boxOf('Favourites', Icons.check_box_outline_blank),
        findsOneWidget,
      );

      await tester.tap(find.text('Holiday'));
      await tester.pumpAndSettle();
      expect(takenOut, 'Holiday');
      expect(added, isNull);

      await tester.tap(find.byIcon(Icons.drive_file_move_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wedding'));
      await tester.pumpAndSettle();
      expect(added, 'Wedding');
    });

    testWidgets('offers only what suits several items together', (
      tester,
    ) async {
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 3,
          fileCount: 3,
          multiSelect: true,
        ),
      );

      expect(rowLabels(tester), [
        'Add photos and videos',
        'Add to Favourites',
        'Add to album',
        'Download',
        'Identify People',
        'Tag Photos',
        'Pod Share',
        'Delete',
        'Stop selecting several',
        'Done',
        'Sort',
        'View',
        'More',
      ]);

      await openMore(tester);
      expect(find.text('Duplicate'), findsOneWidget);
      expect(find.text('Name Places'), findsOneWidget);
      expect(find.text('Rename'), findsNothing);
      expect(find.text('Get Info'), findsNothing);
    });

    testWidgets('Done and Select several both stop selecting several', (
      tester,
    ) async {
      var toggled = 0;
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 2,
          fileCount: 2,
          multiSelect: true,
          actions: MediaActions(
            onAddFiles: () {},
            onDelete: () {},
            onDuplicate: () {},
            onRename: () {},
            onShare: () {},
            onShareCopy: (_, _) {},
            onView: () {},
            onPreview: () {},
            onSlideshow: () {},
            onGetInfo: () {},
            onDownload: () {},
            onExport: () {},
            onImport: () {},
            onMoveToPod: () {},
            onMoveToDevice: () {},
            onIdentifyPeople: () {},
            onTagPhotos: () {},
            onNamePlaces: () {},
            onToggleFavourite: () {},
            onAddToAlbum: (_) {},
            onTakeOutOfAlbum: (_) {},
            onCreateAlbum: () {},
            onRemoveFromAlbum: () {},
            onRefresh: () {},
            onSort: (_) {},
            onToggleMultiSelect: () => toggled++,
          ),
        ),
      );

      await tester.tap(find.text('Done'));
      await tester.tap(find.byIcon(Icons.library_add_check));
      expect(toggled, 2);
    });

    testWidgets('offers no Select several with a mouse', (tester) async {
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 2,
          fileCount: 2,
        ),
      );

      expect(rowLabels(tester), isNot(contains('Select several')));
      expect(rowLabels(tester), isNot(contains('Done')));
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('will not share files and folders together', (tester) async {
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 2,
          fileCount: 1,
          multiSelect: true,
        ),
      );

      expect(rowLabels(tester), isNot(contains('Pod Share')));
      expect(rowLabels(tester), contains('Delete'));
    });

    testWidgets('keeps to the agreed order, Create new album first', (
      tester,
    ) async {
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.albums,
          selectionCount: 1,
          fileCount: 1,
          canRemoveFromAlbum: true,
        ),
      );

      expect(rowLabels(tester), [
        'Create new album',
        'Add to Favourites',
        'Add to album',
        'Preview',
        'Download',
        'Identify People',
        'Tag Photos',
        'Pod Share',
        'Delete',
        'Remove from album',
        'Select several',
        'Sort',
        'View',
        'More',
      ]);
    });

    testWidgets('every button carries a Markdown tooltip', (tester) async {
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.albums,
          selectionCount: 1,
          fileCount: 1,
          canRemoveFromAlbum: true,
        ),
      );

      for (final element in find.byType(IconButton).evaluate()) {
        expect(
          find.ancestor(
            of: find.byWidget(element.widget),
            matching: find.byType(MarkdownTooltip),
          ),
          findsWidgets,
        );
      }
    });

    testWidgets('offers Create new album in the Albums section only', (
      tester,
    ) async {
      await tester.pumpWidget(toolbar(section: LibrarySection.library));
      expect(find.bySemanticsLabel('Create new album'), findsNothing);

      await tester.pumpWidget(toolbar(section: LibrarySection.albums));
      expect(find.bySemanticsLabel('Create new album'), findsOneWidget);
    });

    testWidgets('offers Remove from album only when it can be done', (
      tester,
    ) async {
      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.library,
          selectionCount: 1,
          fileCount: 1,
          canRemoveFromAlbum: true,
        ),
      );
      expect(find.byIcon(Icons.remove_circle_outline), findsNothing);

      await tester.pumpWidget(
        toolbar(section: LibrarySection.albums, selectionCount: 1),
      );
      expect(find.byIcon(Icons.remove_circle_outline), findsNothing);

      await tester.pumpWidget(
        toolbar(
          section: LibrarySection.albums,
          selectionCount: 1,
          fileCount: 1,
          canRemoveFromAlbum: true,
        ),
      );
      expect(find.byIcon(Icons.remove_circle_outline), findsOneWidget);
    });
  });

  group('AlbumList', () {
    Widget albumList({
      required List<AlbumEntry> albums,
      void Function(String)? onShare,
      void Function(String)? onRename,
      void Function(String)? onDelete,
      void Function(String)? onDecline,
    }) => _wrap(
      AlbumList(
        albums: albums,
        tileExtent: 100,
        isSelected: (_, _) => false,
        isFavourite: (_) => false,
        onTap: (_, _) {},
        onActivate: (_, _) {},
        onToggleFavourite: (_) {},
        onShare: onShare ?? (_) {},
        onRemoveFromAlbum: (_, _) {},
        onRename: onRename ?? (_) {},
        onDelete: onDelete ?? (_) {},
        onDecline: onDecline ?? (_) {},
      ),
    );

    testWidgets('marks an album shared with the user, which can only be '
        'declined', (tester) async {
      String? declined;
      String? deleted;

      await tester.pumpWidget(
        albumList(
          onDelete: (album) => deleted = album,
          onDecline: (album) => declined = album,
          albums: const [
            AlbumEntry(
              id: 'https://pod.example/alice/photopod/data/albums/Holiday.json',
              name: 'Holiday',
              items: [],
              sharedBy: 'https://pod.example/alice/profile/card#me',
            ),
          ],
        ),
      );

      expect(find.byIcon(Icons.people), findsOneWidget);
      expect(find.text('0 items · shared by alice'), findsOneWidget);
      expect(find.byIcon(podShareIcon), findsNothing);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pump();
      expect(
        declined,
        'https://pod.example/alice/photopod/data/albums/Holiday.json',
      );
      expect(deleted, isNull);
    });

    testWidgets('marks an album the user has shared', (tester) async {
      await tester.pumpWidget(
        albumList(
          albums: const [
            AlbumEntry(name: 'Holiday', items: [], isSharedOut: true),
          ],
        ),
      );

      expect(find.byIcon(Icons.people), findsOneWidget);
      expect(find.text('0 items · shared'), findsOneWidget);
      expect(find.byIcon(podShareIcon), findsOneWidget);
    });

    testWidgets('gives Favourites no edit or delete button', (tester) async {
      await tester.pumpWidget(
        albumList(
          albums: [
            const AlbumEntry(name: 'Favourites', items: [], isSystem: true),
            AlbumEntry(name: 'Holiday', items: [_item('beach.jpg')]),
          ],
        ),
      );

      expect(find.text('Favourites'), findsOneWidget);
      expect(find.text('Holiday'), findsOneWidget);
      expect(find.text('1 item'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    });

    testWidgets('offers every album, Favourites included, a share button', (
      tester,
    ) async {
      final shared = <String>[];

      await tester.pumpWidget(
        albumList(
          albums: const [
            AlbumEntry(name: 'Favourites', items: [], isSystem: true),
            AlbumEntry(name: 'Holiday', items: []),
          ],
          onShare: shared.add,
        ),
      );

      final buttons = find.byIcon(podShareIcon);
      expect(buttons, findsNWidgets(2));
      await tester.tap(buttons.first);
      await tester.tap(buttons.last);
      await tester.pump();
      expect(shared, ['Favourites', 'Holiday']);
    });

    testWidgets('reports rename and delete for the right album', (
      tester,
    ) async {
      String? renamed;
      String? deleted;

      await tester.pumpWidget(
        albumList(
          albums: const [AlbumEntry(name: 'Holiday', items: [])],
          onRename: (album) => renamed = album,
          onDelete: (album) => deleted = album,
        ),
      );

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pump();
      expect(renamed, 'Holiday');
      expect(deleted, 'Holiday');
    });

    testWidgets('opens into rows of tiles that fill the width, as the '
        'Library does, and closes again', (tester) async {
      await tester.pumpWidget(
        albumList(
          albums: [
            AlbumEntry(
              name: 'Holiday',
              items: [for (var i = 0; i < 10; i++) _item('$i.mp4')],
            ),
          ],
        ),
      );

      expect(find.byType(MediaTile), findsNothing);

      await tester.tap(find.text('Holiday'));
      await tester.pumpAndSettle();

      // Too many for one row of 100 pixel tiles, so they wrap onto a second
      // row rather than running off to the side.

      final tiles = find.byType(MediaTile);
      expect(tiles, findsNWidgets(10));
      final first = tester.getTopLeft(tiles.first);
      final last = tester.getTopLeft(tiles.last);
      expect(last.dy, greaterThan(first.dy));
      expect(last.dx, lessThan(tester.getTopLeft(tiles.at(5)).dx));

      await tester.tap(find.text('Holiday'));
      await tester.pumpAndSettle();
      expect(find.byType(MediaTile), findsNothing);
    });
  });

  group('PaginationBar', () {
    testWidgets('hides the page controls for a single page', (tester) async {
      await tester.pumpWidget(
        _wrap(
          PaginationBar(
            page: 0,
            pageCount: 1,
            total: 3,
            shown: 3,
            selected: 0,
            onPage: (_) {},
          ),
        ),
      );

      expect(find.text('3 of 3 shown'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsNothing);
    });

    testWidgets('steps forward a page and reports the selection', (
      tester,
    ) async {
      int? requested;

      await tester.pumpWidget(
        _wrap(
          PaginationBar(
            page: 0,
            pageCount: 3,
            total: 60,
            shown: 20,
            selected: 4,
            onPage: (page) => requested = page,
          ),
        ),
      );

      expect(find.text('20 of 60 shown  ·  4 selected'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();
      expect(requested, 1);
    });
  });

  group('MediaTile selection', () {
    Widget tile({required bool selected, bool showCheck = false}) => _wrap(
      SizedBox(
        width: 140,
        height: 140,
        child: MediaTile(
          item: _item('beach.jpg'),
          selected: selected,
          showCheck: showCheck,
          favourite: false,
          onTap: () {},
          onActivate: () {},
          onToggleFavourite: () {},
        ),
      ),
    );

    testWidgets('outlines a single selection without a tick', (tester) async {
      await tester.pumpWidget(tile(selected: true));
      expect(find.byIcon(Icons.check), findsNothing);
    });

    testWidgets('ticks a selection while selecting several', (tester) async {
      await tester.pumpWidget(tile(selected: true, showCheck: true));
      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets('marks an item the user has shared', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 140,
            height: 140,
            child: MediaTile(
              item: _item('beach.jpg'),
              selected: false,
              sharedOut: true,
              favourite: false,
              onTap: () {},
              onActivate: () {},
              onToggleFavourite: () {},
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.people), findsOneWidget);
      expect(find.bySemanticsLabel('Shared by you'), findsOneWidget);
    });
  });

  group('MediaTile info button', () {
    Widget tile({required bool selected, VoidCallback? onInfo}) => _wrap(
      SizedBox(
        width: 140,
        height: 140,
        child: MediaTile(
          item: _item('beach.jpg'),
          selected: selected,
          favourite: false,
          onTap: () {},
          onActivate: () {},
          onToggleFavourite: () {},
          onInfo: onInfo,
        ),
      ),
    );

    testWidgets('appears beside the heart on a selected tile', (tester) async {
      await tester.pumpWidget(tile(selected: true, onInfo: () {}));
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    });

    testWidgets('appears on hover', (tester) async {
      await tester.pumpWidget(tile(selected: false, onInfo: () {}));
      expect(find.byIcon(Icons.info_outline), findsNothing);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byType(MediaTile)));
      await tester.pump();
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
    });

    testWidgets('opens Get Info when tapped', (tester) async {
      var opened = 0;
      await tester.pumpWidget(tile(selected: true, onInfo: () => opened++));

      // As for the heart, the tap settles once the tile stops waiting for a
      // second one.

      await tester.tap(find.byIcon(Icons.info_outline));
      await tester.pump(const Duration(milliseconds: 400));
      expect(opened, 1);
    });

    testWidgets('is absent when nothing would open', (tester) async {
      await tester.pumpWidget(tile(selected: true));
      expect(find.byIcon(Icons.info_outline), findsNothing);
    });
  });

  group('TileRow', () {
    Widget row({
      Set<String> selected = const {},
      bool showTicks = false,
      void Function(MediaItem, List<MediaItem>)? onTap,
      void Function(MediaItem, List<MediaItem>)? onActivate,
    }) => _wrap(
      TileRow(
        items: [_item('a.jpg'), _item('b.jpg')],
        tileExtent: 120,
        selection: TileSelection(
          isSelected: (item) => selected.contains(item.name),
          isFavourite: (_) => false,
          isSharedOut: (_) => false,
          showTicks: showTicks,
          onTap: onTap ?? (_, _) {},
          onActivate: onActivate ?? (_, _) {},
          onToggleFavourite: (_) {},
          onInfo: (_) {},
        ),
      ),
    );

    testWidgets('selects with a click and previews with a double click, '
        'as the Library does', (tester) async {
      final tapped = <String>[];
      final activated = <String>[];
      await tester.pumpWidget(
        row(
          onTap: (item, row) => tapped.add('${item.name} of ${row.length}'),
          onActivate: (item, row) =>
              activated.add('${item.name} of ${row.length}'),
        ),
      );

      await tester.tap(find.byType(MediaTile).last);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tapped, ['b.jpg of 2']);
      expect(activated, isEmpty);

      await tester.tap(find.byType(MediaTile).first);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byType(MediaTile).first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(activated, ['a.jpg of 2']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('hands a tap straight on, on a phone', (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(row(onTap: (item, _) => tapped.add(item.name)));

      await tester.tap(find.byType(MediaTile).first);
      await tester.pump();
      expect(tapped, ['a.jpg']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('ticks the selected tiles only while asked to', (tester) async {
      await tester.pumpWidget(row(selected: {'a.jpg'}));
      expect(find.byIcon(Icons.check), findsNothing);

      await tester.pumpWidget(row(selected: {'a.jpg'}, showTicks: true));
      expect(find.byIcon(Icons.check), findsOneWidget);
    });
  });
}
