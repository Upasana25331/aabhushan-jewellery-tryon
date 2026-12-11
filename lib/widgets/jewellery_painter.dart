import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../models/jewellery_item.dart';
import '../services/face_tracker.dart';
import '../utils/coordinate_mapper.dart';

/// Draws the selected jewellery on top of the camera preview.
///
/// Idea: every frame we know the face box, the head tilt (roll) and the head
/// turn (yaw). We pick an attachment point for the jewellery relative to the
/// face, rotate/scale the PNG to match and draw it. The point of the image that
/// is pinned to the body is the item's anchor (anchorX / anchorY).
class JewelleryPainter extends CustomPainter {
  JewelleryPainter({
    required this.tracker,
    required this.item,
    required this.image,
    required this.lens,
  }) : super(repaint: tracker.face);

  final FaceTracker tracker;
  final JewelleryItem item;
  final ui.Image? image;
  final CameraLensDirection lens;

  @override
  void paint(Canvas canvas, Size size) {
    final face = tracker.face.value;
    final img = image;
    if (face == null || img == null || !item.type.canTryOn) return;

    final mapper = CoordinateMapper(
      canvasSize: size,
      imageSize: face.imageSize,
      rotation: face.rotation,
      lens: lens,
    );

    final box = mapper.mapRect(face.box);
    final faceW = box.width;
    final faceH = box.height;
    if (faceW <= 0 || faceH <= 0) return;

    // Head tilt in screen space. ML Kit reports counter-clockwise as positive;
    // a mirrored preview flips that. (If the jewellery tilts the wrong way on
    // your phone, flip the sign here.)
    final roll = face.rollDeg * math.pi / 180 * (mapper.mirrored ? 1 : -1);
    final cosR = math.cos(roll);
    final sinR = math.sin(roll);

    // A point given in "face units" (-0.5..0.5 across the face box), rotated
    // with the head so it stays glued to the same spot on the face.
    Offset local(double dx, double dy) {
      final x = dx * faceW;
      final y = dy * faceH;
      return box.center + Offset(x * cosR - y * sinR, x * sinR + y * cosR);
    }

    // When the head turns, things appear narrower.
    final yawRad = face.yawDeg * math.pi / 180;
    final squash = math.max(0.55, math.cos(yawRad));

    switch (item.type) {
      case JewelleryType.earring:
        _paintEarrings(canvas, img, face, mapper, box, local, roll, squash);
      case JewelleryType.necklace:
        final w = faceW * item.sizeFactor;
        final h = w * img.height / img.width;
        _drawSprite(
          canvas,
          img,
          anchor: local(0, 0.5 + item.yOffset),
          width: w,
          height: h,
          angle: roll,
          scaleX: 0.8 + 0.2 * math.cos(yawRad),
        );
      case JewelleryType.tikka:
        final h = faceH * item.sizeFactor;
        final w = h * img.width / img.height;
        _drawSprite(
          canvas,
          img,
          anchor: local(0, -0.5 + item.yOffset),
          width: w,
          height: h,
          angle: roll,
          scaleX: squash,
        );
      case JewelleryType.hand:
        break; // catalogue only
    }
  }

  void _paintEarrings(
    Canvas canvas,
    ui.Image img,
    TrackedFace face,
    CoordinateMapper mapper,
    Rect box,
    Offset Function(double, double) local,
    double roll,
    double squash,
  ) {
    final h = box.height * item.sizeFactor;
    final w = h * img.width / img.height;

    // Decide which detected ear is on the screen's left / right.
    Offset? leftEar;
    Offset? rightEar;
    for (final p in face.ears.map(mapper.map)) {
      if (p.dx < box.center.dx) {
        leftEar = p;
      } else {
        rightEar = p;
      }
    }
    // ML Kit often can't see ears on a front-facing face: estimate from the box.
    leftEar ??= local(-0.53, 0.05);
    rightEar ??= local(0.53, 0.05);

    // The landmark is the middle of the ear; the lobe is a bit lower
    // (in the direction of the tilted head).
    final lobe = Offset(-math.sin(roll), math.cos(roll)) *
        (box.height * (0.06 + item.yOffset));

    // Which way the face points on screen, to hide the ear that is turned away.
    final yaw = face.yawDeg;
    final facingScreenRight = mapper.mirrored ? yaw < 0 : yaw > 0;
    double opacityFor({required bool isRightEar}) {
      final isFarEar = isRightEar == facingScreenRight;
      if (!isFarEar) return 1;
      return (1 - (yaw.abs() - 15) / 20).clamp(0.0, 1.0);
    }

    for (final (ear, isRight) in [(leftEar, false), (rightEar, true)]) {
      _drawSprite(
        canvas,
        img,
        anchor: ear + lobe,
        width: w,
        height: h,
        angle: roll,
        scaleX: squash,
        flipX: item.mirrorSecond && isRight,
        opacity: opacityFor(isRightEar: isRight),
      );
    }
  }

  /// Draws [img] so that its anchor point sits on [anchor], rotated by [angle].
  void _drawSprite(
    Canvas canvas,
    ui.Image img, {
    required Offset anchor,
    required double width,
    required double height,
    required double angle,
    double scaleX = 1,
    bool flipX = false,
    double opacity = 1,
  }) {
    if (opacity <= 0) return;
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(255, 255, 255, opacity);

    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.rotate(angle);
    canvas.scale(flipX ? -scaleX : scaleX, 1);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromLTWH(-item.anchorX * width, -item.anchorY * height, width, height),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(JewelleryPainter old) =>
      old.item != item || old.image != image || old.lens != lens;
}
