import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/notebook.dart';
import '../../../domain/models/notebook_file.dart';
import '../../../domain/models/opened_file.dart';
import '../../../domain/models/outside_text.dart';
import '../../../domain/models/scan.dart';
import '../../../routing/routes.dart';
import '../../backup/widgets/backup_questions.dart';
import '../../core/layout/window_size.dart';
import '../../core/try_or_tell.dart';
import '../view_models/notebook_list_view_model.dart';
import 'notebook_dialogs.dart';
import 'notebook_picker.dart';
import 'shared_pictures_sheet.dart';

const _pdfFiles = XTypeGroup(
  label: 'PDF',
  extensions: ['pdf'],
  mimeTypes: ['application/pdf'],
  uniformTypeIdentifiers: ['com.adobe.pdf'],
);

/// Lets the user pick a PDF, which then opens as a new notebook.
Future<void> importPdf(BuildContext context) async {
  final file = await tryOrTell(
    context,
    () => openFile(acceptedTypeGroups: const [_pdfFiles]),
    "Couldn't open the file picker.",
  );
  if (file == null || !context.mounted) return;
  await _importPdf(context, file.path, file.name);
}

Future<void> _importPdf(BuildContext context, String path, String name) async {
  final viewModel = context.read<NotebookListViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  var failed = false;
  final notebook = await tryOrTell(
    context,
    () => viewModel.importPdf(path, fileName: name),
    "Couldn't import the PDF.",
    onError: () => failed = true,
  );
  if (failed) return;
  if (notebook == null) {
    _tell(messenger, _unreadable(name));
  } else if (context.mounted) {
    context.go(Routes.notebook(notebook.id));
  }
}

/// [name] for the middle of a message, where a long one would push the rest
/// off the screen.
String _short(String name) => shortened(name, 60).text;

String _unreadable(String pdf) =>
    "${_short(pdf)} couldn't be opened. It may be damaged or locked with a "
    'password.';

const _notebookFiles = XTypeGroup(
  label: 'LockIn Z notebooks',
  extensions: [NotebookFile.extension],
  mimeTypes: NotebookFile.mimeTypes,
  // iOS has no type for notebook files until the app declares one.
  uniformTypeIdentifiers: ['public.data'],
);

/// Lets the user pick a notebook file or a backup, and imports it.
Future<void> pickNotebookFile(BuildContext context) async {
  final file = await tryOrTell(
    context,
    () => openFile(acceptedTypeGroups: const [_notebookFiles]),
    "Couldn't open the file picker.",
  );
  if (file == null || !context.mounted) return;
  await _openNotebookFile(context, file.path, file.name);
}

/// Imports the notebook file at [path], called [name], asking first what to
/// do with notebooks that are here already. Opens the notebook if it's one.
Future<void> _openNotebookFile(
  BuildContext context,
  String path,
  String name,
) async {
  final viewModel = context.read<NotebookListViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final shown = _short(name);
  void tell(String message) =>
      messenger.showSnackBar(SnackBar(content: Text(message)));
  void explain(NotebookFileException error) => tell(switch (error.problem) {
    NotebookFileProblem.tooNew =>
      '$shown was made with a newer version of LockIn Z. Update the app '
          'to open it.',
    NotebookFileProblem.unreadable =>
      "$shown couldn't be opened. It may be damaged, or not a LockIn Z "
          'notebook file.',
  });

  final NotebookFileSummary summary;
  try {
    summary = await viewModel.readNotebookFile(path);
  } on NotebookFileException catch (error) {
    explain(error);
    return;
  } catch (error, stackTrace) {
    reportError(error, stackTrace);
    tell("Couldn't open $shown.");
    return;
  }
  if (summary.notebooks.isEmpty) {
    tell('$shown has no notebooks in it.');
    return;
  }
  if (summary.filesElsewhere > 0) {
    if (!context.mounted) return;
    switch (await askAboutFilesElsewhere(context, summary.filesElsewhere)) {
      case FilesElsewhere.bringBack:
        if (context.mounted) {
          unawaited(context.push(Routes.phoneRestorePath));
        }
        return;
      case FilesElsewhere.leaveOut:
        break;
      case null:
        return;
    }
  }
  var existing = ExistingNotebooks.keepBoth;
  if (summary.existing.isNotEmpty) {
    if (!context.mounted) return;
    final choice = await askAboutExistingNotebooks(context, summary.existing);
    if (choice == null) return;
    existing = choice;
  }
  final List<Notebook> notebooks;
  try {
    notebooks = await viewModel.importNotebookFile(path, existing: existing);
  } on NotebookFileException catch (error) {
    explain(error);
    return;
  } catch (error, stackTrace) {
    reportError(error, stackTrace);
    tell("Couldn't import $shown.");
    return;
  }
  final count = notebooks.length == 1
      ? '1 notebook'
      : '${notebooks.length} notebooks';
  if (summary.hasSettings) {
    tell(
      summary.hasStickers
          ? 'Restored $count, your stickers, and your planner, folders and '
                'settings.'
          : 'Restored $count and your planner, folders and settings.',
    );
  } else if (notebooks case [final notebook] when context.mounted) {
    context.go(Routes.notebook(notebook.id));
  } else {
    tell('Imported $count.');
  }
}

