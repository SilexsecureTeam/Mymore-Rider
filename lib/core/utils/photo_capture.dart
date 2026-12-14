import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Lets the rider pick a package/delivery photo from the camera or, as a
/// fallback, their photo library — camera hardware isn't available on
/// iOS/Android simulators, and even on real devices the picker can fail
/// (permission denial, a second concurrent request, etc.), so every path
/// here is wrapped to fail gracefully instead of throwing.
Future<Uint8List?> pickDeliveryPhoto(BuildContext context) async {
  // Proof photos must be taken live; picking an old image from the gallery
  // would defeat the point. Debug builds keep the gallery so the flow can
  // still be exercised on simulators, which have no camera.
  final ImageSource? source = kDebugMode
      ? await showModalBottomSheet<ImageSource>(
          context: context,
          backgroundColor: Colors.transparent,
          builder: (context) => const _PhotoSourceSheet(),
        )
      : ImageSource.camera;
  if (source == null) return null;

  try {
    // Downscale: full-resolution photos are 3-6 MB and the API rejects them
    // ("The photos.0 failed to upload" — PHP upload_max_filesize is 2 MB by
    // default). 1600px at q70 is a few hundred KB and plenty for proof.
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 70,
    );
    if (picked == null) return null;
    return await picked.readAsBytes();
  } catch (e) {
    if (context.mounted) {
      final reason = source == ImageSource.camera
          ? 'Camera unavailable (simulators have no camera) — try "Choose from Gallery" instead.'
          : "Couldn't open the photo library.";
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(reason)));
    }
    return null;
  }
}

class _PhotoSourceSheet extends StatelessWidget {
  const _PhotoSourceSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.camera_alt_outlined,
                color: AppColors.primary,
              ),
              title: const Text('Take Photo', style: AppTextStyles.body),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppColors.primary,
              ),
              title: const Text(
                'Choose from Gallery',
                style: AppTextStyles.body,
              ),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
  }
}

/// Android can kill the app while the camera app is open (common on
/// low-memory phones); the photo then arrives on the next launch instead of
/// to the original pick call. Returns that photo, if any.
Future<Uint8List?> recoverLostPhoto() async {
  if (!Platform.isAndroid) return null;
  try {
    final lost = await ImagePicker().retrieveLostData();
    final file = lost.file ?? lost.files?.firstOrNull;
    if (lost.isEmpty || file == null) return null;
    return await file.readAsBytes();
  } catch (_) {
    return null;
  }
}
