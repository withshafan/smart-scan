import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:image/image.dart' as img;
import '../models/document.dart';

class ExportService {
  /// Generates a perfect PDF – auto‑trims white borders from every image.
  Future<File> generatePdf(
    List<Document> documents, {
    String fileName = 'document',
  }) async {
    final pdf = pw.Document();

    for (final doc in documents) {
      for (final path in doc.images) {
        final file = File(path);
        if (!await file.exists()) continue;

        final bytes = await file.readAsBytes();

        // Auto‑crop to content
        final trimmedBytes = _trimBorder(bytes);
        final image = pw.MemoryImage(trimmedBytes);

        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: pw.EdgeInsets.zero,
            build: (context) {
              return pw.Container(
                color: PdfColors.white,
                child: pw.Center(
                  child: pw.Image(image, fit: pw.BoxFit.contain),
                ),
              );
            },
          ),
        );
      }
    }

    final safeName = fileName.replaceAll(RegExp(r'[\/\\?%*:|"<>]'), '_');
    final dir = await getApplicationDocumentsDirectory();
    final output = File('${dir.path}/$safeName.pdf');
    await output.writeAsBytes(await pdf.save());
    return output;
  }

  Future<void> shareFile(File file) async {
    await Share.shareXFiles([XFile(file.path)]);
  }

  // ---------------------------------------------------------------------------
  //  Remove white/light borders – returns the cropped JPEG bytes
  // ---------------------------------------------------------------------------
  Uint8List _trimBorder(Uint8List bytes) {
    try {
      final original = img.decodeImage(bytes);
      if (original == null) return bytes;

      final width = original.width;
      final height = original.height;

      int minX = width, minY = height, maxX = 0, maxY = 0;
      const threshold = 240; // near‑white

      for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
          final pixel = original.getPixel(x, y);
          final r = pixel.r.toInt();
          final g = pixel.g.toInt();
          final b = pixel.b.toInt();

          if (r < threshold || g < threshold || b < threshold) {
            if (x < minX) minX = x;
            if (x > maxX) maxX = x;
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
          }
        }
      }

      if (minX > maxX || minY > maxY) return bytes;

      minX = (minX - 1).clamp(0, width - 1);
      minY = (minY - 1).clamp(0, height - 1);
      maxX = (maxX + 1).clamp(0, width - 1);
      maxY = (maxY + 1).clamp(0, height - 1);

      final cropped = img.copyCrop(
        original,
        x: minX,
        y: minY,
        width: maxX - minX + 1,
        height: maxY - minY + 1,
      );

      final croppedBytes = img.encodeJpg(cropped, quality: 95);
      return Uint8List.fromList(croppedBytes);
    } catch (_) {
      return bytes;
    }
  }
}
