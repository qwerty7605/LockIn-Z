import 'dart:convert';

import 'package:flutter/widgets.dart' show StringCharacters;

import '../../domain/models/notebook.dart';

/// [title] as the name of a file ending in [extension], such as
/// `Biology.pdf`, also if it ends in that already.
String fileNameFor(String title, String extension) {
  final end = '.$extension';
  final base = title.toLowerCase().endsWith(end)
      ? title.substring(0, title.length - end.length)
      : title;
  return '${folderNameFor(base)}$end';
}

/// [title] as the name of a folder. Characters some systems don't allow in
/// names become dashes.
String folderNameFor(String title) {
  var name = title.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F\x7F]'), '-').trim();
  // Leading dots hide files on some systems.
  name = name.replaceFirst(RegExp(r'^\.+'), '').trim();
  // Names can have up to 255 bytes, which most scripts use more of.
  while (name.length > 100 || utf8.encode(name).length > 200) {
    name = name.characters.skipLast(1).toString();
  }
  // Windows drops trailing dots and spaces.
  name = name.replaceFirst(RegExp(r'[. ]+$'), '');
  return name.isEmpty ? Notebook.defaultTitle : name;
}

/// [id] as the name of a file, which can only be one in the folder it's put
/// in. Throws an [ArgumentError] if it could be anywhere else, like
/// `../settings`.
///
/// IDs from outside the app are checked where they come in. This is in case
/// one ever isn't.
String safeFileId(String id) => RegExp(r'^[A-Za-z0-9_-]{1,100}$').hasMatch(id)
    ? id
    : throw ArgumentError.value(id, 'id', "Can't name a file");

/// The name of the file of a recording started at [startedAt], in local
/// time, such as `2026-12-16 09-30-05.m4a`.
String recordingFileName(DateTime startedAt) {
  final time = startedAt.toLocal();
  String two(int number) => '$number'.padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)} '
      '${two(time.hour)}-${two(time.minute)}-${two(time.second)}.m4a';
}
