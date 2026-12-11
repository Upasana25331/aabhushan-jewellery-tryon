# Aabhushan – Virtual Jewellery Try-On (Flutter)

A mobile app that lets you **try jewellery on your own face through the camera**, in real time – the same idea as Lenskart's "try on specs", but for **earrings, necklaces and maang tikka**, in a soft gold-and-pearl "aesthetic" style.
One Dart/Flutter codebase builds for **Android and iPhone (iOS)**.

> College project. The jewellery images are procedurally drawn demo sprites and the prices are made up.

---

## 1. What the app does

1. **Home screen** – hero banner, category filters (Earrings / Necklaces / Maang Tikka / Rings & Bracelets / ♡ Saved) and a grid of pieces with prices in ₹. Tap the heart to save a piece.
2. **Try-on screen** – opens the front camera, finds your face and draws the selected piece on it:
   - studs and drops sit on your ear lobes,
   - necklaces and chokers rest below your chin on the neck,
   - the maang tikka hangs on the forehead from the hair parting.
3. The jewellery **follows your head**: it tilts when you tilt, gets narrower when you turn, and the ear turned away from the camera fades out.
4. **Swipe the bottom strip** to switch pieces, **flip the camera** (back camera = try it on a friend) and press the **shutter button** to save a photo of the look to the phone gallery.
5. **Rings, bangles & bracelets** open a product page. Their try-on needs hand tracking and is listed as future scope.

Everything runs **on the phone** – no internet is needed for the try-on, and no photo is uploaded anywhere.

## 2. Catalogue (15 pieces)

| Category | Pieces | Image |
|---|---|---|
| Earrings | **Bow Wreath Studs**, **Wire Bow & Pearl** | real photo cut-outs |
| Earrings | Leaf & Pearl Studs, Chain Drops | drawn placeholders |
| Necklaces | **Pearl Layers**, **Emerald Wire Choker** | real photo cut-outs |
| Necklaces | Padlock Chain, Dewdrop Choker | drawn placeholders |
| Maang Tikka | Ruby Tikka, Kundan Tikka, Pearl Tikka | drawn placeholders |
| Rings & Bracelets (view only) | **Pearl Bracelet** | real photo cut-out |
| Rings & Bracelets (view only) | Wave Ring, Solitaire Ring, Plain Gold Bangle | drawn placeholders |

The real pieces were cut out from product photos with `tools/cutout.py`. Replace the drawn placeholders the same way (see section 10).

> **Photo rights:** the real cut-outs come from product photos supplied by the project author. They are fine for a private college demo, but do not publish them in a public repository or claim them as your own work. For a public repo use your own photos or photos licensed for reuse (Pexels, Unsplash, Pixabay), or keep `assets/jewellery/` out of git.

## 3. Tech stack

| Part | Technology | Why |
|---|---|---|
| App framework | **Flutter / Dart** | one codebase → Android + iOS |
| Camera | `camera` | live preview + raw frame stream |
| Face detection | `google_mlkit_face_detection` (Google ML Kit) | fast, on-device; gives face box, head angles, ear landmarks |
| Drawing | Flutter `CustomPainter` (Canvas) | draws PNG jewellery over the preview at camera speed |
| Photo saving | `gal` | saves the captured look to the gallery |
| Typography | `google_fonts` | Cormorant Garamond (headings) + Jost (body) |
| Assets | transparent PNGs in `assets/jewellery/` | real photos cut out with `tools/cutout.py` (rembg), placeholders drawn by `tools/generate_jewellery_assets.py` |

## 4. How it works (the pipeline)

```
Camera frame ─► InputImage ─► ML Kit FaceDetector ─► TrackedFace ─► JewelleryPainter ─► drawn on screen
 (nv21/bgra)   (+rotation)     (box, roll, yaw,      (smoothed)     (anchor point, rotate,
                                ear landmarks)                        scale, draw PNG)
```

