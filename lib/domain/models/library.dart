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
    )._repaired();
  }

  /// By ID.
  final Map<String, Folder> folders;

  /// Which folder each notebook is in, by notebook ID.
  final Map<String, String> placements;

  /// The IDs of the notebooks shown first.
  final Set<String> pinned;
  final NotebookSort sort;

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

  /// This library with [other]'s folders, places and pins added. Where both
  /// have the same folder or notebook, [other] wins. Keeps this order.
  Library mergedWith(Library other) => _copy(
    folders: {...folders, ...other.folders},
    placements: {...placements, ...other.placements},
    pinned: {...pinned, ...other.pinned},
  )._repaired();

  /// Leaves only the places and pins of [notebookIds], so notebooks that
  /// were deleted are forgotten.
  Library keepingOnly(Set<String> notebookIds) => _copy(
    placements: {
      for (final MapEntry(:key, :value) in placements.entries)
        if (notebookIds.contains(key)) key: value,
    },
    pinned: pinned.intersection(notebookIds),
  );

  Map<String, Object?> toJson() => {
    'folders': [for (final folder in folders.values) folder.toJson()],
    'placements': placements,
    'pinned': pinned.toList(),
    'sort': sort.name,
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
  }) => Library(
    folders: folders ?? this.folders,
    placements: placements ?? this.placements,
    pinned: pinned ?? this.pinned,
    sort: sort ?? this.sort,
  );
}
