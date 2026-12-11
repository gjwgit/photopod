/// Read and write media held in a Solid Pod.
///
// Time-stamp: <Thursday 2026-12-10 05:24:58 +1100 Graham Williams>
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
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;

import 'package:http/http.dart' as http;
import 'package:solidpod/solidpod.dart';

import 'package:photopod/constants/media.dart';
import 'package:photopod/models/albums.dart' show albumsFolderName;
import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/container_listing.dart';
import 'package:photopod/services/device_store.dart';
import 'package:photopod/services/media_catalog.dart';
import 'package:photopod/services/media_envelope.dart';
import 'package:photopod/services/media_integrity.dart';
import 'package:photopod/services/media_names.dart';
import 'package:photopod/services/media_store.dart';
import 'package:photopod/services/pod_write.dart';
import 'package:photopod/services/shared_names.dart';
import 'package:photopod/services/temp_file_stub.dart'
    if (dart.library.io) 'package:photopod/services/temp_file_io.dart';

/// Raised when the Solid server refuses or fails a request. The message is
/// written for the user, since it is what the error dialogues display.

class PodMediaException implements Exception {
  /// What went wrong, in terms the user can act on.

  final String message;

  const PodMediaException(this.message);

  @override
  String toString() => message;
}

/// How many photos and videos are downloaded whole at once.

const int originalsAtOnce = 2;

/// How many times a download of a photo or video that the server cuts short
/// is tried before giving up.

const int readAttempts = 3;

/// How long to wait before trying a download again; the wait grows with
/// each attempt.

const Duration retryPause = Duration(seconds: 2);

/// Reading and writing the photo and video files themselves.
///
/// Media is stored the way every Pod app in this family stores its data:
/// through solidpod's [writePod], which encrypts the content, wraps it in
/// Turtle and writes an accompanying `.acl`. Each file is stored under a
/// random name of its own, such as `3f9c…e1.jpg.enc.ttl`, and the name the
/// user gave it is kept inside the file, encrypted with the photo (see
/// [encodeMedia]), and in [MediaCatalog], which lets a folder be listed without
/// reading every file in it. Files added before that keep the name they were
/// stored under, `beach.jpg.enc.ttl`, and PhotoPod shows it without the
/// suffix.
///
/// The alternative — writing the raw bytes under their own name — leaves the
/// files invisible to the shared file browsers, which list only `.ttl`
/// resources, and with no access control list to share through. Reading still
/// copes with a plain resource so that anything already in the album, or put
/// there by another tool, is not lost from view.
///
/// A new file is written with solidpod's `writeLargeFile`, which sends it in
/// encrypted chunks of a few megabytes to a hidden folder beside it,
/// `.3f9c…e1.jpg.enc.chunks/`, and keeps at `3f9c…e1.jpg.enc.ttl` only a
/// small Turtle file listing the chunks and holding their key. A whole photo
/// or video in a single request was too much for some servers, which reset
/// the connection part way through. A file written whole before then is
/// still read, renamed and shared as it was.

class PodMediaService {
  const PodMediaService._();

  /// The Pod-relative path of the folder PhotoPod browses, `photopod/data`.

  static Future<String> rootPath() async => getDataDirPath();

  /// The absolute URL of the container at Pod-relative [podPath].

  static Future<String> folderUrl(String podPath) async => getDirUrl(podPath);

  /// The folders and media files directly inside [podPath].
  ///
  /// When [kinds] is given, only files of those kinds are returned, which is
  /// what keeps the Videos section free of photos and keeps PhotoPod's own
  /// bookkeeping files, such as the list of favourites, out of the album
  /// altogether. Pass null to list every resource, as the recursive copy and
  /// move operations need to. Folders are always included, because a folder
  /// may hold either kind. Nothing from a subfolder is included; the user has
  /// to open it first.