1. `tryon_screen.dart` starts the camera and receives frames from `startImageStream`.
2. `input_image_utils.dart` wraps each frame for ML Kit and tells it how the sensor is rotated.
3. `face_tracker.dart` runs the detector (one frame at a time – extra frames are dropped so the UI never lags), picks the biggest face and **smooths** the result so jewellery doesn't jitter.
4. `coordinate_mapper.dart` converts ML Kit's image coordinates into screen coordinates (scale + rotation + mirror for the selfie camera).
5. `jewellery_painter.dart` decides *where* each type attaches **relative to the face box**, so it works for any face size or distance:
   - earring → ear landmark (or estimated from the face box when ML Kit can't see the ear) + a little lower for the lobe
   - necklace → bottom of the face box (chin) + offset, width = fraction of face width
   - tikka → top of the face box, height = fraction of face height

   Every image has an **anchor** – the point of the picture that gets pinned to the body (centre of a stud, top of a chain …). The painter rotates by the head roll, squeezes by `cos(yaw)`, mirrors the image for the second ear if the design is asymmetric, and draws it with `drawImageRect`.
6. The **shutter** wraps the camera + overlay in a `RepaintBoundary`, converts it to a PNG with `toImage` and saves it with `Gal.putImageBytes`.

## 5. Folder structure

```
aabhushan_tryon/
├── pubspec.yaml                  # dependencies + assets (like build.gradle)
├── assets/jewellery/*.png        # 15 transparent jewellery sprites (5 real, 10 drawn)
├── tools/cutout.py               # photo → transparent sprite (background removal)
├── tools/generate_jewellery_assets.py   # draws the placeholder sprites
├── test/widget_test.dart         # unit tests (catalogue, anchors, price formatting)
└── lib/
    ├── main.dart                 # app entry
    ├── theme/app_theme.dart      # colours + fonts  ← change the look here
    ├── models/jewellery_item.dart
    ├── data/catalog.dart         # the product list – add products here
    ├── screens/
    │   ├── home_screen.dart      # hero, filters, grid
    │   ├── tryon_screen.dart     # camera + overlay + picker + shutter
    │   └── product_screen.dart   # detail page for rings & bangles
    ├── services/
    │   ├── face_tracker.dart     # ML Kit + smoothing
    │   ├── image_loader.dart     # PNG → ui.Image cache
    │   └── wishlist.dart         # saved hearts (in memory)
    ├── utils/
    │   ├── input_image_utils.dart
    │   ├── coordinate_mapper.dart
    │   └── format.dart           # ₹1,23,456 formatting
    └── widgets/
        ├── jewellery_painter.dart  # the AR drawing code
        ├── heart_button.dart
        └── pill_chip.dart
```

## 6. Design

| Token | Value | Used for |
|---|---|---|
| Cream | `#FAF5EE` | backgrounds |
| Blush | `#F3DDD6` | cards and thumbnails (makes pearls and gold stand out) |
| Champagne gold | `#C9A66B` | outlines, selected ring |
| Deep gold | `#9A7740` | prices, small labels |
| Emerald | `#1F4D3A` | main buttons |
| Ink | `#2B2623` | text |

Headings use **Cormorant Garamond** (elegant serif), body text uses **Jost**. All colours and text styles live in `lib/theme/app_theme.dart`.

## 7. Setup & run

Install [Flutter](https://docs.flutter.dev/get-started/install) and Android Studio (Xcode on a Mac for iPhone). Check with `flutter doctor`.

```bash
cd aabhushan_tryon
flutter create --org com.yourname --project-name aabhushan_tryon --platforms=android,ios .
flutter pub get
```

(`flutter create .` never overwrites your `lib/`, so it is safe to run on this folder.)

### Android – edits
1. `android/app/build.gradle.kts` (or `build.gradle`): set `minSdk = 24`.
2. `android/app/src/main/AndroidManifest.xml` – add above `<application>`:
   ```xml
   <uses-permission android:name="android.permission.CAMERA" />
   <uses-feature android:name="android.hardware.camera" android:required="false" />
   <!-- fonts are downloaded the first time the app runs -->
   <uses-permission android:name="android.permission.INTERNET" />
   <!-- saving the photo on Android 9 and older -->
   <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29" />
   ```

### iOS – edits (needs a Mac + Xcode)
1. `ios/Runner/Info.plist`: add
   ```xml
   <key>NSCameraUsageDescription</key>
   <string>The camera is used to show jewellery on your face.</string>
   <key>NSMicrophoneUsageDescription</key>
   <string>Not used, required by the camera plugin.</string>
   <key>NSPhotoLibraryAddUsageDescription</key>
   <string>Save your try-on photos to your photo library.</string>
   ```
2. Set the iOS deployment target to **15.5** (and `platform :ios, '15.5'` in `ios/Podfile`). Also read the iOS notes on the
   [google_mlkit_face_detection](https://pub.dev/packages/google_mlkit_face_detection) page.
   Test on a **real iPhone** – the camera does not work in the simulator.

### Run
```bash
flutter run            # with an Android phone (USB debugging on) or an iPhone connected
flutter test           # unit tests
```
Use a **real phone**; emulators have no real face to detect.

## 8. Kotlin → Dart cheat sheet (you already know Kotlin)

| Kotlin / Android | Dart / Flutter |
|---|---|
| `val x = 5` / `var x = 5` | `final x = 5;` / `var x = 5;` |
| `fun add(a: Int, b: Int): Int` | `int add(int a, int b)` |
| `String?`, `?.`, `?:` | `String?`, `?.`, `??` |
| `lateinit var` | `late` |
| `data class` | class with `final` fields + `const` constructor |
| `enum class` + `when` | `enum` + `switch` (expression form in Dart 3) |
| coroutines `suspend` / `launch` | `async` / `await` / `Future` |
| `Flow` / `LiveData` | `Stream` / `ValueNotifier` / `ChangeNotifier` |
| XML layout files | widget tree written in Dart (like Jetpack Compose) |
| `RecyclerView` | `ListView.builder` / `GridView` |
| `onCreate` / `onDestroy` | `initState` / `dispose` |
| `startActivity(Intent)` | `Navigator.push` |
| `Canvas` in `onDraw` | `CustomPainter.paint` |
| `build.gradle` dependencies | `pubspec.yaml` |

## 9. Add your own jewellery

1. Get a product photo on a plain background, shot straight on, one piece per photo (for earrings, one single earring). Models wearing the piece are hard to cut out cleanly – product shots work best.
2. Turn it into a transparent sprite with the included tool (needs Python):
   ```bash
   pip install "rembg[cpu]" pillow scipy numpy
   python tools/cutout.py photo.jpg assets/jewellery/my_piece.png
   ```
   If the photo shows several pieces, run `python tools/cutout.py photo.jpg x --list` to see them numbered, then keep the one you want with `--piece 2`. For thin wire pieces add `--hole-area 0 --alpha-cut 110`. The first run downloads a ~180 MB model once.
3. Add an entry in `lib/data/catalog.dart` and tune it on a real face:
   - `anchorX`, `anchorY` – which point of the image is pinned to the body (0..1). Studs: the middle. Chains: the top (`0.5, 0`).
   - `sizeFactor` – earring/tikka: height as a fraction of the face height; necklace: width as a fraction of the face width.
   - `yOffset` – shifts it down (earring: from the lobe, necklace: from the chin).
   - `mirrorSecond: true` – flips the image on the second ear (for asymmetric designs like the leaf).

Other ways to cut out a photo: remove.bg, Canva's background remover, Photoshop. Only use photos you own or that are licensed for reuse (e.g. Unsplash / Pexels / Pixabay).

