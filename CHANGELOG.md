# PhotoPod Change Log

Noted here are the high-level changes for the app. Each update
includes a short user-oriented description.

You can run the app in your
[**browser**](https://photopod.solidcommunity.au) or else download and
install locally the latest version from the [Solid Community
AU](https://solidcommunity.au) or directly: for **Android** as
[aab](https://solidcommunity.au/installers/photopod.aab) or
[apk](https://solidcommunity.au/installers/photopod.apk); for **GNU/Linux** as
[deb](https://solidcommunity.au/installers/photopod_amd64.deb) or
[snap](https://solidcommunity.au/installers/photopod_amd64.snap) or
[zip](https://solidcommunity.au/installers/photopod-linux.zip); for **macOS** as
[dmg](https://solidcommunity.au/installers/photopod-macos.dmg) or
[zip](https://solidcommunity.au/installers/photopod-macos.zip); for **Windows**
as
[exe](https://solidcommunity.au/installers/photopod-windows-inno.exe)
or [zip](https://solidcommunity.au/installers/photopod-windows.zip).

Contributions are welcome. Visit
[github](https://github.com/anusii/photopod) to submit an issue or, even
better, fork the repository yourself, update the code, and submit a
Pull Request.

We make this project available for free so if you appreciate the app
then please show some ❤️ and tap on the star at
[GitHub](https://github.com/anusii/photopod) to support our work.

This app is authored by Tony Chen and [Graham
Williams](https://togaware.com/graham.williams.html).

## 1.4 Slideshow and Fullscreen

+ Slideshow caption adds where the photo was taken [1.4.2 20261226 gjw]
+ Slideshow key i shows album, file name and date of photo [1.4.1 20261226 gjw]
+ Fullscreen button shows the album photos as a slideshow [1.4.0 20261225 gjw]

## 1.3 AI Tools - Face and Tag

+ Pod login record now kept by solidui 2.3 [1.3.52 20261224 gjw]
+ Start into app if no Pod, else Login page if timed out [1.3.51 20261223 gjw]
+ Spinner at start up, not an empty People or Tags page [1.3.50 20261223 gjw]
+ Note at start up when a previous Pod login has expired [1.3.49 20261223 gjw]
+ Identify and Tag report photos the analyser could not read [1.3.48 20261222 gjw]
+ Every tooltip is Markdown, Identify and Tag buttons get one [1.3.47 20261222 gjw]
+ Split five long source files to keep each under 300 lines [1.3.46 20261221 gjw]
+ Default profile menu, snap keeps key via secret portal [1.3.45 20261221 gjw]
+ Get Info shows where the photo date came from, and sets it [1.3.44 20261216 gjw]
+ Name Places progress card has a Cancel to stop part way [1.3.43 20261216 gjw]
+ Name Places in More names where selected photos were taken [1.3.42 20261216 gjw]
+ Get Info can name the place a photo was taken from its GPS [1.3.41 20261216 gjw]
+ Shared photo thumbnails kept in your Pod, so load faster [1.3.40 20261216 gjw]
+ Sharing updates in the background, names album when done [1.3.39 20261216 gjw]
+ Photo tooltips explain with a headline and description [1.3.38 20261216 gjw]
+ Shared albums carry date, place, tags, people to recipients [1.3.37 20261216 gjw]
+ Add to album ticks the albums a photo is in, untick removes [1.3.36 20261216 gjw]
+ Album photos wrap into rows as in the Library, and scroll [1.3.35 20261216 gjw]
+ Album share says photos are shared on Done, then confirms [1.3.34 20261215 gjw]
+ Warn of browser storage loss on a move to this browser [1.3.33 20261214 gjw]
+ Template v0.8.16, skip generated code in CI unused files [1.3.32 20261213 gjw]
+ Move the storage dialogs to their own files, clear lint [1.3.31 20261213 gjw]
+ Keep photos in the browser without login, warn of loss [1.3.30 20261213 gjw]
+ Show a spinner, not the drop page, while photos load [1.3.29 20261213 gjw]
+ Use solidpod 2.1.3 for quicker opening of photos [1.3.28 20261213 gjw]
+ Keep the scroll position when the album reloads [1.3.27 20261213 gjw]
+ Merge exact duplicates when moving to or from the Pod [1.3.26 20261213 gjw]
+ Use solidpod 2.1.2, drop the XWayland workaround [1.3.25 20261213 gjw]
+ Register upload keys twenty at a time for large Pods [1.3.24 20261213 gjw]
+ Fix logging in from the web app run locally [1.3.23 20261212 gjw]
+ Quicker Pod uploads, fill the window on scaled Wayland [1.3.22 20261211 gjw]
+ Link INFO and About to the web page, note open source [1.3.21 20261211 gjw]
+ Say a duplicate is on this device when it is not in the Pod [1.3.20 20261211 gjw]
+ Summarise what moved when a Pod move is cancelled [1.3.19 20261211 gjw]
+ Ask whether to add photos to the Pod or this device [1.3.18 20261211 gjw]
+ Add file time stamps, split large files, clear lint checks [1.3.17 20261210 gjw]
+ Upload media in chunks to avoid dropped connections [1.3.16 20261209 gjw]
+ Keep photos on device without login, move to and from a Pod [1.3.15 20261208 gjw]
+ Export and import album to a folder with metadata, faces [1.3.14 20261208 gjw]
+ Start on photo drop page, no demos, add Refresh from Pod [1.3.13 20261208 gjw]
+ Click to select, tap to preview, clear face/tag results [1.3.12 20261208 tonypioneer]
+ Migrate to material_ui with solidui 2.0.2 [1.3.11 20261208 gjw]
+ Allow web login to pods [1.3.10 20261126 tonypioneer]
+ Support TEE Analyser demonstrator for AI models [1.3.9 20261126 tonypioneer]
+ Add option to share photos amongst other apps [1.3.8 20261126 tonypioneer]
+ Detect duplicates and retry writes if required [1.3.7 20261118 tonypioneer]
+ Remove the Videos page, videos stay in the other sections [1.3.6 20261117 gjwgit]
+ Photos within a day in the order they were taken [1.3.5 20261117 gjwgit]
+ Privacy policy, Play feature graphic, About credits Togaware [1.3.4 20261117 gjwgit]
+ App icons for Android, desktop and web [1.3.3 20261117 gjwgit]
+ Move analyser to solidcommunity dev server [1.3.2 20261117 tonypioneer]
+ Add AI tags for photos [1.3.1 20261116 tonypioneer]
+ Add facial recognition [1.3.0 20261116 tonypioneer]

## 1.2 Single Photo Store

+ Support sort by name locations [1.2.7 20261116 gjwgit]
+ Photo counts in each section heading, Maps headed alike [1.2.6 20261109 gjwgit]
+ Type a place in Get Info, looked up to save its location [1.2.5 20261109 gjwgit]
+ Filter bar to search by person, tag, title, date or location [1.2.4 20261109 gjwgit]
+ Show the photo title in the preview [1.2.3 20261109 gjwgit]
+ Photo titles in Get Info, titles on the map [1.2.2 20261109 gjwgit]
+ Tags and people in Get Info, info button on tiles [1.2.1 20261109 gjwgit]
+ Catalog, single photo store, folders become albums [1.2.0 20261108 gjwgit]

## 1.1 Functional Updates

+ Remove face recognition to fix the macOS build [1.1.4 20261108 gjwgit]
+ Add sample photos when not logged in [1.1.3 20261108 tonypioneer]
+ Skip login. [1.1.2 20261105 tonypioneer]
+ Initial face recognition. [1.1.1 20261105 tonypioneer]
+ Random filenames [1.1.0 20261105 tonypioneer]

## 1.0 Initial Functional Release

+ Video thumbnails fixes [1.0.4 20261028 tonypioneer]
+ Thumbnail to zoom updates [1.0.3 20261022 tonypioneer]
+ Bug fix video playback on Linux [1.0.2 20261009 tonypioneer]
+ Hide unused buttons [1.0.1 20261008 tonypioneer]
+ Move to simplified Login of solidui 1.5 [1.0.0 20261008 gjw]

## 0.1 Initial App

+ Use ad hoc build for macOS installer when unsigned [0.1.15 20261008 gjw]
+ Esri topographic is now the default map [0.1.14 20261008 gjw]
+ Update to solidui 1.4.6 to avoid login screen flash [0.1.13 20261008 gjw]
+ Drag and drop photos and videos into the Library [0.1.12 20261007 tonypioneer]
+ Share albums with others and see what is shared with you [0.1.11 20261007 tonypioneer]
+ Albums: create albums and add photos to them [0.1.10 20261007 tonypioneer]
+ Choose a map provider for the Maps section [0.1.9 20261007 tonypioneer]
+ Fix the GNU/Linux installer builds, which failed to package [0.1.8 20260925 gjw]
+ Initial photo and video album app [0.1.7 20260922 tonypioneer]
+ Maps section places geotagged photos on a map [0.1.6 20260923 tonypioneer]
+ Get Info describes the selected photo or video [0.1.5 20260923 tonypioneer]
+ Favourites: heart on anything, kept in your Pod [0.1.4 20260923 tonypioneer]
+ Videos section gathers every video in the album [0.1.3 20260923 tonypioneer]
+ Library shows photos and videos as tiles [0.1.2 20260923 tonypioneer]
+ Fix files losing their encryption key when the name held a space or a
  character outside the Latin alphabet [0.1.1 20260923 tonypioneer]
+ Read the Pod's encryption keys once at the start rather than from every
  tile at once [0.1.0 20260923 tonypioneer]