  static Future<List<MediaItem>> listFolder(
    String podPath, {
    Set<MediaKind>? kinds,
  }) async {
    final url = await folderUrl(podPath);
    final body = await _get(url, 'listing the folder');
    await MediaCatalog.ensureLoaded();
    final entries = parseContainerListing(body);

    // The album files are PhotoPod's own bookkeeping, filed in a folder of
    // their own at the top of the album, and the store is listed shard by
    // shard by [MediaStore], so neither is ever shown as one of the user's
    // folders.

    final atRoot = podPath == await rootPath();

    final items = <MediaItem>[];
    for (final entry in entries) {
      final isFolder = entry.isContainer || entry.rawName.endsWith('/');
      final raw = isFolder
          ? entry.rawName.substring(0, entry.rawName.length - 1)
          : entry.rawName;
      if (raw.isEmpty || raw.startsWith('.')) continue;
      if (atRoot &&
          isFolder &&
          (raw == albumsFolderName || raw == storeFolderName)) {
        continue;
      }

      // A file or folder is shown under the name the user gave it. One added
      // before names were kept apart is shown under its stored name, less
      // the encryption suffix the user never sees. Either way, the extension
      // that decides which section a file belongs to is the one in that
      // name.

      final path = '$podPath/$raw';
      final storedName = decodeName(raw);
      final name =
          MediaCatalog.nameOf(path) ??
          (isFolder ? storedName : displayNameOf(storedName));
      if (!isFolder && kinds != null && !kinds.contains(kindOf(name))) {
        continue;
      }

      items.add(
        MediaItem(
          name: name,
          rawName: raw,
          path: path,
          url: '${_withSlash(url)}$raw${isFolder ? '/' : ''}',
          isFolder: isFolder,
          isEncrypted: !isFolder && storedName.endsWith(encryptedSuffix),
          modified: entry.modified,
          taken: isFolder ? null : MediaCatalog.takenOf(path),
          size: isFolder ? null : entry.size,
        ),
      );
    }
    return items;
  }

  /// The bytes of the photo or video [item] holds.

  static Future<Uint8List> readBytes(MediaItem item) async =>
      (await readMedia(item)).bytes;

  /// The bytes of the photo or video [item] holds, and the name stored
  /// inside the file with them, if any.
  ///
  /// An encrypted resource is read and decrypted through solidpod, which
  /// needs the security key to be available first; see [encodeMedia] for
  /// what it holds. A plain resource is fetched directly. A file shared from
  /// someone else's Pod is read by its URL, and solidpod decrypts it with the
  /// key its owner shared along with it.
  ///
  /// A photo or video can be many megabytes, and a server asked for several
  /// at once may close the connection part way through one. So no more than
  /// [originalsAtOnce] are downloaded at a time, and a download that is cut
  /// short is tried again, up to [readAttempts] times in all, with a pause
  /// between. A file that arrives whole but cannot be decoded is not asked
  /// for again: it would only arrive the same way.
  ///
  /// Whatever name is found is remembered: for a shared file in
  /// [SharedNames], which is how the user comes to see the name its owner
  /// gave it, and for one of the user's own that [MediaCatalog] has lost, in
  /// [MediaCatalog].

  ///
  /// A photo or video kept on this device is read straight from its file;
  /// see [DeviceStore].

  static Future<MediaContent> readMedia(MediaItem item) async {
    if (item.isOnDevice) {
      return (bytes: await DeviceStore.read(item.path), name: null);
    }
    await _acquire();
    try {
      final media = await _download(item);
      final name = media.name;
      if (name != null) _remember(item, name);
      return media;
    } finally {
      _release();
    }
  }

  static Future<MediaContent> _download(MediaItem item) async {
    for (var attempt = 1; ; attempt++) {
      try {
        if (!item.isEncrypted) {
          return (bytes: await _readRaw(item.url), name: null);
        }
        final content = item.isShared
            ? await readPod(item.url, pathType: PathType.absoluteUrl)
            : await readPod(item.path, pathType: PathType.relativeToPod);
        if (isChunkedMetadata(content)) {
          return decodeMediaBytes(await _readChunked(item));
        }
        return _decode(item, content);
      } on http.ClientException catch (e) {
        if (attempt >= readAttempts) {
          throw PodMediaException(
            'The server stopped sending "${item.name}" part way through, '
            '$readAttempts times. Please try again later.',
          );
        }
        debugPrint(
          'PhotoPod: reading ${item.url} was cut short ($e); '
          'trying again (attempt ${attempt + 1} of $readAttempts).',
        );
        await Future<void>.delayed(retryPause * attempt);
      }
    }
  }

  // The bytes of [item], stored in chunks by `writeLargeFile`. solidpod
  // finds the chunks from a path relative to the Pod of whoever owns the
  // file, so a shared file's URL is cut back to that.

  static Future<Uint8List> _readChunked(MediaItem item) async {
    final owner = item.sharedBy;
    var path = item.path;
    if (owner != null) {
      final root = await getDirUrl('', webId: owner);
      if (!item.url.startsWith(root)) {
        throw PodMediaException(
          '"${item.name}" is not in the Pod of whoever shared it.',
        );
      }
      path = item.url.substring(root.length);
    }
    return readLargeFileAsBytes(
      remoteFilePath: chunkedBasePath(path),
      ownerWebId: owner,
      isPodRelativePath: true,
    );
  }

