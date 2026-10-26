import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import '../../domain/contracts.dart';

/// Writes image-only PDFs by streaming each JPEG from disk as a DCTDecode
/// XObject. Memory use is bounded by one copy buffer, not by page count.
final class StreamingPdfWriter implements PdfWriter {
  const StreamingPdfWriter();
  @override
  Future<void> write(List<PdfPageImage> pages, String destination) async {
    try {
      await Isolate.run(() => writePdfSync(pages, destination));
    } on ScanFailure {
      rethrow;
    } on FileSystemException catch (error) {
      throw ScanFailure(
        error.osError?.errorCode == 28
            ? FailureCode.insufficientSpace
            : FailureCode.storage,
      );
    }
  }
}

final class JpegInfo {
  const JpegInfo(this.width, this.height, this.components);
  final int width;
  final int height;
  final int components;
}

/// Reads frame dimensions from the first SOF marker without decoding pixels.
JpegInfo readJpegInfo(RandomAccessFile file) {
  file.setPositionSync(0);
  final start = file.readSync(2);
  if (start.length != 2 || start[0] != 0xFF || start[1] != 0xD8) {
    throw const ScanFailure(FailureCode.invalidImage);
  }
  while (true) {
    final marker = file.readSync(2);
    if (marker.length != 2 || marker[0] != 0xFF) {
      throw const ScanFailure(FailureCode.invalidImage);
    }
    final code = marker[1];
    if (code == 0xFF) {
      file.setPositionSync(file.positionSync() - 1);
      continue;
    }
    if (code == 0xD8 || (code >= 0xD0 && code <= 0xD7) || code == 0x01) {
      continue;
    }
    final lengthBytes = file.readSync(2);
    if (lengthBytes.length != 2) {
      throw const ScanFailure(FailureCode.invalidImage);
    }
    final length = lengthBytes[0] << 8 | lengthBytes[1];
    if (length < 2) throw const ScanFailure(FailureCode.invalidImage);
    final isFrame =
        code >= 0xC0 &&
        code <= 0xCF &&
        code != 0xC4 &&
        code != 0xC8 &&
        code != 0xCC;
    if (isFrame) {
      final frame = file.readSync(6);
      if (frame.length != 6) throw const ScanFailure(FailureCode.invalidImage);
      return JpegInfo(
        frame[3] << 8 | frame[4],
        frame[1] << 8 | frame[2],
        frame[5],
      );
    }
    if (code == 0xD9 || code == 0xDA) {
      throw const ScanFailure(FailureCode.invalidImage);
    }
    file.setPositionSync(file.positionSync() + length - 2);
  }
}

String _number(double value) {
  final text = value.toStringAsFixed(3);
  return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
}

void writePdfSync(List<PdfPageImage> pages, String destination) {
  if (pages.isEmpty) throw ArgumentError('A PDF requires at least one page.');
  final temporary = File('$destination.part');
  final output = temporary.openSync(mode: FileMode.write);
  final offsets = <int>[];
  var position = 0;
  void bytes(List<int> data) {
    output.writeFromSync(data);
    position += data.length;
  }

  void text(String value) => bytes(latin1.encode(value));
  void begin(int object) {
    while (offsets.length < object) {
      offsets.add(0);
    }
    offsets[object - 1] = position;
    text('$object 0 obj\n');
  }

  var completed = false;
  try {
    // Binary comment marks the file as binary for transfer tools.
    bytes([...latin1.encode('%PDF-1.4\n%'), 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);
    begin(1);
    text('<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
    begin(2);
    final kids = [for (var i = 0; i < pages.length; i++) '${3 + i * 3} 0 R'];
    text(
      '<< /Type /Pages /Kids [${kids.join(' ')}] /Count ${pages.length} >>\n'
      'endobj\n',
    );
    final buffer = Uint8List(256 * 1024);
    for (var i = 0; i < pages.length; i++) {
      final page = pages[i];
      final p = page.placement;
      final pageObject = 3 + i * 3;
      begin(pageObject);
      text(
        '<< /Type /Page /Parent 2 0 R '
        '/MediaBox [0 0 ${_number(p.pageWidth)} ${_number(p.pageHeight)}] '
        '/Resources << /XObject << /Im0 ${pageObject + 2} 0 R >> >> '
        '/Contents ${pageObject + 1} 0 R >>\nendobj\n',
      );
      final content = latin1.encode(
        'q ${_number(p.width)} 0 0 ${_number(p.height)} '
        '${_number(p.x)} ${_number(p.y)} cm /Im0 Do Q',
      );
      begin(pageObject + 1);
      text('<< /Length ${content.length} >>\nstream\n');
      bytes(content);
      text('\nendstream\nendobj\n');
      final image = File(page.path).openSync();
      try {
        final info = readJpegInfo(image);
        final colorSpace = switch (info.components) {
          1 => '/DeviceGray',
          3 => '/DeviceRGB',
          _ => throw const ScanFailure(FailureCode.invalidImage),
        };
        final length = image.lengthSync();
        begin(pageObject + 2);
        text(
          '<< /Type /XObject /Subtype /Image /Width ${info.width} '
          '/Height ${info.height} /ColorSpace $colorSpace '
          '/BitsPerComponent 8 /Filter /DCTDecode /Length $length >>\n'
          'stream\n',
        );
        image.setPositionSync(0);
        var remaining = length;
        while (remaining > 0) {
          final read = image.readIntoSync(buffer);
          if (read <= 0) throw const ScanFailure(FailureCode.storage);
          output.writeFromSync(buffer, 0, read);
          position += read;
          remaining -= read;
        }
        text('\nendstream\nendobj\n');
      } finally {
        image.closeSync();
      }
    }
    final xref = position;
    final table = StringBuffer('xref\n0 ${offsets.length + 1}\n')
      ..write('0000000000 65535 f \n');
    for (final offset in offsets) {
      table.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
    }
    table.write(
      'trailer\n<< /Size ${offsets.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xref\n%%EOF\n',
    );
    text(table.toString());
    output.flushSync();
    completed = true;
  } finally {
    output.closeSync();
    if (!completed && temporary.existsSync()) temporary.deleteSync();
  }
  temporary.renameSync(destination);
}