/// How long something may take before the user is told it's going on.
const _patience = Duration(milliseconds: 700);

/// Opens what another app sent, once it's copied into the app: a PDF becomes
/// a notebook, a notebook file is imported, and the user says where pictures
/// go.
Future<void> openSentFiles(BuildContext context) async {
  final viewModel = context.read<NotebookListViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final sent = await tryOrTell(
    context,
    () => _sayingIfSlow(
      messenger,
      'Getting the file…',
      viewModel.takeOpenedFiles,
      onCancel: viewModel.giveUpOpenedFiles,
    ),
    "Couldn't open the file.",
  );
  if (sent == null) return;
  try {
    if (context.mounted) await _openFiles(context, sent);
  } finally {
    await viewModel.doneWithOpenedFiles();
  }
}

Future<void> _openFiles(BuildContext context, SentFiles sent) async {
  final messenger = ScaffoldMessenger.of(context);
  final problem = _problemWith(sent, deviceName(context));
  final pictures = sent.of(FileKind.picture);
  // Where pictures go is asked over a message, which nobody would see.
  if (problem != null && pictures.isEmpty) _tell(messenger, problem);
  for (final file in sent.of(FileKind.notebook)) {
    // It may bring a newer copy of the notebook that's open.
    if (!context.mounted || !await _goToList(context)) return;
    if (!context.mounted) return;
    await _openNotebookFile(context, file.path, file.name);
  }
  if (!context.mounted) return;
  await _openPdfs(context, sent.of(FileKind.pdf));
  if (!context.mounted) return;
  await _openPictures(context, pictures, problem: problem);
}

/// The names of files the app could open, if they were what they say.
final _known = RegExp(
  r'\.(pdf|lockinz|jpe?g|png|webp|gif|bmp|hei[cf]|avif)$',
  caseSensitive: false,
);

/// What to tell about the files in [sent] that can't be opened on this
/// [device]; null if all can.
String? _problemWith(SentFiles sent, String device) {
  final office = sent.of(FileKind.office);
  final unknown = sent.of(FileKind.unknown);
  if (sent.noRoom) {
    return "There isn't enough room on your $device. Free some up, then try "
        'again.';
  }
  if (office case [final file, ...]) {
    return "LockIn Z can't open Word, PowerPoint or Excel files. Save "
        '${office.length == 1 ? _short(file.name) : 'them'} as a PDF, then '
        'open that.';
  }
  if (unknown case [final file] when sent.failed == 0) {
    if (_known.hasMatch(file.name)) {
      return "${_short(file.name)} couldn't be opened. It may be damaged.";
    }
    return "LockIn Z can't open ${_short(file.name)}. It opens PDFs, pictures and "
        'notebook files.';
  }
  final failed = sent.failed + unknown.length;
  if (failed > 0) {
    final all = failed + sent.files.length - unknown.length;
    return all == 1
        ? "Couldn't open the file."
        : failed == all
        ? "Couldn't open the files."
        : "Couldn't open $failed of the $all files.";
  }
  return sent.leftOut == 0
      ? null
      : "That's too many at once: the last ${sent.leftOut} were left out.";
}

