import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../theme/js.dart';

/// Photos are shown 3:4 (portrait) on cards and profiles, so they are cropped to that on the phone.
const double kPhotoAspect = 3 / 4;

/// Tips, then gallery or camera, then a 3:4 crop. Returns the cropped file, or null when cancelled.
/// With [source] given the tips are skipped.
Future<File?> pickProfilePhoto(BuildContext context, {ImageSource? source}) async {
  source ??= await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => const _PhotoTipsSheet(),
  );
  if (source == null) return null;
  final picked = await ImagePicker().pickImage(source: source, maxWidth: 2200, maxHeight: 2200, imageQuality: 92);
  if (picked == null) return null;
  final bytes = await picked.readAsBytes();
  if (!context.mounted) return null;
  final cropped = await Navigator.of(context, rootNavigator: true).push<Uint8List>(
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => PhotoCropScreen(image: bytes)),
  );
  if (cropped == null) return null;
  final file = File('${Directory.systemTemp.path}/abhyasi_photo_${DateTime.now().millisecondsSinceEpoch}.jpg');
  await file.writeAsBytes(cropped, flush: true);
  return file;
}

class _PhotoTipsSheet extends StatelessWidget {
  const _PhotoTipsSheet();

  @override
  Widget build(BuildContext context) {
    Widget tip(IconData icon, String text, bool good) => Expanded(
          child: Column(children: [
            Container(
              height: 64,
              width: double.infinity,
              decoration: BoxDecoration(
                color: good ? const Color(0xFFEAF6EE) : Js.redSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Stack(alignment: Alignment.center, children: [
                Icon(icon, size: 30, color: good ? Js.green : Js.red),
                Positioned(
                  right: 6,
                  top: 6,
                  child: Icon(good ? Icons.check_circle : Icons.cancel, size: 16, color: good ? Js.green : Js.red),
                ),
              ]),
            ),
            const SizedBox(height: 6),
            Text(text,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: Js.text, height: 1.2)),
          ]),
        );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Js.line, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 16),
          const Text('Add a photo that gets noticed', style: Js.h2),
          const SizedBox(height: 4),
          const Text('Profiles with a clear photo get many more interests.', style: Js.small),
          const SizedBox(height: 18),
          const Text('Do', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Js.green)),
          const SizedBox(height: 8),
          Row(children: [
            tip(Icons.face_retouching_natural, 'Clear, front\nfacing', true),
            const SizedBox(width: 10),
            tip(Icons.person_outline, 'Only you in\nthe photo', true),
            const SizedBox(width: 10),
            tip(Icons.wb_sunny_outlined, 'Good light,\nrecent photo', true),
          ]),
          const SizedBox(height: 16),
          const Text("Don't", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Js.red)),
          const SizedBox(height: 8),
          Row(
              children: [
            tip(Icons.blur_on, 'Blurred or\ndark', false),
            tip(Icons.groups_outlined, 'Group\nphoto', false),
            tip(Icons.face_6_outlined, 'Side face or\nsunglasses', false),
            tip(Icons.branding_watermark_outlined, 'Watermark\nor text', false),
          ].expand((w) => [w, const SizedBox(width: 8)]).toList()
                ..removeLast()),
          const SizedBox(height: 12),
          const Text('After choosing, you can zoom and move the photo so it fits the frame.',
              style: TextStyle(fontSize: 12.5, color: Js.muted)),
          const SizedBox(height: 18),
          JsButton('Choose from Gallery', onPressed: () => Navigator.pop(context, ImageSource.gallery)),
          const SizedBox(height: 10),
          JsButton('Take a Photo', outlined: true, onPressed: () => Navigator.pop(context, ImageSource.camera)),
        ]),
      ),
    );
  }
}

/// Move and zoom the photo inside a fixed 3:4 frame, the shape it is shown in.
class PhotoCropScreen extends StatefulWidget {
  final Uint8List image;
  const PhotoCropScreen({super.key, required this.image});

  @override
  State<PhotoCropScreen> createState() => _PhotoCropScreenState();
}

class _PhotoCropScreenState extends State<PhotoCropScreen> {
  final _crop = CropController();
  bool _ready = false;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Adjust Photo', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
      ),
      body: Column(children: [
        Expanded(
          child: Crop(
            image: widget.image,
            controller: _crop,
            aspectRatio: kPhotoAspect,
            interactive: true,
            fixCropRect: true,
            initialRectBuilder: InitialRectBuilder.withBuilder((viewport, image) {
              final w = math.min(viewport.width * 0.88, viewport.height * 0.9 * kPhotoAspect);
              return Rect.fromCenter(center: viewport.center, width: w, height: w / kPhotoAspect);
            }),
            baseColor: Colors.black,
            maskColor: Colors.black.withValues(alpha: 0.6),
            cornerDotBuilder: (size, edge) => const SizedBox.shrink(),
            progressIndicator: const CircularProgressIndicator(color: Colors.white),
            onStatusChanged: (s) {
              final ready = s == CropStatus.ready;
              if (ready != _ready && mounted) setState(() => _ready = ready);
            },
            onCropped: (result) {
              switch (result) {
                case CropSuccess(:final croppedImage):
                  Navigator.pop(context, croppedImage);
                case CropFailure():
                  setState(() => _busy = false);
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Could not crop this photo. Please try another one.')));
              }
            },
          ),
        ),
        Container(
          color: Colors.black,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: SafeArea(
            top: false,
            child: Column(children: [
              const Text('Pinch to zoom and drag to place your face in the frame',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 13.5)),
              const SizedBox(height: 14),
              JsButton('Use Photo',
                  busy: _busy,
                  onPressed: !_ready
                      ? null
                      : () {
                          setState(() => _busy = true);
                          _crop.crop();
                        }),
            ]),
          ),
        ),
      ]),
    );
  }
}
