import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Picks files on Android through MainActivity.kt, which copies each one
/// into the app's cache a little at a time. The file_selector package reads
/// picked files whole into memory, which runs out with a big PDF or backup
/// and closes the app (https://github.com/flutter/flutter/issues/141002).
/// The package's own functions, such as `openFile`, then use this.
class AndroidFilePicker extends FileSelectorPlatform {
  AndroidFilePicker(this._others);

  /// What does the rest, such as picking a folder.
  final FileSelectorPlatform _others;

  static const _channel = MethodChannel('lockin_z/picked_files');

  /// Picks files with this on Android. Elsewhere the package already gives
  /// paths without reading the files.
  static void use() {
    if (kIsWeb || !Platform.isAndroid) return;
    FileSelectorPlatform.instance = AndroidFilePicker(
      FileSelectorPlatform.instance,
    );
  }

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => (await _pick(acceptedTypeGroups, multiple: false)).firstOrNull;

  @override
  Future<List<XFile>> openFiles({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) => _pick(acceptedTypeGroups, multiple: true);

  @override
  Future<String?> getDirectoryPathWithOptions(FileDialogOptions options) =>
      _others.getDirectoryPathWithOptions(options);

  @override
  Future<List<String>> getDirectoryPathsWithOptions(
    FileDialogOptions options,
  ) => _others.getDirectoryPathsWithOptions(options);

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) => _others.getSaveLocation(
    acceptedTypeGroups: acceptedTypeGroups,
    options: options,
  );

  /// Asks for files of [groups]' types, all of them if none are given, and
  /// returns copies named as the user knows them; none if they cancel.
  /// Throws [PlatformException] if they can't be copied.
  Future<List<XFile>> _pick(
    List<XTypeGroup>? groups, {
    required bool multiple,
  }) async {
    final picked = await _channel.invokeListMethod<Object?>('pick', {
      'mimeTypes': [
        for (final group in groups ?? const <XTypeGroup>[]) ...?group.mimeTypes,
      ],
      'extensions': [
        for (final group in groups ?? const <XTypeGroup>[])
          ...?group.extensions,
      ],
      'multiple': multiple,
    });
    return [
      for (final copy in picked ?? const <Object?>[])
        if (copy case {'path': final String path}) XFile(path),
    ];
  }
}
