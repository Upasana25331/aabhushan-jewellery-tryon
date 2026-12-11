import 'dart:io';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';

import '../data/catalog.dart';
import '../models/jewellery_item.dart';
import '../services/face_tracker.dart';
import '../services/image_loader.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/input_image_utils.dart';
import '../widgets/heart_button.dart';
import '../widgets/jewellery_painter.dart';
import '../widgets/pill_chip.dart';

class TryOnScreen extends StatefulWidget {
  const TryOnScreen({super.key, required this.initialItem});

  final JewelleryItem initialItem;

  @override
  State<TryOnScreen> createState() => _TryOnScreenState();
}

class _TryOnScreenState extends State<TryOnScreen> with WidgetsBindingObserver {
  final FaceTracker _tracker = FaceTracker();
  final GlobalKey _shotKey = GlobalKey(); // what the "photo" captures

  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  CameraLensDirection _lens = CameraLensDirection.front;

  late JewelleryItem _item = widget.initialItem;
  ui.Image? _image;
  String? _error;
  bool _switching = false;
  bool _flash = false;
  bool _saving = false;

  // ------------------------------------------------------------------ setup

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Portrait only keeps the camera / face coordinate maths simple.
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _loadImage(_item);
    _startCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _tracker.dispose();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Release the camera when the app goes to the background.
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _stopCamera();
    } else if (state == AppLifecycleState.resumed && _controller == null) {
      _startCamera();
    }
  }

  Future<void> _loadImage(JewelleryItem item) async {
    final img = await ImageLoader.load(item.asset);
    if (!mounted || _item.id != item.id) return; // user already picked another
    setState(() => _image = img);
  }

  // ----------------------------------------------------------------- camera

  Future<void> _startCamera() async {
    try {
      if (_cameras.isEmpty) _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) setState(() => _error = 'No camera found on this device.');
        return;
      }
      final description = _cameras.firstWhere(
        (c) => c.lensDirection == _lens,
        orElse: () => _cameras.first,
      );
      final controller = CameraController(
        description,
        ResolutionPreset.medium, // 480p is plenty for face tracking and fast
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      await controller.startImageStream(
        (image) => _onCameraImage(image, controller, description),
      );
      if (mounted) setState(() => _error = null);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.code.startsWith('CameraAccess')
            ? 'Camera permission was denied.\nPlease allow camera access in '
                'Settings to use the try-on.'
            : 'Camera error: ${e.description ?? e.code}';
      });
    }
  }

  Future<void> _stopCamera() async {
    final controller = _controller;
    if (controller == null) return;
    _controller = null;
    if (mounted) setState(() {});
    // Let the UI drop the preview before the controller is disposed.
    await WidgetsBinding.instance.endOfFrame;
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (_) {}
    await controller.dispose();
  }

  Future<void> _switchCamera() async {
    if (_switching || _controller == null) return;
    _switching = true;
    _lens = _lens == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;
    await _stopCamera();
    _tracker.reset();
    await _startCamera();
    _switching = false;
  }

  void _onCameraImage(
    CameraImage image,
    CameraController controller,
    CameraDescription camera,
  ) {
    if (_tracker.busy) return; // still working on the previous frame: drop this one
    final input = inputImageFromCameraImage(
      image: image,
      camera: camera,
      deviceOrientation: controller.value.deviceOrientation,
    );
    if (input == null) return;
    _tracker.process(input);
  }

  // ---------------------------------------------------------------- capture

  /// Saves exactly what is on screen (camera + jewellery) to the gallery.
  Future<void> _capture() async {
    if (_saving) return;
    final boundary =
        _shotKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    _saving = true;
    setState(() => _flash = true);
    Future.delayed(const Duration(milliseconds: 160), () {
      if (mounted) setState(() => _flash = false);
    });
    try {
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('empty image');
      await Gal.putImageBytes(
        data.buffer.asUint8List(),
        name: 'aabhushan_${DateTime.now().millisecondsSinceEpoch}',
      );
      _toast('Saved to your gallery');
    } catch (e) {
      debugPrint('Capture failed: $e');
      _toast('Could not save the photo. Check gallery permission.');
    } finally {
      _saving = false;
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // --------------------------------------------------------------------- UI

  void _selectItem(JewelleryItem item) {
    setState(() => _item = item);
    _loadImage(item);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(32)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: Colors.black),
                  RepaintBoundary(key: _shotKey, child: _buildCamera()),
                  IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _flash ? 0.85 : 0,
                      duration: const Duration(milliseconds: 120),
                      child: const ColoredBox(color: Colors.white),
                    ),
                  ),
                  _buildTopBar(),
                  if (_controller != null) _buildShutter(),
                ],
              ),
            ),
          ),
          _buildBottomPanel(),
        ],
      ),
    );
  }

  Widget _buildCamera() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography, color: Colors.white54, size: 56),
              const SizedBox(height: 16),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: bodyStyle(size: 16, color: Colors.white70),
              ),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.gold,
                    foregroundColor: AppColors.ink),
                onPressed: () {
                  setState(() => _error = null);
                  _startCamera();
                },
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(
          child: CircularProgressIndicator(color: AppColors.gold));
    }

    // Show the preview full-screen ("cover"). The painter sits INSIDE the
    // preview, so it is scaled together with the video and stays aligned.
    const previewWidth = 360.0;
    final previewHeight = previewWidth * controller.value.aspectRatio;
    return ClipRect(
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: previewWidth,
            height: previewHeight,
            child: CameraPreview(
              controller,
              child: CustomPaint(
                painter: JewelleryPainter(
                  tracker: _tracker,
                  item: _item,
                  image: _image,
                  lens: _lens,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final style = IconButton.styleFrom(backgroundColor: AppColors.frostButton);
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    style: style,
                    color: AppColors.ink,
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  HeartButton(itemId: _item.id, filled: true),
                  const SizedBox(width: 8),
                  IconButton(
                    style: style,
                    color: AppColors.ink,
                    icon: const Icon(Icons.cameraswitch_outlined),
                    onPressed: _switchCamera,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _buildFaceHint(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShutter() {
    return Positioned(
      bottom: 20,
      left: 0,
      right: 0,
      child: Center(
        child: GestureDetector(
          onTap: _capture,
          child: Container(
            width: 72,
            height: 72,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
            ),
            child: const DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomPanel() {
    final items = itemsOfType(_item.type);
    final tryOnTypes =
        JewelleryType.values.where((t) => t.canTryOn).toList();
    return Container(
      color: AppColors.cream,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    _item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: displayStyle(size: 25),
                  ),
                ),
                Text(
                  formatInr(_item.priceInr),
                  style: bodyStyle(
                    size: 17,
                    color: AppColors.goldDark,
                    weight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final type in tryOnTypes)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: PillChip(
                        label: type.label,
                        selected: _item.type == type,
                        onTap: () {
                          if (_item.type != type) {
                            _selectItem(itemsOfType(type).first);
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (context, index) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final it = items[i];
                  final selected = it.id == _item.id;
                  return GestureDetector(
                    onTap: () => _selectItem(it),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 76,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.blush,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected ? AppColors.gold : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: Image.asset(it.asset, fit: BoxFit.contain),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  /// "Looking for your face..." message that disappears once a face is found.
  Widget _buildFaceHint() {
    return ValueListenableBuilder<TrackedFace?>(
      valueListenable: _tracker.face,
      builder: (context, face, child) {
        return AnimatedOpacity(
          opacity: face == null ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.frostButton,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Looking for your face... hold the phone at eye level',
              style: bodyStyle(size: 12.5),
            ),
          ),
        );
      },
    );
  }
}
