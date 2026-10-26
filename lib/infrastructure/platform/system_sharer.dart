import 'package:share_plus/share_plus.dart';

import '../../domain/contracts.dart';
import 'native_gateway.dart';

final class SystemSharer implements DocumentSharer {
  const SystemSharer(this.native);
  final NativeGateway native;

  @override
  Future<bool> save(String path) => native.saveDocument(path);

  @override
  Future<void> share(String path) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: 'application/pdf')],
          fileNameOverrides: [path.split('/').last],
        ),
      );
    } on Exception {
      throw const ScanFailure(FailureCode.unsupported);
    }
  }
}
