import 'dart:async';

import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../data/database/app_database.dart';
import '../data/repositories/ai_repository.dart';
import '../data/repositories/drive_backup_repository.dart';
import '../data/repositories/flashcard_reminder_repository.dart';
import '../data/repositories/font_repository.dart';
import '../data/repositories/handwriting_repository.dart';
import '../data/repositories/image_repository.dart';
import '../data/repositories/notebook_file_repository.dart';
import '../data/repositories/notebook_repository.dart';
import '../data/repositories/notebook_text_repository.dart';
import '../data/repositories/own_sound_repository.dart';
import '../data/repositories/opened_file_repository.dart';
import '../data/repositories/page_clip_repository.dart';
import '../data/repositories/page_design_repository.dart';
import '../data/repositories/page_repository.dart';
import '../data/repositories/pdf_repository.dart';
import '../data/repositories/pdf_scan_words_repository.dart';
import '../data/repositories/plan_repository.dart';
import '../data/repositories/planner_repository.dart';
import '../data/repositories/plans_preview.dart';
import '../data/repositories/problem_repository.dart';
import '../data/repositories/reminder_repository.dart';
import '../data/repositories/phone_backup_repository.dart';
import '../data/repositories/phone_calendar_repository.dart';
import '../data/repositories/phone_folder_repository.dart';
import '../data/repositories/photo_repository.dart';
import '../data/repositories/picture_words_repository.dart';
import '../data/repositories/recording_repository.dart';
import '../data/repositories/cover_repository.dart';
import '../data/repositories/friends_repository.dart';
import '../data/repositories/home_widget_repository.dart';
import '../data/repositories/scan_repository.dart';
import '../data/repositories/search_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/storage_repository.dart';
import '../data/repositories/study_sound_repository.dart';
import '../data/repositories/sticker_repository.dart';
import '../data/repositories/undo_repository.dart';
import '../data/repositories/version_repository.dart';
import '../data/repositories/schedule_photo_repository.dart';
import '../data/repositories/schedule_repository.dart';
import '../data/repositories/study_repository.dart';
import '../data/repositories/subject_repository.dart';
import '../data/repositories/writing_sound_repository.dart';
import '../data/services/ai_reports.dart';
import '../data/services/alarms.dart';
import '../data/services/backup_place.dart';
import '../data/services/font_store.dart';
import '../data/services/google_account.dart';
import '../data/services/friends_api.dart';
import '../data/services/home_screen_widget.dart';
import '../data/services/image_store.dart';
import '../data/services/notebook_archive.dart';
import '../data/services/open_ai.dart';
import '../data/services/opened_files.dart';
import '../data/services/pdf_store.dart';
import '../data/services/phone_folder.dart';
import '../data/services/phone_region.dart';
import '../data/services/phone_voice.dart';
import '../data/services/photo_picker.dart';
import '../data/services/photo_straightener.dart';
import '../data/services/picture_decoder.dart';
import '../data/services/plan_server.dart';
import '../data/services/pretend_plans.dart';
import '../data/services/recording_store.dart';
import '../data/services/reminders.dart';
import '../data/services/scan_store.dart';
import '../data/services/shop.dart';
import '../data/services/sound_store.dart';
import '../data/services/study_sound_player.dart';
import '../data/services/text_scanner.dart';
import '../data/services/wallpapers.dart';
import '../ui/editor/notebook_pdf.dart';
import '../ui/notebooks/practice_notebook.dart';

