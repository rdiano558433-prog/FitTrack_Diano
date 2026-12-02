import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../core/config.dart';

/// Uploads images to the existing Cloudinary account through a restricted
/// unsigned upload preset. The Cloudinary API secret is never in the app.
class CloudinaryService {
  static final _picker = ImagePicker();

  static Future<XFile?> pick() => _picker.pickImage(
    source: ImageSource.gallery,
    maxWidth: 1600,
    imageQuality: 85,
  );

  /// Returns the `secure_url` of the uploaded image.
  static Future<String> upload(XFile file, {required String folder}) async {
    if (AppConfig.cloudinaryCloudName.isEmpty ||
        AppConfig.cloudinaryUploadPreset.isEmpty) {
      throw StateError(
        'Cloudinary is not configured. Run with '
        '--dart-define=CLOUDINARY_CLOUD_NAME=your_cloud_name and '
        '--dart-define=CLOUDINARY_UPLOAD_PRESET=your_unsigned_preset.',
      );
    }

    final Uint8List bytes = await file.readAsBytes();
    if (bytes.lengthInBytes > 8 * 1024 * 1024) {
      throw Exception('Image must be smaller than 8 MB.');
    }
    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/${AppConfig.cloudinaryCloudName}/image/upload',
    );
    final req = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = AppConfig.cloudinaryUploadPreset
      ..fields['folder'] = 'fittrack/$folder'
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: file.name),
      );
    final res = await http.Response.fromStream(await req.send());
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) {
      throw Exception(
        'Image upload failed: ${(body['error'] as Map?)?['message'] ?? res.reasonPhrase}',
      );
    }
    return body['secure_url'] as String;
  }

  /// Picks and uploads in one step. Returns null if the user cancelled.
  static Future<String?> pickAndUpload({required String folder}) async {
    final f = await pick();
    if (f == null) return null;
    return upload(f, folder: folder);
  }

  /// Cloudinary on-the-fly transformation for thumbnails.
  static String thumb(String url, {int w = 400, int h = 300}) {
    if (!url.contains('/upload/')) return url;
    return url.replaceFirst(
      '/upload/',
      '/upload/c_fill,w_$w,h_$h,q_auto,f_auto/',
    );
  }
}
