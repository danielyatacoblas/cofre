import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Re-encodes a receipt photo as a downscaled JPEG with no metadata.
///
/// Decoding and re-encoding drops EXIF (GPS position, device model, time)
/// because only pixels are written back. Returns null if the bytes are not
/// an image.
Uint8List? sanitizeReceiptImage(
  Uint8List bytes, {
  int maxSide = 1600,
  int quality = 80,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  // Apply the EXIF orientation to the pixels before the tag is dropped.
  var image = img.bakeOrientation(decoded);
  if (image.width > maxSide || image.height > maxSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: maxSide)
        : img.copyResize(image, height: maxSide);
  }
  image.exif = img.ExifData();
  return img.encodeJpg(image, quality: quality);
}

/// True if the JPEG carries an EXIF (APP1) segment.
bool jpegHasExif(Uint8List jpeg) {
  var i = 2; // skip SOI
  while (i + 4 <= jpeg.length && jpeg[i] == 0xFF) {
    final marker = jpeg[i + 1];
    if (marker == 0xDA) return false; // start of scan: no more headers
    final len = (jpeg[i + 2] << 8) | jpeg[i + 3];
    if (marker == 0xE1 &&
        i + 10 <= jpeg.length &&
        String.fromCharCodes(jpeg.sublist(i + 4, i + 8)) == 'Exif') {
      return true;
    }
    i += 2 + len;
  }
  return false;
}
