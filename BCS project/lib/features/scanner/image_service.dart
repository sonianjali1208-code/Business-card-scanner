import 'package:image_picker/image_picker.dart';

class ImageService {
  final ImagePicker _picker = ImagePicker();

  // Capture business card
  Future<XFile?> captureCard() async {
    return _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 95,
      maxWidth: 2400,
      maxHeight: 2400,
    );
  }

  // Select business card from gallery
  Future<XFile?> pickFromGallery() async {
    return _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 95,
      maxWidth: 2400,
      maxHeight: 2400,
    );
  }
}
