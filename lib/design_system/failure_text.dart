import '../domain/contracts.dart';
import '../l10n/app_localizations.dart';

String failureText(AppLocalizations text, ScanFailure failure) =>
    switch (failure.code) {
      FailureCode.permissionDenied => text.permissionDenied,
      FailureCode.permissionRestricted => text.permissionRestricted,
      FailureCode.cameraUnavailable => text.cameraUnavailable,
      FailureCode.invalidImage => text.invalidImage,
      FailureCode.invalidGeometry => text.invalidGeometry,
      FailureCode.insufficientSpace => text.insufficientSpace,
      FailureCode.resourceLimit => text.resourceLimit,
      FailureCode.pageLimit => text.pageLimit,
      FailureCode.interrupted => text.interrupted,
      FailureCode.cancelled => text.cancelled,
      FailureCode.unsupported => text.unsupported,
      FailureCode.storage => text.storage,
      FailureCode.processing => text.processingError,
    };