  // What [content], read for [item], holds. A file the server kept only
  // part of is reported as incomplete, since reading it again cannot help.

  static MediaContent _decode(MediaItem item, String content) {
    try {
      return decodeMedia(content);
    } on FormatException catch (e) {
      if (isCutShort(content)) {
        debugPrint(
          'PhotoPod: ${item.url} is incomplete on the Pod: it stops after '
          '${content.length} characters.',
        );
        throw IncompleteMediaException(item.name);
      }
      debugPrint('PhotoPod: ${item.url} could not be decoded: ${e.message}');
      throw PodMediaException(
        'The contents of "${item.name}" are not in the format PhotoPod '
        'stores media in.',
      );
    }
  }

  // The downloads under way, and those waiting for one to finish.

  static int _active = 0;
  static final List<Completer<void>> _waiting = [];

  static Future<void> _acquire() async {
    if (_active < originalsAtOnce) {
      _active++;
      return;
    }
    final turn = Completer<void>();
    _waiting.add(turn);
    await turn.future;
  }

  // Hand the slot straight to the next download waiting, if there is one,
  // rather than freeing it for whoever asks first.

  static void _release() {
    if (_waiting.isEmpty) {
      _active--;
    } else {
      _waiting.removeAt(0).complete();
    }
  }

  static void _remember(MediaItem item, String name) {
    if (item.isShared) {
      SharedNames.instance.learn(item.url, name);
      return;
    }
    if (MediaCatalog.nameOf(item.path) == null) {
      unawaited(
        MediaCatalog.set(item.path, name).catchError(
          (Object e) => debugPrint('PhotoPod: could not restore a name: $e'),
        ),
      );
    }
  }

  /// Store [bytes] at Pod-relative [path], as found by [newStoredPath], with
  /// the name the user knows the file by, [name], inside it.
  ///
  /// The file is encrypted and given an access control list, so it shows up
  /// in the shared file browsers and can be shared with another WebID. Pass
  /// [overwrite] to replace a file that is already there, as a rename does:
  /// solidpod then encrypts with the key the file already has, so everyone it
  /// is shared with can still read it. The caller must have secured the
  /// security key first, with SolidUI's `getKeyFromUserIfRequired`.
  ///
  /// A write the connection or the server lets down is tried again, as
  /// [writePodRetrying] describes, and one that still fails removes what
  /// arrived of a new file. A server that loses the connection part way
  /// through may also keep what arrived and report success, so the end of
  /// the stored file is looked at afterwards. A file
  /// that stops short is written once more, and if it still stops short the
  /// write fails: a new file is removed, so no broken copy is left, while
  /// one being replaced is left as it is.

  ///
  /// Where this device can hand solidpod a file to read from, which a browser
  /// cannot, a file larger than [chunkedFrom] is stored in chunks; see
  /// [writeChunked]. A smaller one would make only a single chunk, which
  /// solidpod sends twice, the second time to seal its encryption, along
  /// with half a dozen requests to set up the folder of chunks, so it is
  /// sent once, whole, instead: about twice as quick for a typical phone
  /// photo, and no more at risk of a dropped connection. A file stored
  /// whole that is being replaced, as on a rename, is written whole again, so
  /// that it keeps its key and stays shared with everyone it was.

  /// The size above which a file is stored in chunks: solidpod's own chunk
  /// size, below which a file makes only one chunk.

  static const int chunkedFrom = 2 * 1024 * 1024;

  static Future<void> writeMedia({
    required String path,
    required Uint8List bytes,
    required String name,
    bool overwrite = false,
  }) async {
    if (TempFiles.isSupported &&
        path.endsWith('.ttl') &&
        bytes.length > chunkedFrom) {
      if (!overwrite) {
        return writeChunked(path: path, bytes: bytes, name: name);
      }
      if (await isChunked(path)) {
        await removeChunked(path);
        return writeChunked(path: path, bytes: bytes, name: name);
      }
    }

    final content = encodeMedia(name, bytes);
    final url = await getFileUrl(path);
    for (var attempt = 1; ; attempt++) {
      try {
        await writePodRetrying(
          path,
          content,
          overwrite: overwrite || attempt > 1,
        );
      } on Object catch (e) {
        if (!isTransientWriteError(e)) rethrow;

        // Every attempt was cut short or turned away. Whatever arrived of a
        // new file is removed, as for one stored incomplete below, and the
        // user is told in words they can act on rather than in solidpod's.

        debugPrint('PhotoPod: could not store $url: $e');
        if (!overwrite) await _removeIncomplete(url);
        throw PodMediaException(
          'The server did not accept "$name" after $writeAttempts attempts. '
          'This can happen when the connection drops part way through a '
          'large upload, as it may over a mobile network. Please try again, '
          'ideally over Wi-Fi.\n\nDetails: $e',
        );
      }
      if (await _storedWhole(url)) return;
      debugPrint('PhotoPod: $url was stored incomplete (attempt $attempt).');
      if (attempt >= 2) break;
    }
    if (!overwrite) await _removeIncomplete(url);
    throw PodMediaException(
      'The server kept only part of "$name", so it was not added. Please '
      'try again; if it keeps happening, the server may limit how large a '
      'file it will take.',
    );
  }

