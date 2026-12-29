import 'outside_values.dart' show isId;
import 'picture_place.dart';

/// A folder that notebooks and other folders are kept in.
class Folder {
  const Folder({
    required this.id,
    required this.name,
    required this.createdAt,
    this.parentId,
    this.color,
  });

  /// The name used when the user leaves it empty.
  static const defaultName = 'Untitled folder';

  /// The colors a folder can have, as 32-bit ARGB. The first is the default.
  static const colors = [
    0xFFC8B0D4, // lilac
    0xFFF8CBDC, // blush
    0xFFB5D8C3, // sage
    0xFFAFCDEB, // sky
    0xFFF7D98B, // sunflower
    0xFFF6B99B, // peach
    0xFFB8E3E0, // mint
    0xFFC9C5CC, // stone
  ];

  final String id;
  final String name;
  final DateTime createdAt;

  /// The folder it's in, or null if it's on the home screen.
  final String? parentId;

  /// 32-bit ARGB, or null for the default.
  final int? color;

  int get shownColor => color ?? colors.first;

  Folder copyWith({String? name, int? color}) => Folder(
    id: id,
    name: name ?? this.name,
    createdAt: createdAt,
    parentId: parentId,
    color: color ?? this.color,
  );

  Folder movedTo(String? parentId) => Folder(
    id: id,
    name: name,
    createdAt: createdAt,
    parentId: parentId,
    color: color,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'parentId': ?parentId,
    'color': ?color,
  };

  /// Reads a folder saved by [toJson], or null if it's damaged.
  static Folder? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    final name = json['name'];
    final createdAt = DateTime.tryParse('${json['createdAt']}');
    final parentId = json['parentId'];
    final color = json['color'];
    if (id is! String || id.isEmpty || name is! String || createdAt == null) {
      return null;
    }
    return Folder(
      id: id,
      name: name,
      createdAt: createdAt.toUtc(),
      parentId: parentId is String ? parentId : null,
      color: color is int ? color : null,
    );
  }
}

/// A colored label notebooks can have, to group them across folders.
class NotebookLabel {
  const NotebookLabel({
    required this.id,
    required this.name,
    required this.color,
  });

  /// The colors a label can have, as 32-bit ARGB: stronger than folders',
  /// so a small dot shows.
  static const colors = [
    0xFF8E5BA8, // purple
    0xFFD9597F, // rose
    0xFF3F9A6B, // green
    0xFF3B7DC4, // blue
    0xFFE0A526, // gold
    0xFFE07A45, // orange
    0xFF2A9D96, // teal
    0xFF7A7480, // gray
  ];

  final String id;
  final String name;
  final int color;

  NotebookLabel copyWith({String? name, int? color}) => NotebookLabel(
    id: id,
    name: name ?? this.name,
    color: color ?? this.color,
  );

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'color': color};

  /// Reads a label saved by [toJson], or null if it's damaged.
  static NotebookLabel? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    final name = json['name'];
    final color = json['color'];
    if (id is! String || id.isEmpty || name is! String) return null;
    return NotebookLabel(
      id: id,
      name: name,
      color: color is int ? color : colors.first,
    );
  }
}

/// How a notebook's cover looks: a color, or a picture from the phone.
class CoverLook {
  const CoverLook({
    this.color,
    this.pictureId,
    this.place = PicturePlace.middle,
  });

  /// 32-bit ARGB, or null for the default.
  final int? color;

  /// The kept picture's ID, which wins over [color].
  final String? pictureId;

  /// The part of the picture that shows. [color] is beside one that shows
  /// whole.
  final PicturePlace place;

  bool get isDefault => color == null && pictureId == null;

  Map<String, Object?> toJson() => {
    'color': ?color,
    'pictureId': ?pictureId,
    if (pictureId != null && place != PicturePlace.middle)
      'place': place.toJson(),
  };

  static CoverLook? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final color = json['color'];
    final pictureId = json['pictureId'];
    final look = CoverLook(
      color: color is int ? color : null,
      pictureId: pictureId is String && isId(pictureId) ? pictureId : null,
      place: PicturePlace.fromJson(json['place']),
    );
    return look.isDefault ? null : look;
  }
}

/// How the notebooks in a folder are ordered. Stored by name, so values can
/// be added but never renamed.
enum NotebookSort {
  /// Most recently edited first.
  edited,

  /// A to Z.
  name,

  /// Newest first.
  created,
}

/// How the user keeps their notebooks: the folders, which folder each
/// notebook is in, which are pinned to the top, and the order. A notebook
/// that's in no folder, or in one that's gone, is on the home screen.
class Library {
  const Library({
    this.folders = const {},
    this.placements = const {},
    this.pinned = const {},
    this.sort = NotebookSort.edited,
    this.labels = const {},
    this.notebookLabels = const {},
    this.covers = const {},
  });

