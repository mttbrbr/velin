import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:velin/domain/contracts.dart';
import 'package:velin/domain/scan.dart';
import 'package:velin/infrastructure/export/streaming_pdf_writer.dart';

// 3x2 RGB and 2x3 grayscale baseline JPEGs.
const rgbJpeg =
    '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDABALDA4MChAODQ4SERATGCgaGBYWGDEjJR0oOjM9PDkzODdASFxOQERXRTc4UG1RV19iZ2hnPk1xeXBkeFxlZ2P/2wBDARESEhgVGC8aGi9jQjhCY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2NjY2P/wAARCAACAAMDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDkqKKK5T3j/9k=';
const grayJpeg =
    '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDABALDA4MChAODQ4SERATGCgaGBYWGDEjJR0oOjM9PDkzODdASFxOQERXRTc4UG1RV19iZ2hnPk1xeXBkeFxlZ2P/wAALCAADAAIBAREA/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/9oACAEBAAA/ACv/2Q==';

void main() {
  late Directory directory;
  setUp(() => directory = Directory.systemTemp.createTempSync('velin-pdf'));
  tearDown(() => directory.deleteSync(recursive: true));

  String jpeg(String name, String data) {
    final file = File('${directory.path}/$name')
      ..writeAsBytesSync(base64Decode(data));
    return file.path;
  }

  test('reads JPEG frame size and components without decoding', () {
    final rgb = File(jpeg('rgb.jpg', rgbJpeg)).openSync();
    final gray = File(jpeg('gray.jpg', grayJpeg)).openSync();
    addTearDown(rgb.closeSync);
    addTearDown(gray.closeSync);
    final a = readJpegInfo(rgb), b = readJpegInfo(gray);
    expect([a.width, a.height, a.components], [3, 2, 3]);
    expect([b.width, b.height, b.components], [2, 3, 1]);
  });

  test('writes a structurally valid multi-page PDF with exact xref', () async {
    final destination = '${directory.path}/out.pdf';
    await const StreamingPdfWriter().write([
      PdfPageImage(
        path: jpeg('rgb.jpg', rgbJpeg),
        placement: pdfPlacement(3000, 2000, PdfPaper.a4),
      ),
      PdfPageImage(
        path: jpeg('gray.jpg', grayJpeg),
        placement: pdfPlacement(2000, 3000, PdfPaper.document),
      ),
    ], destination);
    final bytes = File(destination).readAsBytesSync();
    final text = latin1.decode(bytes);
    expect(text, startsWith('%PDF-1.4\n'));
    expect(text.trimRight(), endsWith('%%EOF'));
    expect(File('$destination.part').existsSync(), isFalse);
    expect('/Type /Page '.allMatches(text), hasLength(2));
    expect(text, contains('/Count 2'));
    expect(text, contains('/ColorSpace /DeviceRGB'));
    expect(text, contains('/ColorSpace /DeviceGray'));
    expect(text, contains('/MediaBox [0 0 841.89 595.276]'));
    expect(text, contains('/MediaBox [0 0 480 720]'));
    // Each JPEG is embedded byte-for-byte.
    expect(text, contains(latin1.decode(base64Decode(grayJpeg))));
    final start = int.parse(
      RegExp(r'startxref\n(\d+)').firstMatch(text)!.group(1)!,
    );
    expect(text.substring(start), startsWith('xref\n0 '));
    final entries = RegExp(r'(\d{10}) 00000 n ').allMatches(text).toList();
    // Catalog, page tree, then page/content/image per page.
    expect(entries, hasLength(8));
    for (var i = 0; i < entries.length; i++) {
      final offset = int.parse(entries[i].group(1)!);
      expect(text.substring(offset), startsWith('${i + 1} 0 obj\n'));
    }
  });

  test('a non-JPEG page fails without leaving a partial file', () async {
    final bad = File('${directory.path}/bad.jpg')..writeAsStringSync('no');
    final destination = '${directory.path}/out.pdf';
    await expectLater(
      const StreamingPdfWriter().write([
        PdfPageImage(
          path: bad.path,
          placement: pdfPlacement(10, 10, PdfPaper.document),
        ),
      ], destination),
      throwsA(isA<ScanFailure>()),
    );
    expect(File(destination).existsSync(), isFalse);
    expect(File('$destination.part').existsSync(), isFalse);
  });
}
