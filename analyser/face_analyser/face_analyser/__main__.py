"""Command line for the PhotoPod face analyser.

Copyright (C) 2026, Software Innovation Institute, ANU.

Licensed under the GNU General Public License, Version 3 (the "License").

License: https://opensource.org/license/gpl-3-0.

This program is free software: you can redistribute it and/or modify it under
the terms of the GNU General Public License as published by the Free Software
Foundation, either version 3 of the License, or (at your option) any later
version.

This program is distributed in the hope that it will be useful, but WITHOUT
ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
FOR A PARTICULAR PURPOSE. See the GNU General Public License for more
details.

You should have received a copy of the GNU General Public License along with
this program. If not, see https://opensource.org/license/gpl-3-0.

Authors: Tony Chen
"""

#   python -m face_analyser --config config.yaml watch
#   python -m face_analyser --config config.yaml check
#   python -m face_analyser --config config.yaml run-once [WEBID...]
#   python -m face_analyser --config config.yaml fetch-models
#   python -m face_analyser --config config.yaml embed-tags
#   python -m face_analyser --config config.yaml analyse PHOTO...
#
# Exit status 2 is a configuration error, which the systemd unit does not
# restart on, since restarting cannot fix it. A Solid server that is down or
# restarting is not one: `watch` waits for it, and the other commands exit
# with status 1.

from __future__ import annotations

import argparse
import json
import logging
import sys
import time
from pathlib import Path

import httpx

from . import __version__, notify
from .config import Config, ConfigError, load
from .engine import FaceEngine, ImageError
from .crypto import DecryptionError
from .inbox import items_in as inbox_items, open_document, shared_inboxes
from .keys import KeyStoreError, PodKeys, SharedResource
from .models import TAG_IMAGE_MODEL, ModelError, ensure_all, ensure_siglip
from .service import AnalyserService, NotShared
from .tagger import TagEngine, embed_vocabulary
from .solid_client import SolidClient, SolidError

log = logging.getLogger('face_analyser')

EXIT_UNAVAILABLE = 1
EXIT_CONFIG = 2

# How long `watch` waits, at most, between attempts to reach a Solid server
# that is down or restarting.

_MAX_STARTUP_PAUSE = 300.0


def _parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog='face_analyser',
        description='Find the faces in, and the tags for, the photos PhotoPod '
                    'users share with the Analyser Pod, and write them back '
                    'into their Pods.')
    parser.add_argument('--config', type=Path, default=Path('config.yaml'))
    parser.add_argument('--verbose', '-v', action='store_true')
    parser.add_argument('--version', action='version', version=__version__)
    commands = parser.add_subparsers(dest='command', required=True)
    commands.add_parser('watch', help='answer each request as it is made, '
                                      'for ever (systemd\'s mode)')
    commands.add_parser('check', help='verify the models and the Analyser Pod')
    once = commands.add_parser('run-once', help='answer the requests waiting, '
                                                'or the inboxes of the Pods '
                                                'named')
    once.add_argument('web_ids', nargs='*')
    commands.add_parser('fetch-models', help='download the face and tag models')
    commands.add_parser('embed-tags', help='describe tag_vocabulary.json '
                                           'again, after changing it')
    analyse = commands.add_parser('analyse', help='the faces in, and tags '
                                                  'for, local photos')
    analyse.add_argument('photos', nargs='+', type=Path)
    analyse.add_argument('--full', action='store_true',
                         help='print embeddings and face pictures as well')
    return parser


def main(argv: list[str] | None = None) -> int:
    args = _parser().parse_args(argv)
    logging.basicConfig(
        level=logging.DEBUG if args.verbose else logging.INFO,
        format='%(asctime)s %(levelname)s %(name)s: %(message)s')
    for noisy in ('httpx', 'httpcore', 'rdflib'):
        logging.getLogger(noisy).setLevel(logging.WARNING)

    try:
        config = load(args.config)
    except ConfigError as e:
        print(f'Configuration error: {e}', file=sys.stderr)
        return EXIT_CONFIG
    for warning in config.warnings:
        log.warning(warning)

    tagging = config.tags is not None and config.tags.enabled

    if args.command in ('fetch-models', 'embed-tags'):
        try:
            if args.command == 'embed-tags':
                print(f'OK  {embed_vocabulary(config.engine.models_dir)}')
                return 0
            paths = list(ensure_all(config.engine.models_dir))
            if tagging:
                paths += ensure_siglip(config.engine.models_dir,
                                       (TAG_IMAGE_MODEL,))
            for path in paths:
                print(f'OK  {path}')
        except ModelError as e:
            print(e, file=sys.stderr)
            return 1
        return 0

    try:
        engine = FaceEngine(config.engine, download=False)
        tagger = TagEngine(config.tags, download=False) if tagging else None
    except ModelError as e:
        print(e, file=sys.stderr)
        return EXIT_CONFIG

    if args.command == 'analyse':
        return _analyse(engine, tagger, args.photos, full=args.full)

    try:
        config.require_credentials()
    except ConfigError as e:
        print(f'Configuration error: {e}', file=sys.stderr)
        return EXIT_CONFIG

    client = SolidClient(config.analyser.server_url, config.analyser.client_id,
                         config.analyser.client_secret,
                         timeout=config.analyser.request_timeout)
    try:
        keys = _open_analyser_pod(client, config,
                                  wait=args.command == 'watch')
    except (SolidError, KeyStoreError) as e:
        client.close()
        print(f'The Analyser Pod cannot be used: {e}', file=sys.stderr)
        if isinstance(e, SolidError) and e.transient:
            return EXIT_UNAVAILABLE
        return EXIT_CONFIG
    except KeyboardInterrupt:
        client.close()
        return 0

    service = AnalyserService(config, client, keys, engine, tagger)
    try:
        if args.command == 'check':
            return _check(config, service)
        if args.command == 'run-once':
            return _run_once(service, args.web_ids)
        try:
            service.watch()
        except KeyboardInterrupt:
            pass
        return 0
    finally:
        client.close()