/// Opens [pdfs] as notebooks: one by itself is shown, several are only added.
/// A PDF that's here already isn't imported again, as the user's notes are
/// on the one before.
Future<void> _openPdfs(BuildContext context, List<OpenedFile> pdfs) async {
  if (pdfs.isEmpty) return;
  final viewModel = context.read<NotebookListViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final imported = <Notebook>[];
  final here = <({Notebook notebook, String path})>[];
  final unreadable = <OpenedFile>[];
  final worked = await tryOrTell(
    context,
    () => _sayingIfSlow(
      messenger,
      pdfs.length == 1
          ? 'Opening ${_short(pdfs.single.name)}…'
          : 'Opening ${pdfs.length} PDFs…',
      () async {
        for (final pdf in pdfs) {
          final before = await viewModel.notebookWithPdf(pdf.path);
          if (before != null) {
            here.add(before);
            continue;
          }
          final notebook = await viewModel.importPdf(
            pdf.path,
            fileName: pdf.name,
          );
          notebook == null ? unreadable.add(pdf) : imported.add(notebook);
        }
        return true;
      },
    ),
    pdfs.length == 1 ? "Couldn't open the PDF." : "Couldn't open the PDFs.",
  );
  if (worked == null || !context.mounted) return;
  if (pdfs case [final pdf]) {
    if (imported case [final notebook]) {
      _show(context, notebook);
    } else if (here case [(:final notebook, :final path)]) {
      _show(
        context,
        notebook,
        message: 'You opened this PDF before. Here are your notes on it.',
        action: SnackBarAction(
          label: 'Import again',
          onPressed: () {
            if (context.mounted) {
              unawaited(_importPdf(context, path, pdf.name));
            }
          },
        ),
      );
    } else {
      _tell(messenger, _unreadable(pdf.name));
    }
    return;
  }
  final folder = viewModel.folder;
  if (!viewModel.isRecording) context.go(Routes.notebooks);
  _tell(
    messenger,
    [
      if (imported.isNotEmpty)
        'Imported ${_pdfs(imported.length)}'
            '${folder == null ? '' : ' into ${_short(folder.name)}'}.',
      if (here.isNotEmpty)
        here.length == 1
            ? '1 was in your notebooks already.'
            : '${here.length} were in your notebooks already.',
      if (unreadable.isNotEmpty)
        "${_pdfs(unreadable.length)} couldn't be opened: damaged, or locked "
            'with a password.',
    ].join(' '),
  );
}

String _pdfs(int count) => count == 1 ? '1 PDF' : '$count PDFs';

