# PhotoPod Analyser

A headless Python service that finds the faces for PhotoPod's **People**
section and the tags for its **Tags** section, in the photos a user chooses,
when they tap **Identify People** or **Tag Photos**. It works through Pod
sharing alone, as HealthPod's blood pressure analyser does: the user's Pod
shares a folder holding those photos with the **Analyser Pod**
(`https://pods.dev.solidcommunity.au/analyser/profile/card#me`), the service
looks at them and writes the results back into the user's Pod.

> PhotoPod's desktop and Android builds now send photos to **TeePod**, the
> same models running in a trusted execution environment, whenever they
> carry its client certificate (see PhotoPod's README, *People and Tags:
> where photos are looked at*). This service still answers the web build,
> which cannot reach TeePod, and any build without the certificate, so it
> must keep running.

- No port, no HTTP interface, nothing the app calls. The service talks only to
  Solid servers, logged in as the Analyser. The users' Pods may be on the
  Analyser's server or any other.
- It never looks at a user's Pod on a timer. Sharing the folder is the request:
  the Analyser's server notifies the service the moment it happens (Solid
  Notifications), and the service reads that folder then, and only then.
- People and Tags each share a folder of their own, the **face inbox** and the **tag inbox**, each only when the user
  asks.
- Photos are decrypted only in this service's memory.
- Finds and recognises faces with InsightFace's **buffalo_l** models (SCRFD-10GF
  and ArcFace ResNet-50), the set Immich uses, and tags photos with Google's **SigLIP** ViT-B/16, all run through ONNX
  Runtime. See
  [Models and licence](#models-and-licence).
- Lives at `photopod/analyser/face_analyser`, laid out like
  `healthpod/analyser/bp_analyser`.

## Contents

- [How it works](#how-it-works)
- [What PhotoPod does](#what-photopod-does)
- [Preparing the Analyser Pod](#preparing-the-analyser-pod)
- [Installing on the Solid server](#installing-on-the-solid-server)
- [Running it](#running-it)
- [Models and licence](#models-and-licence)
- [Privacy and security](#privacy-and-security)
- [Development](#development)

## How it works

```text
┌──────────────────────────── Solid servers ───────────────────────────┐
│                                                                      │
│  Alice's Pod                                                         │
│    photopod/data/<photos, renditions, faces.json>   (not shared)     │
│    photopod/data/.faces-inbox/   while asked: shared with Analyser   │
│        <key>.enc.ttl         a photo, left by PhotoPod               │
│        <key>.faces.enc.ttl   its faces, written by the Analyser      │
│        done                  every photo answered                    │
│    photopod/data/.tags-inbox/         likewise, for Tag Photos       │
│        <key>.tags.enc.ttl    its tags, written by the Analyser       │
│              ▲   │                                                   │
│     answer   │   │ read, decrypt                                     │
│              │   ▼                                                   │
│        ┌────────────────────┐        Analyser's Pod                  │
│        │  face_analyser     │ ◄───── photopod/shared/shared-keys.ttl │
│        │  (this service)    │ notified (each inbox's folder key)     │
│        └────────────────────┘                                        │
└──────────────────────────────────────────────────────────────────────┘
```

1. **Asking.** The user selects photos and taps **Identify People**.
   PhotoPod creates `photopod/data/.faces-inbox/` with a folder key of its
   own, leaves the selected photos in it, and only then shares the folder
   with the Analyser for Read and Write (solidpod `grantPermission`, as
   HealthPod shares its blood pressure folder). solidpod seals the folder key
   into the Analyser's `photopod/shared/shared-keys.ttl`. **Tag Photos** does
   the same with `photopod/data/.tags-inbox/`.
2. **Hearing.** The service subscribes to that file through the server's
   WebSocketChannel2023 (`notify.py`), so the server tells it at once. It
   reads the file and finds the inbox newly shared, and only that one: an
   inbox it has already answered is not read again until it is shared again.
3. **Analysing.** For each photo waiting there, `<key>.enc.ttl`, it reads and
   decrypts it with the folder key, in memory, and finds the faces or the
   tags, as the inbox asks.
4. **Answering.** It writes the result beside the photo as
   `<key>.faces.enc.ttl` or `<key>.tags.enc.ttl`, encrypted with the same
   folder key in exactly the form solidpod's `writePod(inheritKeyFrom:)`
   writes, so PhotoPod reads it with `readPod()` like any file of its own.
   Then it removes the photo. Once every photo is answered it writes `done`.
5. **Filing.** PhotoPod files each answer in the user's
   `faces.json.enc.ttl` or `tags.json.enc.ttl` and the catalog, deletes it,
   and on `done` revokes the share and removes the inbox.

Nothing about any user is kept by the Analyser, neither in its Pod nor on its
host. Requests made while the service was stopped are answered when it starts.

### The files in the inbox

`<key>` is the random part of the photo's stored name (32 hex digits), or a
digest of its path for a photo stored before random names. It says nothing
about the photo.

A photo, inside its encryption:

```json
{
  "format": "photopod-face-request",
  "version": 1,
  "image": "<base64 JPEG>"
}
```

the 2048 px large rendition, with its EXIF, XMP and IPTC blocks taken out by
PhotoPod first (`withoutMetadata` in `lib/services/analyser_inbox.dart`), so that
it says nothing of where or when it was taken.

An answer, inside its encryption:

```json
{
  "format": "photopod-face-result",
  "version": 1,
  "model": "buffalo_l:scrfd-10g+arcface-w600k-r50",
  "analysed": "2026-11-10T09:00:00.000+00:00",
  "width": 1054,
  "height": 1280,
  "faces": [
    {
      "box": [
        0.5403,
        0.2819,
        0.1801,
        0.2101
      ],
      "score": 0.935,
      "embedding": "<base64 of 512 little-endian float32, unit length>",
      "image": "<base64 96x96 JPEG>"
    }
  ]
}
```

or `"failed": "<why>"` in place of the faces for a photo that could not be
read, which would fail the same way again. A photo the shared key cannot open
is not answered at all, since it is the key and not the photo that is wrong.
`model` must equal `faceModelId` in PhotoPod's `lib/models/face_book.dart`.

In the tag inbox the photo's format is `photopod-tag-request`, and the
answer:

```json
{
  "format": "photopod-tag-result",
  "version": 1,
  "model": "siglip-b16-webli:tags-v1",
  "analysed": "2026-11-11T09:00:00.000+00:00",
  "width": 2048,
  "height": 1365,
  "tags": [
    {
      "tag": "Mountains",
      "category": "Nature",
      "score": 0.604
    },
    {
      "tag": "Lake",
      "category": "Nature",
      "score": 0.209
    }
  ]
}
```

best first, empty when no tag fits well enough. `model` must equal
`tagModelId` in PhotoPod's `lib/services/tag_results.dart`.

The modules `crypto.py`, `turtle.py`, `pod_paths.py`, `solid_client.py` and
`keys.py` are taken from HealthPod's analyser, and `tests/test_crypto.py`
with them: its vectors were generated by solidpod's own Dart libraries, so a
failure there is a compatibility break, not a test to adjust.

## What PhotoPod does

People and Tags work alike (`lib/services/analyser_section.dart`), each
with its own inbox (`lib/services/analyser_inbox.dart`) and file.

- **Identify People** and **Tag Photos** (the selection toolbar, and each
  section's Unprocessed row): create the inbox, leave the selected photos in
  it, share it with the Analyser, file the answers as they come, and on
  `done` revoke the share and remove the inbox (`lib/services/analyser_section_scan.dart`). Nothing is shared at any
  other
  time, and nothing is sent unasked: adding photos sends nothing.
- **Entering the Pod**: the user's own `faces.json.enc.ttl` and
  `tags.json.enc.ttl` are read as soon as the security key is entered. They
  are the record of every photo already looked at.
- **Opening People or Tags**: a request cut short, as by the app closing, is
  finished and closed.
- **Filing**: answers are saved to the file **before** they are deleted, so a
  crash loses nothing. The people named in each photo, and its tags, are put
  in the catalog, where Get Info shows them and the filter bar finds them.
- **Deleting a photo** deletes its faces and tags from both files, and its
  photo or answer from either inbox if still there.
- **Tests** use `test/fixtures/samples/faces.json` and
  `test/fixtures/samples/tags.json`, worked out once with `./run.sh analyse`
  (see [Development](#development)).

## Preparing the Analyser Pod

The Analyser is an ordinary Pod with an ordinary account on a Community Solid
Server (CSS):

- Solid server: `https://pods.dev.solidcommunity.au`
- Analyser WebID: `https://pods.dev.solidcommunity.au/analyser/profile/card#me`

The WebID is configured in two places, which must agree:
`assets/config/analyser.json` in PhotoPod, and `analyser.web_id` in this
service's `config.yaml`. The service needs three secrets, gathered in the steps
below: the Analyser Pod's **security key** (step 2) and a pair of **client
credentials** (step 3).

### 0. Check the server

All three should print `200`, and the last `"client_credentials"`:

```bash
SERVER=https://pods.dev.solidcommunity.au
curl -s -o /dev/null -w '%{http_code}\n' "$SERVER/.account/" \
     -H 'Accept: application/json'
curl -s -o /dev/null -w '%{http_code}\n' \
     "$SERVER/.well-known/openid-configuration"
curl -s -o /dev/null -w '%{http_code}\n' \
     "$SERVER/.notifications/WebSocketChannel2023/"
curl -s "$SERVER/.well-known/openid-configuration" \
  | grep -o '"client_credentials"'
```

Run every command of steps 0 and 3 in the **same** terminal: the variables do
not outlive it. Do not name a variable `HOST`, which zsh already sets to the
local machine's name.

### 1. Create the account and the Pod

1. Register at
   `https://pods.dev.solidcommunity.au/.account/login/password/register/`
   with an e-mail address kept for the Analyser, and keep the password: step 3
   needs it.
2. On the account page, create a Pod named **`analyser`**, in lower case. Pod
   names are case-sensitive, and the WebID depends on it.
3. The profile must now be public. This prints `200`:

   ```bash
   curl -s -o /dev/null -w '%{http_code}\n' \
        https://pods.dev.solidcommunity.au/analyser/profile/card
   ```

### 2. Initialise it with PhotoPod

The service reads keys that only PhotoPod creates. Log in to PhotoPod as the
Analyser account **once**, with the server
`https://pods.dev.solidcommunity.au`, and choose a security key when asked.
Keep it: the service needs it, and it cannot be recovered from the server.
PhotoPod then creates `analyser/photopod/encryption/`,
`sharing/public-key.ttl`, `shared/` and `logs/`.

Until then PhotoPod cannot share an inbox with the Analyser ("The Analyser Pod
is not set up for PhotoPod yet"), and `./run.sh check` reports that
`photopod/encryption/enc-keys.ttl` does not exist. Log out, then check; this
prints `200`:

```bash
curl -s -o /dev/null -w '%{http_code}\n' \
  https://pods.dev.solidcommunity.au/analyser/photopod/sharing/public-key.ttl
```

If HealthPod's analyser shares this Pod, initialise it with HealthPod as well.

### 3. Issue client credentials

PhotoPod logs in through a browser; a service cannot. CSS issues long-lived
client credentials for exactly this case: an id and a secret bound to the
Analyser's WebID, which the service exchanges for an access token at
`https://pods.dev.solidcommunity.au/.oidc/token` whenever it needs one.

On your own machine, a step at a time, checking each output before going on.

**a. The account and its password.** The password is neither shown nor kept
in the shell's history:

```bash
SERVER=https://pods.dev.solidcommunity.au
WEBID="$SERVER/analyser/profile/card#me"
EMAIL='analyser@example.org'          # the address registered in step 1
printf 'Password: '; read -rs PASSWORD; echo
```

**b. Log in to the account API:**

```bash
LOGIN=$(curl -s "$SERVER/.account/" -H 'Accept: application/json' \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["controls"]["password"]["login"])')
echo "$LOGIN"    # https://pods.dev.solidcommunity.au/.account/login/password/

TOKEN=$(curl -s -X POST "$LOGIN" -H 'Content-Type: application/json' \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}" \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["authorization"])')
echo "${TOKEN:0:8}..."
```

`KeyError: 'authorization'` means the e-mail address or the password is wrong.

**c. Find where credentials are issued:**

```bash
CC=$(curl -s "$SERVER/.account/" -H 'Accept: application/json' \
  -H "Authorization: CSS-Account-Token $TOKEN" \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["controls"]["account"]["clientCredentials"])')
echo "$CC"       # .../.account/account/<id>/client-credentials/
```

**d. Issue them:**

```bash
curl -s -X POST "$CC" -H 'Content-Type: application/json' \
  -H "Authorization: CSS-Account-Token $TOKEN" \
  -d "{\"name\":\"face-analyser\",\"webId\":\"$WEBID\"}"
```

The answer is `{"id": "...", "secret": "...", "resource": "..."}`. **The secret
is shown only this once**: put all three in a password manager. A pair of its
own, rather than HealthPod's analyser's, means either can be revoked alone.

**e. Forget the secrets:**

```bash
unset PASSWORD TOKEN
```

To revoke the pair later, log in again as in a and b, then:

```bash
curl -s -X DELETE '<the resource URL from d>' \
     -H "Authorization: CSS-Account-Token $TOKEN"
```

## Installing on the Solid server

The service goes in `/opt/photopod`, a folder of its own, apart from the Solid
server's `/opt/solid`, for two reasons: anything under the server's storage
root would become a Pod resource, and `/opt/solid` is closed to every account
but the server's own (`drwxr-x--- solid solid`), so the `photopod` account
could not reach the service inside it.

It needs Python 3.10 or later with `venv` (the server has 3.12), outbound
HTTPS to the Solid servers, and PyPI, GitHub and Hugging Face while `setup.sh`
runs. No firewall rule, reverse proxy or certificate is needed: it opens no
port. Both models together take about 1 GB of memory.

### 4. Copy it to the server

From the PhotoPod folder on your own machine, with your own account on the
server in place of `you`:

```bash
TARGET=pods.dev.solidcommunity.au
rsync -av --delete --exclude='.venv' --exclude='var' --exclude='config.yaml' \
      --exclude='__pycache__' --exclude='.DS_Store' \
      analyser/face_analyser/ you@$TARGET:/tmp/face_analyser/
```

`TARGET=...` goes on a line of its own. Written in front of `rsync` with a
trailing backslash, it would set the variable for `rsync` alone, after
`$TARGET` had already been expanded.

### 5. Install it

On the server:

```bash
sudo useradd --system --home /opt/photopod --shell /usr/sbin/nologin photopod
sudo mkdir -p /opt/photopod
sudo rsync -a /tmp/face_analyser/ /opt/photopod/face_analyser/
sudo chown -R photopod:photopod /opt/photopod

# Every folder on the way must be open to photopod.
sudo -u photopod namei -l /opt/photopod/face_analyser/setup.sh

# The virtual environment, the models (647 MB) and config.yaml.
sudo -u photopod bash /opt/photopod/face_analyser/setup.sh

sudo grep web_id /opt/photopod/face_analyser/config.yaml
# web_id: https://pods.dev.solidcommunity.au/analyser/profile/card#me
```

`setup.sh` writes `config.yaml` from `config.example.yaml` only when there is
none, so on a host that had an older version, correct `web_id` by hand.

### 6. Give it its secrets

```bash
sudo cp /opt/photopod/face_analyser/systemd/photopod-face-analyser.env \
        /etc/photopod-face-analyser.env
sudo chmod 600 /etc/photopod-face-analyser.env
sudo nano /etc/photopod-face-analyser.env
```

```bash
PHOTOPOD_FACE_ANALYSER_SECURITY_KEY=<the security key from step 2>
PHOTOPOD_FACE_ANALYSER_CLIENT_ID=<the id from step 3>
PHOTOPOD_FACE_ANALYSER_CLIENT_SECRET=<the secret from step 3>
```

### 7. Check it

```bash
sudo systemd-run --pipe --wait -p User=photopod \
    -p EnvironmentFile=/etc/photopod-face-analyser.env \
    -p WorkingDirectory=/opt/photopod/face_analyser \
    /opt/photopod/face_analyser/run.sh check
```

| `check` says                             | Cause                                     |
|------------------------------------------|-------------------------------------------|
| `invalid_client`                         | the client id or secret is wrong (step 3) |
| `enc-keys.ttl` does not exist            | not initialised with PhotoPod (step 2)    |
| the security key does not unlock the Pod | not the key chosen in step 2              |
| no WebSocketChannel2023                  | the server's notifications are off        |
| a connection timeout                     | the host cannot reach the Solid server    |
| `FAIL  … the GCM tag does not match`     | the key shared is not the photo's         |
| `FAIL  … unknown encryption version`     | a newer solidpod than this service        |

For each inbox shared, `check` tries the key shared on every photo waiting,
and says how each is encrypted. solidpod before 2.1.3 wrote AES-SIC and named
no version; from 2.1.3 it writes AES-GCM, `encVersion "v2"`. The service reads
both, and answers each photo as it was written, so that the PhotoPod that
asked, however old, can read the answer.

### 8. Start it

```bash
sudo cp /opt/photopod/face_analyser/systemd/photopod-face-analyser.service \
        /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl reset-failed photopod-face-analyser 2>/dev/null
sudo systemctl enable --now photopod-face-analyser
systemctl status photopod-face-analyser --no-pager      # active (running)
journalctl -u photopod-face-analyser -f --since now
```

`--since now` leaves out the journal of earlier attempts.

### 9. Try it from PhotoPod

Build and release PhotoPod with the WebID in `assets/config/analyser.json`.
Log in as an ordinary user, not the Analyser, select a few photos and tap **Identify People**, then **Tag Photos**. The
journal shows a line for each:

```text
pods.dev.solidcommunity.au-alice faces: 3 analysed, 0 failed
pods.dev.solidcommunity.au-alice tags: 3 analysed, 0 failed
```

Faces and tags are both answered by this one service; there is nothing else
to deploy.

### When it will not start

`status=203/EXEC` means systemd could not run the interpreter at all: the unit
in `/etc/systemd/system/` names a path that does not exist. Compare the two:

```bash
systemctl cat photopod-face-analyser | grep -E 'WorkingDirectory|ExecStart'
ls -l /opt/photopod/face_analyser/.venv/bin/python
sudo -u photopod /opt/photopod/face_analyser/.venv/bin/python -c 'print("ok")'
```

An installed unit still naming `/opt/solid/analyser` is an old copy: copy the
unit again, as in step 8, and run `systemctl daemon-reload`. A missing
`.venv` means `setup.sh` did not finish; run it again. A `.venv` whose
interpreter (`readlink -f .venv/bin/python`) lies under `/root` or `/home`
cannot be run by `photopod`; remove `.venv` and run
`sudo -u photopod env PYTHON=/usr/bin/python3 bash setup.sh`.

`Permission denied` from `setup.sh` means a folder above it is closed to
`photopod`; `namei -l` names it. The service must not be installed under
`/opt/solid`.

Exit status 2 is a configuration error, such as missing models, missing
credentials or a security key that does not unlock the Pod. systemd does not
restart the service after it; `run.sh check` says which.

A Solid server that is down or restarting is not a configuration error. When
it cannot be reached, or answers 5xx (Caddy answers 502 until the server
behind it is up), the service logs `The Solid server is not ready` and tries
again, at intervals growing to five minutes, until it answers. `systemctl
status` cuts long lines short; read the whole message with:

```bash
journalctl -u photopod-face-analyser -n 50 --no-pager -l
```

### Updating

Copy the new version to `/tmp/face_analyser` as in step 4, then on the server:

```bash
sudo systemctl stop photopod-face-analyser
sudo rsync -a /tmp/face_analyser/ /opt/photopod/face_analyser/
sudo chown -R photopod:photopod /opt/photopod
sudo -u photopod bash /opt/photopod/face_analyser/setup.sh
sudo cp /opt/photopod/face_analyser/systemd/photopod-face-analyser.service \
        /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl start photopod-face-analyser
```

`config.yaml` and `/etc/photopod-face-analyser.env` are never overwritten. A
`config.yaml` from before Tags has no `tags` section, and the defaults (Tags
on, `.tags-inbox`) apply.

### Removing it

```bash
sudo systemctl disable --now photopod-face-analyser
sudo rm /etc/systemd/system/photopod-face-analyser.service
sudo systemctl daemon-reload
sudo systemctl reset-failed
sudo shred -u /etc/photopod-face-analyser.env
sudo rm -rf /opt/photopod/face_analyser
sudo userdel photopod
```

Then revoke its client credentials, as at the end of step 3. On a host where
an older version lived under `/opt/solid/analyser`, remove
`/opt/solid/analyser/face_analyser` instead, leaving anything else there, such
as HealthPod's analyser, alone, and run `userdel` without `-r`, which would
remove the home folder with everything in it.

## Running it

```bash
./run.sh check                 # models, Analyser Pod, notifications
./run.sh watch                 # what systemd runs: answer requests as made
./run.sh run-once              # answer the requests waiting, then stop
./run.sh run-once WEBID        # answer one Pod's inboxes now, asked or not
./run.sh analyse PHOTO...      # faces and tags of local photos, no Pod involved
./run.sh test                  # the offline test suite
```

Each request answered logs one line, for example
`pods.dev.solidcommunity.au-alice faces: 3 analysed, 0 failed`. `check` fails
when the server offers no WebSocketChannel2023 subscription, which `watch`
needs.

## Models and licence

`./run.sh fetch-models` (run by `setup.sh`) downloads InsightFace's
`buffalo_l.zip` once (275 MB), checks its SHA-256, and keeps the two models
used, each checked again, in `var/models`:

- `det_10g.onnx`: **SCRFD-10GF**, which finds each face and five landmarks (eyes, nose tip, corners of the mouth);
- `w600k_r50.onnx`: **ArcFace ResNet-50** trained on WebFace600K, which
  describes each face, aligned by those landmarks to 112 x 112, as 512
  numbers.

They are run directly with ONNX Runtime, following InsightFace's own code,
rather than through the `insightface` package, which needs a C compiler to
install.

On PhotoPod's sample photos it finds every portrait (YuNet, used before,
missed one) and nothing in the landscapes. The same person scores 0.64 to
0.84 and strangers at most 0.07; PhotoPod files faces together at 0.40 (`faceMatchThreshold` in
`lib/models/face_book.dart`).

**Licence.** InsightFace's code is MIT, but its pretrained models are released
"for non-commercial research purposes only"
(<https://github.com/deepinsight/insightface#license>). That suits research
use; a commercial deployment needs a licence from InsightFace, or other
models. Changing models means changing `MODEL_ID` in `face_analyser/__init__.py`
and `faceModelId` in PhotoPod, and choosing a new threshold; PhotoPod then
starts every faces file afresh.

### Tags

The tag model is Google's **SigLIP** ViT-B/16 (WebLI, 224 px), in the ONNX
export Immich publishes on Hugging Face, pinned to one revision and checked
by SHA-256. Only its image half (372 MB) is fetched by `fetch-models`.

The tags and their categories are in `face_analyser/tag_vocabulary.json`
(83 tags under Nature, Places, People, Animals, Food and drink, Things,
Occasions and Documents). Each is described once by SigLIP's text half as
"a photo of ..." and the descriptions ship beside it in `tag_vocabulary.npz`.
For a photo, the closeness to every tag is turned into shares of one whole;
a tag is kept when it takes at least 0.12 of the whole and lies at least
0.035 close, four at most (`tags` in `config.example.yaml`). On the sample
photos this gives, for example, Canyon for the Grand Canyon, Mountains, Lake
and Glacier for Moraine Lake, and Portrait for the portraits.

To change the vocabulary, edit the JSON, raise its `version`, run
`./run.sh embed-tags` (which fetches the text half, 441 MB, and needs the
`tokenizers` package), and change `tagModelId` in PhotoPod to match. PhotoPod
then tags every photo afresh.

**Licence.** SigLIP's weights are released by Google under the Apache License
2.0 (<https://github.com/google-research/big_vision>), which allows
commercial use.

## Privacy and security

- **What is shared:** only the face inbox or the tag inbox, holding only the
  photos the user selected, without where they were taken, and only once
  they tap **Identify People** or **Tag Photos**. The photos themselves,
  their renditions, names, albums and everything else in PhotoPod stay as
  private as they were.
- **How long:** the share lasts until the photos are answered, usually
  seconds, and PhotoPod then revokes it and removes the inbox.
- **When:** the service reads a user's Pod only when notified that the user
  has just shared an inbox. It never looks on a timer.
- **Where:** photos are decrypted only in this process's memory, never
  written to disk and never logged; the log records how many photos each
  request held.
- **No exposure:** the service listens on no port, so there is nothing to
  reach it by but the Pods themselves.
- **The Analyser's security key** unlocks every key shared with the Analyser
  Pod. Keep it in `/etc/photopod-face-analyser.env` (mode 600), not in
  `config.yaml`.

## Development

```bash
./setup.sh
./run.sh test
```

- `tests/test_pipeline.py`: requests answered against an in-memory Pod (photo in, answer written into the user's inbox
  in solidpod's form and
  opened with the user's folder key, photo removed, `done` written,
  unreadable photos answered, a photo the key cannot open left alone, each
  request answered once, a Pod that has not asked never read, a closed inbox
  passed over, answering on each notification, the shared keys opened once).
  The WebSocket itself is not exercised; `./run.sh check` and the journal
  show it working against the server.
- `tests/test_engine.py`: SCRFD and ArcFace on PhotoPod's sample photos (needs the models; skipped without them).
- `tests/test_tagger.py`: SigLIP on the sample photos, and the shipped
  descriptions against the vocabulary.
- `tests/test_crypto.py`: solidpod compatibility vectors.

When the models or the sample album change, regenerate PhotoPod's
`test/fixtures/samples/faces.json` from the PhotoPod folder and check it with
`flutter test test/face_engine_test.dart`:

```bash
A=analyser/face_analyser
$A/.venv/bin/python -I - "$A" test/fixtures/samples <<'PY'
import json, pathlib, subprocess, sys
a, demo = sys.argv[1], pathlib.Path(sys.argv[2])
photos = sorted(p for p in demo.glob('*.jpg') if not p.stem.endswith('_poster'))
out = subprocess.run([f'{a}/run.sh', 'analyse', '--full',
                      *[str(p.resolve()) for p in photos]],
                     capture_output=True, text=True, check=True).stdout
results = json.loads(out)
data = {'format': 'photopod-demo-faces', 'version': 1,
        'model': next(iter(results.values()))['model'],
        'faces': {pathlib.Path(k).name: v['faces']
                  for k, v in results.items() if v['faces']}}
(demo / 'faces.json').write_text(json.dumps(data, separators=(',', ':')))
PY
```

Likewise `test/fixtures/samples/tags.json`, checked with
`flutter test test/tag_results_test.dart`:

```bash
A=analyser/face_analyser
$A/.venv/bin/python -I - "$A" test/fixtures/samples <<'PY'
import json, pathlib, subprocess, sys
a, demo = sys.argv[1], pathlib.Path(sys.argv[2])
photos = sorted(p for p in demo.glob('*.jpg') if not p.stem.endswith('_poster'))
out = subprocess.run([f'{a}/run.sh', 'analyse',
                      *[str(p.resolve()) for p in photos]],
                     capture_output=True, text=True, check=True).stdout
results = json.loads(out)
data = {'model': 'siglip-b16-webli:tags-v1',
        'tags': {pathlib.Path(k).name: v['tags'] for k, v in results.items()}}
(demo / 'tags.json').write_text(json.dumps(data, indent=1))
PY
```
