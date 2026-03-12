// camera_service.dart
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';

class CameraService {
  static final ImagePicker _picker = ImagePicker();

  static Future<File?> takePhoto() async {
    try {
      // Check platform
      if (kIsWeb) {
        // For web platform
        print('Taking photo on web platform');
        final XFile? photo = await _picker.pickImage(
          source: ImageSource.camera,
          preferredCameraDevice: CameraDevice.rear,
          maxWidth: 1920,
          maxHeight: 1080,
          imageQuality: 90,
        );

        if (photo != null) {
          // For web, we can't create a File directly
          // We'll handle it differently in the main code
          return null;
        }
      } else {
        // For mobile platform - check permissions
        print('Taking photo on mobile platform');

        // Check camera permission
        PermissionStatus cameraStatus = await Permission.camera.status;
        if (cameraStatus.isDenied || cameraStatus.isRestricted) {
          cameraStatus = await Permission.camera.request();
          if (!cameraStatus.isGranted) {
            throw Exception('Camera permission denied');
          }
        }

        if (cameraStatus.isPermanentlyDenied) {
          throw Exception(
              'Camera permission permanently denied. Please enable it in settings.');
        }

        // Take photo
        final XFile? photo = await _picker.pickImage(
          source: ImageSource.camera,
          preferredCameraDevice: CameraDevice.rear,
          maxWidth: 1920,
          maxHeight: 1080,
          imageQuality: 90,
        );

        if (photo != null) {
          return File(photo.path);
        }
      }
    } catch (e) {
      print('Camera error: $e');
      rethrow;
    }
    return null;
  }

  static Future<File?> pickFromGallery() async {
    try {
      if (!kIsWeb) {
        // Check storage permission for mobile
        PermissionStatus storageStatus = await Permission.storage.status;
        if (storageStatus.isDenied || storageStatus.isRestricted) {
          storageStatus = await Permission.storage.request();
          if (!storageStatus.isGranted) {
            throw Exception('Storage permission denied');
          }
        }
      }

      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 90,
      );

      if (image != null) {
        return kIsWeb ? null : File(image.path);
      }
    } catch (e) {
      print('Gallery error: $e');
      rethrow;
    }
    return null;
  }
}
