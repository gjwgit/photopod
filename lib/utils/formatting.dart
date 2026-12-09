/// Format sizes and dates for display.
///
// Time-stamp: <Monday 2026-11-09 16:41:37 +1100 Graham Williams>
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

/// A short, human readable rendering of [bytes], such as `2.4 MB`.

String formatBytes(int? bytes) {
  if (bytes == null) return '';
  if (bytes < 1024) return '$bytes B';

  const units = ['KB', 'MB', 'GB', 'TB'];
  var value = bytes / 1024;
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final digits = value >= 100 ? 0 : 1;
  return '${value.toStringAsFixed(digits)} ${units[unit]}';
}

/// A sortable, unambiguous rendering of [when] in local time, such as
/// `2026-09-22 14:05`. Returns an em dash when the server did not report a
/// time for the resource.

String formatDateTime(DateTime? when) {
  if (when == null) return '—';
  final local = when.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-'
      '${_two(local.month)}-${_two(local.day)} '
      '${_two(local.hour)}:${_two(local.minute)}';
}

String _two(int value) => value.toString().padLeft(2, '0');

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// The heading over one day of photos, such as `Sat, 5 April`. The year is
/// added, as in `Sat, 5 April 2025`, for any day outside the year [now] falls
/// in, which defaults to today.

String formatDayHeading(DateTime day, {DateTime? now}) {
  final heading =
      '${_weekdays[day.weekday - 1]}, ${day.day} ${_months[day.month - 1]}';
  return day.year == (now ?? DateTime.now()).year
      ? heading
      : '$heading ${day.year}';
}

/// A month and its year, such as `April 2025`.

String formatMonthYear(DateTime when) =>
    '${_months[when.month - 1]} ${when.year}';

/// [count] with its thousands separated by commas, such as `12,345`.

String formatCount(int count) => count.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => ',',
);