  /// Store [bytes] at Pod-relative [path], with [name] inside, through
  /// solidpod's `writeLargeFile`: encrypted, in chunks, each sent in a
  /// request of its own, with the list of chunks and their key at [path].
  ///
  /// Nothing may be at [path] yet. A write the connection or the server lets
  /// down is tried again from the start, as [retryWrite] describes, once
  /// whatever the failed attempt left is removed. One that still fails is
  /// removed in turn, so no broken copy is left in the album.
  ///
  /// The chunks are given no access control lists of their own, and nor is
  /// the file at [path], so all of them follow the folder they are in until
  /// the file is shared. Sharing then gives the file a list, and the folder
  /// of chunks one that its chunks follow; see [chunkFolderOf].

  static Future<void> writeChunked({
    required String path,
    required Uint8List bytes,
    required String name,
  }) async {
    final url = await getFileUrl(path);
    try {
      await TempFiles.withFile(
        encodeMediaBytes(name, bytes),
        (local) => retryWrite(
          (attempt) => writeLargeFile(
            localFilePath: local,
            remoteFilePath: chunkedBasePath(path),
            isPodRelativePath: true,
            createAcl: false,
          ),
          beforeRetry: () async {
            await removeChunked(path);
            await KeyManager.removeIndividualKey(resourcePath: path);
          },
          what: path,
        ),
      );
    } on Object catch (e) {
      debugPrint('PhotoPod: could not store $url: $e');
      await removeChunked(path);
      if (!isTransientWriteError(e)) rethrow;
      throw PodMediaException(
        'The server did not accept "$name" after $writeAttempts attempts. '
        'This can happen when the connection drops part way through a '
        'large upload, as it may over a mobile network. Please try again, '
        'ideally over Wi-Fi.\n\nDetails: $e',
      );
    }
  }

  /// Whether the file at Pod-relative [path] is stored in chunks, which is
  /// to say whether its hidden folder of chunks is there.

  static Future<bool> isChunked(String path) async =>
      await chunkFolderOf(await getFileUrl(path)) != null;

  /// The URL of the hidden folder holding the chunks of the file at [url],
  /// or null when there is none, as for a file stored whole.

  static Future<String?> chunkFolderOf(String url) async {
    if (!url.endsWith('.ttl')) return null;
    final folder = chunkFolderUrl(url);
    return await folderExists(folder) ? folder : null;
  }

  /// Remove the file at Pod-relative [path] that is stored in chunks: the
  /// chunks, their folder, and the list of them at [path], along with
  /// anyone's access to them. What is not there is passed over, so this
  /// also tidies up after a write cut short at any point. Failures are
  /// logged rather than passed on.

  static Future<void> removeChunked(String path) async {
    try {
      await deleteLargeFile(
        remoteFilePath: chunkedBasePath(path),
        isPodRelativePath: true,
      );
    } on Object catch (e) {
      debugPrint('PhotoPod: could not delete the chunks of $path: $e');
    }

    // `deleteLargeFile` finds the chunks from the list at [path], so when the
    // list never arrived, or the delete stopped part way, the folder is
    // removed whole instead, along with the list if it is still there.

    try {
      final url = await getFileUrl(path);
      final folder = chunkFolderUrl(url);
      final slash = path.lastIndexOf('/');
      final parent = slash < 0 ? '' : path.substring(0, slash);
      final hidden = folder.substring(0, folder.length - 1);
      await deleteItems(
        parentPath: parent,
        fileNames: [if (await fileExists(url)) path.substring(slash + 1)],
        directoryNames: [
          if (await folderExists(folder))
            hidden.substring(hidden.lastIndexOf('/') + 1),
        ],
      );
    } on Object catch (e) {
      debugPrint('PhotoPod: could not tidy up after $path: $e');
    }
  }

  // Remove what arrived of a new file at [url] that could not be stored
  // whole, so that no broken copy is left in the album.

  static Future<void> _removeIncomplete(String url) async {
    try {
      if (await fileExists(url)) await deleteFile(fileUrl: url);
    } on Object catch (e) {
      debugPrint('PhotoPod: could not remove the incomplete $url: $e');
    }
  }