/// App-wide objects. The app passes its database file; tests pass an
/// in-memory database, a [pdfStore], [recordingStore], [imageStore],
/// [stickerStore], [coverStore], [schedulePhotoStore], [fontStore],
/// [soundStore], [scanStore], [phoneFolder] and [notebookArchive] that keep no
/// files, a [pictureDecoder] that needs no real images, a [photoPicker] that
/// opens no camera, a [photoStraightener] and a [textScanner] that work on no
/// real pictures, [openedFiles] that no other app sent, a [googleAccount] that
/// signs in to no one, an [openAi] that sends nothing, a [planServer] and
/// [shop] where nobody pays, a [studySoundPlayer] that plays nothing,
/// [wallpapers] of no real phone, a [phoneRegion] that's the same wherever the
/// tests run, and [problems] that keep no file. A [plansPreview] takes the
/// place of the server and the shop. [showAiCosts] is for the developer's own
/// copy; see [showsAiCosts].
List<SingleChildWidget> appProviders(
  AppDatabase database, {
  ProblemRepository? problems,
  PdfStore? pdfStore,
  RecordingStore? recordingStore,
  ImageStore? imageStore,
  ImageStore? stickerStore,
  ImageStore? coverStore,
  ImageStore? schedulePhotoStore,
  FontStore? fontStore,
  SoundStore? soundStore,
  ScanStore? scanStore,
  PhoneFolder? phoneFolder,
  PictureDecoder pictureDecoder = const PictureDecoder(),
  PhotoPicker? photoPicker,
  PhotoStraightener photoStraightener = const PhotoStraightener(),
  NotebookArchive? notebookArchive,
  OpenedFiles? openedFiles,
  GoogleAccount? googleAccount,
  OpenAi? openAi,
  PlanServer? planServer,
  Shop shop = const NoShop(),
  PlansPreview? plansPreview,
  Reminders? reminders,
  Alarms? alarms,
  StudySoundPlayer? studySoundPlayer,
  FriendsApi? friendsApi,
  HomeScreenWidget homeScreenWidget = const HomeScreenWidget(),
  TextScanner textScanner = const MlKitTextScanner(),
  Wallpapers wallpapers = const Wallpapers(),
  PhoneRegion phoneRegion = const PhoneRegion(),
  PhoneVoice? phoneVoice,
  AiReports? aiReports,
  bool showAiCosts = showsAiCosts,
}) {
  final pdfs = pdfStore ?? PdfStore();
  final recordings = recordingStore ?? RecordingStore();
  final images = imageStore ?? ImageStore();
  final stickers = stickerStore ?? ImageStore.stickers();
  final fonts = fontStore ?? FontStore();
  final sounds = soundStore ?? SoundStore();
  final soundPlayer = studySoundPlayer ?? StudySoundPlayer(files: sounds);
  final folder = phoneFolder ?? PhoneFolder();
  final notebookPdf = NotebookPdf(
    PageRepository(database),
    ImageRepository(database, images, decoder: pictureDecoder),
    FontRepository(fonts),
    PdfRepository(database, pdfs),
  );
  return [
    Provider<NotebookRepository>(create: (_) => NotebookRepository(database)),
    Provider<PageRepository>(create: (_) => PageRepository(database)),
    Provider<SettingsRepository>(create: (_) => SettingsRepository(database)),
    Provider<PdfRepository>(create: (_) => PdfRepository(database, pdfs)),
    Provider<UndoRepository>(create: (_) => UndoRepository(database)),
    Provider<ProblemRepository>(
      create: (_) => problems ?? ProblemRepository(database),
    ),
    Provider<PlannerRepository>(create: (_) => PlannerRepository(database)),
    Provider<SubjectRepository>(create: (_) => SubjectRepository(database)),
    Provider<PageDesignRepository>(
      create: (_) => PageDesignRepository(database),
    ),
    Provider<ScheduleRepository>(create: (_) => ScheduleRepository(database)),
    Provider<PhoneCalendarRepository>(
      create: (_) => PhoneCalendarRepository(database),
    ),
    Provider<ReminderRepository>(
      // Made at once: each start of the app sets the reminders of repeating
      // entries further ahead, even if the planner isn't opened.
      lazy: false,
      create: (_) =>
          ReminderRepository(
            reminders ?? Reminders(),
            alarms: alarms ?? Alarms(),
            settings: SettingsRepository(database),
          )..moveOn(
            PlannerRepository(database),
            schedules: ScheduleRepository(database),
          ),
    ),
    Provider<VersionRepository>(
      create: (_) => VersionRepository(database, pdfs, images, recordings),
    ),
    Provider<RecordingRepository>(
      create: (_) => RecordingRepository(database, recordings),
    ),
    Provider<ImageRepository>(
      create: (_) => ImageRepository(database, images, decoder: pictureDecoder),
    ),
    Provider<PhotoRepository>(
      create: (_) => PhotoRepository(
        SettingsRepository(database),
        picker: photoPicker,
        decoder: pictureDecoder,
        straightener: photoStraightener,
      ),
    ),
    Provider<ScanRepository>(
      create: (context) => ScanRepository(
        context.read(),
        SettingsRepository(database),
        picker: photoPicker,
        store: scanStore,
        decoder: pictureDecoder,
      ),
    ),
    Provider<OpenedFileRepository>(
      create: (_) => OpenedFileRepository(files: openedFiles),
    ),
    ChangeNotifierProvider<PageClipRepository>(
      create: (_) => PageClipRepository(),
    ),
    Provider<StickerRepository>(
      create: (_) =>
          StickerRepository(database, stickers, decoder: pictureDecoder),
    ),
    Provider<NotebookFileRepository>(
      create: (_) => NotebookFileRepository(
        database,
        pdfs,
        recordings,
        imageStore: images,
        stickerStore: stickers,
        fontStore: fonts,
        archive: notebookArchive,
      ),
    ),
    Provider<DriveBackupRepository>(
      create: (_) => DriveBackupRepository(
        database,
        pdfs,
        recordings,
        account: googleAccount ?? GoogleAccount(),
        imageStore: images,
        stickerStore: stickers,
        fontStore: fonts,
        notesPdf: (id, title) => notebookPdf.write(id, title: title),
      ),
    ),
    Provider<NotebookPdf>.value(value: notebookPdf),
    Provider<PracticeNotebook>(
      create: (context) => PracticeNotebook(context.read(), context.read()),
    ),
    Provider<HandwritingRepository>(
      create: (_) => const HandwritingRepository(),
    ),
    Provider<FontRepository>(create: (_) => FontRepository(fonts)),
    Provider<PictureWordsRepository>(
      create: (context) => PictureWordsRepository(
        database,
        imageRepository: context.read(),
        scanner: textScanner,
      ),
    ),
    Provider<PdfScanWordsRepository>(
      create: (_) => PdfScanWordsRepository(
        database,
        pdfRepository: PdfRepository(database, pdfs),
        scanner: textScanner,
      ),
    ),
    Provider<NotebookTextRepository>(
      create: (context) => NotebookTextRepository(
        pageRepository: PageRepository(database),
        pdfRepository: PdfRepository(database, pdfs),
        handwritingRepository: const HandwritingRepository(),
        settingsRepository: SettingsRepository(database),
        pictureWordsRepository: context.read(),
        pdfScanWordsRepository: context.read(),
      ),
    ),
    Provider<FriendsRepository>(
      // Made at once, so the study timer's state is sent as it changes.
      lazy: false,
      create: (_) => FriendsRepository(
        SettingsRepository(database),
        friendsApi ?? FriendsApi(),
        subjects: SubjectRepository(database),
      )..startSyncing(),
      dispose: (_, friends) => friends.dispose(),
    ),
    Provider<HomeWidgetRepository>(
      // Made at once, so the home screen widget keeps up with changes.
      lazy: false,
      create: (_) => HomeWidgetRepository(
        PlannerRepository(database),
        SettingsRepository(database),
        homeScreenWidget,
      )..startSyncing(),
      dispose: (_, widget) => widget.dispose(),
    ),
    Provider<CoverRepository>(
      create: (_) => CoverRepository(
        coverStore ?? ImageStore.covers(),
        picker: photoPicker,
        decoder: pictureDecoder,
      ),
    ),
    Provider<SchedulePhotoRepository>(
      create: (_) => SchedulePhotoRepository(
        schedulePhotoStore ?? ImageStore.schedulePhotos(),
      ),
    ),
    Provider<Wallpapers>.value(value: wallpapers),
    Provider<PhoneRegion>.value(value: phoneRegion),
    Provider<AiReports>(create: (_) => aiReports ?? AiReports()),
    Provider<PhoneVoice>(create: (_) => phoneVoice ?? PhoneVoice()),
    // Opened by the editor while writing sounds, and closed with it.
    Provider<WritingSoundRepository>(create: (_) => WritingSoundRepository()),
    Provider<StudySoundRepository>(
      create: (_) => StudySoundRepository(soundPlayer),
      dispose: (_, sounds) => unawaited(sounds.close()),
    ),
    Provider<OwnSoundRepository>(
      create: (_) =>
          OwnSoundRepository(database, store: sounds, player: soundPlayer),
    ),
    Provider<SearchRepository>(
      create: (context) => SearchRepository(
        database,
        notebookRepository: NotebookRepository(database),
        pageRepository: PageRepository(database),
        notebookTextRepository: context.read(),
        pictureWordsRepository: context.read(),
        pdfScanWordsRepository: context.read(),
      ),
    ),
    if (plansPreview != null)
      ChangeNotifierProvider<PlansPreview>.value(value: plansPreview),
    ChangeNotifierProvider<PlanRepository>(
      // Made at once: what was paid for just before the app was closed may
      // not be set up yet.
      lazy: false,
      create: (_) {
        final plans = PlanRepository(
          SettingsRepository(database),
          server: plansPreview?.server ?? planServer,
          shop: plansPreview?.shop ?? shop,
          clock: plansPreview?.now,
        );
        // The server is only asked where the study tools are used, but a
        // preview's is in the app itself.
        unawaited(plansPreview == null ? plans.start() : plans.refresh());
        return plans;
      },
    ),
    Provider<AiRepository>(
      create: (context) => AiRepository(
        SettingsRepository(database),
        openAi:
            openAi ??
            (plansPreview == null
                ? null
                : PretendlyPaidAi(plansPreview.server)),
        plans: context.read(),
        showsCosts: showAiCosts,
      ),
    ),
    Provider<StudyRepository>(
      create: (context) => StudyRepository(
        database,
        aiRepository: context.read(),
        notebookTextRepository: context.read(),
      ),
    ),
    Provider<FlashcardReminderRepository>(
      // Made at once, so the reminders keep up with the cards.
      lazy: false,
      create: (context) => FlashcardReminderRepository(
        context.read(),
        SettingsRepository(database),
        context.read(),
      )..startSyncing(),
      dispose: (_, reminder) => reminder.dispose(),
    ),
    Provider<StorageRepository>(
      create: (_) => StorageRepository(database, phoneFolder: folder),
    ),
    Provider<PhoneFolderRepository>(
      create: (_) => PhoneFolderRepository(
        database,
        pdfs,
        recordings,
        images,
        folder: folder,
      ),
    ),
    Provider<PhoneBackupRepository>(
      create: (context) => PhoneBackupRepository(
        database,
        files: context.read(),
        copies: context.read(),
        folder: BackupFolder(folder),
      ),
    ),
  ];
}
