import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// What we know about the user's face in one camera frame.
/// All positions are in ML Kit image space (not screen space yet).
class TrackedFace {
  const TrackedFace({
    required this.box,
    required this.rollDeg,
    required this.yawDeg,
    required this.ears,
    required this.imageSize,
    required this.rotation,
  });

  final Rect box;

  /// Head tilt (ear towards shoulder), degrees.
  final double rollDeg;

  /// Head turn (left / right), degrees.
  final double yawDeg;

  /// Ear landmarks ML Kit managed to find (0, 1 or 2 points, sorted by x).
  final List<Offset> ears;

  final Size imageSize;
  final InputImageRotation rotation;
}

/// Runs ML Kit face detection on camera frames and publishes a smoothed
/// [TrackedFace] through [face]. The painter listens to that notifier, so the
/// widget tree is not rebuilt for every frame.
class FaceTracker {
  FaceTracker()
      : _detector = FaceDetector(
          options: FaceDetectorOptions(
            enableLandmarks: true, // ear positions
            performanceMode: FaceDetectorMode.fast,
            minFaceSize: 0.2,
          ),
        );

  final FaceDetector _detector;
  final ValueNotifier<TrackedFace?> face = ValueNotifier<TrackedFace?>(null);

  bool _busy = false;
  bool _disposed = false;
  int _misses = 0;

  /// Keep showing the last position for a few frames when detection blinks.
  static const int _missTolerance = 6;

  /// 0..1 - higher follows the face faster, lower is smoother.
  static const double _smoothing = 0.5;

  bool get busy => _busy;

  Future<void> process(InputImage input) async {
    if (_busy || _disposed) return;
    _busy = true;
    try {
      final faces = await _detector.processImage(input);
      if (_disposed) return;

      if (faces.isEmpty) {
        if (++_misses > _missTolerance) face.value = null;
        return;
      }
      _misses = 0;

      // If several people are in view, track the biggest (closest) face.
      final f = faces.reduce((a, b) =>
          _area(a.boundingBox) >= _area(b.boundingBox) ? a : b);
      final meta = input.metadata!;

      final ears = <Offset>[];
      for (final type in [FaceLandmarkType.leftEar, FaceLandmarkType.rightEar]) {
        final p = f.landmarks[type]?.position;
        if (p != null) ears.add(Offset(p.x.toDouble(), p.y.toDouble()));
      }
      ears.sort((a, b) => a.dx.compareTo(b.dx));

      var next = TrackedFace(
        box: f.boundingBox,
        rollDeg: f.headEulerAngleZ ?? 0,
        yawDeg: f.headEulerAngleY ?? 0,
        ears: ears,
        imageSize: meta.size,
        rotation: meta.rotation,
      );

      final prev = face.value;
      if (prev != null &&
          prev.imageSize == next.imageSize &&
          prev.rotation == next.rotation) {
        next = _blend(prev, next);
      }
      face.value = next;
    } catch (e) {
      debugPrint('Face detection failed: $e');
    } finally {
      _busy = false;
    }
  }

  void reset() {
    _misses = 0;
    face.value = null;
  }

  Future<void> dispose() async {
    _disposed = true;
    face.dispose();
    await _detector.close();
  }

  // ---- smoothing helpers (removes jitter so jewellery doesn't shake) ----

  static double _area(Rect r) => r.width * r.height;

  static double _lerp(double a, double b) => a + (b - a) * _smoothing;

  static TrackedFace _blend(TrackedFace a, TrackedFace b) {
    final sameEars = a.ears.length == b.ears.length;
    return TrackedFace(
      box: Rect.fromLTRB(
        _lerp(a.box.left, b.box.left),
        _lerp(a.box.top, b.box.top),
        _lerp(a.box.right, b.box.right),
        _lerp(a.box.bottom, b.box.bottom),
      ),
      rollDeg: _lerp(a.rollDeg, b.rollDeg),
      yawDeg: _lerp(a.yawDeg, b.yawDeg),
      ears: sameEars
          ? [
              for (var i = 0; i < b.ears.length; i++)
                Offset(_lerp(a.ears[i].dx, b.ears[i].dx),
                    _lerp(a.ears[i].dy, b.ears[i].dy)),
            ]
          : b.ears,
      imageSize: b.imageSize,
      rotation: b.rotation,
    );
  }
}