/// Asks where [pictures] go, and puts them there: on the page in view, or
/// each on a page of its own, once the user has gone through them. Tells the
/// [problem] with those that aren't among them.
Future<void> _openPictures(
  BuildContext context,
  List<OpenedFile> pictures, {
  String? problem,
}) async {
  if (pictures.isEmpty) return;
  final viewModel = context.read<NotebookListViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  const failure = "Couldn't add the pictures.";
  if (router.state.uri.path == Routes.scanPath) {
    // The user is going through pages, which these are too.
    if (problem != null) _tell(messenger, problem);
    final fit = await tryOrTell(
      context,
      () => viewModel.addToScan(pictures),
      failure,
    );
    if (fit != null && fit < pictures.length) _tellFull(messenger);
    return;
  }
  await viewModel.loaded;
  if (!context.mounted) return;
  final openId = Routes.notebookAtPath(router.state.uri.path);
  final open = openId != null && viewModel.canPutOnPage(openId)
      ? viewModel.notebooks.where((each) => each.id == openId).firstOrNull
      : null;
  final place = await showSharedPicturesSheet(
    context,
    count: pictures.length,
    open: open?.title,
    hasNotebooks: viewModel.notebooks.isNotEmpty,
    note: problem,
  );
  if (place == null || !context.mounted) return;
  String? notebookId;
  switch (place) {
    case PicturePlace.page:
      await tryOrTell(
        context,
        () => viewModel.putOnPage(open!.id, pictures),
        failure,
      );
      return;
    case PicturePlace.notebook:
      final picked = await pickNotebook(
        context,
        title: pictures.length == 1 ? 'Add it to' : 'Add them to',
        notebooks: viewModel.notebooks,
        library: viewModel.library,
      );
      if (picked == null) return;
      notebookId = picked.id;
    case PicturePlace.newNotebook:
      break;
  }
  if (!context.mounted || !await _goToList(context) || !context.mounted) return;
  final fit = await tryOrTell(
    context,
    () => viewModel.startScanWith(pictures, notebookId: notebookId),
    failure,
  );
  if (fit == null) return;
  unawaited(
    router.push<bool>(Routes.scanPath).then((isDone) {
      // A new notebook opens by itself.
      if (isDone == true && notebookId != null) {
        router.go(Routes.notebook(notebookId));
      }
    }),
  );
  if (fit < pictures.length) _tellFull(messenger);
}

void _tellFull(ScaffoldMessengerState messenger) => _tell(
  messenger,
  "That's ${Scan.mostPages} pages, the most in one go. The others were left "
  'out.',
);

/// Opens [notebook], and says [message]. If another one is recording, that
/// would end it, so the user picks when.
void _show(
  BuildContext context,
  Notebook notebook, {
  String? message,
  SnackBarAction? action,
}) {
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  final path = Routes.notebook(notebook.id);
  if (router.state.uri.path != path) {
    if (context.read<NotebookListViewModel>().isRecording) {
      return _tell(
        messenger,
        '"${_short(notebook.title)}" is in your notebooks. Opening it now '
        'would end your recording.',
        action: SnackBarAction(label: 'Open', onPressed: () => router.go(path)),
      );
    }
    router.go(path);
  }
  if (message != null) _tell(messenger, message, action: action);
}

/// Closes what's open over the notebook list. Asks first if a notebook is
/// recording, as that ends it. Returns false if the user would rather go on.
Future<bool> _goToList(BuildContext context) async {
  final router = GoRouter.of(context);
  if (context.read<NotebookListViewModel>().isRecording) {
    final end = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End your recording?'),
        content: const Text(
          "This closes the notebook you're recording in, which ends the "
          "recording. What's recorded so far is saved in the notebook.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('End it'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep recording'),
          ),
        ],
      ),
    );
    if (end != true) return false;
  }
  if (router.state.uri.path != Routes.notebooks) {
    router.go(Routes.notebooks);
    // What's opened next goes over the list only once it's there.
    await WidgetsBinding.instance.endOfFrame;
  }
  return true;
}

/// Does [work]. If it takes a while, says [message] until it's done, with a
/// button to give up if [onCancel] does.
Future<T> _sayingIfSlow<T>(
  ScaffoldMessengerState messenger,
  String message,
  Future<T> Function() work, {
  VoidCallback? onCancel,
}) async {
  var isShown = false;
  final timer = Timer(_patience, () {
    if (!messenger.mounted) return;
    isShown = true;
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(hours: 1),
          action: onCancel == null
              ? null
              : SnackBarAction(label: 'Cancel', onPressed: onCancel),
        ),
      ).closed.whenComplete(() => isShown = false);
  });
  try {
    return await work();
  } finally {
    timer.cancel();
    if (isShown && messenger.mounted) messenger.clearSnackBars();
  }
}

void _tell(
  ScaffoldMessengerState messenger,
  String message, {
  SnackBarAction? action,
}) => messenger.showSnackBar(
  SnackBar(
    content: Text(message),
    persist: false,
    duration: action == null
        ? const Duration(seconds: 4)
        : const Duration(seconds: 8),
    action: action,
  ),
);
