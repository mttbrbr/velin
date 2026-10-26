// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Velin';

  @override
  String get headline => 'Every detail.\nSimply captured.';

  @override
  String get intro =>
      'Scan one or more pages, refine them and save them as a PDF. Everything stays on this device until you export it.';

  @override
  String get scan => 'Scan a document';

  @override
  String get importImage => 'Import images';

  @override
  String get capture => 'Capture page';

  @override
  String get camera => 'Camera';

  @override
  String get close => 'Close';

  @override
  String get retry => 'Try again';

  @override
  String get processing => 'Preparing your page…';

  @override
  String get detecting => 'Finding the document…';

  @override
  String get rendering => 'Refining the image…';

  @override
  String get importing => 'Importing your image…';

  @override
  String get capturing => 'Capturing your page…';

  @override
  String get frameDocument => 'Frame the whole document';

  @override
  String get documentFound => 'Document found · tap to capture';

  @override
  String get checkEdges => 'Check the edges before continuing';

  @override
  String get edges => 'Adjust edges';

  @override
  String get apply => 'Apply';

  @override
  String get reset => 'Reset';

  @override
  String get rotate => 'Rotate clockwise';

  @override
  String get original => 'Original';

  @override
  String get natural => 'Natural color';

  @override
  String get clean => 'Clean document';

  @override
  String get grayscale => 'Grayscale';

  @override
  String get blackAndWhite => 'Black and white';

  @override
  String get compare => 'Compare original';

  @override
  String get processed => 'Processed';

  @override
  String get shadows => 'Shadow reduction';

  @override
  String get torch => 'Torch';

  @override
  String get appearance => 'Appearance';

  @override
  String get systemTheme => 'System appearance';

  @override
  String get lightTheme => 'Light';

  @override
  String get darkTheme => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get licenses => 'Licenses';

  @override
  String get prototypeNotice =>
      'Technical preview: automatic edge detection still needs your review.';

  @override
  String get permissionDenied =>
      'Camera access is disabled. Allow access in your device settings or import an image.';

  @override
  String get permissionRestricted =>
      'Camera access is restricted on this device. You can still import an image.';

  @override
  String get cameraUnavailable =>
      'The camera is unavailable. Close other camera apps and try again.';

  @override
  String get invalidImage =>
      'This image cannot be opened. Select a JPEG, PNG or HEIC within the supported limits.';

  @override
  String get invalidGeometry =>
      'These edges do not form a valid document. Adjust the corners and try again.';

  @override
  String get insufficientSpace =>
      'There is not enough storage. Free up space and try again.';

  @override
  String get resourceLimit =>
      'This operation exceeds the available resources. Try a smaller image.';

  @override
  String get interrupted =>
      'The operation was interrupted. Your existing originals were kept.';

  @override
  String get cancelled => 'Operation cancelled.';

  @override
  String get unsupported => 'This feature is unavailable on this device.';

  @override
  String get storage =>
      'The image could not be saved. Check available storage and try again.';

  @override
  String get processingError =>
      'The image could not be processed. Try again or adjust the edges.';

  @override
  String get cornerTopLeft => 'Top left corner';

  @override
  String get cornerTopRight => 'Top right corner';

  @override
  String get cornerBottomRight => 'Bottom right corner';

  @override
  String get cornerBottomLeft => 'Bottom left corner';

  @override
  String get moveUp => 'Move up';

  @override
  String get moveDown => 'Move down';

  @override
  String get moveLeft => 'Move left';

  @override
  String get moveRight => 'Move right';

  @override
  String get loading => 'Opening your document…';

  @override
  String pageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String pageOf(int index, int total) {
    return 'Page $index of $total';
  }

  @override
  String get done => 'Done';

  @override
  String get edgesShort => 'Edges';

  @override
  String get rotateShort => 'Rotate';

  @override
  String get style => 'Style';

  @override
  String get compareShort => 'Compare';

  @override
  String get deletePage => 'Delete page';

  @override
  String get deleteShort => 'Delete';

  @override
  String get pageDeleted => 'Page deleted';

  @override
  String get undo => 'Undo';

  @override
  String get addPage => 'Add page';

  @override
  String get scanPages => 'Scan pages';

  @override
  String get applyToAll => 'Apply to all pages';

  @override
  String get edgesCorrect => 'Edges are correct';

  @override
  String get pageFailed => 'This page could not be processed.';

  @override
  String get export => 'Export PDF';

  @override
  String get fileName => 'File name';

  @override
  String get paper => 'Page size';

  @override
  String get paperDocument => 'Fit document';

  @override
  String get paperA4 => 'A4';

  @override
  String get paperLetter => 'Letter';

  @override
  String get quality => 'Quality';

  @override
  String get qualityCompact => 'Compact';

  @override
  String get qualityBalanced => 'Balanced';

  @override
  String get qualityHigh => 'High';

  @override
  String get save => 'Save';

  @override
  String get share => 'Share';

  @override
  String get cancel => 'Cancel';

  @override
  String exportingPage(int done, int total) {
    return 'Preparing page $done of $total…';
  }

  @override
  String get writingPdf => 'Writing the PDF…';

  @override
  String get savedPdf => 'PDF saved';

  @override
  String unreviewed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages have edges you have not checked.',
      one: '1 page has edges you have not checked.',
    );
    return '$_temp0';
  }

  @override
  String get review => 'Review';

  @override
  String get finishTitle => 'Start a new document?';

  @override
  String get finishBody =>
      'Velin does not keep a library. Starting over deletes these pages from the app; the PDF you exported is not affected.';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get newDocument => 'New document';

  @override
  String get discardTitle => 'Discard this document?';

  @override
  String discardBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'All $count pages will be deleted from this device.',
      one: 'The page will be deleted from this device.',
    );
    return '$_temp0';
  }

  @override
  String get discard => 'Discard';

  @override
  String defaultTitle(String date) {
    return 'Scan $date';
  }

  @override
  String get pageLimit => 'A document can contain up to 100 pages.';

  @override
  String get settings => 'Settings';

  @override
  String pageNumber(int number) {
    return 'Page $number';
  }
}
