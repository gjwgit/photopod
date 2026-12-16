/// When a photo was taken: shown, and set by the user.
///
// Time-stamp: <Tuesday 2026-12-08 06:56:56 +1100 Graham Williams>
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

import 'package:gap/gap.dart';
import 'package:markdown_tooltip/markdown_tooltip.dart';
import 'package:material_ui/material_ui.dart';

import 'package:photopod/utils/formatting.dart';

/// Asks the user for a date and time, starting from [initial]; null when
/// they cancel.

typedef DateTimePick =
    Future<DateTime?> Function(BuildContext context, DateTime initial);

/// When a photo was taken, where that date came from, and a button to set
/// it.
///
/// The date is what places the photo in the timeline. It comes from the
/// camera where the photo records one; failing that it is when the file was
/// last changed before it was added, which may be long after, so the user is
/// told so and can set the real date. A date the user set that differs from
/// the camera's can be put back to the camera's.

class DateEditor extends StatefulWidget {
  const DateEditor({
    super.key,
    required this.taken,
    required this.onChanged,
    this.cameraTaken,
    this.fileModified,
    this.pick = pickDateTime,
  });

  /// The date the photo is filed under now, if it has one.

  final DateTime? taken;

  /// The date the camera recorded in the photo, if it did.

  final DateTime? cameraTaken;

  /// When the file was last changed, which is the date used when the photo
  /// carries none of its own.

  final DateTime? fileModified;

  /// Called with the date chosen.

  final ValueChanged<DateTime> onChanged;

  final DateTimePick pick;

  @override
  State<DateEditor> createState() => _DateEditorState();
}

class _DateEditorState extends State<DateEditor> {
  bool _picking = false;

  Future<void> _set() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final initial = widget.taken ?? widget.cameraTaken ?? widget.fileModified;
      final chosen = await widget.pick(
        context,
        (initial ?? DateTime.now()).toLocal(),
      );
      if (chosen != null && mounted) widget.onChanged(chosen);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final taken = widget.taken;
    final camera = widget.cameraTaken;
    final small = Theme.of(context).textTheme.bodySmall;

    final String origin;
    if (taken == null) {
      origin =
          'No date is known for this photo, so it is not in the timeline. '
          'Set the date it was taken.';
    } else if (camera != null && sameMinute(taken, camera)) {
      origin = 'As the camera recorded it.';
    } else if (camera == null &&
        widget.fileModified != null &&
        sameMinute(taken, widget.fileModified!)) {
      origin =
          'The photo carries no date of its own, so this is when its file '
          'was last changed. Set the date it was taken if you know it.';
    } else if (camera != null) {
      origin = 'As you set it. The camera recorded ${formatDateTime(camera)}.';
    } else {
      origin = 'As you set it.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Icon(Icons.event_outlined, size: 20),
            const Gap(8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(taken == null ? 'No date' : formatDateTime(taken)),
                  Text(origin, style: small),
                ],
              ),
            ),
            MarkdownTooltip(
              message: '''

              **Set the date**

              Choose the day and time this photo was taken. It moves to that
              day in the timeline, and the date goes with the photo to anyone
              it is shared with. The photo file itself is not changed.

              ''',
              child: IconButton(
                icon: const Icon(Icons.edit_calendar_outlined, size: 20),
                onPressed: _picking ? null : _set,
              ),
            ),
          ],
        ),
        if (taken != null && camera != null && !sameMinute(taken, camera))
          Align(
            alignment: Alignment.centerLeft,
            child: MarkdownTooltip(
              message:
                  '''

              **Use the camera's date**

              Put the date back to ${formatDateTime(camera)}, as the camera
              recorded it when the photo was taken.

              ''',
              child: TextButton.icon(
                icon: const Icon(Icons.restore, size: 18),
                label: const Text("Use the camera's date"),
                onPressed: () => widget.onChanged(camera),
              ),
            ),
          ),
      ],
    );
  }
}

/// Whether [a] and [b] are the same to the minute, which is as finely as the
/// date is shown.

bool sameMinute(DateTime a, DateTime b) {
  DateTime minute(DateTime when) {
    final local = when.toLocal();
    return DateTime(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
    );
  }

  return minute(a) == minute(b);
}

/// Ask for a day, then the time of day, starting from [initial]. Cancelling
/// the time keeps the time [initial] had.

Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) async {
  final first = DateTime(1826);
  final last = DateTime.now().add(const Duration(days: 1));
  final day = await showDatePicker(
    context: context,
    initialDate: initial.isBefore(first)
        ? first
        : initial.isAfter(last)
        ? last
        : initial,
    firstDate: first,
    lastDate: last,
    helpText: 'Date taken',
  );
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
    helpText: 'Time taken',
  );
  final at = time ?? TimeOfDay.fromDateTime(initial);
  return DateTime(day.year, day.month, day.day, at.hour, at.minute);
}
