import 'dart:io';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';

/// Converts points from ML Kit's image space into the coordinate space of the
/// on-screen camera preview (where we draw the jewellery).
///
/// Three things have to be handled:
///  1. Scale  - the camera frame (e.g. 480x640) is shown at a different size.
///  2. Rotation - on Android the raw frame is sideways, so width/height swap.
///  3. Mirroring - the front camera preview is a mirror image on Android.
///     (On iOS the camera plugin already mirrors the frames themselves.)
class CoordinateMapper {
  CoordinateMapper({
    required this.canvasSize,
    required this.imageSize,
    required this.rotation,
    required this.lens,
  });

  final Size canvasSize;
  final Size imageSize;
  final InputImageRotation rotation;
  final CameraLensDirection lens;

  bool get mirrored =>
      Platform.isAndroid && lens == CameraLensDirection.front;

  bool get _swapped =>
      rotation == InputImageRotation.rotation90deg ||
      rotation == InputImageRotation.rotation270deg;

  // Size of the frame as ML Kit reports coordinates for it.
  double get _sourceWidth =>
      _swapped && !Platform.isIOS ? imageSize.height : imageSize.width;
  double get _sourceHeight =>
      _swapped && !Platform.isIOS ? imageSize.width : imageSize.height;

  Offset map(Offset p) {
    final x = p.dx * canvasSize.width / _sourceWidth;
    final y = p.dy * canvasSize.height / _sourceHeight;
    return Offset(mirrored ? canvasSize.width - x : x, y);
  }

  Rect mapRect(Rect r) => Rect.fromPoints(map(r.topLeft), map(r.bottomRight));
}
