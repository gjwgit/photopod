/// Set an mpv property on a media_kit player, on the native backend.
///
// Time-stamp: <Friday 2026-11-06 01:01:57 +1100 Tony Chen>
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

import 'package:media_kit/media_kit.dart';

/// Set the mpv property [name] to [value] on [player].

Future<void> setMpvProperty(Player player, String name, String value) =>
    (player.platform as NativePlayer).setProperty(name, value);