  // Whether the file at [url] arrived whole. A server that cannot say
  // without sending the whole file back is taken at its word.

  static Future<bool> _storedWhole(String url) async {
    try {
      return await MediaIntegrity.endsWhole(url) ?? true;
    } on Object catch (e) {
      debugPrint('PhotoPod: could not check $url was stored whole: $e');
      return true;
    }
  }

  /// A Pod-relative path inside [podPath], under a random name, for a new
  /// file the user calls [displayName].
  ///
  /// The random part is long enough that two files will never draw the same
  /// name, but the folder is asked anyway, and a name already taken is drawn
  /// again.

  static Future<String> newStoredPath(
    String podPath,
    String displayName,
  ) async {
    final dirUrl = await folderUrl(podPath);
    while (true) {
      final name = randomStoredName(displayName);
      if (!await fileExists('$dirUrl$name')) return '$podPath/$name';
    }
  }

  static Future<Uint8List> _readRaw(String url) async {
    final (:accessToken, :dPopToken) = await getTokensForResource(url, 'GET');
    final response = await http.get(
      Uri.parse(url),
      headers: {
        'Accept': '*/*',
        'Authorization': 'DPoP $accessToken',
        'DPoP': dPopToken,
      },
    );
    if (response.statusCode != 200) {
      throw PodMediaException(
        _describe(response.statusCode, 'reading the file'),
      );
    }
    return response.bodyBytes;
  }

  /// Whether a container exists at [url].

  static Future<bool> folderExists(String url) async =>
      await checkResourceStatus(_withSlash(url), isFile: false) ==
      ResourceStatus.exist;

  /// Whether a file exists at [url].

  static Future<bool> fileExists(String url) async =>
      await checkResourceStatus(url) == ResourceStatus.exist;

  /// Create the container at [url] if it is not already there.
  ///
  /// Some Solid servers create missing parent containers on a write and
  /// others do not, so PhotoPod always asks for the container explicitly
  /// before writing into it.

  static Future<void> ensureFolder(String url) async {
    final dirUrl = _withSlash(url);
    if (await folderExists(dirUrl)) return;
    await createDir(dirUrl);
  }

  /// Issue an authenticated GET and return the body, turning the server's
  /// status codes into messages the user can read.

  static Future<String> _get(String url, String action) async {
    final target = _withSlash(url);
    final (:accessToken, :dPopToken) = await getTokensForResource(
      target,
      'GET',
    );
    final response = await http.get(
      Uri.parse(target),
      headers: {
        'Accept': 'text/turtle',
        'Authorization': 'DPoP $accessToken',
        'DPoP': dPopToken,
      },
    );
    if (response.statusCode != 200) {
      throw PodMediaException(_describe(response.statusCode, action));
    }
    return response.body;
  }

  static String _describe(int status, String action) => switch (status) {
    401 || 403 => 'You do not have permission for $action on this Pod.',
    404 => 'The resource was not found while $action.',
    _ => 'The server returned status $status while $action.',
  };

  static String _withSlash(String url) => url.endsWith('/') ? url : '$url/';

  /// The readable form of a resource name the server spells with
  /// percent-escapes, so `my%20photo.jpg` is shown as `my photo.jpg`. A name
  /// that is not valid escaping is left exactly as it came.

  static String decodeName(String raw) {
    try {
      return Uri.decodeComponent(raw);
    } on FormatException {
      return raw;
    }
  }
}

/// The path solidpod's large-file functions are given for the file at
/// [path]: [path] without its `.ttl`, which they add back for the list of
/// chunks, and from which they name the hidden folder of chunks.

String chunkedBasePath(String path) =>
    path.endsWith('.ttl') ? path.substring(0, path.length - 4) : path;

/// The URL of the hidden folder `writeLargeFile` keeps the chunks of the
/// file at [url] in, `.3f9c…e1.jpg.enc.chunks/` beside `3f9c…e1.jpg.enc.ttl`.

String chunkFolderUrl(String url) {
  final base = chunkedBasePath(url);
  final slash = base.lastIndexOf('/');
  return '${base.substring(0, slash + 1)}.${base.substring(slash + 1)}.chunks/';
}

/// Whether [content], read from a media file, is the list of chunks
/// `writeLargeFile` keeps for a file stored in chunks, rather than a file
/// stored whole: a whole one holds a JSON header or base64, never Turtle.

bool isChunkedMetadata(String content) {
  final text = content.trimLeft();
  return (text.startsWith('@prefix') || text.startsWith('<')) &&
      content.contains('dataChunk');
}
