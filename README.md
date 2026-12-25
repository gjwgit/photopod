# PhotoPod

PhotoPod is a privacy-first photo manager. It stores, organises and
views your photos and videos locally on your device or in your own
[Solid](https://solidproject.org) Pod. On your Solid Pod server of
choice everything lives under `photopod/data/`, in ordinary image and
video files that any other Solid application can read if you so
choose. PhotoPod is open source, and its source code is available on
[GitHub](https://github.com/gjwgit/photopod).

## Sections

The navigation rail of the app offers different ways to view the
photos.

- **Library** — every photo and video in your library is presented as
  a wall of tiles.From here you can add photos or video, make copies,
  move them between your device and the Pod, or renames them.
- **Favourites** — everything you have put a heart on, gathered from
  every folder in the album.
- **Albums** — the albums you have made and those shared with you, each
  opening out into a row of its photos and videos.
- **People** — your photos by who is in them, found by the PhotoPod
  Analyser.
- **Tags** — your photos grouped by what they show, such as beaches,
  mountains or dogs, worked out by the PhotoPod Analyser.
- **Maps** — the photos that carry GPS coordinates, shown where they
  were taken, on an [OpenStreetMap](https://www.openstreetmap.org) map.

## Features

The same list is in the app's About dialogue and on the Solid Community
[showcase](https://solidcommunity.au/showcase/). What needs a Solid Pod
says so.

- Run it in the browser with no login, keeping photos in the browser, or install
  it on Android, Linux, macOS or Windows.
- Drag photos (JPG, PNG, GIF, TIFF) and videos (MP4, MOV) onto the app, or add
  them with the picker.
- Browse your Library as a wall of tiles, photos and videos together.
- Put a heart on anything and find it again under Favourites.
- Gather photos and videos into Albums of your own.
- Play an album as a fullscreen slideshow, with its album, name, date and place
  a key away.
- Play videos without leaving the app.
- See on a Map where your photos were taken.
- Sort by name, by date or by the place each photo was taken.
- Get Info for the size, the camera, the exposure, the dimensions and the place.
- Add, delete, duplicate and rename photos and videos.
- Send copies to Signal, WhatsApp or email through the share sheet.
- Identify the people in your photos (Pod only).
- Tag your photos with what they show (Pod only).
- Keep photos and videos encrypted with your security key (Pod only).
- Pod Share photos, videos and albums with others by WebID (Pod only).
- Have your photos, hearts and albums follow you to all your devices (Pod only).

## Feature details

- Sign in with the standard Solid-OIDC flow through
  [solidui](https://pub.dev/packages/solidui)'s login screen.
- Photos: JPG, JPEG, PNG, GIF and TIFF. Videos: MP4 and MOV.
- Tiles carry no file names — an album is looked at, not read. The name
  is a hover away, and **Get Info** writes out everything else: the
  size, the dates, the pixel dimensions, the camera, the exposure and
  the place the photo was taken.
- Put a heart on any photo or video, from its tile, from the toolbar or
  from the preview. Hearts are kept in your Pod, so they follow you from
  one device to the next.
- A detailed list is still a tap away in **View**, for when the name,
  the size and the date matter more than the picture. **View** also sets
  how big the tiles are and how many items appear on a page.
- Add, delete, duplicate and rename photos and videos. A duplicate sits
  beside its original as `beach_copy.jpg`, then `beach_copy_1.jpg` and
  so on. A heart, and a place in an album, follow a photo through a
  rename.
- Gather photos and videos into albums with **Add to album**, whose
  menu ends in **Create new album...**. The **Albums** section lists your
  albums, A to Z, then those shared with you, each as a row you open to
  scroll sideways through its photos; each album can be renamed or deleted
  from its title bar. Favourites has a section of its own. It is offered
  in **Add to album** too, as a system album that can be neither renamed
  nor deleted.
- **Pod Share** any file or folder with other WebIDs using Solid's own
  access control, including the permissions each recipient is granted.
  Nothing is copied: they see the items where they are, on your Pod.
- **Share** a copy of the selected photos and videos, or of the one
  you are previewing, with any other app, such as Signal, WhatsApp,
  Teams or email, through the device's own share sheet. On the
  desktop, **Copy** puts the photo on the clipboard to paste wherever
  you like; on Linux, which has no share sheet, Copy is the way to
  share. Pod Share has its own icon, so that the familiar share icon
  always means sending a copy.
- The preview offers what the toolbar does for the photo it shows:
  Favourite, Identify People, Tag Photo, Pod Share, Share, Delete,
  Download and Get Info. Deleting from the preview closes it first.
  On a phone they sit in a bar along the bottom, the less used of them
  in a menu.
- Files are encrypted at rest with your Solid security key.
- Sort by file name or by date, in either direction, or by location: the
  city or region each photo was taken in, such as Canberra, Australia, with
  the photos that do not say where under Others. The regions are bundled
  with the app from [GeoNames](https://www.geonames.org/) (CC BY 4.0), so
  where your photos were taken is never sent anywhere to name it.
- **Fullscreen** in the toolbar plays the photos on show as a slideshow,
  each for five seconds, from the selected photo if there is one. In
  Albums it plays the album the selection is in, or every album in turn.
  The arrow keys or a swipe step back and forward, Space pauses, **i**
  shows the album, file name, date and place along the bottom, and a tap
  or Escape comes back. The screen is kept awake while it plays.
- Selecting and previewing follow the platform. On the desktop and the
  web, click a photo to select it, hold Ctrl (Command on a Mac) while
  clicking to select several, click an empty area to clear the
  selection, and double click a photo to preview it, full size, in a
  dialogue. On Android and iOS, tap a photo to open it full screen, with
  its name along the top and its actions along the bottom, and swipe left
  or right to step through the others; tap **Select several** to select
  photos instead, and **Done** to clear the selection and stop. Library,
  Favourites, Albums, People and Tags all behave the same way, and People
  and Tags have the same toolbar as the others for what is selected.
- **People** and **Tags** each have a button to delete what the analysers
  found, so that the photos can be looked at afresh: in the selected
  photos when some are selected, and otherwise in every photo. What you
  said yourself in Get Info is kept.

## Storage

Photos and videos are written under `photopod/data/` through solidpod's
`writePod`, the same way every app in this family stores its data: the
content is encrypted, wrapped in Turtle and given an access control list.
Each file is stored under a random name that keeps only its extension, so
a photo added as `beach.jpg` is stored as `3f9c…e1.jpg.enc.ttl` alongside
`3f9c…e1.jpg.enc.ttl.acl`. Its own name is written inside the file, ahead
of the picture, and encrypted with it, so the server never sees it while
anyone it is shared with does. Folders have random names too.

Storing media this way keeps it visible to the shared Solid file browsers,
which list only `.ttl` resources, and gives each file the access control
list that sharing works through. The cost is that a photo cannot be shown
without fetching and decrypting it, which takes far too long for a camera
original in every tile. So PhotoPod stores two smaller copies of each
photo when it is added, a small one for the grid, carrying the photo's
EXIF details, and a large one for the preview, encrypted in the hidden
`.thumbnails` folder. They are cached in memory once fetched. Only
downloading fetches the original.

PhotoPod's own bookkeeping is encrypted JSON, each file stored as
`<name>.json.enc.ttl` in `photopod/data/`: the catalog of names, places and
people (`catalog.json`), the favourites (`favourites.json`), the faces and
tags the Analyser found (`faces.json`, `tags.json`), and what has been
shared (`album-shares.json`, `shared-names.json`). Each album is a file of
its own in `photopod/data/albums/`, under a random name with the album's
name inside it, so there are exactly as many albums as files there. The
Library hides the `albums` folder.

Reading still copes with a plain, unencrypted resource, so anything
already in the album, or put there by another tool or an earlier build,
stays visible. Plain bookkeeping files from earlier builds are moved to
their encrypted form the first time they are written.

### Resource names

Because files, folders and albums are stored under random names, the name
the user gives one never reaches a URL and may be in any script, with any
punctuation. It only has to be one a file system will take, since a
downloaded photo carries its name onto the user's own machine, so
`/ \ : * ? " < > |` and control characters are refused.

The random names also sidestep a solidpod problem. solidpod files a
resource's encryption key under a URL it rebuilds from the resource's own
URL, and the two halves of that round trip disagree about escaping: the
path is taken out of the URL with `Uri.pathSegments`, which decodes each
segment, and the URL is put back together by joining the segments
verbatim, which does not encode them again. A photo stored as
`my%20photo.jpg.enc.ttl` would have its key filed under
`.../my photo.jpg.enc.ttl`, where nothing ever looks for it, and the key
file left holding a subject IRI with a raw space in it — which is not valid
Turtle, and which costs every key written after it when that file is next
read back. A random name uses only characters a URL carries unescaped, so
the round trip is the identity.

## Photo details and the map

The size, dates and address of a file come from the Solid server. The
dimensions, the camera, the exposure and the coordinates come from the
photo's own EXIF block, which means the file has to be fetched,
decrypted and decoded before any of it is known.

That decode is the same one that produces the grid thumbnail, and both
results are cached together, so a photo already looked at in the Library
costs nothing to describe or to place on the map, and vice versa.

The Favourites and Maps sections are views over the whole album
rather than over one folder, so they walk the folders once and share the
result. The walk stops after 400 folders or 12 levels, and says so when
it has.

## Starting up

PhotoPod does not ask anyone to log in before they can look around. A
visitor goes straight into the app and lands on an empty Library, ready
for photos and videos to be dragged onto it. Dropping some, or choosing
them with the picker, does not need a login either: until the visitor
logs in, PhotoPod keeps them in the browser's own storage, on that
computer only.

The first time photos are kept this way PhotoPod warns that the browser
can delete them: when its site data is cleared, on its own when the
disk runs short, and in Safari after seven days without a visit
(unless PhotoPod has been added to the Dock or Home Screen). To
keep them permanently the visitor logs in and keeps them in their Pod,
encrypted and private, or installs the app, which keeps them in a
folder of its own on the device.

The photos in `test/fixtures/samples/` are used by the tests only and are
not bundled with the app. Each is from Wikimedia Commons and is in the
public domain or released under CC0.

## People and Tags: where photos are looked at

Faces and tags are worked out only for the photos the user chooses, with
**Identify People** or **Tag Photos**, by whichever of two analysers the
user chooses. Both run the same models (InsightFace buffalo_l for faces,
SigLIP ViT-B/16 for tags), and their answers are filed the same way, so
People and Tags do not care which one did the work.

The first time photos are to be looked at, PhotoPod asks which analyser to
use, and says how private each keeps the photos: TeePod gives **Premium
Privacy Protection**, the Solid Community analyser **Standard Privacy
Protection**. The choice is
kept on the device (`lib/models/analyser_choice.dart`) and can be changed
at any time with the shield in the People or Tags status line
(`lib/dialogs/analyser_choice_dialog.dart`). When TeePod is chosen and
cannot be reached, PhotoPod reports it rather than quietly sending the
photos to the other analyser.

- **TeePod** (Premium Privacy Protection), on the desktop and Android builds. TeePod
  is an image analyser running in a trusted execution environment, a Google Cloud
  Confidential Space virtual machine whose memory its host cannot read.
  PhotoPod connects to it directly, over mutual TLS, and before it sends a
  single photo it checks an attestation token signed by Google: that TeePod
  runs the exact container image named in `assets/config/teepod.json`, in
  Confidential Space, and holds the private key of the TLS certificate
  PhotoPod is connected to. Nothing is left in the Pod and nothing is
  shared. See `lib/services/teepod/` and
  [`assets/config/teepod/README.md`](assets/config/teepod/README.md), which
  explains the client certificate the build needs.
- **The Pod Analyser** (`analyser/face_analyser`) on the Solid Community
  server (Standard Privacy Protection), in every build, and the only
  choice on the web, which cannot reach TeePod (see
  [`support/teepod/WEB.md`](support/teepod/WEB.md)), and in any build
  without TeePod's client certificate. The photos are left, encrypted, in a
  folder of the user's Pod shared with the Analyser for as long as it
  takes, and the Analyser writes its answers back there. The Analyser runs
  on an ordinary server, so whoever operates it could see the photos while
  they are looked at.

Either way, a photo is sent as its large rendition, without its EXIF block
or anything else saying where and when it was taken.

TeePod's tag vocabulary is not the Pod Analyser's, so its phrases are
filed under the Pod Analyser's tag names and categories wherever the two
mean the same (`lib/services/teepod/tag_answers.dart`), and photos tagged on
the web and on the desktop sit together in Tags.

When TeePod is redeployed, its image digest changes and
`expectedImageDigest` must be updated to match; until it is, PhotoPod
refuses to send it anything, and says why. The deployed TeePod is currently
a Confidential Space *debug* image, which its operator can look inside, so
`allowDebugImage` is true; set it to false once TeePod runs on a
production image.

## People: how a face becomes a name

**From PhotoPod's side.** When the user taps **Identify People**, each
chosen photo's large rendition, stripped of its EXIF, XMP, IPTC and
comments (`withoutMetadata` in `lib/services/analyser_inbox.dart`), goes
to the chosen analyser. For every face it finds, the analyser answers with
a box (as fractions of the photo's width and height), a detection score, a
small square picture of the face, and a 512-number ArcFace embedding that
describes the face. The analyser keeps nothing, and it never names anyone.

PhotoPod does the grouping itself, in `FaceBook`
(`lib/models/face_book.dart`). A new face joins the person whose faces it
is most like on average, when the cosine similarity is at least 0.40
(`faceMatchThreshold`), and otherwise starts a new, unnamed person. The
same person matched themselves at 0.64 to 0.84 in testing, and strangers at
no more than 0.07. Comparing with the average of each person's faces,
rather than with any single face, keeps one blurred face from joining two
people together. A photo looked at again keeps each face with the person
it was under, so a name or a merge is never undone.

Naming is always the user's. Naming an Unknown person in People, or a face
chip in Get Info, names every face filed under them, past and future. A
name the user typed in Get Info before any analysis also counts: once a
face is found where that name's box is, or it is the only face in a photo
given only one name, that person takes the name. Two people found to be
the same can be merged by giving them the same name.

Everything is kept, encrypted, in the user's Pod. `faces.json` holds the
faces file: every face with its box, picture and embedding, every person
with their name or alias, and every photo already looked at, so that none
is sent twice. `catalog.json` holds who is in each photo, as Get Info
shows it and the filter searches it. A named person is listed there as
found by the analyser, and the user's own entries always win.

**From the photo's side.** The photo itself is never changed. The original
stays as the camera wrote it, EXIF and all, and nothing is written into it:
no names, no face regions, no tags. What the analyser sees is a copy that
says nothing about where, when or with what it was taken. On the Solid
Community analyser that copy sits encrypted in a Pod folder shared with the
analyser only while the request runs, and is deleted with the analyser's
answers once they are filed. With TeePod it goes straight to the enclave
and nothing is left in the Pod. Everything learnt about the photo lives
beside it in PhotoPod's encrypted files, keyed by its stored name.

So the names travel with PhotoPod, not with the file. A downloaded photo
carries no names. A photo shared in an album carries the names its owner
gave, as part of the album's shared details, not the faces file. An export
includes the faces (`photopod_faces.json`) only when the user chooses to
keep them. Deleting a photo forgets its faces, and **People** has a button
to delete the faces found in the selected photos, or in all of them, so
that they can be looked at afresh.

## Getting started

```bash
flutter pub get
flutter run
```

Before submitting a pull request:

```bash
make prep
```
