import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

void registerNativeLicenses() {
  const notices = {
    'OpenCV 4.14.0': 'third_party/OPENCV-LICENSE.txt',
    'Carotene HAL': 'third_party/CAROTENE-LICENSE.txt',
    'Android CPU features': 'third_party/ANDROID-CPUFEATURES-LICENSE.txt',
  };
  LicenseRegistry.addLicense(() async* {
    for (final entry in notices.entries) {
      yield LicenseEntryWithLineBreaks([
        entry.key,
      ], await rootBundle.loadString(entry.value));
    }
  });
}
