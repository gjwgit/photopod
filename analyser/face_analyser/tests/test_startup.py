"""Starting while the Solid server is down or restarting.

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

# The service is started with the server, and Caddy answers 502 until the
# Solid server behind it is up. That used to end the service with exit status
# 2, which systemd does not restart on, so no request was answered again.

from __future__ import annotations

import unittest
from pathlib import Path
from unittest import mock

import httpx

from face_analyser import __main__ as cli
from face_analyser.config import AnalyserConfig, Config, InboxConfig, WatchConfig
from face_analyser.engine import EngineConfig
from face_analyser.solid_client import ForbiddenError, SolidError
from face_analyser.tagger import TagConfig

SERVER = 'https://server'


def _config() -> Config:
    return Config(
        analyser=AnalyserConfig(web_id=f'{SERVER}/analyser/profile/card#me',
                                app_dir_name='photopod', server_url=SERVER,
                                security_key='key', client_id='id',
                                client_secret='secret'),
        inbox=InboxConfig(),
        watch=WatchConfig(),
        engine=EngineConfig(models_dir=Path('.')),
        tags=TagConfig(models_dir=Path('.')),
    )


class FlakyClient:
    """Fails to log in with each error given, in turn, then succeeds."""

    def __init__(self, *errors: Exception) -> None:
        self.errors = list(errors)
        self.logins = 0

    def login(self) -> None:
        self.logins += 1
        if self.errors:
            raise self.errors.pop(0)


class TransientTest(unittest.TestCase):

    def test_server_faults_are_transient(self):
        for code in (None, 500, 502, 503, 504, 408, 429):
            self.assertTrue(SolidError('x', code).transient, code)

    def test_configuration_faults_are_not(self):
        for code in (200, 400, 401, 403, 404):
            self.assertFalse(SolidError('x', code).transient, code)


@mock.patch.object(cli, 'PodKeys')
@mock.patch.object(cli.time, 'sleep')
class OpenAnalyserPodTest(unittest.TestCase):

    def test_watch_waits_for_a_restarting_server(self, sleep, pod_keys):
        client = FlakyClient(
            SolidError('cannot read openid-configuration: HTTP 502', 502),
            httpx.ConnectError('refused'),
            SolidError('HTTP 503', 503))

        keys = cli._open_analyser_pod(client, _config(), wait=True)

        self.assertIs(keys, pod_keys.return_value)
        self.assertEqual(client.logins, 4)
        self.assertEqual(sleep.call_count, 3)
        pod_keys.return_value.unlock.assert_called_once()

    def test_watch_still_stops_on_wrong_credentials(self, sleep, pod_keys):
        client = FlakyClient(SolidError('login failed: HTTP 401', 401))

        with self.assertRaises(SolidError):
            cli._open_analyser_pod(client, _config(), wait=True)
        sleep.assert_not_called()

    def test_watch_still_stops_when_access_is_denied(self, sleep, pod_keys):
        client = FlakyClient()
        pod_keys.return_value.unlock.side_effect = ForbiddenError('no', 403)

        with self.assertRaises(SolidError):
            cli._open_analyser_pod(client, _config(), wait=True)
        sleep.assert_not_called()

    def test_check_does_not_wait(self, sleep, pod_keys):
        client = FlakyClient(httpx.ConnectError('refused'))

        with self.assertRaises(SolidError) as raised:
            cli._open_analyser_pod(client, _config(), wait=False)
        self.assertTrue(raised.exception.transient)
        sleep.assert_not_called()


if __name__ == '__main__':
    unittest.main()
