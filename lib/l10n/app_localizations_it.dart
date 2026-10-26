// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get appName => 'Velin';

  @override
  String get headline => 'Ogni dettaglio.\nCon semplicità.';

  @override
  String get intro =>
      'Scansiona una o più pagine, sistemale e salvale in PDF. Tutto resta su questo dispositivo finché non esporti.';

  @override
  String get scan => 'Scansiona un documento';

  @override
  String get importImage => 'Importa immagini';

  @override
  String get capture => 'Acquisisci pagina';

  @override
  String get camera => 'Fotocamera';

  @override
  String get close => 'Chiudi';

  @override
  String get retry => 'Riprova';

  @override
  String get processing => 'Preparazione della pagina…';

  @override
  String get detecting => 'Rilevamento del documento…';

  @override
  String get rendering => 'Elaborazione dell’immagine…';

  @override
  String get importing => 'Importazione dell’immagine…';

  @override
  String get capturing => 'Acquisizione della pagina…';

  @override
  String get frameDocument => 'Inquadra il documento intero';

  @override
  String get documentFound => 'Documento rilevato · tocca per acquisire';

  @override
  String get checkEdges => 'Controlla i bordi prima di continuare';

  @override
  String get edges => 'Correggi bordi';

  @override
  String get apply => 'Applica';

  @override
  String get reset => 'Ripristina';

  @override
  String get rotate => 'Ruota in senso orario';

  @override
  String get original => 'Originale';

  @override
  String get natural => 'Colore naturale';

  @override
  String get clean => 'Documento pulito';

  @override
  String get grayscale => 'Scala di grigi';

  @override
  String get blackAndWhite => 'Bianco e nero';

  @override
  String get compare => 'Confronta originale';

  @override
  String get processed => 'Elaborata';

  @override
  String get shadows => 'Riduzione ombre';

  @override
  String get torch => 'Torcia';

  @override
  String get appearance => 'Aspetto';

  @override
  String get systemTheme => 'Aspetto di sistema';

  @override
  String get lightTheme => 'Chiaro';

  @override
  String get darkTheme => 'Scuro';

  @override
  String get language => 'Lingua';

  @override
  String get licenses => 'Licenze';

  @override
  String get prototypeNotice =>
      'Anteprima tecnica: il rilevamento automatico dei bordi richiede ancora la tua verifica.';

  @override
  String get permissionDenied =>
      'L’accesso alla fotocamera è disattivato. Consentilo nelle impostazioni del dispositivo oppure importa un’immagine.';

  @override
  String get permissionRestricted =>
      'L’accesso alla fotocamera è limitato su questo dispositivo. Puoi comunque importare un’immagine.';

  @override
  String get cameraUnavailable =>
      'La fotocamera non è disponibile. Chiudi le altre app che la usano e riprova.';

  @override
  String get invalidImage =>
      'Impossibile aprire l’immagine. Scegli un JPEG, PNG o HEIC entro i limiti supportati.';

  @override
  String get invalidGeometry =>
      'I bordi non formano un documento valido. Correggi gli angoli e riprova.';

  @override
  String get insufficientSpace =>
      'Spazio di archiviazione insufficiente. Libera spazio e riprova.';

  @override
  String get resourceLimit =>
      'L’operazione supera le risorse disponibili. Prova un’immagine più piccola.';

  @override
  String get interrupted =>
      'L’operazione è stata interrotta. Gli originali esistenti sono stati conservati.';

  @override
  String get cancelled => 'Operazione annullata.';

  @override
  String get unsupported =>
      'La funzione non è disponibile su questo dispositivo.';

  @override
  String get storage =>
      'Impossibile salvare l’immagine. Controlla lo spazio disponibile e riprova.';

  @override
  String get processingError =>
      'Impossibile elaborare l’immagine. Riprova oppure correggi i bordi.';

  @override
  String get cornerTopLeft => 'Angolo in alto a sinistra';

  @override
  String get cornerTopRight => 'Angolo in alto a destra';

  @override
  String get cornerBottomRight => 'Angolo in basso a destra';

  @override
  String get cornerBottomLeft => 'Angolo in basso a sinistra';

  @override
  String get moveUp => 'Sposta su';

  @override
  String get moveDown => 'Sposta giù';

  @override
  String get moveLeft => 'Sposta a sinistra';

  @override
  String get moveRight => 'Sposta a destra';

  @override
  String get loading => 'Apertura del documento…';

  @override
  String pageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine',
      one: '1 pagina',
    );
    return '$_temp0';
  }

  @override
  String pageOf(int index, int total) {
    return 'Pagina $index di $total';
  }

  @override
  String get done => 'Fine';

  @override
  String get edgesShort => 'Bordi';

  @override
  String get rotateShort => 'Ruota';

  @override
  String get style => 'Stile';

  @override
  String get compareShort => 'Confronta';

  @override
  String get deletePage => 'Elimina pagina';

  @override
  String get deleteShort => 'Elimina';

  @override
  String get pageDeleted => 'Pagina eliminata';

  @override
  String get undo => 'Annulla';

  @override
  String get addPage => 'Aggiungi pagina';

  @override
  String get scanPages => 'Scansiona pagine';

  @override
  String get applyToAll => 'Applica a tutte le pagine';

  @override
  String get edgesCorrect => 'Bordi corretti';

  @override
  String get pageFailed => 'Impossibile elaborare questa pagina.';

  @override
  String get export => 'Esporta PDF';

  @override
  String get fileName => 'Nome file';

  @override
  String get paper => 'Formato pagina';

  @override
  String get paperDocument => 'Come il documento';

  @override
  String get paperA4 => 'A4';

  @override
  String get paperLetter => 'Letter';

  @override
  String get quality => 'Qualità';

  @override
  String get qualityCompact => 'Compatta';

  @override
  String get qualityBalanced => 'Bilanciata';

  @override
  String get qualityHigh => 'Alta';

  @override
  String get save => 'Salva';

  @override
  String get share => 'Condividi';

  @override
  String get cancel => 'Annulla';

  @override
  String exportingPage(int done, int total) {
    return 'Preparazione pagina $done di $total…';
  }

  @override
  String get writingPdf => 'Creazione del PDF…';

  @override
  String get savedPdf => 'PDF salvato';

  @override
  String unreviewed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pagine hanno bordi non ancora controllati.',
      one: '1 pagina ha bordi non ancora controllati.',
    );
    return '$_temp0';
  }

  @override
  String get review => 'Rivedi';

  @override
  String get finishTitle => 'Iniziare un nuovo documento?';

  @override
  String get finishBody =>
      'Velin non conserva un archivio. Ricominciando, queste pagine vengono eliminate dall’app; il PDF esportato non viene toccato.';

  @override
  String get keepEditing => 'Continua a modificare';

  @override
  String get newDocument => 'Nuovo documento';

  @override
  String get discardTitle => 'Eliminare questo documento?';

  @override
  String discardBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tutte le $count pagine verranno eliminate da questo dispositivo.',
      one: 'La pagina verrà eliminata da questo dispositivo.',
    );
    return '$_temp0';
  }

  @override
  String get discard => 'Elimina';

  @override
  String defaultTitle(String date) {
    return 'Scansione $date';
  }

  @override
  String get pageLimit => 'Un documento può contenere fino a 100 pagine.';

  @override
  String get settings => 'Impostazioni';

  @override
  String pageNumber(int number) {
    return 'Pagina $number';
  }
}
