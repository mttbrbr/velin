import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_it.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('it'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Velin'**
  String get appName;

  /// No description provided for @headline.
  ///
  /// In en, this message translates to:
  /// **'Every detail.\nSimply captured.'**
  String get headline;

  /// No description provided for @intro.
  ///
  /// In en, this message translates to:
  /// **'Scan one or more pages, refine them and save them as a PDF. Everything stays on this device until you export it.'**
  String get intro;

  /// No description provided for @scan.
  ///
  /// In en, this message translates to:
  /// **'Scan a document'**
  String get scan;

  /// No description provided for @importImage.
  ///
  /// In en, this message translates to:
  /// **'Import images'**
  String get importImage;

  /// No description provided for @capture.
  ///
  /// In en, this message translates to:
  /// **'Capture page'**
  String get capture;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @processing.
  ///
  /// In en, this message translates to:
  /// **'Preparing your page…'**
  String get processing;

  /// No description provided for @detecting.
  ///
  /// In en, this message translates to:
  /// **'Finding the document…'**
  String get detecting;

  /// No description provided for @rendering.
  ///
  /// In en, this message translates to:
  /// **'Refining the image…'**
  String get rendering;

  /// No description provided for @importing.
  ///
  /// In en, this message translates to:
  /// **'Importing your image…'**
  String get importing;

  /// No description provided for @capturing.
  ///
  /// In en, this message translates to:
  /// **'Capturing your page…'**
  String get capturing;

  /// No description provided for @frameDocument.
  ///
  /// In en, this message translates to:
  /// **'Frame the whole document'**
  String get frameDocument;

  /// No description provided for @documentFound.
  ///
  /// In en, this message translates to:
  /// **'Document found · tap to capture'**
  String get documentFound;

  /// No description provided for @checkEdges.
  ///
  /// In en, this message translates to:
  /// **'Check the edges before continuing'**
  String get checkEdges;

  /// No description provided for @edges.
  ///
  /// In en, this message translates to:
  /// **'Adjust edges'**
  String get edges;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @rotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate clockwise'**
  String get rotate;

  /// No description provided for @original.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get original;

  /// No description provided for @natural.
  ///
  /// In en, this message translates to:
  /// **'Natural color'**
  String get natural;

  /// No description provided for @clean.
  ///
  /// In en, this message translates to:
  /// **'Clean document'**
  String get clean;

  /// No description provided for @grayscale.
  ///
  /// In en, this message translates to:
  /// **'Grayscale'**
  String get grayscale;

  /// No description provided for @blackAndWhite.
  ///
  /// In en, this message translates to:
  /// **'Black and white'**
  String get blackAndWhite;

  /// No description provided for @compare.
  ///
  /// In en, this message translates to:
  /// **'Compare original'**
  String get compare;

  /// No description provided for @processed.
  ///
  /// In en, this message translates to:
  /// **'Processed'**
  String get processed;

  /// No description provided for @shadows.
  ///
  /// In en, this message translates to:
  /// **'Shadow reduction'**
  String get shadows;

  /// No description provided for @torch.
  ///
  /// In en, this message translates to:
  /// **'Torch'**
  String get torch;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @systemTheme.
  ///
  /// In en, this message translates to:
  /// **'System appearance'**
  String get systemTheme;

  /// No description provided for @lightTheme.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get lightTheme;

  /// No description provided for @darkTheme.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get darkTheme;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Licenses'**
  String get licenses;

  /// No description provided for @prototypeNotice.
  ///
  /// In en, this message translates to:
  /// **'Technical preview: automatic edge detection still needs your review.'**
  String get prototypeNotice;

  /// No description provided for @permissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera access is disabled. Allow access in your device settings or import an image.'**
  String get permissionDenied;

  /// No description provided for @permissionRestricted.
  ///
  /// In en, this message translates to:
  /// **'Camera access is restricted on this device. You can still import an image.'**
  String get permissionRestricted;

  /// No description provided for @cameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The camera is unavailable. Close other camera apps and try again.'**
  String get cameraUnavailable;

  /// No description provided for @invalidImage.
  ///
  /// In en, this message translates to:
  /// **'This image cannot be opened. Select a JPEG, PNG or HEIC within the supported limits.'**
  String get invalidImage;

  /// No description provided for @invalidGeometry.
  ///
  /// In en, this message translates to:
  /// **'These edges do not form a valid document. Adjust the corners and try again.'**
  String get invalidGeometry;

  /// No description provided for @insufficientSpace.
  ///
  /// In en, this message translates to:
  /// **'There is not enough storage. Free up space and try again.'**
  String get insufficientSpace;

  /// No description provided for @resourceLimit.
  ///
  /// In en, this message translates to:
  /// **'This operation exceeds the available resources. Try a smaller image.'**
  String get resourceLimit;

  /// No description provided for @interrupted.
  ///
  /// In en, this message translates to:
  /// **'The operation was interrupted. Your existing originals were kept.'**
  String get interrupted;

  /// No description provided for @cancelled.
  ///
  /// In en, this message translates to:
  /// **'Operation cancelled.'**
  String get cancelled;

  /// No description provided for @unsupported.
  ///
  /// In en, this message translates to:
  /// **'This feature is unavailable on this device.'**
  String get unsupported;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'The image could not be saved. Check available storage and try again.'**
  String get storage;

  /// No description provided for @processingError.
  ///
  /// In en, this message translates to:
  /// **'The image could not be processed. Try again or adjust the edges.'**
  String get processingError;

  /// No description provided for @cornerTopLeft.
  ///
  /// In en, this message translates to:
  /// **'Top left corner'**
  String get cornerTopLeft;

  /// No description provided for @cornerTopRight.
  ///
  /// In en, this message translates to:
  /// **'Top right corner'**
  String get cornerTopRight;

  /// No description provided for @cornerBottomRight.
  ///
  /// In en, this message translates to:
  /// **'Bottom right corner'**
  String get cornerBottomRight;

  /// No description provided for @cornerBottomLeft.
  ///
  /// In en, this message translates to:
  /// **'Bottom left corner'**
  String get cornerBottomLeft;

  /// No description provided for @moveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveUp;

  /// No description provided for @moveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get moveDown;

  /// No description provided for @moveLeft.
  ///
  /// In en, this message translates to:
  /// **'Move left'**
  String get moveLeft;

  /// No description provided for @moveRight.
  ///
  /// In en, this message translates to:
  /// **'Move right'**
  String get moveRight;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Opening your document…'**
  String get loading;

  /// No description provided for @pageCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String pageCount(int count);

  /// No description provided for @pageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {index} of {total}'**
  String pageOf(int index, int total);

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @edgesShort.
  ///
  /// In en, this message translates to:
  /// **'Edges'**
  String get edgesShort;

  /// No description provided for @rotateShort.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get rotateShort;

  /// No description provided for @style.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get style;

  /// No description provided for @compareShort.
  ///
  /// In en, this message translates to:
  /// **'Compare'**
  String get compareShort;

  /// No description provided for @deletePage.
  ///
  /// In en, this message translates to:
  /// **'Delete page'**
  String get deletePage;

  /// No description provided for @deleteShort.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteShort;

  /// No description provided for @pageDeleted.
  ///
  /// In en, this message translates to:
  /// **'Page deleted'**
  String get pageDeleted;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @addPage.
  ///
  /// In en, this message translates to:
  /// **'Add page'**
  String get addPage;

  /// No description provided for @scanPages.
  ///
  /// In en, this message translates to:
  /// **'Scan pages'**
  String get scanPages;

  /// No description provided for @applyToAll.
  ///
  /// In en, this message translates to:
  /// **'Apply to all pages'**
  String get applyToAll;

  /// No description provided for @edgesCorrect.
  ///
  /// In en, this message translates to:
  /// **'Edges are correct'**
  String get edgesCorrect;

  /// No description provided for @pageFailed.
  ///
  /// In en, this message translates to:
  /// **'This page could not be processed.'**
  String get pageFailed;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get export;

  /// No description provided for @fileName.
  ///
  /// In en, this message translates to:
  /// **'File name'**
  String get fileName;

  /// No description provided for @paper.
  ///
  /// In en, this message translates to:
  /// **'Page size'**
  String get paper;

  /// No description provided for @paperDocument.
  ///
  /// In en, this message translates to:
  /// **'Fit document'**
  String get paperDocument;

  /// No description provided for @paperA4.
  ///
  /// In en, this message translates to:
  /// **'A4'**
  String get paperA4;

  /// No description provided for @paperLetter.
  ///
  /// In en, this message translates to:
  /// **'Letter'**
  String get paperLetter;

  /// No description provided for @quality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get quality;

  /// No description provided for @qualityCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get qualityCompact;

  /// No description provided for @qualityBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get qualityBalanced;

  /// No description provided for @qualityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get qualityHigh;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @exportingPage.
  ///
  /// In en, this message translates to:
  /// **'Preparing page {done} of {total}…'**
  String exportingPage(int done, int total);

  /// No description provided for @writingPdf.
  ///
  /// In en, this message translates to:
  /// **'Writing the PDF…'**
  String get writingPdf;

  /// No description provided for @savedPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF saved'**
  String get savedPdf;

  /// No description provided for @unreviewed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page has edges you have not checked.} other{{count} pages have edges you have not checked.}}'**
  String unreviewed(int count);

  /// No description provided for @review.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get review;

  /// No description provided for @finishTitle.
  ///
  /// In en, this message translates to:
  /// **'Start a new document?'**
  String get finishTitle;

  /// No description provided for @finishBody.
  ///
  /// In en, this message translates to:
  /// **'Velin does not keep a library. Starting over deletes these pages from the app; the PDF you exported is not affected.'**
  String get finishBody;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @newDocument.
  ///
  /// In en, this message translates to:
  /// **'New document'**
  String get newDocument;

  /// No description provided for @discardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard this document?'**
  String get discardTitle;

  /// No description provided for @discardBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The page will be deleted from this device.} other{All {count} pages will be deleted from this device.}}'**
  String discardBody(int count);

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @defaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan {date}'**
  String defaultTitle(String date);

  /// No description provided for @pageLimit.
  ///
  /// In en, this message translates to:
  /// **'A document can contain up to 100 pages.'**
  String get pageLimit;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @pageNumber.
  ///
  /// In en, this message translates to:
  /// **'Page {number}'**
  String pageNumber(int number);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'it'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'it':
      return AppLocalizationsIt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