def _open_analyser_pod(client: SolidClient, config: Config, *,
                       wait: bool) -> PodKeys:
    """Log in to the Analyser Pod and unlock its keys.

    The service is commonly started with the Solid server, at boot or after
    an upgrade, and the server may not be answering yet. With `wait`, a
    server that is down or restarting is tried again, at growing intervals,
    until it answers; only an answer that says the configuration is wrong
    (unknown credentials, a Pod not initialised, a wrong security key) ends
    the service.
    """

    pause = max(1.0, config.watch.reconnect_seconds)
    delay = min(5.0, pause)
    while True:
        try:
            client.login()
            keys = PodKeys(client, config)
            keys.unlock()
            return keys
        except httpx.TransportError as e:
            if not wait:
                raise SolidError(f'cannot reach the Solid server: {e!r}') from e
            log.warning('The Solid server cannot be reached (%r); trying '
                        'again in %.0f s', e, delay)
        except SolidError as e:
            if not (wait and e.transient):
                raise
            log.warning('The Solid server is not ready (%s); trying again in '
                        '%.0f s', e, delay)
        time.sleep(delay)
        delay = min(delay * 2, max(pause, _MAX_STARTUP_PAUSE))


def _check(config: Config, service: AnalyserService) -> int:
    for kind in service.kinds:
        print(f'OK    {kind.name} model loads ({kind.engine.model_id})')
    if service.kind('tags') is None:
        print('INFO  tagging is turned off (tags.enabled)')
    print(f'OK    logged in and unlocked {config.analyser.web_id}')
    try:
        shared = service.keys.shared_resources()
    except SolidError as e:
        print(f'FAIL  cannot read the shared keys: {e}')
        return 1
    failed = False
    for kind in service.kinds:
        inboxes = shared_inboxes(shared, config, kind.fragment)
        print(f'OK    {len(inboxes)} Pod(s) share a {kind.name} inbox now')
        for url, share in sorted(inboxes.items()):
            print(f'      {url}')
            failed |= not _check_inbox(service, url, share)
    try:
        channel = notify.subscription_service(
            service.client, config.analyser.pod_root)
    except SolidError as e:
        print(f'FAIL  the server cannot say when requests are made: {e}')
        return 1
    print(f'OK    requests are notified through {channel}')
    return 1 if failed else 0


def _check_inbox(service: AnalyserService, url: str,
                 share: SharedResource) -> bool:
    """Whether the key shared for the inbox at [url] opens the photos
    waiting there. Prints what it finds."""

    try:
        items = inbox_items(service.client.list_container(url))
    except SolidError as e:
        print(f'      INFO  cannot list it: {e}')
        return True
    if not items:
        print('      INFO  no photo waiting')
        return True
    good = True
    for item in items:
        text = service.client.get_text(item.url)
        changed = _modified(service.client, item.url)
        try:
            _, version = open_document(text, item.url, {url: share.key},
                                       service.config)
        except DecryptionError as e:
            good = False
            print(f'      FAIL  {item.key}: {e}; written {changed}')
        else:
            print(f'      OK    {item.key}: opens '
                  f'({version or "v1, AES-SIC"}); written {changed}')
    return good


def _modified(client: SolidClient, url: str) -> str:
    """When the resource at [url] last changed, as the server says."""

    try:
        response = client.request('HEAD', url)
    except Exception as e:  # noqa: BLE001 - only a diagnosis
        return f'(unknown: {e!r})'
    return response.headers.get('Last-Modified', '(not given)')


def _run_once(service: AnalyserService, web_ids: list[str]) -> int:
    if not web_ids:
        reports = service.respond()
    else:
        reports = []
        for web_id in web_ids:
            for kind in service.kinds:
                try:
                    reports.append(service.run(web_id, kind.name))
                except NotShared as e:
                    print(f'{web_id}: {e}', file=sys.stderr)
    json.dump([r.to_json() for r in reports], sys.stdout, indent=2)
    print()
    return 1 if any(r.errors for r in reports) else 0


def _analyse(engine: FaceEngine, tagger: TagEngine | None,
             photos: list[Path], *, full: bool) -> int:
    status = 0
    results = {}
    for photo in photos:
        try:
            data = photo.read_bytes()
            result = engine.analyse(data)
            if tagger is not None:
                result['tags'] = tagger.analyse(data)['tags']
        except (OSError, ImageError) as e:
            print(f'{photo}: {e}', file=sys.stderr)
            status = 1
            continue
        if not full:
            for face in result['faces']:
                face.pop('embedding')
                face['image'] = bool(face.get('image'))
        results[str(photo)] = result
    json.dump(results, sys.stdout, indent=2)
    print()
    return status


if __name__ == '__main__':
    sys.exit(main())