  /// Reads a library saved by [toJson]. Anything damaged is left out, and a
  /// folder whose parent is gone, or that would be inside itself, goes to
  /// the home screen.
  factory Library.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const Library();
    final folders = <String, Folder>{};
    if (json['folders'] case final List<Object?> list) {
      for (final folder in list.map(Folder.fromJson).nonNulls) {
        folders[folder.id] = folder;
      }
    }
    return Library(
      folders: folders,
      placements: {
        if (json['placements'] case final Map<String, Object?> map)
          for (final MapEntry(:key, :value) in map.entries)
            if (value is String) key: value,
      },
      pinned: {
        if (json['pinned'] case final List<Object?> list)
          for (final id in list)
            if (id is String) id,
      },
      sort:
          NotebookSort.values.asNameMap()[json['sort']] ?? NotebookSort.edited,
      labels: {
        if (json['labels'] case final List<Object?> list)
          for (final label in list.map(NotebookLabel.fromJson).nonNulls)
            label.id: label,
      },
      notebookLabels: {
        if (json['notebookLabels'] case final Map<String, Object?> map)
          for (final MapEntry(:key, :value) in map.entries)
            if (value is List<Object?>) key: {...value.whereType<String>()},
      },
      covers: {
        if (json['covers'] case final Map<String, Object?> map)
          for (final MapEntry(:key, :value) in map.entries)
            key: ?CoverLook.fromJson(value),
      },
    )._repaired();
  }

  /// By ID.
  final Map<String, Folder> folders;

  /// Which folder each notebook is in, by notebook ID.
  final Map<String, String> placements;

  /// The IDs of the notebooks shown first.
  final Set<String> pinned;
  final NotebookSort sort;

  /// By ID.
  final Map<String, NotebookLabel> labels;

  /// The IDs of each notebook's labels, by notebook ID. May name labels
  /// that are gone; [labelsOf] leaves those out.
  final Map<String, Set<String>> notebookLabels;

  /// How each notebook's cover looks, by notebook ID; missing for the
  /// default.
  final Map<String, CoverLook> covers;

  /// The labels A to Z.
  List<NotebookLabel> get sortedLabels =>
      labels.values.toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// [notebookId]'s labels, A to Z.
  List<NotebookLabel> labelsOf(String notebookId) => [
    for (final label in sortedLabels)
      if (notebookLabels[notebookId]?.contains(label.id) ?? false) label,
  ];

  /// The look of [notebookId]'s cover.
  CoverLook coverOf(String notebookId) =>
      covers[notebookId] ?? const CoverLook();

  /// The folder [notebookId] is in, or null for the home screen.
  String? folderOf(String notebookId) {
    final id = placements[notebookId];
    return folders.containsKey(id) ? id : null;
  }

  /// The folders right inside [parentId], or on the home screen for null,
  /// A to Z.
  List<Folder> foldersIn(String? parentId) => [
    for (final folder in folders.values)
      if (folder.parentId == parentId) folder,
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// The folders from the home screen down to [folderId], it included.
  List<Folder> pathTo(String? folderId) {
    final path = <Folder>[];
    var folder = folders[folderId];
    while (folder != null && path.length <= folders.length) {
      path.insert(0, folder);
      folder = folders[folder.parentId];
    }
    return path;
  }

  /// Whether [folderId] is [ancestorId] or somewhere inside it.
  bool isWithin(String? folderId, String ancestorId) =>
      pathTo(folderId).any((folder) => folder.id == ancestorId);

  bool isPinned(String notebookId) => pinned.contains(notebookId);

  /// Adds [folder], or replaces the one with its ID.
  Library withFolder(Folder folder) =>
      _copy(folders: {...folders, folder.id: folder})._repaired();

  /// Takes out folder [id]. What was in it moves to the folder it was in.
  Library withoutFolder(String id) {
    final gone = folders[id];
    if (gone == null) return this;
    return _copy(
      folders: {
        for (final folder in folders.values)
          if (folder.id != id)
            folder.id: folder.parentId == id
                ? folder.movedTo(gone.parentId)
                : folder,
      },
      placements: {
        for (final MapEntry(:key, :value) in placements.entries)
          if (value != id) key: value,
        for (final MapEntry(:key, :value) in placements.entries)
          if (value == id) key: ?gone.parentId,
      },
    );
  }

  /// Moves folder [id] into [parentId], or to the home screen for null.
  /// Does nothing if that's inside the folder itself.
  Library withFolderMoved(String id, String? parentId) {
    final folder = folders[id];
    if (folder == null) return this;
    if (parentId != null && isWithin(parentId, id)) return this;
    return withFolder(folder.movedTo(parentId));
  }

  /// Puts notebook [notebookId] in [folderId], or on the home screen for
  /// null.
  Library withNotebookIn(String notebookId, String? folderId) => _copy(
    placements: {
      for (final MapEntry(:key, :value) in placements.entries)
        if (key != notebookId) key: value,
      if (folderId != null && folders.containsKey(folderId))
        notebookId: folderId,
    },
  );

  Library withPinned(String notebookId, bool value) => _copy(
    pinned: value
        ? {...pinned, notebookId}
        : {
            for (final id in pinned)
              if (id != notebookId) id,
          },
  );

  Library withSort(NotebookSort sort) => _copy(sort: sort);

  /// Adds [label], or replaces the one with its ID.
  Library withLabel(NotebookLabel label) =>
      _copy(labels: {...labels, label.id: label});

  /// Takes out label [id], from every notebook too.
  Library withoutLabel(String id) => _copy(
    labels: {
      for (final label in labels.values)
        if (label.id != id) label.id: label,
    },
    notebookLabels: {
      for (final MapEntry(:key, :value) in notebookLabels.entries)
        if (value.difference({id}) case final rest when rest.isNotEmpty)
          key: rest,
    },
  );

  /// Gives [notebookId] label [labelId], or takes it away.
  Library withNotebookLabel(String notebookId, String labelId, bool value) {
    final now = {...?notebookLabels[notebookId]};
    value ? now.add(labelId) : now.remove(labelId);
    return _copy(
      notebookLabels: {
        for (final MapEntry(:key, :value) in notebookLabels.entries)
          if (key != notebookId) key: value,
        if (now.isNotEmpty) notebookId: now,
      },
    );
  }

  /// Forgets notebook [notebookId]: its folder, pin, labels and cover.
  Library forgetting(String notebookId) => withNotebookIn(notebookId, null)
      .withPinned(notebookId, false)
      .withCover(notebookId, const CoverLook())
      ._copy(
        notebookLabels: {
          for (final MapEntry(:key, :value) in notebookLabels.entries)
            if (key != notebookId) key: value,
        },
      );

  /// Gives [notebookId]'s cover [look].
  Library withCover(String notebookId, CoverLook look) => _copy(
    covers: {
      for (final MapEntry(:key, :value) in covers.entries)
        if (key != notebookId) key: value,
      if (!look.isDefault) notebookId: look,
    },
  );

  /// This library with [other]'s folders, places and pins added. Where both
  /// have the same folder or notebook, [other] wins. Keeps this order.
  Library mergedWith(Library other) => _copy(
    folders: {...folders, ...other.folders},
    placements: {...placements, ...other.placements},
    pinned: {...pinned, ...other.pinned},
    labels: {...labels, ...other.labels},
    notebookLabels: {...notebookLabels, ...other.notebookLabels},
    covers: {...covers, ...other.covers},
  )._repaired();

  /// Leaves only the places and pins of [notebookIds], so notebooks that
  /// were deleted are forgotten.
  Library keepingOnly(Set<String> notebookIds) => _copy(
    placements: {
      for (final MapEntry(:key, :value) in placements.entries)
        if (notebookIds.contains(key)) key: value,
    },
    pinned: pinned.intersection(notebookIds),
    notebookLabels: {
      for (final MapEntry(:key, :value) in notebookLabels.entries)
        if (notebookIds.contains(key)) key: value,
    },
    covers: {
      for (final MapEntry(:key, :value) in covers.entries)
        if (notebookIds.contains(key)) key: value,
    },
  );

  Map<String, Object?> toJson() => {
    'folders': [for (final folder in folders.values) folder.toJson()],
    'placements': placements,
    'pinned': pinned.toList(),
    'sort': sort.name,
    'labels': [for (final label in labels.values) label.toJson()],
    'notebookLabels': {
      for (final MapEntry(:key, :value) in notebookLabels.entries)
        key: value.toList(),
    },
    'covers': {
      for (final MapEntry(:key, :value) in covers.entries) key: value.toJson(),
    },
  };

  /// Sends folders whose parent is gone, or that are inside themselves, to
  /// the home screen.
  Library _repaired() {
    var repaired = folders;
    for (final folder in folders.values) {
      final parent = folder.parentId;
      if (parent == null) continue;
      if (!folders.containsKey(parent) || _loops(folder.id)) {
        repaired = {...repaired, folder.id: folder.movedTo(null)};
      }
    }
    return identical(repaired, folders) ? this : _copy(folders: repaired);
  }

  bool _loops(String id) {
    final seen = <String>{};
    String? at = id;
    while (at != null) {
      if (!seen.add(at)) return true;
      at = folders[at]?.parentId;
    }
    return false;
  }

  Library _copy({
    Map<String, Folder>? folders,
    Map<String, String>? placements,
    Set<String>? pinned,
    NotebookSort? sort,
    Map<String, NotebookLabel>? labels,
    Map<String, Set<String>>? notebookLabels,
    Map<String, CoverLook>? covers,
  }) => Library(
    folders: folders ?? this.folders,
    placements: placements ?? this.placements,
    pinned: pinned ?? this.pinned,
    sort: sort ?? this.sort,
    labels: labels ?? this.labels,
    notebookLabels: notebookLabels ?? this.notebookLabels,
    covers: covers ?? this.covers,
  );
}
