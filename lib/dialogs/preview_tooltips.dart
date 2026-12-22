/// What the preview's buttons do, and the Markdown tooltips they wear.
///
// Time-stamp: <Tuesday 2026-12-22 10:00:00 +1100 Graham Williams>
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

part of 'preview_dialog.dart';

/// What the header offers besides Favourite, Share, Delete and Close. On a
/// narrow screen these go into a menu.

enum _HeaderAction {
  identify(Icons.face_outlined, 'Identify People', '''

  **Identify People**

  Have the analyser you choose find the faces in this photo. Only this photo
  is sent, without where it was taken, and the analyser keeps no copy.

  '''),
  tag(Icons.sell_outlined, 'Tag Photo', '''

  **Tag Photo**

  Have the analyser you choose say what this photo shows, such as Beach, Dog
  or Receipt. Only this photo is sent, without where it was taken, and the
  analyser keeps no copy.

  '''),
  podShare(podShareIcon, 'Pod Share', '''

  **Pod Share**

  Give other Solid users access to this photo or video, straight from your
  Pod.

  '''),
  download(Icons.download_outlined, 'Download', '''

  **Download**

  Save the original photo or video to this device.

  '''),
  info(Icons.info_outline, 'Get Info', '''

  **Get Info**

  See and change what is known about this photo or video: when and where it
  was taken, its title, the people in it and its tags.

  ''');

  const _HeaderAction(this.icon, this.label, this.tooltip);

  final IconData icon;
  final String label;
  final String tooltip;
}

/// The Markdown tooltips of the preview's buttons that the full screen
/// preview shares with the header.

const _closeTooltip = '''

**Close**

Close the preview.

''';

const _moreTooltip = '''

**More**

Further actions for this photo or video.

''';

const _deleteTooltip = '''

**Delete**

Delete this photo or video from your Pod.

''';

const _declineTooltip = '''

**Decline this shared item**

Stop seeing this item someone shared with you. Their copy is not touched.

''';
