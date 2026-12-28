// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $NotebooksTable extends Notebooks
    with TableInfo<$NotebooksTable, NotebookRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotebooksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, title, createdAt, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notebooks';
  @override
  VerificationContext validateIntegrity(
    Insertable<NotebookRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NotebookRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NotebookRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $NotebooksTable createAlias(String alias) {
    return $NotebooksTable(attachedDatabase, alias);
  }
}

class NotebookRow extends DataClass implements Insertable<NotebookRow> {
  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  const NotebookRow({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  NotebooksCompanion toCompanion(bool nullToAbsent) {
    return NotebooksCompanion(
      id: Value(id),
      title: Value(title),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory NotebookRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NotebookRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  NotebookRow copyWith({
    String? id,
    String? title,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => NotebookRow(
    id: id ?? this.id,
    title: title ?? this.title,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  NotebookRow copyWithCompanion(NotebooksCompanion data) {
    return NotebookRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NotebookRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, title, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NotebookRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class NotebooksCompanion extends UpdateCompanion<NotebookRow> {
  final Value<String> id;
  final Value<String> title;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const NotebooksCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NotebooksCompanion.insert({
    required String id,
    required String title,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<NotebookRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NotebooksCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return NotebooksCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotebooksCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PdfFilesTable extends PdfFiles
    with TableInfo<$PdfFilesTable, PdfFileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PdfFilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES notebooks (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageCountMeta = const VerificationMeta(
    'pageCount',
  );
  @override
  late final GeneratedColumn<int> pageCount = GeneratedColumn<int>(
    'page_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    notebookId,
    name,
    pageCount,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pdf_files';
  @override
  VerificationContext validateIntegrity(
    Insertable<PdfFileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_notebookIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('page_count')) {
      context.handle(
        _pageCountMeta,
        pageCount.isAcceptableOrUnknown(data['page_count']!, _pageCountMeta),
      );
    } else if (isInserting) {
      context.missing(_pageCountMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PdfFileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PdfFileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      pageCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page_count'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PdfFilesTable createAlias(String alias) {
    return $PdfFilesTable(attachedDatabase, alias);
  }
}

class PdfFileRow extends DataClass implements Insertable<PdfFileRow> {
  final String id;
  final String notebookId;

  /// The file's name when it was imported, like `Lecture 3.pdf`.
  final String name;
  final int pageCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  const PdfFileRow({
    required this.id,
    required this.notebookId,
    required this.name,
    required this.pageCount,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['notebook_id'] = Variable<String>(notebookId);
    map['name'] = Variable<String>(name);
    map['page_count'] = Variable<int>(pageCount);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PdfFilesCompanion toCompanion(bool nullToAbsent) {
    return PdfFilesCompanion(
      id: Value(id),
      notebookId: Value(notebookId),
      name: Value(name),
      pageCount: Value(pageCount),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory PdfFileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PdfFileRow(
      id: serializer.fromJson<String>(json['id']),
      notebookId: serializer.fromJson<String>(json['notebookId']),
      name: serializer.fromJson<String>(json['name']),
      pageCount: serializer.fromJson<int>(json['pageCount']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'notebookId': serializer.toJson<String>(notebookId),
      'name': serializer.toJson<String>(name),
      'pageCount': serializer.toJson<int>(pageCount),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PdfFileRow copyWith({
    String? id,
    String? notebookId,
    String? name,
    int? pageCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => PdfFileRow(
    id: id ?? this.id,
    notebookId: notebookId ?? this.notebookId,
    name: name ?? this.name,
    pageCount: pageCount ?? this.pageCount,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PdfFileRow copyWithCompanion(PdfFilesCompanion data) {
    return PdfFileRow(
      id: data.id.present ? data.id.value : this.id,
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      name: data.name.present ? data.name.value : this.name,
      pageCount: data.pageCount.present ? data.pageCount.value : this.pageCount,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PdfFileRow(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('name: $name, ')
          ..write('pageCount: $pageCount, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, notebookId, name, pageCount, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PdfFileRow &&
          other.id == this.id &&
          other.notebookId == this.notebookId &&
          other.name == this.name &&
          other.pageCount == this.pageCount &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PdfFilesCompanion extends UpdateCompanion<PdfFileRow> {
  final Value<String> id;
  final Value<String> notebookId;
  final Value<String> name;
  final Value<int> pageCount;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PdfFilesCompanion({
    this.id = const Value.absent(),
    this.notebookId = const Value.absent(),
    this.name = const Value.absent(),
    this.pageCount = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PdfFilesCompanion.insert({
    required String id,
    required String notebookId,
    required String name,
    required int pageCount,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       notebookId = Value(notebookId),
       name = Value(name),
       pageCount = Value(pageCount),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<PdfFileRow> custom({
    Expression<String>? id,
    Expression<String>? notebookId,
    Expression<String>? name,
    Expression<int>? pageCount,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (notebookId != null) 'notebook_id': notebookId,
      if (name != null) 'name': name,
      if (pageCount != null) 'page_count': pageCount,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PdfFilesCompanion copyWith({
    Value<String>? id,
    Value<String>? notebookId,
    Value<String>? name,
    Value<int>? pageCount,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PdfFilesCompanion(
      id: id ?? this.id,
      notebookId: notebookId ?? this.notebookId,
      name: name ?? this.name,
      pageCount: pageCount ?? this.pageCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (pageCount.present) {
      map['page_count'] = Variable<int>(pageCount.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PdfFilesCompanion(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('name: $name, ')
          ..write('pageCount: $pageCount, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PagesTable extends Pages with TableInfo<$PagesTable, PageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES notebooks (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<PaperStyle, String> paper =
      GeneratedColumn<String>(
        'paper',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: Constant(PaperStyle.blank.name),
      ).withConverter<PaperStyle>($PagesTable.$converterpaper);
  static const VerificationMeta _paperSpacingMeta = const VerificationMeta(
    'paperSpacing',
  );
  @override
  late final GeneratedColumn<double> paperSpacing = GeneratedColumn<double>(
    'paper_spacing',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _paperColorMeta = const VerificationMeta(
    'paperColor',
  );
  @override
  late final GeneratedColumn<int> paperColor = GeneratedColumn<int>(
    'paper_color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _paperLineColorMeta = const VerificationMeta(
    'paperLineColor',
  );
  @override
  late final GeneratedColumn<int> paperLineColor = GeneratedColumn<int>(
    'paper_line_color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _paperTemplateMeta = const VerificationMeta(
    'paperTemplate',
  );
  @override
  late final GeneratedColumn<String> paperTemplate = GeneratedColumn<String>(
    'paper_template',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bookmarkMeta = const VerificationMeta(
    'bookmark',
  );
  @override
  late final GeneratedColumn<String> bookmark = GeneratedColumn<String>(
    'bookmark',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<double> width = GeneratedColumn<double>(
    'width',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(NotebookPage.a4Width),
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<double> height = GeneratedColumn<double>(
    'height',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(NotebookPage.a4Height),
  );
  static const VerificationMeta _pdfFileIdMeta = const VerificationMeta(
    'pdfFileId',
  );
  @override
  late final GeneratedColumn<String> pdfFileId = GeneratedColumn<String>(
    'pdf_file_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES pdf_files (id)',
    ),
  );
  static const VerificationMeta _pdfPageIndexMeta = const VerificationMeta(
    'pdfPageIndex',
  );
  @override
  late final GeneratedColumn<int> pdfPageIndex = GeneratedColumn<int>(
    'pdf_page_index',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    notebookId,
    position,
    paper,
    paperSpacing,
    paperColor,
    paperLineColor,
    paperTemplate,
    bookmark,
    width,
    height,
    pdfFileId,
    pdfPageIndex,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pages';
  @override
  VerificationContext validateIntegrity(
    Insertable<PageRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_notebookIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('paper_spacing')) {
      context.handle(
        _paperSpacingMeta,
        paperSpacing.isAcceptableOrUnknown(
          data['paper_spacing']!,
          _paperSpacingMeta,
        ),
      );
    }
    if (data.containsKey('paper_color')) {
      context.handle(
        _paperColorMeta,
        paperColor.isAcceptableOrUnknown(data['paper_color']!, _paperColorMeta),
      );
    }
    if (data.containsKey('paper_line_color')) {
      context.handle(
        _paperLineColorMeta,
        paperLineColor.isAcceptableOrUnknown(
          data['paper_line_color']!,
          _paperLineColorMeta,
        ),
      );
    }
    if (data.containsKey('paper_template')) {
      context.handle(
        _paperTemplateMeta,
        paperTemplate.isAcceptableOrUnknown(
          data['paper_template']!,
          _paperTemplateMeta,
        ),
      );
    }
    if (data.containsKey('bookmark')) {
      context.handle(
        _bookmarkMeta,
        bookmark.isAcceptableOrUnknown(data['bookmark']!, _bookmarkMeta),
      );
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    }
    if (data.containsKey('pdf_file_id')) {
      context.handle(
        _pdfFileIdMeta,
        pdfFileId.isAcceptableOrUnknown(data['pdf_file_id']!, _pdfFileIdMeta),
      );
    }
    if (data.containsKey('pdf_page_index')) {
      context.handle(
        _pdfPageIndexMeta,
        pdfPageIndex.isAcceptableOrUnknown(
          data['pdf_page_index']!,
          _pdfPageIndexMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PageRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      paper: $PagesTable.$converterpaper.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}paper'],
        )!,
      ),
      paperSpacing: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}paper_spacing'],
      ),
      paperColor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paper_color'],
      ),
      paperLineColor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paper_line_color'],
      ),
      paperTemplate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}paper_template'],
      ),
      bookmark: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bookmark'],
      ),
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}width'],
      )!,
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}height'],
      )!,
      pdfFileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pdf_file_id'],
      ),
      pdfPageIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pdf_page_index'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PagesTable createAlias(String alias) {
    return $PagesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<PaperStyle, String, String> $converterpaper =
      const EnumNameConverter<PaperStyle>(PaperStyle.values);
}

class PageRow extends DataClass implements Insertable<PageRow> {
  final String id;
  final String notebookId;

  /// Zero-based place of the page in its notebook.
  final int position;
  final PaperStyle paper;

  /// The space between lines or dots in millimeters, if not the usual one.
  final double? paperSpacing;

  /// 32-bit ARGB: the paper's color, if not white, and its lines', if not
  /// picked by the app.
  final int? paperColor;
  final int? paperLineColor;

  /// For a planner notebook's page, its `PlannerTemplate` as JSON.
  final String? paperTemplate;

  /// For a bookmarked page, its bookmark's name, empty if it has none;
  /// null when the page isn't bookmarked.
  final String? bookmark;

  /// Size in PDF points.
  final double width;
  final double height;

  /// The PDF page shown under the ink, for pages imported from a PDF.
  final String? pdfFileId;

  /// Zero-based page number in that PDF.
  final int? pdfPageIndex;
  final DateTime createdAt;
  final DateTime updatedAt;
  const PageRow({
    required this.id,
    required this.notebookId,
    required this.position,
    required this.paper,
    this.paperSpacing,
    this.paperColor,
    this.paperLineColor,
    this.paperTemplate,
    this.bookmark,
    required this.width,
    required this.height,
    this.pdfFileId,
    this.pdfPageIndex,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['notebook_id'] = Variable<String>(notebookId);
    map['position'] = Variable<int>(position);
    {
      map['paper'] = Variable<String>($PagesTable.$converterpaper.toSql(paper));
    }
    if (!nullToAbsent || paperSpacing != null) {
      map['paper_spacing'] = Variable<double>(paperSpacing);
    }
    if (!nullToAbsent || paperColor != null) {
      map['paper_color'] = Variable<int>(paperColor);
    }
    if (!nullToAbsent || paperLineColor != null) {
      map['paper_line_color'] = Variable<int>(paperLineColor);
    }
    if (!nullToAbsent || paperTemplate != null) {
      map['paper_template'] = Variable<String>(paperTemplate);
    }
    if (!nullToAbsent || bookmark != null) {
      map['bookmark'] = Variable<String>(bookmark);
    }
    map['width'] = Variable<double>(width);
    map['height'] = Variable<double>(height);
    if (!nullToAbsent || pdfFileId != null) {
      map['pdf_file_id'] = Variable<String>(pdfFileId);
    }
    if (!nullToAbsent || pdfPageIndex != null) {
      map['pdf_page_index'] = Variable<int>(pdfPageIndex);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PagesCompanion toCompanion(bool nullToAbsent) {
    return PagesCompanion(
      id: Value(id),
      notebookId: Value(notebookId),
      position: Value(position),
      paper: Value(paper),
      paperSpacing: paperSpacing == null && nullToAbsent
          ? const Value.absent()
          : Value(paperSpacing),
      paperColor: paperColor == null && nullToAbsent
          ? const Value.absent()
          : Value(paperColor),
      paperLineColor: paperLineColor == null && nullToAbsent
          ? const Value.absent()
          : Value(paperLineColor),
      paperTemplate: paperTemplate == null && nullToAbsent
          ? const Value.absent()
          : Value(paperTemplate),
      bookmark: bookmark == null && nullToAbsent
          ? const Value.absent()
          : Value(bookmark),
      width: Value(width),
      height: Value(height),
      pdfFileId: pdfFileId == null && nullToAbsent
          ? const Value.absent()
          : Value(pdfFileId),
      pdfPageIndex: pdfPageIndex == null && nullToAbsent
          ? const Value.absent()
          : Value(pdfPageIndex),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory PageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PageRow(
      id: serializer.fromJson<String>(json['id']),
      notebookId: serializer.fromJson<String>(json['notebookId']),
      position: serializer.fromJson<int>(json['position']),
      paper: $PagesTable.$converterpaper.fromJson(
        serializer.fromJson<String>(json['paper']),
      ),
      paperSpacing: serializer.fromJson<double?>(json['paperSpacing']),
      paperColor: serializer.fromJson<int?>(json['paperColor']),
      paperLineColor: serializer.fromJson<int?>(json['paperLineColor']),
      paperTemplate: serializer.fromJson<String?>(json['paperTemplate']),
      bookmark: serializer.fromJson<String?>(json['bookmark']),
      width: serializer.fromJson<double>(json['width']),
      height: serializer.fromJson<double>(json['height']),
      pdfFileId: serializer.fromJson<String?>(json['pdfFileId']),
      pdfPageIndex: serializer.fromJson<int?>(json['pdfPageIndex']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'notebookId': serializer.toJson<String>(notebookId),
      'position': serializer.toJson<int>(position),
      'paper': serializer.toJson<String>(
        $PagesTable.$converterpaper.toJson(paper),
      ),
      'paperSpacing': serializer.toJson<double?>(paperSpacing),
      'paperColor': serializer.toJson<int?>(paperColor),
      'paperLineColor': serializer.toJson<int?>(paperLineColor),
      'paperTemplate': serializer.toJson<String?>(paperTemplate),
      'bookmark': serializer.toJson<String?>(bookmark),
      'width': serializer.toJson<double>(width),
      'height': serializer.toJson<double>(height),
      'pdfFileId': serializer.toJson<String?>(pdfFileId),
      'pdfPageIndex': serializer.toJson<int?>(pdfPageIndex),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PageRow copyWith({
    String? id,
    String? notebookId,
    int? position,
    PaperStyle? paper,
    Value<double?> paperSpacing = const Value.absent(),
    Value<int?> paperColor = const Value.absent(),
    Value<int?> paperLineColor = const Value.absent(),
    Value<String?> paperTemplate = const Value.absent(),
    Value<String?> bookmark = const Value.absent(),
    double? width,
    double? height,
    Value<String?> pdfFileId = const Value.absent(),
    Value<int?> pdfPageIndex = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => PageRow(
    id: id ?? this.id,
    notebookId: notebookId ?? this.notebookId,
    position: position ?? this.position,
    paper: paper ?? this.paper,
    paperSpacing: paperSpacing.present ? paperSpacing.value : this.paperSpacing,
    paperColor: paperColor.present ? paperColor.value : this.paperColor,
    paperLineColor: paperLineColor.present
        ? paperLineColor.value
        : this.paperLineColor,
    paperTemplate: paperTemplate.present
        ? paperTemplate.value
        : this.paperTemplate,
    bookmark: bookmark.present ? bookmark.value : this.bookmark,
    width: width ?? this.width,
    height: height ?? this.height,
    pdfFileId: pdfFileId.present ? pdfFileId.value : this.pdfFileId,
    pdfPageIndex: pdfPageIndex.present ? pdfPageIndex.value : this.pdfPageIndex,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PageRow copyWithCompanion(PagesCompanion data) {
    return PageRow(
      id: data.id.present ? data.id.value : this.id,
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      position: data.position.present ? data.position.value : this.position,
      paper: data.paper.present ? data.paper.value : this.paper,
      paperSpacing: data.paperSpacing.present
          ? data.paperSpacing.value
          : this.paperSpacing,
      paperColor: data.paperColor.present
          ? data.paperColor.value
          : this.paperColor,
      paperLineColor: data.paperLineColor.present
          ? data.paperLineColor.value
          : this.paperLineColor,
      paperTemplate: data.paperTemplate.present
          ? data.paperTemplate.value
          : this.paperTemplate,
      bookmark: data.bookmark.present ? data.bookmark.value : this.bookmark,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      pdfFileId: data.pdfFileId.present ? data.pdfFileId.value : this.pdfFileId,
      pdfPageIndex: data.pdfPageIndex.present
          ? data.pdfPageIndex.value
          : this.pdfPageIndex,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PageRow(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('position: $position, ')
          ..write('paper: $paper, ')
          ..write('paperSpacing: $paperSpacing, ')
          ..write('paperColor: $paperColor, ')
          ..write('paperLineColor: $paperLineColor, ')
          ..write('paperTemplate: $paperTemplate, ')
          ..write('bookmark: $bookmark, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('pdfFileId: $pdfFileId, ')
          ..write('pdfPageIndex: $pdfPageIndex, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    notebookId,
    position,
    paper,
    paperSpacing,
    paperColor,
    paperLineColor,
    paperTemplate,
    bookmark,
    width,
    height,
    pdfFileId,
    pdfPageIndex,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PageRow &&
          other.id == this.id &&
          other.notebookId == this.notebookId &&
          other.position == this.position &&
          other.paper == this.paper &&
          other.paperSpacing == this.paperSpacing &&
          other.paperColor == this.paperColor &&
          other.paperLineColor == this.paperLineColor &&
          other.paperTemplate == this.paperTemplate &&
          other.bookmark == this.bookmark &&
          other.width == this.width &&
          other.height == this.height &&
          other.pdfFileId == this.pdfFileId &&
          other.pdfPageIndex == this.pdfPageIndex &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PagesCompanion extends UpdateCompanion<PageRow> {
  final Value<String> id;
  final Value<String> notebookId;
  final Value<int> position;
  final Value<PaperStyle> paper;
  final Value<double?> paperSpacing;
  final Value<int?> paperColor;
  final Value<int?> paperLineColor;
  final Value<String?> paperTemplate;
  final Value<String?> bookmark;
  final Value<double> width;
  final Value<double> height;
  final Value<String?> pdfFileId;
  final Value<int?> pdfPageIndex;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PagesCompanion({
    this.id = const Value.absent(),
    this.notebookId = const Value.absent(),
    this.position = const Value.absent(),
    this.paper = const Value.absent(),
    this.paperSpacing = const Value.absent(),
    this.paperColor = const Value.absent(),
    this.paperLineColor = const Value.absent(),
    this.paperTemplate = const Value.absent(),
    this.bookmark = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.pdfFileId = const Value.absent(),
    this.pdfPageIndex = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PagesCompanion.insert({
    required String id,
    required String notebookId,
    required int position,
    this.paper = const Value.absent(),
    this.paperSpacing = const Value.absent(),
    this.paperColor = const Value.absent(),
    this.paperLineColor = const Value.absent(),
    this.paperTemplate = const Value.absent(),
    this.bookmark = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.pdfFileId = const Value.absent(),
    this.pdfPageIndex = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       notebookId = Value(notebookId),
       position = Value(position),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<PageRow> custom({
    Expression<String>? id,
    Expression<String>? notebookId,
    Expression<int>? position,
    Expression<String>? paper,
    Expression<double>? paperSpacing,
    Expression<int>? paperColor,
    Expression<int>? paperLineColor,
    Expression<String>? paperTemplate,
    Expression<String>? bookmark,
    Expression<double>? width,
    Expression<double>? height,
    Expression<String>? pdfFileId,
    Expression<int>? pdfPageIndex,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (notebookId != null) 'notebook_id': notebookId,
      if (position != null) 'position': position,
      if (paper != null) 'paper': paper,
      if (paperSpacing != null) 'paper_spacing': paperSpacing,
      if (paperColor != null) 'paper_color': paperColor,
      if (paperLineColor != null) 'paper_line_color': paperLineColor,
      if (paperTemplate != null) 'paper_template': paperTemplate,
      if (bookmark != null) 'bookmark': bookmark,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (pdfFileId != null) 'pdf_file_id': pdfFileId,
      if (pdfPageIndex != null) 'pdf_page_index': pdfPageIndex,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PagesCompanion copyWith({
    Value<String>? id,
    Value<String>? notebookId,
    Value<int>? position,
    Value<PaperStyle>? paper,
    Value<double?>? paperSpacing,
    Value<int?>? paperColor,
    Value<int?>? paperLineColor,
    Value<String?>? paperTemplate,
    Value<String?>? bookmark,
    Value<double>? width,
    Value<double>? height,
    Value<String?>? pdfFileId,
    Value<int?>? pdfPageIndex,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PagesCompanion(
      id: id ?? this.id,
      notebookId: notebookId ?? this.notebookId,
      position: position ?? this.position,
      paper: paper ?? this.paper,
      paperSpacing: paperSpacing ?? this.paperSpacing,
      paperColor: paperColor ?? this.paperColor,
      paperLineColor: paperLineColor ?? this.paperLineColor,
      paperTemplate: paperTemplate ?? this.paperTemplate,
      bookmark: bookmark ?? this.bookmark,
      width: width ?? this.width,
      height: height ?? this.height,
      pdfFileId: pdfFileId ?? this.pdfFileId,
      pdfPageIndex: pdfPageIndex ?? this.pdfPageIndex,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (paper.present) {
      map['paper'] = Variable<String>(
        $PagesTable.$converterpaper.toSql(paper.value),
      );
    }
    if (paperSpacing.present) {
      map['paper_spacing'] = Variable<double>(paperSpacing.value);
    }
    if (paperColor.present) {
      map['paper_color'] = Variable<int>(paperColor.value);
    }
    if (paperLineColor.present) {
      map['paper_line_color'] = Variable<int>(paperLineColor.value);
    }
    if (paperTemplate.present) {
      map['paper_template'] = Variable<String>(paperTemplate.value);
    }
    if (bookmark.present) {
      map['bookmark'] = Variable<String>(bookmark.value);
    }
    if (width.present) {
      map['width'] = Variable<double>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<double>(height.value);
    }
    if (pdfFileId.present) {
      map['pdf_file_id'] = Variable<String>(pdfFileId.value);
    }
    if (pdfPageIndex.present) {
      map['pdf_page_index'] = Variable<int>(pdfPageIndex.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PagesCompanion(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('position: $position, ')
          ..write('paper: $paper, ')
          ..write('paperSpacing: $paperSpacing, ')
          ..write('paperColor: $paperColor, ')
          ..write('paperLineColor: $paperLineColor, ')
          ..write('paperTemplate: $paperTemplate, ')
          ..write('bookmark: $bookmark, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('pdfFileId: $pdfFileId, ')
          ..write('pdfPageIndex: $pdfPageIndex, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StrokesTable extends Strokes with TableInfo<$StrokesTable, StrokeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StrokesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageIdMeta = const VerificationMeta('pageId');
  @override
  late final GeneratedColumn<String> pageId = GeneratedColumn<String>(
    'page_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES pages (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<StrokeTool, String> tool =
      GeneratedColumn<String>(
        'tool',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<StrokeTool>($StrokesTable.$convertertool);
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<double> width = GeneratedColumn<double>(
    'width',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<StrokePoint>, Uint8List>
  points = GeneratedColumn<Uint8List>(
    'points',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  ).withConverter<List<StrokePoint>>($StrokesTable.$converterpoints);
  static const VerificationMeta _patternMeta = const VerificationMeta(
    'pattern',
  );
  @override
  late final GeneratedColumn<String> pattern = GeneratedColumn<String>(
    'pattern',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _roundEndsMeta = const VerificationMeta(
    'roundEnds',
  );
  @override
  late final GeneratedColumn<double> roundEnds = GeneratedColumn<double>(
    'round_ends',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    pageId,
    tool,
    color,
    width,
    points,
    pattern,
    roundEnds,
    startedAt,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'strokes';
  @override
  VerificationContext validateIntegrity(
    Insertable<StrokeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('page_id')) {
      context.handle(
        _pageIdMeta,
        pageId.isAcceptableOrUnknown(data['page_id']!, _pageIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pageIdMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    } else if (isInserting) {
      context.missing(_colorMeta);
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    } else if (isInserting) {
      context.missing(_widthMeta);
    }
    if (data.containsKey('pattern')) {
      context.handle(
        _patternMeta,
        pattern.isAcceptableOrUnknown(data['pattern']!, _patternMeta),
      );
    }
    if (data.containsKey('round_ends')) {
      context.handle(
        _roundEndsMeta,
        roundEnds.isAcceptableOrUnknown(data['round_ends']!, _roundEndsMeta),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StrokeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StrokeRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      pageId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}page_id'],
      )!,
      tool: $StrokesTable.$convertertool.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}tool'],
        )!,
      ),
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color'],
      )!,
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}width'],
      )!,
      points: $StrokesTable.$converterpoints.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.blob,
          data['${effectivePrefix}points'],
        )!,
      ),
      pattern: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pattern'],
      ),
      roundEnds: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}round_ends'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $StrokesTable createAlias(String alias) {
    return $StrokesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<StrokeTool, String, String> $convertertool =
      const EnumNameConverter<StrokeTool>(StrokeTool.values);
  static TypeConverter<List<StrokePoint>, Uint8List> $converterpoints =
      const StrokePointsConverter();
}

class StrokeRow extends DataClass implements Insertable<StrokeRow> {
  final String id;
  final String pageId;
  final StrokeTool tool;

  /// 32-bit ARGB.
  final int color;

  /// Base width in page points.
  final double width;
  final List<StrokePoint> points;

  /// For tape, the name of the pattern printed on it.
  final String? pattern;

  /// For tape, how round its ends are: 0 cut square, 1 a half circle.
  final double roundEnds;

  /// When drawing began. Orders the strokes on a page.
  final DateTime startedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  const StrokeRow({
    required this.id,
    required this.pageId,
    required this.tool,
    required this.color,
    required this.width,
    required this.points,
    this.pattern,
    required this.roundEnds,
    required this.startedAt,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['page_id'] = Variable<String>(pageId);
    {
      map['tool'] = Variable<String>($StrokesTable.$convertertool.toSql(tool));
    }
    map['color'] = Variable<int>(color);
    map['width'] = Variable<double>(width);
    {
      map['points'] = Variable<Uint8List>(
        $StrokesTable.$converterpoints.toSql(points),
      );
    }
    if (!nullToAbsent || pattern != null) {
      map['pattern'] = Variable<String>(pattern);
    }
    map['round_ends'] = Variable<double>(roundEnds);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StrokesCompanion toCompanion(bool nullToAbsent) {
    return StrokesCompanion(
      id: Value(id),
      pageId: Value(pageId),
      tool: Value(tool),
      color: Value(color),
      width: Value(width),
      points: Value(points),
      pattern: pattern == null && nullToAbsent
          ? const Value.absent()
          : Value(pattern),
      roundEnds: Value(roundEnds),
      startedAt: Value(startedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory StrokeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StrokeRow(
      id: serializer.fromJson<String>(json['id']),
      pageId: serializer.fromJson<String>(json['pageId']),
      tool: $StrokesTable.$convertertool.fromJson(
        serializer.fromJson<String>(json['tool']),
      ),
      color: serializer.fromJson<int>(json['color']),
      width: serializer.fromJson<double>(json['width']),
      points: serializer.fromJson<List<StrokePoint>>(json['points']),
      pattern: serializer.fromJson<String?>(json['pattern']),
      roundEnds: serializer.fromJson<double>(json['roundEnds']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'pageId': serializer.toJson<String>(pageId),
      'tool': serializer.toJson<String>(
        $StrokesTable.$convertertool.toJson(tool),
      ),
      'color': serializer.toJson<int>(color),
      'width': serializer.toJson<double>(width),
      'points': serializer.toJson<List<StrokePoint>>(points),
      'pattern': serializer.toJson<String?>(pattern),
      'roundEnds': serializer.toJson<double>(roundEnds),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StrokeRow copyWith({
    String? id,
    String? pageId,
    StrokeTool? tool,
    int? color,
    double? width,
    List<StrokePoint>? points,
    Value<String?> pattern = const Value.absent(),
    double? roundEnds,
    DateTime? startedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => StrokeRow(
    id: id ?? this.id,
    pageId: pageId ?? this.pageId,
    tool: tool ?? this.tool,
    color: color ?? this.color,
    width: width ?? this.width,
    points: points ?? this.points,
    pattern: pattern.present ? pattern.value : this.pattern,
    roundEnds: roundEnds ?? this.roundEnds,
    startedAt: startedAt ?? this.startedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  StrokeRow copyWithCompanion(StrokesCompanion data) {
    return StrokeRow(
      id: data.id.present ? data.id.value : this.id,
      pageId: data.pageId.present ? data.pageId.value : this.pageId,
      tool: data.tool.present ? data.tool.value : this.tool,
      color: data.color.present ? data.color.value : this.color,
      width: data.width.present ? data.width.value : this.width,
      points: data.points.present ? data.points.value : this.points,
      pattern: data.pattern.present ? data.pattern.value : this.pattern,
      roundEnds: data.roundEnds.present ? data.roundEnds.value : this.roundEnds,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StrokeRow(')
          ..write('id: $id, ')
          ..write('pageId: $pageId, ')
          ..write('tool: $tool, ')
          ..write('color: $color, ')
          ..write('width: $width, ')
          ..write('points: $points, ')
          ..write('pattern: $pattern, ')
          ..write('roundEnds: $roundEnds, ')
          ..write('startedAt: $startedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    pageId,
    tool,
    color,
    width,
    points,
    pattern,
    roundEnds,
    startedAt,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StrokeRow &&
          other.id == this.id &&
          other.pageId == this.pageId &&
          other.tool == this.tool &&
          other.color == this.color &&
          other.width == this.width &&
          other.points == this.points &&
          other.pattern == this.pattern &&
          other.roundEnds == this.roundEnds &&
          other.startedAt == this.startedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class StrokesCompanion extends UpdateCompanion<StrokeRow> {
  final Value<String> id;
  final Value<String> pageId;
  final Value<StrokeTool> tool;
  final Value<int> color;
  final Value<double> width;
  final Value<List<StrokePoint>> points;
  final Value<String?> pattern;
  final Value<double> roundEnds;
  final Value<DateTime> startedAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StrokesCompanion({
    this.id = const Value.absent(),
    this.pageId = const Value.absent(),
    this.tool = const Value.absent(),
    this.color = const Value.absent(),
    this.width = const Value.absent(),
    this.points = const Value.absent(),
    this.pattern = const Value.absent(),
    this.roundEnds = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StrokesCompanion.insert({
    required String id,
    required String pageId,
    required StrokeTool tool,
    required int color,
    required double width,
    required List<StrokePoint> points,
    this.pattern = const Value.absent(),
    this.roundEnds = const Value.absent(),
    required DateTime startedAt,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       pageId = Value(pageId),
       tool = Value(tool),
       color = Value(color),
       width = Value(width),
       points = Value(points),
       startedAt = Value(startedAt),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<StrokeRow> custom({
    Expression<String>? id,
    Expression<String>? pageId,
    Expression<String>? tool,
    Expression<int>? color,
    Expression<double>? width,
    Expression<Uint8List>? points,
    Expression<String>? pattern,
    Expression<double>? roundEnds,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pageId != null) 'page_id': pageId,
      if (tool != null) 'tool': tool,
      if (color != null) 'color': color,
      if (width != null) 'width': width,
      if (points != null) 'points': points,
      if (pattern != null) 'pattern': pattern,
      if (roundEnds != null) 'round_ends': roundEnds,
      if (startedAt != null) 'started_at': startedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StrokesCompanion copyWith({
    Value<String>? id,
    Value<String>? pageId,
    Value<StrokeTool>? tool,
    Value<int>? color,
    Value<double>? width,
    Value<List<StrokePoint>>? points,
    Value<String?>? pattern,
    Value<double>? roundEnds,
    Value<DateTime>? startedAt,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return StrokesCompanion(
      id: id ?? this.id,
      pageId: pageId ?? this.pageId,
      tool: tool ?? this.tool,
      color: color ?? this.color,
      width: width ?? this.width,
      points: points ?? this.points,
      pattern: pattern ?? this.pattern,
      roundEnds: roundEnds ?? this.roundEnds,
      startedAt: startedAt ?? this.startedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (pageId.present) {
      map['page_id'] = Variable<String>(pageId.value);
    }
    if (tool.present) {
      map['tool'] = Variable<String>(
        $StrokesTable.$convertertool.toSql(tool.value),
      );
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (width.present) {
      map['width'] = Variable<double>(width.value);
    }
    if (points.present) {
      map['points'] = Variable<Uint8List>(
        $StrokesTable.$converterpoints.toSql(points.value),
      );
    }
    if (pattern.present) {
      map['pattern'] = Variable<String>(pattern.value);
    }
    if (roundEnds.present) {
      map['round_ends'] = Variable<double>(roundEnds.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StrokesCompanion(')
          ..write('id: $id, ')
          ..write('pageId: $pageId, ')
          ..write('tool: $tool, ')
          ..write('color: $color, ')
          ..write('width: $width, ')
          ..write('points: $points, ')
          ..write('pattern: $pattern, ')
          ..write('roundEnds: $roundEnds, ')
          ..write('startedAt: $startedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ImageFilesTable extends ImageFiles
    with TableInfo<$ImageFilesTable, ImageFileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ImageFilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES notebooks (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ImageFormat, String> format =
      GeneratedColumn<String>(
        'format',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ImageFormat>($ImageFilesTable.$converterformat);
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    notebookId,
    name,
    format,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'image_files';
  @override
  VerificationContext validateIntegrity(
    Insertable<ImageFileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_notebookIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ImageFileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ImageFileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      format: $ImageFilesTable.$converterformat.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}format'],
        )!,
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ImageFilesTable createAlias(String alias) {
    return $ImageFilesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ImageFormat, String, String> $converterformat =
      const EnumNameConverter<ImageFormat>(ImageFormat.values);
}

class ImageFileRow extends DataClass implements Insertable<ImageFileRow> {
  final String id;
  final String notebookId;

  /// What the file was called where it came from, like `Screenshot.png`.
  final String name;
  final ImageFormat format;
  final DateTime createdAt;
  final DateTime updatedAt;
  const ImageFileRow({
    required this.id,
    required this.notebookId,
    required this.name,
    required this.format,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['notebook_id'] = Variable<String>(notebookId);
    map['name'] = Variable<String>(name);
    {
      map['format'] = Variable<String>(
        $ImageFilesTable.$converterformat.toSql(format),
      );
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ImageFilesCompanion toCompanion(bool nullToAbsent) {
    return ImageFilesCompanion(
      id: Value(id),
      notebookId: Value(notebookId),
      name: Value(name),
      format: Value(format),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ImageFileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ImageFileRow(
      id: serializer.fromJson<String>(json['id']),
      notebookId: serializer.fromJson<String>(json['notebookId']),
      name: serializer.fromJson<String>(json['name']),
      format: $ImageFilesTable.$converterformat.fromJson(
        serializer.fromJson<String>(json['format']),
      ),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'notebookId': serializer.toJson<String>(notebookId),
      'name': serializer.toJson<String>(name),
      'format': serializer.toJson<String>(
        $ImageFilesTable.$converterformat.toJson(format),
      ),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  ImageFileRow copyWith({
    String? id,
    String? notebookId,
    String? name,
    ImageFormat? format,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => ImageFileRow(
    id: id ?? this.id,
    notebookId: notebookId ?? this.notebookId,
    name: name ?? this.name,
    format: format ?? this.format,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ImageFileRow copyWithCompanion(ImageFilesCompanion data) {
    return ImageFileRow(
      id: data.id.present ? data.id.value : this.id,
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      name: data.name.present ? data.name.value : this.name,
      format: data.format.present ? data.format.value : this.format,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ImageFileRow(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('name: $name, ')
          ..write('format: $format, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, notebookId, name, format, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ImageFileRow &&
          other.id == this.id &&
          other.notebookId == this.notebookId &&
          other.name == this.name &&
          other.format == this.format &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ImageFilesCompanion extends UpdateCompanion<ImageFileRow> {
  final Value<String> id;
  final Value<String> notebookId;
  final Value<String> name;
  final Value<ImageFormat> format;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ImageFilesCompanion({
    this.id = const Value.absent(),
    this.notebookId = const Value.absent(),
    this.name = const Value.absent(),
    this.format = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ImageFilesCompanion.insert({
    required String id,
    required String notebookId,
    required String name,
    required ImageFormat format,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       notebookId = Value(notebookId),
       name = Value(name),
       format = Value(format),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<ImageFileRow> custom({
    Expression<String>? id,
    Expression<String>? notebookId,
    Expression<String>? name,
    Expression<String>? format,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (notebookId != null) 'notebook_id': notebookId,
      if (name != null) 'name': name,
      if (format != null) 'format': format,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ImageFilesCompanion copyWith({
    Value<String>? id,
    Value<String>? notebookId,
    Value<String>? name,
    Value<ImageFormat>? format,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ImageFilesCompanion(
      id: id ?? this.id,
      notebookId: notebookId ?? this.notebookId,
      name: name ?? this.name,
      format: format ?? this.format,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(
        $ImageFilesTable.$converterformat.toSql(format.value),
      );
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ImageFilesCompanion(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('name: $name, ')
          ..write('format: $format, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PageImagesTable extends PageImages
    with TableInfo<$PageImagesTable, PageImageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PageImagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageIdMeta = const VerificationMeta('pageId');
  @override
  late final GeneratedColumn<String> pageId = GeneratedColumn<String>(
    'page_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES pages (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _imageFileIdMeta = const VerificationMeta(
    'imageFileId',
  );
  @override
  late final GeneratedColumn<String> imageFileId = GeneratedColumn<String>(
    'image_file_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES image_files (id)',
    ),
  );
  static const VerificationMeta _xMeta = const VerificationMeta('x');
  @override
  late final GeneratedColumn<double> x = GeneratedColumn<double>(
    'x',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _yMeta = const VerificationMeta('y');
  @override
  late final GeneratedColumn<double> y = GeneratedColumn<double>(
    'y',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<double> width = GeneratedColumn<double>(
    'width',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<double> height = GeneratedColumn<double>(
    'height',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cropLeftMeta = const VerificationMeta(
    'cropLeft',
  );
  @override
  late final GeneratedColumn<double> cropLeft = GeneratedColumn<double>(
    'crop_left',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _cropTopMeta = const VerificationMeta(
    'cropTop',
  );
  @override
  late final GeneratedColumn<double> cropTop = GeneratedColumn<double>(
    'crop_top',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _cropRightMeta = const VerificationMeta(
    'cropRight',
  );
  @override
  late final GeneratedColumn<double> cropRight = GeneratedColumn<double>(
    'crop_right',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _cropBottomMeta = const VerificationMeta(
    'cropBottom',
  );
  @override
  late final GeneratedColumn<double> cropBottom = GeneratedColumn<double>(
    'crop_bottom',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _rotationMeta = const VerificationMeta(
    'rotation',
  );
  @override
  late final GeneratedColumn<double> rotation = GeneratedColumn<double>(
    'rotation',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    pageId,
    imageFileId,
    x,
    y,
    width,
    height,
    cropLeft,
    cropTop,
    cropRight,
    cropBottom,
    rotation,
    addedAt,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'page_images';
  @override
  VerificationContext validateIntegrity(
    Insertable<PageImageRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('page_id')) {
      context.handle(
        _pageIdMeta,
        pageId.isAcceptableOrUnknown(data['page_id']!, _pageIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pageIdMeta);
    }
    if (data.containsKey('image_file_id')) {
      context.handle(
        _imageFileIdMeta,
        imageFileId.isAcceptableOrUnknown(
          data['image_file_id']!,
          _imageFileIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_imageFileIdMeta);
    }
    if (data.containsKey('x')) {
      context.handle(_xMeta, x.isAcceptableOrUnknown(data['x']!, _xMeta));
    } else if (isInserting) {
      context.missing(_xMeta);
    }
    if (data.containsKey('y')) {
      context.handle(_yMeta, y.isAcceptableOrUnknown(data['y']!, _yMeta));
    } else if (isInserting) {
      context.missing(_yMeta);
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    } else if (isInserting) {
      context.missing(_widthMeta);
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    } else if (isInserting) {
      context.missing(_heightMeta);
    }
    if (data.containsKey('crop_left')) {
      context.handle(
        _cropLeftMeta,
        cropLeft.isAcceptableOrUnknown(data['crop_left']!, _cropLeftMeta),
      );
    }
    if (data.containsKey('crop_top')) {
      context.handle(
        _cropTopMeta,
        cropTop.isAcceptableOrUnknown(data['crop_top']!, _cropTopMeta),
      );
    }
    if (data.containsKey('crop_right')) {
      context.handle(
        _cropRightMeta,
        cropRight.isAcceptableOrUnknown(data['crop_right']!, _cropRightMeta),
      );
    }
    if (data.containsKey('crop_bottom')) {
      context.handle(
        _cropBottomMeta,
        cropBottom.isAcceptableOrUnknown(data['crop_bottom']!, _cropBottomMeta),
      );
    }
    if (data.containsKey('rotation')) {
      context.handle(
        _rotationMeta,
        rotation.isAcceptableOrUnknown(data['rotation']!, _rotationMeta),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PageImageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PageImageRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      pageId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}page_id'],
      )!,
      imageFileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image_file_id'],
      )!,
      x: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}x'],
      )!,
      y: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}y'],
      )!,
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}width'],
      )!,
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}height'],
      )!,
      cropLeft: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}crop_left'],
      )!,
      cropTop: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}crop_top'],
      )!,
      cropRight: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}crop_right'],
      )!,
      cropBottom: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}crop_bottom'],
      )!,
      rotation: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rotation'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PageImagesTable createAlias(String alias) {
    return $PageImagesTable(attachedDatabase, alias);
  }
}

class PageImageRow extends DataClass implements Insertable<PageImageRow> {
  final String id;
  final String pageId;
  final String imageFileId;

  /// The image's frame, in page points from the page's top left: where
  /// the part of the picture it shows is.
  final double x;
  final double y;
  final double width;
  final double height;

  /// The part of the picture it shows, as shares of the whole picture's
  /// width and height; see ImageCrop.
  final double cropLeft;
  final double cropTop;
  final double cropRight;
  final double cropBottom;

  /// How far it's turned clockwise about its middle, in radians.
  final double rotation;

  /// When it was put on the page. Orders the images on a page: later ones
  /// lie on top.
  final DateTime addedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  const PageImageRow({
    required this.id,
    required this.pageId,
    required this.imageFileId,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.cropLeft,
    required this.cropTop,
    required this.cropRight,
    required this.cropBottom,
    required this.rotation,
    required this.addedAt,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['page_id'] = Variable<String>(pageId);
    map['image_file_id'] = Variable<String>(imageFileId);
    map['x'] = Variable<double>(x);
    map['y'] = Variable<double>(y);
    map['width'] = Variable<double>(width);
    map['height'] = Variable<double>(height);
    map['crop_left'] = Variable<double>(cropLeft);
    map['crop_top'] = Variable<double>(cropTop);
    map['crop_right'] = Variable<double>(cropRight);
    map['crop_bottom'] = Variable<double>(cropBottom);
    map['rotation'] = Variable<double>(rotation);
    map['added_at'] = Variable<DateTime>(addedAt);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PageImagesCompanion toCompanion(bool nullToAbsent) {
    return PageImagesCompanion(
      id: Value(id),
      pageId: Value(pageId),
      imageFileId: Value(imageFileId),
      x: Value(x),
      y: Value(y),
      width: Value(width),
      height: Value(height),
      cropLeft: Value(cropLeft),
      cropTop: Value(cropTop),
      cropRight: Value(cropRight),
      cropBottom: Value(cropBottom),
      rotation: Value(rotation),
      addedAt: Value(addedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory PageImageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PageImageRow(
      id: serializer.fromJson<String>(json['id']),
      pageId: serializer.fromJson<String>(json['pageId']),
      imageFileId: serializer.fromJson<String>(json['imageFileId']),
      x: serializer.fromJson<double>(json['x']),
      y: serializer.fromJson<double>(json['y']),
      width: serializer.fromJson<double>(json['width']),
      height: serializer.fromJson<double>(json['height']),
      cropLeft: serializer.fromJson<double>(json['cropLeft']),
      cropTop: serializer.fromJson<double>(json['cropTop']),
      cropRight: serializer.fromJson<double>(json['cropRight']),
      cropBottom: serializer.fromJson<double>(json['cropBottom']),
      rotation: serializer.fromJson<double>(json['rotation']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'pageId': serializer.toJson<String>(pageId),
      'imageFileId': serializer.toJson<String>(imageFileId),
      'x': serializer.toJson<double>(x),
      'y': serializer.toJson<double>(y),
      'width': serializer.toJson<double>(width),
      'height': serializer.toJson<double>(height),
      'cropLeft': serializer.toJson<double>(cropLeft),
      'cropTop': serializer.toJson<double>(cropTop),
      'cropRight': serializer.toJson<double>(cropRight),
      'cropBottom': serializer.toJson<double>(cropBottom),
      'rotation': serializer.toJson<double>(rotation),
      'addedAt': serializer.toJson<DateTime>(addedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PageImageRow copyWith({
    String? id,
    String? pageId,
    String? imageFileId,
    double? x,
    double? y,
    double? width,
    double? height,
    double? cropLeft,
    double? cropTop,
    double? cropRight,
    double? cropBottom,
    double? rotation,
    DateTime? addedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => PageImageRow(
    id: id ?? this.id,
    pageId: pageId ?? this.pageId,
    imageFileId: imageFileId ?? this.imageFileId,
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    height: height ?? this.height,
    cropLeft: cropLeft ?? this.cropLeft,
    cropTop: cropTop ?? this.cropTop,
    cropRight: cropRight ?? this.cropRight,
    cropBottom: cropBottom ?? this.cropBottom,
    rotation: rotation ?? this.rotation,
    addedAt: addedAt ?? this.addedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PageImageRow copyWithCompanion(PageImagesCompanion data) {
    return PageImageRow(
      id: data.id.present ? data.id.value : this.id,
      pageId: data.pageId.present ? data.pageId.value : this.pageId,
      imageFileId: data.imageFileId.present
          ? data.imageFileId.value
          : this.imageFileId,
      x: data.x.present ? data.x.value : this.x,
      y: data.y.present ? data.y.value : this.y,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      cropLeft: data.cropLeft.present ? data.cropLeft.value : this.cropLeft,
      cropTop: data.cropTop.present ? data.cropTop.value : this.cropTop,
      cropRight: data.cropRight.present ? data.cropRight.value : this.cropRight,
      cropBottom: data.cropBottom.present
          ? data.cropBottom.value
          : this.cropBottom,
      rotation: data.rotation.present ? data.rotation.value : this.rotation,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PageImageRow(')
          ..write('id: $id, ')
          ..write('pageId: $pageId, ')
          ..write('imageFileId: $imageFileId, ')
          ..write('x: $x, ')
          ..write('y: $y, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('cropLeft: $cropLeft, ')
          ..write('cropTop: $cropTop, ')
          ..write('cropRight: $cropRight, ')
          ..write('cropBottom: $cropBottom, ')
          ..write('rotation: $rotation, ')
          ..write('addedAt: $addedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    pageId,
    imageFileId,
    x,
    y,
    width,
    height,
    cropLeft,
    cropTop,
    cropRight,
    cropBottom,
    rotation,
    addedAt,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PageImageRow &&
          other.id == this.id &&
          other.pageId == this.pageId &&
          other.imageFileId == this.imageFileId &&
          other.x == this.x &&
          other.y == this.y &&
          other.width == this.width &&
          other.height == this.height &&
          other.cropLeft == this.cropLeft &&
          other.cropTop == this.cropTop &&
          other.cropRight == this.cropRight &&
          other.cropBottom == this.cropBottom &&
          other.rotation == this.rotation &&
          other.addedAt == this.addedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PageImagesCompanion extends UpdateCompanion<PageImageRow> {
  final Value<String> id;
  final Value<String> pageId;
  final Value<String> imageFileId;
  final Value<double> x;
  final Value<double> y;
  final Value<double> width;
  final Value<double> height;
  final Value<double> cropLeft;
  final Value<double> cropTop;
  final Value<double> cropRight;
  final Value<double> cropBottom;
  final Value<double> rotation;
  final Value<DateTime> addedAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PageImagesCompanion({
    this.id = const Value.absent(),
    this.pageId = const Value.absent(),
    this.imageFileId = const Value.absent(),
    this.x = const Value.absent(),
    this.y = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.cropLeft = const Value.absent(),
    this.cropTop = const Value.absent(),
    this.cropRight = const Value.absent(),
    this.cropBottom = const Value.absent(),
    this.rotation = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PageImagesCompanion.insert({
    required String id,
    required String pageId,
    required String imageFileId,
    required double x,
    required double y,
    required double width,
    required double height,
    this.cropLeft = const Value.absent(),
    this.cropTop = const Value.absent(),
    this.cropRight = const Value.absent(),
    this.cropBottom = const Value.absent(),
    this.rotation = const Value.absent(),
    required DateTime addedAt,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       pageId = Value(pageId),
       imageFileId = Value(imageFileId),
       x = Value(x),
       y = Value(y),
       width = Value(width),
       height = Value(height),
       addedAt = Value(addedAt),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<PageImageRow> custom({
    Expression<String>? id,
    Expression<String>? pageId,
    Expression<String>? imageFileId,
    Expression<double>? x,
    Expression<double>? y,
    Expression<double>? width,
    Expression<double>? height,
    Expression<double>? cropLeft,
    Expression<double>? cropTop,
    Expression<double>? cropRight,
    Expression<double>? cropBottom,
    Expression<double>? rotation,
    Expression<DateTime>? addedAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pageId != null) 'page_id': pageId,
      if (imageFileId != null) 'image_file_id': imageFileId,
      if (x != null) 'x': x,
      if (y != null) 'y': y,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (cropLeft != null) 'crop_left': cropLeft,
      if (cropTop != null) 'crop_top': cropTop,
      if (cropRight != null) 'crop_right': cropRight,
      if (cropBottom != null) 'crop_bottom': cropBottom,
      if (rotation != null) 'rotation': rotation,
      if (addedAt != null) 'added_at': addedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PageImagesCompanion copyWith({
    Value<String>? id,
    Value<String>? pageId,
    Value<String>? imageFileId,
    Value<double>? x,
    Value<double>? y,
    Value<double>? width,
    Value<double>? height,
    Value<double>? cropLeft,
    Value<double>? cropTop,
    Value<double>? cropRight,
    Value<double>? cropBottom,
    Value<double>? rotation,
    Value<DateTime>? addedAt,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PageImagesCompanion(
      id: id ?? this.id,
      pageId: pageId ?? this.pageId,
      imageFileId: imageFileId ?? this.imageFileId,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      cropLeft: cropLeft ?? this.cropLeft,
      cropTop: cropTop ?? this.cropTop,
      cropRight: cropRight ?? this.cropRight,
      cropBottom: cropBottom ?? this.cropBottom,
      rotation: rotation ?? this.rotation,
      addedAt: addedAt ?? this.addedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (pageId.present) {
      map['page_id'] = Variable<String>(pageId.value);
    }
    if (imageFileId.present) {
      map['image_file_id'] = Variable<String>(imageFileId.value);
    }
    if (x.present) {
      map['x'] = Variable<double>(x.value);
    }
    if (y.present) {
      map['y'] = Variable<double>(y.value);
    }
    if (width.present) {
      map['width'] = Variable<double>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<double>(height.value);
    }
    if (cropLeft.present) {
      map['crop_left'] = Variable<double>(cropLeft.value);
    }
    if (cropTop.present) {
      map['crop_top'] = Variable<double>(cropTop.value);
    }
    if (cropRight.present) {
      map['crop_right'] = Variable<double>(cropRight.value);
    }
    if (cropBottom.present) {
      map['crop_bottom'] = Variable<double>(cropBottom.value);
    }
    if (rotation.present) {
      map['rotation'] = Variable<double>(rotation.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PageImagesCompanion(')
          ..write('id: $id, ')
          ..write('pageId: $pageId, ')
          ..write('imageFileId: $imageFileId, ')
          ..write('x: $x, ')
          ..write('y: $y, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('cropLeft: $cropLeft, ')
          ..write('cropTop: $cropTop, ')
          ..write('cropRight: $cropRight, ')
          ..write('cropBottom: $cropBottom, ')
          ..write('rotation: $rotation, ')
          ..write('addedAt: $addedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PageTextsTable extends PageTexts
    with TableInfo<$PageTextsTable, PageTextRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PageTextsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageIdMeta = const VerificationMeta('pageId');
  @override
  late final GeneratedColumn<String> pageId = GeneratedColumn<String>(
    'page_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES pages (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fontMeta = const VerificationMeta('font');
  @override
  late final GeneratedColumn<String> font = GeneratedColumn<String>(
    'font',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fontSizeMeta = const VerificationMeta(
    'fontSize',
  );
  @override
  late final GeneratedColumn<double> fontSize = GeneratedColumn<double>(
    'font_size',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _xMeta = const VerificationMeta('x');
  @override
  late final GeneratedColumn<double> x = GeneratedColumn<double>(
    'x',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _yMeta = const VerificationMeta('y');
  @override
  late final GeneratedColumn<double> y = GeneratedColumn<double>(
    'y',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<double> width = GeneratedColumn<double>(
    'width',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<double> height = GeneratedColumn<double>(
    'height',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rotationMeta = const VerificationMeta(
    'rotation',
  );
  @override
  late final GeneratedColumn<double> rotation = GeneratedColumn<double>(
    'rotation',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _linkMeta = const VerificationMeta('link');
  @override
  late final GeneratedColumn<String> link = GeneratedColumn<String>(
    'link',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tableLookMeta = const VerificationMeta(
    'tableLook',
  );
  @override
  late final GeneratedColumn<String> tableLook = GeneratedColumn<String>(
    'table_look',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lookMeta = const VerificationMeta('look');
  @override
  late final GeneratedColumn<String> look = GeneratedColumn<String>(
    'look',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    pageId,
    content,
    font,
    fontSize,
    color,
    x,
    y,
    width,
    height,
    rotation,
    link,
    tableLook,
    look,
    addedAt,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'page_texts';
  @override
  VerificationContext validateIntegrity(
    Insertable<PageTextRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('page_id')) {
      context.handle(
        _pageIdMeta,
        pageId.isAcceptableOrUnknown(data['page_id']!, _pageIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pageIdMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('font')) {
      context.handle(
        _fontMeta,
        font.isAcceptableOrUnknown(data['font']!, _fontMeta),
      );
    }
    if (data.containsKey('font_size')) {
      context.handle(
        _fontSizeMeta,
        fontSize.isAcceptableOrUnknown(data['font_size']!, _fontSizeMeta),
      );
    } else if (isInserting) {
      context.missing(_fontSizeMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    } else if (isInserting) {
      context.missing(_colorMeta);
    }
    if (data.containsKey('x')) {
      context.handle(_xMeta, x.isAcceptableOrUnknown(data['x']!, _xMeta));
    } else if (isInserting) {
      context.missing(_xMeta);
    }
    if (data.containsKey('y')) {
      context.handle(_yMeta, y.isAcceptableOrUnknown(data['y']!, _yMeta));
    } else if (isInserting) {
      context.missing(_yMeta);
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    } else if (isInserting) {
      context.missing(_widthMeta);
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    } else if (isInserting) {
      context.missing(_heightMeta);
    }
    if (data.containsKey('rotation')) {
      context.handle(
        _rotationMeta,
        rotation.isAcceptableOrUnknown(data['rotation']!, _rotationMeta),
      );
    }
    if (data.containsKey('link')) {
      context.handle(
        _linkMeta,
        link.isAcceptableOrUnknown(data['link']!, _linkMeta),
      );
    }
    if (data.containsKey('table_look')) {
      context.handle(
        _tableLookMeta,
        tableLook.isAcceptableOrUnknown(data['table_look']!, _tableLookMeta),
      );
    }
    if (data.containsKey('look')) {
      context.handle(
        _lookMeta,
        look.isAcceptableOrUnknown(data['look']!, _lookMeta),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PageTextRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PageTextRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      pageId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}page_id'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      font: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}font'],
      ),
      fontSize: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}font_size'],
      )!,
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color'],
      )!,
      x: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}x'],
      )!,
      y: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}y'],
      )!,
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}width'],
      )!,
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}height'],
      )!,
      rotation: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rotation'],
      )!,
      link: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}link'],
      ),
      tableLook: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}table_look'],
      ),
      look: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}look'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PageTextsTable createAlias(String alias) {
    return $PageTextsTable(attachedDatabase, alias);
  }
}

class PageTextRow extends DataClass implements Insertable<PageTextRow> {
  final String id;
  final String pageId;
  final String content;

  /// The font's key; see FontStore. Null for the app's own font.
  final String? font;

  /// In page points.
  final double fontSize;

  /// 32-bit ARGB.
  final int color;

  /// The text's frame, in page points from the page's top left, before
  /// it's turned.
  final double x;
  final double y;
  final double width;
  final double height;

  /// How far it's turned clockwise about its middle, in radians.
  final double rotation;

  /// Where a tap on it goes, as `PageLink` writes it; null if it's no link.
  final String? link;

  /// How it looks as a table, as `PageTable` writes it; null if it's none.
  final String? tableLook;

  /// How its letters and lines look, as `TextLook` writes it; null if plain.
  final String? look;

  /// When it was put on the page. Orders the text on a page: later ones
  /// lie on top.
  final DateTime addedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  const PageTextRow({
    required this.id,
    required this.pageId,
    required this.content,
    this.font,
    required this.fontSize,
    required this.color,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.rotation,
    this.link,
    this.tableLook,
    this.look,
    required this.addedAt,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['page_id'] = Variable<String>(pageId);
    map['content'] = Variable<String>(content);
    if (!nullToAbsent || font != null) {
      map['font'] = Variable<String>(font);
    }
    map['font_size'] = Variable<double>(fontSize);
    map['color'] = Variable<int>(color);
    map['x'] = Variable<double>(x);
    map['y'] = Variable<double>(y);
    map['width'] = Variable<double>(width);
    map['height'] = Variable<double>(height);
    map['rotation'] = Variable<double>(rotation);
    if (!nullToAbsent || link != null) {
      map['link'] = Variable<String>(link);
    }
    if (!nullToAbsent || tableLook != null) {
      map['table_look'] = Variable<String>(tableLook);
    }
    if (!nullToAbsent || look != null) {
      map['look'] = Variable<String>(look);
    }
    map['added_at'] = Variable<DateTime>(addedAt);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PageTextsCompanion toCompanion(bool nullToAbsent) {
    return PageTextsCompanion(
      id: Value(id),
      pageId: Value(pageId),
      content: Value(content),
      font: font == null && nullToAbsent ? const Value.absent() : Value(font),
      fontSize: Value(fontSize),
      color: Value(color),
      x: Value(x),
      y: Value(y),
      width: Value(width),
      height: Value(height),
      rotation: Value(rotation),
      link: link == null && nullToAbsent ? const Value.absent() : Value(link),
      tableLook: tableLook == null && nullToAbsent
          ? const Value.absent()
          : Value(tableLook),
      look: look == null && nullToAbsent ? const Value.absent() : Value(look),
      addedAt: Value(addedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory PageTextRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PageTextRow(
      id: serializer.fromJson<String>(json['id']),
      pageId: serializer.fromJson<String>(json['pageId']),
      content: serializer.fromJson<String>(json['content']),
      font: serializer.fromJson<String?>(json['font']),
      fontSize: serializer.fromJson<double>(json['fontSize']),
      color: serializer.fromJson<int>(json['color']),
      x: serializer.fromJson<double>(json['x']),
      y: serializer.fromJson<double>(json['y']),
      width: serializer.fromJson<double>(json['width']),
      height: serializer.fromJson<double>(json['height']),
      rotation: serializer.fromJson<double>(json['rotation']),
      link: serializer.fromJson<String?>(json['link']),
      tableLook: serializer.fromJson<String?>(json['tableLook']),
      look: serializer.fromJson<String?>(json['look']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'pageId': serializer.toJson<String>(pageId),
      'content': serializer.toJson<String>(content),
      'font': serializer.toJson<String?>(font),
      'fontSize': serializer.toJson<double>(fontSize),
      'color': serializer.toJson<int>(color),
      'x': serializer.toJson<double>(x),
      'y': serializer.toJson<double>(y),
      'width': serializer.toJson<double>(width),
      'height': serializer.toJson<double>(height),
      'rotation': serializer.toJson<double>(rotation),
      'link': serializer.toJson<String?>(link),
      'tableLook': serializer.toJson<String?>(tableLook),
      'look': serializer.toJson<String?>(look),
      'addedAt': serializer.toJson<DateTime>(addedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PageTextRow copyWith({
    String? id,
    String? pageId,
    String? content,
    Value<String?> font = const Value.absent(),
    double? fontSize,
    int? color,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    Value<String?> link = const Value.absent(),
    Value<String?> tableLook = const Value.absent(),
    Value<String?> look = const Value.absent(),
    DateTime? addedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => PageTextRow(
    id: id ?? this.id,
    pageId: pageId ?? this.pageId,
    content: content ?? this.content,
    font: font.present ? font.value : this.font,
    fontSize: fontSize ?? this.fontSize,
    color: color ?? this.color,
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    height: height ?? this.height,
    rotation: rotation ?? this.rotation,
    link: link.present ? link.value : this.link,
    tableLook: tableLook.present ? tableLook.value : this.tableLook,
    look: look.present ? look.value : this.look,
    addedAt: addedAt ?? this.addedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PageTextRow copyWithCompanion(PageTextsCompanion data) {
    return PageTextRow(
      id: data.id.present ? data.id.value : this.id,
      pageId: data.pageId.present ? data.pageId.value : this.pageId,
      content: data.content.present ? data.content.value : this.content,
      font: data.font.present ? data.font.value : this.font,
      fontSize: data.fontSize.present ? data.fontSize.value : this.fontSize,
      color: data.color.present ? data.color.value : this.color,
      x: data.x.present ? data.x.value : this.x,
      y: data.y.present ? data.y.value : this.y,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      rotation: data.rotation.present ? data.rotation.value : this.rotation,
      link: data.link.present ? data.link.value : this.link,
      tableLook: data.tableLook.present ? data.tableLook.value : this.tableLook,
      look: data.look.present ? data.look.value : this.look,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PageTextRow(')
          ..write('id: $id, ')
          ..write('pageId: $pageId, ')
          ..write('content: $content, ')
          ..write('font: $font, ')
          ..write('fontSize: $fontSize, ')
          ..write('color: $color, ')
          ..write('x: $x, ')
          ..write('y: $y, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('rotation: $rotation, ')
          ..write('link: $link, ')
          ..write('tableLook: $tableLook, ')
          ..write('look: $look, ')
          ..write('addedAt: $addedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    pageId,
    content,
    font,
    fontSize,
    color,
    x,
    y,
    width,
    height,
    rotation,
    link,
    tableLook,
    look,
    addedAt,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PageTextRow &&
          other.id == this.id &&
          other.pageId == this.pageId &&
          other.content == this.content &&
          other.font == this.font &&
          other.fontSize == this.fontSize &&
          other.color == this.color &&
          other.x == this.x &&
          other.y == this.y &&
          other.width == this.width &&
          other.height == this.height &&
          other.rotation == this.rotation &&
          other.link == this.link &&
          other.tableLook == this.tableLook &&
          other.look == this.look &&
          other.addedAt == this.addedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PageTextsCompanion extends UpdateCompanion<PageTextRow> {
  final Value<String> id;
  final Value<String> pageId;
  final Value<String> content;
  final Value<String?> font;
  final Value<double> fontSize;
  final Value<int> color;
  final Value<double> x;
  final Value<double> y;
  final Value<double> width;
  final Value<double> height;
  final Value<double> rotation;
  final Value<String?> link;
  final Value<String?> tableLook;
  final Value<String?> look;
  final Value<DateTime> addedAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PageTextsCompanion({
    this.id = const Value.absent(),
    this.pageId = const Value.absent(),
    this.content = const Value.absent(),
    this.font = const Value.absent(),
    this.fontSize = const Value.absent(),
    this.color = const Value.absent(),
    this.x = const Value.absent(),
    this.y = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.rotation = const Value.absent(),
    this.link = const Value.absent(),
    this.tableLook = const Value.absent(),
    this.look = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PageTextsCompanion.insert({
    required String id,
    required String pageId,
    required String content,
    this.font = const Value.absent(),
    required double fontSize,
    required int color,
    required double x,
    required double y,
    required double width,
    required double height,
    this.rotation = const Value.absent(),
    this.link = const Value.absent(),
    this.tableLook = const Value.absent(),
    this.look = const Value.absent(),
    required DateTime addedAt,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       pageId = Value(pageId),
       content = Value(content),
       fontSize = Value(fontSize),
       color = Value(color),
       x = Value(x),
       y = Value(y),
       width = Value(width),
       height = Value(height),
       addedAt = Value(addedAt),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<PageTextRow> custom({
    Expression<String>? id,
    Expression<String>? pageId,
    Expression<String>? content,
    Expression<String>? font,
    Expression<double>? fontSize,
    Expression<int>? color,
    Expression<double>? x,
    Expression<double>? y,
    Expression<double>? width,
    Expression<double>? height,
    Expression<double>? rotation,
    Expression<String>? link,
    Expression<String>? tableLook,
    Expression<String>? look,
    Expression<DateTime>? addedAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pageId != null) 'page_id': pageId,
      if (content != null) 'content': content,
      if (font != null) 'font': font,
      if (fontSize != null) 'font_size': fontSize,
      if (color != null) 'color': color,
      if (x != null) 'x': x,
      if (y != null) 'y': y,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (rotation != null) 'rotation': rotation,
      if (link != null) 'link': link,
      if (tableLook != null) 'table_look': tableLook,
      if (look != null) 'look': look,
      if (addedAt != null) 'added_at': addedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PageTextsCompanion copyWith({
    Value<String>? id,
    Value<String>? pageId,
    Value<String>? content,
    Value<String?>? font,
    Value<double>? fontSize,
    Value<int>? color,
    Value<double>? x,
    Value<double>? y,
    Value<double>? width,
    Value<double>? height,
    Value<double>? rotation,
    Value<String?>? link,
    Value<String?>? tableLook,
    Value<String?>? look,
    Value<DateTime>? addedAt,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PageTextsCompanion(
      id: id ?? this.id,
      pageId: pageId ?? this.pageId,
      content: content ?? this.content,
      font: font ?? this.font,
      fontSize: fontSize ?? this.fontSize,
      color: color ?? this.color,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      rotation: rotation ?? this.rotation,
      link: link ?? this.link,
      tableLook: tableLook ?? this.tableLook,
      look: look ?? this.look,
      addedAt: addedAt ?? this.addedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (pageId.present) {
      map['page_id'] = Variable<String>(pageId.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (font.present) {
      map['font'] = Variable<String>(font.value);
    }
    if (fontSize.present) {
      map['font_size'] = Variable<double>(fontSize.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (x.present) {
      map['x'] = Variable<double>(x.value);
    }
    if (y.present) {
      map['y'] = Variable<double>(y.value);
    }
    if (width.present) {
      map['width'] = Variable<double>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<double>(height.value);
    }
    if (rotation.present) {
      map['rotation'] = Variable<double>(rotation.value);
    }
    if (link.present) {
      map['link'] = Variable<String>(link.value);
    }
    if (tableLook.present) {
      map['table_look'] = Variable<String>(tableLook.value);
    }
    if (look.present) {
      map['look'] = Variable<String>(look.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PageTextsCompanion(')
          ..write('id: $id, ')
          ..write('pageId: $pageId, ')
          ..write('content: $content, ')
          ..write('font: $font, ')
          ..write('fontSize: $fontSize, ')
          ..write('color: $color, ')
          ..write('x: $x, ')
          ..write('y: $y, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('rotation: $rotation, ')
          ..write('link: $link, ')
          ..write('tableLook: $tableLook, ')
          ..write('look: $look, ')
          ..write('addedAt: $addedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecordingsTable extends Recordings
    with TableInfo<$RecordingsTable, RecordingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES notebooks (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    notebookId,
    startedAt,
    durationMs,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recordings';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecordingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_notebookIdMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecordingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordingRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $RecordingsTable createAlias(String alias) {
    return $RecordingsTable(attachedDatabase, alias);
  }
}

class RecordingRow extends DataClass implements Insertable<RecordingRow> {
  final String id;
  final String notebookId;

  /// When recording began. Ink started t later was written t into the
  /// recording.
  final DateTime startedAt;

  /// Length in milliseconds. Null while recording, and after a recording
  /// was cut off until the app finishes it.
  final int? durationMs;
  final DateTime createdAt;
  final DateTime updatedAt;
  const RecordingRow({
    required this.id,
    required this.notebookId,
    required this.startedAt,
    this.durationMs,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['notebook_id'] = Variable<String>(notebookId);
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  RecordingsCompanion toCompanion(bool nullToAbsent) {
    return RecordingsCompanion(
      id: Value(id),
      notebookId: Value(notebookId),
      startedAt: Value(startedAt),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory RecordingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordingRow(
      id: serializer.fromJson<String>(json['id']),
      notebookId: serializer.fromJson<String>(json['notebookId']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'notebookId': serializer.toJson<String>(notebookId),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'durationMs': serializer.toJson<int?>(durationMs),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  RecordingRow copyWith({
    String? id,
    String? notebookId,
    DateTime? startedAt,
    Value<int?> durationMs = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => RecordingRow(
    id: id ?? this.id,
    notebookId: notebookId ?? this.notebookId,
    startedAt: startedAt ?? this.startedAt,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  RecordingRow copyWithCompanion(RecordingsCompanion data) {
    return RecordingRow(
      id: data.id.present ? data.id.value : this.id,
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordingRow(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('startedAt: $startedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, notebookId, startedAt, durationMs, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordingRow &&
          other.id == this.id &&
          other.notebookId == this.notebookId &&
          other.startedAt == this.startedAt &&
          other.durationMs == this.durationMs &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class RecordingsCompanion extends UpdateCompanion<RecordingRow> {
  final Value<String> id;
  final Value<String> notebookId;
  final Value<DateTime> startedAt;
  final Value<int?> durationMs;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const RecordingsCompanion({
    this.id = const Value.absent(),
    this.notebookId = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordingsCompanion.insert({
    required String id,
    required String notebookId,
    required DateTime startedAt,
    this.durationMs = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       notebookId = Value(notebookId),
       startedAt = Value(startedAt),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<RecordingRow> custom({
    Expression<String>? id,
    Expression<String>? notebookId,
    Expression<DateTime>? startedAt,
    Expression<int>? durationMs,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (notebookId != null) 'notebook_id': notebookId,
      if (startedAt != null) 'started_at': startedAt,
      if (durationMs != null) 'duration_ms': durationMs,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordingsCompanion copyWith({
    Value<String>? id,
    Value<String>? notebookId,
    Value<DateTime>? startedAt,
    Value<int?>? durationMs,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return RecordingsCompanion(
      id: id ?? this.id,
      notebookId: notebookId ?? this.notebookId,
      startedAt: startedAt ?? this.startedAt,
      durationMs: durationMs ?? this.durationMs,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordingsCompanion(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('startedAt: $startedAt, ')
          ..write('durationMs: $durationMs, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings
    with TableInfo<$SettingsTable, SettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class SettingRow extends DataClass implements Insertable<SettingRow> {
  final String key;
  final String value;
  const SettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(key: Value(key), value: Value(value));
  }

  factory SettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  SettingRow copyWith({String? key, String? value}) =>
      SettingRow(key: key ?? this.key, value: value ?? this.value);
  SettingRow copyWithCompanion(SettingsCompanion data) {
    return SettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingRow &&
          other.key == this.key &&
          other.value == this.value);
}

class SettingsCompanion extends UpdateCompanion<SettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<SettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return SettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StickersTable extends Stickers
    with TableInfo<$StickersTable, StickerRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StickersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<double> width = GeneratedColumn<double>(
    'width',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<double> height = GeneratedColumn<double>(
    'height',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    width,
    height,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stickers';
  @override
  VerificationContext validateIntegrity(
    Insertable<StickerRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    } else if (isInserting) {
      context.missing(_widthMeta);
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    } else if (isInserting) {
      context.missing(_heightMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StickerRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StickerRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}width'],
      )!,
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}height'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $StickersTable createAlias(String alias) {
    return $StickersTable(attachedDatabase, alias);
  }
}

class StickerRow extends DataClass implements Insertable<StickerRow> {
  final String id;

  /// Its size in page points.
  final double width;
  final double height;
  final DateTime createdAt;
  final DateTime updatedAt;
  const StickerRow({
    required this.id,
    required this.width,
    required this.height,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['width'] = Variable<double>(width);
    map['height'] = Variable<double>(height);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  StickersCompanion toCompanion(bool nullToAbsent) {
    return StickersCompanion(
      id: Value(id),
      width: Value(width),
      height: Value(height),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory StickerRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StickerRow(
      id: serializer.fromJson<String>(json['id']),
      width: serializer.fromJson<double>(json['width']),
      height: serializer.fromJson<double>(json['height']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'width': serializer.toJson<double>(width),
      'height': serializer.toJson<double>(height),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  StickerRow copyWith({
    String? id,
    double? width,
    double? height,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => StickerRow(
    id: id ?? this.id,
    width: width ?? this.width,
    height: height ?? this.height,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  StickerRow copyWithCompanion(StickersCompanion data) {
    return StickerRow(
      id: data.id.present ? data.id.value : this.id,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StickerRow(')
          ..write('id: $id, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, width, height, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StickerRow &&
          other.id == this.id &&
          other.width == this.width &&
          other.height == this.height &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class StickersCompanion extends UpdateCompanion<StickerRow> {
  final Value<String> id;
  final Value<double> width;
  final Value<double> height;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const StickersCompanion({
    this.id = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StickersCompanion.insert({
    required String id,
    required double width,
    required double height,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       width = Value(width),
       height = Value(height),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<StickerRow> custom({
    Expression<String>? id,
    Expression<double>? width,
    Expression<double>? height,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StickersCompanion copyWith({
    Value<String>? id,
    Value<double>? width,
    Value<double>? height,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return StickersCompanion(
      id: id ?? this.id,
      width: width ?? this.width,
      height: height ?? this.height,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (width.present) {
      map['width'] = Variable<double>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<double>(height.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StickersCompanion(')
          ..write('id: $id, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StickerStrokesTable extends StickerStrokes
    with TableInfo<$StickerStrokesTable, StickerStrokeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StickerStrokesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stickerIdMeta = const VerificationMeta(
    'stickerId',
  );
  @override
  late final GeneratedColumn<String> stickerId = GeneratedColumn<String>(
    'sticker_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES stickers (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<StrokeTool, String> tool =
      GeneratedColumn<String>(
        'tool',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<StrokeTool>($StickerStrokesTable.$convertertool);
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<double> width = GeneratedColumn<double>(
    'width',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<StrokePoint>, Uint8List>
  points = GeneratedColumn<Uint8List>(
    'points',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  ).withConverter<List<StrokePoint>>($StickerStrokesTable.$converterpoints);
  static const VerificationMeta _patternMeta = const VerificationMeta(
    'pattern',
  );
  @override
  late final GeneratedColumn<String> pattern = GeneratedColumn<String>(
    'pattern',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _roundEndsMeta = const VerificationMeta(
    'roundEnds',
  );
  @override
  late final GeneratedColumn<double> roundEnds = GeneratedColumn<double>(
    'round_ends',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    stickerId,
    position,
    tool,
    color,
    width,
    points,
    pattern,
    roundEnds,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sticker_strokes';
  @override
  VerificationContext validateIntegrity(
    Insertable<StickerStrokeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('sticker_id')) {
      context.handle(
        _stickerIdMeta,
        stickerId.isAcceptableOrUnknown(data['sticker_id']!, _stickerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_stickerIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    } else if (isInserting) {
      context.missing(_colorMeta);
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    } else if (isInserting) {
      context.missing(_widthMeta);
    }
    if (data.containsKey('pattern')) {
      context.handle(
        _patternMeta,
        pattern.isAcceptableOrUnknown(data['pattern']!, _patternMeta),
      );
    }
    if (data.containsKey('round_ends')) {
      context.handle(
        _roundEndsMeta,
        roundEnds.isAcceptableOrUnknown(data['round_ends']!, _roundEndsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StickerStrokeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StickerStrokeRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      stickerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sticker_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      tool: $StickerStrokesTable.$convertertool.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}tool'],
        )!,
      ),
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color'],
      )!,
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}width'],
      )!,
      points: $StickerStrokesTable.$converterpoints.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.blob,
          data['${effectivePrefix}points'],
        )!,
      ),
      pattern: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pattern'],
      ),
      roundEnds: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}round_ends'],
      )!,
    );
  }

  @override
  $StickerStrokesTable createAlias(String alias) {
    return $StickerStrokesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<StrokeTool, String, String> $convertertool =
      const EnumNameConverter<StrokeTool>(StrokeTool.values);
  static TypeConverter<List<StrokePoint>, Uint8List> $converterpoints =
      const StrokePointsConverter();
}

class StickerStrokeRow extends DataClass
    implements Insertable<StickerStrokeRow> {
  final String id;
  final String stickerId;

  /// Orders the sticker's ink, drawn from 0 up.
  final int position;
  final StrokeTool tool;

  /// 32-bit ARGB.
  final int color;
  final double width;
  final List<StrokePoint> points;

  /// For tape, the name of the pattern printed on it.
  final String? pattern;

  /// For tape, how round its ends are: 0 cut square, 1 a half circle.
  final double roundEnds;
  const StickerStrokeRow({
    required this.id,
    required this.stickerId,
    required this.position,
    required this.tool,
    required this.color,
    required this.width,
    required this.points,
    this.pattern,
    required this.roundEnds,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['sticker_id'] = Variable<String>(stickerId);
    map['position'] = Variable<int>(position);
    {
      map['tool'] = Variable<String>(
        $StickerStrokesTable.$convertertool.toSql(tool),
      );
    }
    map['color'] = Variable<int>(color);
    map['width'] = Variable<double>(width);
    {
      map['points'] = Variable<Uint8List>(
        $StickerStrokesTable.$converterpoints.toSql(points),
      );
    }
    if (!nullToAbsent || pattern != null) {
      map['pattern'] = Variable<String>(pattern);
    }
    map['round_ends'] = Variable<double>(roundEnds);
    return map;
  }

  StickerStrokesCompanion toCompanion(bool nullToAbsent) {
    return StickerStrokesCompanion(
      id: Value(id),
      stickerId: Value(stickerId),
      position: Value(position),
      tool: Value(tool),
      color: Value(color),
      width: Value(width),
      points: Value(points),
      pattern: pattern == null && nullToAbsent
          ? const Value.absent()
          : Value(pattern),
      roundEnds: Value(roundEnds),
    );
  }

  factory StickerStrokeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StickerStrokeRow(
      id: serializer.fromJson<String>(json['id']),
      stickerId: serializer.fromJson<String>(json['stickerId']),
      position: serializer.fromJson<int>(json['position']),
      tool: $StickerStrokesTable.$convertertool.fromJson(
        serializer.fromJson<String>(json['tool']),
      ),
      color: serializer.fromJson<int>(json['color']),
      width: serializer.fromJson<double>(json['width']),
      points: serializer.fromJson<List<StrokePoint>>(json['points']),
      pattern: serializer.fromJson<String?>(json['pattern']),
      roundEnds: serializer.fromJson<double>(json['roundEnds']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'stickerId': serializer.toJson<String>(stickerId),
      'position': serializer.toJson<int>(position),
      'tool': serializer.toJson<String>(
        $StickerStrokesTable.$convertertool.toJson(tool),
      ),
      'color': serializer.toJson<int>(color),
      'width': serializer.toJson<double>(width),
      'points': serializer.toJson<List<StrokePoint>>(points),
      'pattern': serializer.toJson<String?>(pattern),
      'roundEnds': serializer.toJson<double>(roundEnds),
    };
  }

  StickerStrokeRow copyWith({
    String? id,
    String? stickerId,
    int? position,
    StrokeTool? tool,
    int? color,
    double? width,
    List<StrokePoint>? points,
    Value<String?> pattern = const Value.absent(),
    double? roundEnds,
  }) => StickerStrokeRow(
    id: id ?? this.id,
    stickerId: stickerId ?? this.stickerId,
    position: position ?? this.position,
    tool: tool ?? this.tool,
    color: color ?? this.color,
    width: width ?? this.width,
    points: points ?? this.points,
    pattern: pattern.present ? pattern.value : this.pattern,
    roundEnds: roundEnds ?? this.roundEnds,
  );
  StickerStrokeRow copyWithCompanion(StickerStrokesCompanion data) {
    return StickerStrokeRow(
      id: data.id.present ? data.id.value : this.id,
      stickerId: data.stickerId.present ? data.stickerId.value : this.stickerId,
      position: data.position.present ? data.position.value : this.position,
      tool: data.tool.present ? data.tool.value : this.tool,
      color: data.color.present ? data.color.value : this.color,
      width: data.width.present ? data.width.value : this.width,
      points: data.points.present ? data.points.value : this.points,
      pattern: data.pattern.present ? data.pattern.value : this.pattern,
      roundEnds: data.roundEnds.present ? data.roundEnds.value : this.roundEnds,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StickerStrokeRow(')
          ..write('id: $id, ')
          ..write('stickerId: $stickerId, ')
          ..write('position: $position, ')
          ..write('tool: $tool, ')
          ..write('color: $color, ')
          ..write('width: $width, ')
          ..write('points: $points, ')
          ..write('pattern: $pattern, ')
          ..write('roundEnds: $roundEnds')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    stickerId,
    position,
    tool,
    color,
    width,
    points,
    pattern,
    roundEnds,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StickerStrokeRow &&
          other.id == this.id &&
          other.stickerId == this.stickerId &&
          other.position == this.position &&
          other.tool == this.tool &&
          other.color == this.color &&
          other.width == this.width &&
          other.points == this.points &&
          other.pattern == this.pattern &&
          other.roundEnds == this.roundEnds);
}

class StickerStrokesCompanion extends UpdateCompanion<StickerStrokeRow> {
  final Value<String> id;
  final Value<String> stickerId;
  final Value<int> position;
  final Value<StrokeTool> tool;
  final Value<int> color;
  final Value<double> width;
  final Value<List<StrokePoint>> points;
  final Value<String?> pattern;
  final Value<double> roundEnds;
  final Value<int> rowid;
  const StickerStrokesCompanion({
    this.id = const Value.absent(),
    this.stickerId = const Value.absent(),
    this.position = const Value.absent(),
    this.tool = const Value.absent(),
    this.color = const Value.absent(),
    this.width = const Value.absent(),
    this.points = const Value.absent(),
    this.pattern = const Value.absent(),
    this.roundEnds = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StickerStrokesCompanion.insert({
    required String id,
    required String stickerId,
    required int position,
    required StrokeTool tool,
    required int color,
    required double width,
    required List<StrokePoint> points,
    this.pattern = const Value.absent(),
    this.roundEnds = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       stickerId = Value(stickerId),
       position = Value(position),
       tool = Value(tool),
       color = Value(color),
       width = Value(width),
       points = Value(points);
  static Insertable<StickerStrokeRow> custom({
    Expression<String>? id,
    Expression<String>? stickerId,
    Expression<int>? position,
    Expression<String>? tool,
    Expression<int>? color,
    Expression<double>? width,
    Expression<Uint8List>? points,
    Expression<String>? pattern,
    Expression<double>? roundEnds,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (stickerId != null) 'sticker_id': stickerId,
      if (position != null) 'position': position,
      if (tool != null) 'tool': tool,
      if (color != null) 'color': color,
      if (width != null) 'width': width,
      if (points != null) 'points': points,
      if (pattern != null) 'pattern': pattern,
      if (roundEnds != null) 'round_ends': roundEnds,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StickerStrokesCompanion copyWith({
    Value<String>? id,
    Value<String>? stickerId,
    Value<int>? position,
    Value<StrokeTool>? tool,
    Value<int>? color,
    Value<double>? width,
    Value<List<StrokePoint>>? points,
    Value<String?>? pattern,
    Value<double>? roundEnds,
    Value<int>? rowid,
  }) {
    return StickerStrokesCompanion(
      id: id ?? this.id,
      stickerId: stickerId ?? this.stickerId,
      position: position ?? this.position,
      tool: tool ?? this.tool,
      color: color ?? this.color,
      width: width ?? this.width,
      points: points ?? this.points,
      pattern: pattern ?? this.pattern,
      roundEnds: roundEnds ?? this.roundEnds,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (stickerId.present) {
      map['sticker_id'] = Variable<String>(stickerId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (tool.present) {
      map['tool'] = Variable<String>(
        $StickerStrokesTable.$convertertool.toSql(tool.value),
      );
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (width.present) {
      map['width'] = Variable<double>(width.value);
    }
    if (points.present) {
      map['points'] = Variable<Uint8List>(
        $StickerStrokesTable.$converterpoints.toSql(points.value),
      );
    }
    if (pattern.present) {
      map['pattern'] = Variable<String>(pattern.value);
    }
    if (roundEnds.present) {
      map['round_ends'] = Variable<double>(roundEnds.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StickerStrokesCompanion(')
          ..write('id: $id, ')
          ..write('stickerId: $stickerId, ')
          ..write('position: $position, ')
          ..write('tool: $tool, ')
          ..write('color: $color, ')
          ..write('width: $width, ')
          ..write('points: $points, ')
          ..write('pattern: $pattern, ')
          ..write('roundEnds: $roundEnds, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StickerImagesTable extends StickerImages
    with TableInfo<$StickerImagesTable, StickerImageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StickerImagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stickerIdMeta = const VerificationMeta(
    'stickerId',
  );
  @override
  late final GeneratedColumn<String> stickerId = GeneratedColumn<String>(
    'sticker_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES stickers (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ImageFormat, String> format =
      GeneratedColumn<String>(
        'format',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ImageFormat>($StickerImagesTable.$converterformat);
  static const VerificationMeta _xMeta = const VerificationMeta('x');
  @override
  late final GeneratedColumn<double> x = GeneratedColumn<double>(
    'x',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _yMeta = const VerificationMeta('y');
  @override
  late final GeneratedColumn<double> y = GeneratedColumn<double>(
    'y',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<double> width = GeneratedColumn<double>(
    'width',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<double> height = GeneratedColumn<double>(
    'height',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cropLeftMeta = const VerificationMeta(
    'cropLeft',
  );
  @override
  late final GeneratedColumn<double> cropLeft = GeneratedColumn<double>(
    'crop_left',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _cropTopMeta = const VerificationMeta(
    'cropTop',
  );
  @override
  late final GeneratedColumn<double> cropTop = GeneratedColumn<double>(
    'crop_top',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _cropRightMeta = const VerificationMeta(
    'cropRight',
  );
  @override
  late final GeneratedColumn<double> cropRight = GeneratedColumn<double>(
    'crop_right',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _cropBottomMeta = const VerificationMeta(
    'cropBottom',
  );
  @override
  late final GeneratedColumn<double> cropBottom = GeneratedColumn<double>(
    'crop_bottom',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _rotationMeta = const VerificationMeta(
    'rotation',
  );
  @override
  late final GeneratedColumn<double> rotation = GeneratedColumn<double>(
    'rotation',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    stickerId,
    position,
    name,
    format,
    x,
    y,
    width,
    height,
    cropLeft,
    cropTop,
    cropRight,
    cropBottom,
    rotation,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sticker_images';
  @override
  VerificationContext validateIntegrity(
    Insertable<StickerImageRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('sticker_id')) {
      context.handle(
        _stickerIdMeta,
        stickerId.isAcceptableOrUnknown(data['sticker_id']!, _stickerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_stickerIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('x')) {
      context.handle(_xMeta, x.isAcceptableOrUnknown(data['x']!, _xMeta));
    } else if (isInserting) {
      context.missing(_xMeta);
    }
    if (data.containsKey('y')) {
      context.handle(_yMeta, y.isAcceptableOrUnknown(data['y']!, _yMeta));
    } else if (isInserting) {
      context.missing(_yMeta);
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    } else if (isInserting) {
      context.missing(_widthMeta);
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    } else if (isInserting) {
      context.missing(_heightMeta);
    }
    if (data.containsKey('crop_left')) {
      context.handle(
        _cropLeftMeta,
        cropLeft.isAcceptableOrUnknown(data['crop_left']!, _cropLeftMeta),
      );
    }
    if (data.containsKey('crop_top')) {
      context.handle(
        _cropTopMeta,
        cropTop.isAcceptableOrUnknown(data['crop_top']!, _cropTopMeta),
      );
    }
    if (data.containsKey('crop_right')) {
      context.handle(
        _cropRightMeta,
        cropRight.isAcceptableOrUnknown(data['crop_right']!, _cropRightMeta),
      );
    }
    if (data.containsKey('crop_bottom')) {
      context.handle(
        _cropBottomMeta,
        cropBottom.isAcceptableOrUnknown(data['crop_bottom']!, _cropBottomMeta),
      );
    }
    if (data.containsKey('rotation')) {
      context.handle(
        _rotationMeta,
        rotation.isAcceptableOrUnknown(data['rotation']!, _rotationMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StickerImageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StickerImageRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      stickerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sticker_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      format: $StickerImagesTable.$converterformat.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}format'],
        )!,
      ),
      x: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}x'],
      )!,
      y: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}y'],
      )!,
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}width'],
      )!,
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}height'],
      )!,
      cropLeft: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}crop_left'],
      )!,
      cropTop: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}crop_top'],
      )!,
      cropRight: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}crop_right'],
      )!,
      cropBottom: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}crop_bottom'],
      )!,
      rotation: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rotation'],
      )!,
    );
  }

  @override
  $StickerImagesTable createAlias(String alias) {
    return $StickerImagesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ImageFormat, String, String> $converterformat =
      const EnumNameConverter<ImageFormat>(ImageFormat.values);
}

class StickerImageRow extends DataClass implements Insertable<StickerImageRow> {
  final String id;
  final String stickerId;

  /// Orders the sticker's pictures, bottom first.
  final int position;

  /// What the file was called, like `Screenshot.png`.
  final String name;
  final ImageFormat format;
  final double x;
  final double y;
  final double width;
  final double height;

  /// The part of the picture it shows; see ImageCrop.
  final double cropLeft;
  final double cropTop;
  final double cropRight;
  final double cropBottom;

  /// How far it's turned clockwise about its middle, in radians.
  final double rotation;
  const StickerImageRow({
    required this.id,
    required this.stickerId,
    required this.position,
    required this.name,
    required this.format,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.cropLeft,
    required this.cropTop,
    required this.cropRight,
    required this.cropBottom,
    required this.rotation,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['sticker_id'] = Variable<String>(stickerId);
    map['position'] = Variable<int>(position);
    map['name'] = Variable<String>(name);
    {
      map['format'] = Variable<String>(
        $StickerImagesTable.$converterformat.toSql(format),
      );
    }
    map['x'] = Variable<double>(x);
    map['y'] = Variable<double>(y);
    map['width'] = Variable<double>(width);
    map['height'] = Variable<double>(height);
    map['crop_left'] = Variable<double>(cropLeft);
    map['crop_top'] = Variable<double>(cropTop);
    map['crop_right'] = Variable<double>(cropRight);
    map['crop_bottom'] = Variable<double>(cropBottom);
    map['rotation'] = Variable<double>(rotation);
    return map;
  }

  StickerImagesCompanion toCompanion(bool nullToAbsent) {
    return StickerImagesCompanion(
      id: Value(id),
      stickerId: Value(stickerId),
      position: Value(position),
      name: Value(name),
      format: Value(format),
      x: Value(x),
      y: Value(y),
      width: Value(width),
      height: Value(height),
      cropLeft: Value(cropLeft),
      cropTop: Value(cropTop),
      cropRight: Value(cropRight),
      cropBottom: Value(cropBottom),
      rotation: Value(rotation),
    );
  }

  factory StickerImageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StickerImageRow(
      id: serializer.fromJson<String>(json['id']),
      stickerId: serializer.fromJson<String>(json['stickerId']),
      position: serializer.fromJson<int>(json['position']),
      name: serializer.fromJson<String>(json['name']),
      format: $StickerImagesTable.$converterformat.fromJson(
        serializer.fromJson<String>(json['format']),
      ),
      x: serializer.fromJson<double>(json['x']),
      y: serializer.fromJson<double>(json['y']),
      width: serializer.fromJson<double>(json['width']),
      height: serializer.fromJson<double>(json['height']),
      cropLeft: serializer.fromJson<double>(json['cropLeft']),
      cropTop: serializer.fromJson<double>(json['cropTop']),
      cropRight: serializer.fromJson<double>(json['cropRight']),
      cropBottom: serializer.fromJson<double>(json['cropBottom']),
      rotation: serializer.fromJson<double>(json['rotation']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'stickerId': serializer.toJson<String>(stickerId),
      'position': serializer.toJson<int>(position),
      'name': serializer.toJson<String>(name),
      'format': serializer.toJson<String>(
        $StickerImagesTable.$converterformat.toJson(format),
      ),
      'x': serializer.toJson<double>(x),
      'y': serializer.toJson<double>(y),
      'width': serializer.toJson<double>(width),
      'height': serializer.toJson<double>(height),
      'cropLeft': serializer.toJson<double>(cropLeft),
      'cropTop': serializer.toJson<double>(cropTop),
      'cropRight': serializer.toJson<double>(cropRight),
      'cropBottom': serializer.toJson<double>(cropBottom),
      'rotation': serializer.toJson<double>(rotation),
    };
  }

  StickerImageRow copyWith({
    String? id,
    String? stickerId,
    int? position,
    String? name,
    ImageFormat? format,
    double? x,
    double? y,
    double? width,
    double? height,
    double? cropLeft,
    double? cropTop,
    double? cropRight,
    double? cropBottom,
    double? rotation,
  }) => StickerImageRow(
    id: id ?? this.id,
    stickerId: stickerId ?? this.stickerId,
    position: position ?? this.position,
    name: name ?? this.name,
    format: format ?? this.format,
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    height: height ?? this.height,
    cropLeft: cropLeft ?? this.cropLeft,
    cropTop: cropTop ?? this.cropTop,
    cropRight: cropRight ?? this.cropRight,
    cropBottom: cropBottom ?? this.cropBottom,
    rotation: rotation ?? this.rotation,
  );
  StickerImageRow copyWithCompanion(StickerImagesCompanion data) {
    return StickerImageRow(
      id: data.id.present ? data.id.value : this.id,
      stickerId: data.stickerId.present ? data.stickerId.value : this.stickerId,
      position: data.position.present ? data.position.value : this.position,
      name: data.name.present ? data.name.value : this.name,
      format: data.format.present ? data.format.value : this.format,
      x: data.x.present ? data.x.value : this.x,
      y: data.y.present ? data.y.value : this.y,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      cropLeft: data.cropLeft.present ? data.cropLeft.value : this.cropLeft,
      cropTop: data.cropTop.present ? data.cropTop.value : this.cropTop,
      cropRight: data.cropRight.present ? data.cropRight.value : this.cropRight,
      cropBottom: data.cropBottom.present
          ? data.cropBottom.value
          : this.cropBottom,
      rotation: data.rotation.present ? data.rotation.value : this.rotation,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StickerImageRow(')
          ..write('id: $id, ')
          ..write('stickerId: $stickerId, ')
          ..write('position: $position, ')
          ..write('name: $name, ')
          ..write('format: $format, ')
          ..write('x: $x, ')
          ..write('y: $y, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('cropLeft: $cropLeft, ')
          ..write('cropTop: $cropTop, ')
          ..write('cropRight: $cropRight, ')
          ..write('cropBottom: $cropBottom, ')
          ..write('rotation: $rotation')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    stickerId,
    position,
    name,
    format,
    x,
    y,
    width,
    height,
    cropLeft,
    cropTop,
    cropRight,
    cropBottom,
    rotation,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StickerImageRow &&
          other.id == this.id &&
          other.stickerId == this.stickerId &&
          other.position == this.position &&
          other.name == this.name &&
          other.format == this.format &&
          other.x == this.x &&
          other.y == this.y &&
          other.width == this.width &&
          other.height == this.height &&
          other.cropLeft == this.cropLeft &&
          other.cropTop == this.cropTop &&
          other.cropRight == this.cropRight &&
          other.cropBottom == this.cropBottom &&
          other.rotation == this.rotation);
}

class StickerImagesCompanion extends UpdateCompanion<StickerImageRow> {
  final Value<String> id;
  final Value<String> stickerId;
  final Value<int> position;
  final Value<String> name;
  final Value<ImageFormat> format;
  final Value<double> x;
  final Value<double> y;
  final Value<double> width;
  final Value<double> height;
  final Value<double> cropLeft;
  final Value<double> cropTop;
  final Value<double> cropRight;
  final Value<double> cropBottom;
  final Value<double> rotation;
  final Value<int> rowid;
  const StickerImagesCompanion({
    this.id = const Value.absent(),
    this.stickerId = const Value.absent(),
    this.position = const Value.absent(),
    this.name = const Value.absent(),
    this.format = const Value.absent(),
    this.x = const Value.absent(),
    this.y = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.cropLeft = const Value.absent(),
    this.cropTop = const Value.absent(),
    this.cropRight = const Value.absent(),
    this.cropBottom = const Value.absent(),
    this.rotation = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StickerImagesCompanion.insert({
    required String id,
    required String stickerId,
    required int position,
    required String name,
    required ImageFormat format,
    required double x,
    required double y,
    required double width,
    required double height,
    this.cropLeft = const Value.absent(),
    this.cropTop = const Value.absent(),
    this.cropRight = const Value.absent(),
    this.cropBottom = const Value.absent(),
    this.rotation = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       stickerId = Value(stickerId),
       position = Value(position),
       name = Value(name),
       format = Value(format),
       x = Value(x),
       y = Value(y),
       width = Value(width),
       height = Value(height);
  static Insertable<StickerImageRow> custom({
    Expression<String>? id,
    Expression<String>? stickerId,
    Expression<int>? position,
    Expression<String>? name,
    Expression<String>? format,
    Expression<double>? x,
    Expression<double>? y,
    Expression<double>? width,
    Expression<double>? height,
    Expression<double>? cropLeft,
    Expression<double>? cropTop,
    Expression<double>? cropRight,
    Expression<double>? cropBottom,
    Expression<double>? rotation,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (stickerId != null) 'sticker_id': stickerId,
      if (position != null) 'position': position,
      if (name != null) 'name': name,
      if (format != null) 'format': format,
      if (x != null) 'x': x,
      if (y != null) 'y': y,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (cropLeft != null) 'crop_left': cropLeft,
      if (cropTop != null) 'crop_top': cropTop,
      if (cropRight != null) 'crop_right': cropRight,
      if (cropBottom != null) 'crop_bottom': cropBottom,
      if (rotation != null) 'rotation': rotation,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StickerImagesCompanion copyWith({
    Value<String>? id,
    Value<String>? stickerId,
    Value<int>? position,
    Value<String>? name,
    Value<ImageFormat>? format,
    Value<double>? x,
    Value<double>? y,
    Value<double>? width,
    Value<double>? height,
    Value<double>? cropLeft,
    Value<double>? cropTop,
    Value<double>? cropRight,
    Value<double>? cropBottom,
    Value<double>? rotation,
    Value<int>? rowid,
  }) {
    return StickerImagesCompanion(
      id: id ?? this.id,
      stickerId: stickerId ?? this.stickerId,
      position: position ?? this.position,
      name: name ?? this.name,
      format: format ?? this.format,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      cropLeft: cropLeft ?? this.cropLeft,
      cropTop: cropTop ?? this.cropTop,
      cropRight: cropRight ?? this.cropRight,
      cropBottom: cropBottom ?? this.cropBottom,
      rotation: rotation ?? this.rotation,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (stickerId.present) {
      map['sticker_id'] = Variable<String>(stickerId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(
        $StickerImagesTable.$converterformat.toSql(format.value),
      );
    }
    if (x.present) {
      map['x'] = Variable<double>(x.value);
    }
    if (y.present) {
      map['y'] = Variable<double>(y.value);
    }
    if (width.present) {
      map['width'] = Variable<double>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<double>(height.value);
    }
    if (cropLeft.present) {
      map['crop_left'] = Variable<double>(cropLeft.value);
    }
    if (cropTop.present) {
      map['crop_top'] = Variable<double>(cropTop.value);
    }
    if (cropRight.present) {
      map['crop_right'] = Variable<double>(cropRight.value);
    }
    if (cropBottom.present) {
      map['crop_bottom'] = Variable<double>(cropBottom.value);
    }
    if (rotation.present) {
      map['rotation'] = Variable<double>(rotation.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StickerImagesCompanion(')
          ..write('id: $id, ')
          ..write('stickerId: $stickerId, ')
          ..write('position: $position, ')
          ..write('name: $name, ')
          ..write('format: $format, ')
          ..write('x: $x, ')
          ..write('y: $y, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('cropLeft: $cropLeft, ')
          ..write('cropTop: $cropTop, ')
          ..write('cropRight: $cropRight, ')
          ..write('cropBottom: $cropBottom, ')
          ..write('rotation: $rotation, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StickerTextsTable extends StickerTexts
    with TableInfo<$StickerTextsTable, StickerTextRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StickerTextsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stickerIdMeta = const VerificationMeta(
    'stickerId',
  );
  @override
  late final GeneratedColumn<String> stickerId = GeneratedColumn<String>(
    'sticker_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES stickers (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fontMeta = const VerificationMeta('font');
  @override
  late final GeneratedColumn<String> font = GeneratedColumn<String>(
    'font',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fontSizeMeta = const VerificationMeta(
    'fontSize',
  );
  @override
  late final GeneratedColumn<double> fontSize = GeneratedColumn<double>(
    'font_size',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _xMeta = const VerificationMeta('x');
  @override
  late final GeneratedColumn<double> x = GeneratedColumn<double>(
    'x',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _yMeta = const VerificationMeta('y');
  @override
  late final GeneratedColumn<double> y = GeneratedColumn<double>(
    'y',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<double> width = GeneratedColumn<double>(
    'width',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<double> height = GeneratedColumn<double>(
    'height',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rotationMeta = const VerificationMeta(
    'rotation',
  );
  @override
  late final GeneratedColumn<double> rotation = GeneratedColumn<double>(
    'rotation',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _linkMeta = const VerificationMeta('link');
  @override
  late final GeneratedColumn<String> link = GeneratedColumn<String>(
    'link',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tableLookMeta = const VerificationMeta(
    'tableLook',
  );
  @override
  late final GeneratedColumn<String> tableLook = GeneratedColumn<String>(
    'table_look',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lookMeta = const VerificationMeta('look');
  @override
  late final GeneratedColumn<String> look = GeneratedColumn<String>(
    'look',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    stickerId,
    position,
    content,
    font,
    fontSize,
    color,
    x,
    y,
    width,
    height,
    rotation,
    link,
    tableLook,
    look,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sticker_texts';
  @override
  VerificationContext validateIntegrity(
    Insertable<StickerTextRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('sticker_id')) {
      context.handle(
        _stickerIdMeta,
        stickerId.isAcceptableOrUnknown(data['sticker_id']!, _stickerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_stickerIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('font')) {
      context.handle(
        _fontMeta,
        font.isAcceptableOrUnknown(data['font']!, _fontMeta),
      );
    }
    if (data.containsKey('font_size')) {
      context.handle(
        _fontSizeMeta,
        fontSize.isAcceptableOrUnknown(data['font_size']!, _fontSizeMeta),
      );
    } else if (isInserting) {
      context.missing(_fontSizeMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    } else if (isInserting) {
      context.missing(_colorMeta);
    }
    if (data.containsKey('x')) {
      context.handle(_xMeta, x.isAcceptableOrUnknown(data['x']!, _xMeta));
    } else if (isInserting) {
      context.missing(_xMeta);
    }
    if (data.containsKey('y')) {
      context.handle(_yMeta, y.isAcceptableOrUnknown(data['y']!, _yMeta));
    } else if (isInserting) {
      context.missing(_yMeta);
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    } else if (isInserting) {
      context.missing(_widthMeta);
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    } else if (isInserting) {
      context.missing(_heightMeta);
    }
    if (data.containsKey('rotation')) {
      context.handle(
        _rotationMeta,
        rotation.isAcceptableOrUnknown(data['rotation']!, _rotationMeta),
      );
    }
    if (data.containsKey('link')) {
      context.handle(
        _linkMeta,
        link.isAcceptableOrUnknown(data['link']!, _linkMeta),
      );
    }
    if (data.containsKey('table_look')) {
      context.handle(
        _tableLookMeta,
        tableLook.isAcceptableOrUnknown(data['table_look']!, _tableLookMeta),
      );
    }
    if (data.containsKey('look')) {
      context.handle(
        _lookMeta,
        look.isAcceptableOrUnknown(data['look']!, _lookMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StickerTextRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StickerTextRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      stickerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sticker_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      font: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}font'],
      ),
      fontSize: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}font_size'],
      )!,
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color'],
      )!,
      x: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}x'],
      )!,
      y: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}y'],
      )!,
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}width'],
      )!,
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}height'],
      )!,
      rotation: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rotation'],
      )!,
      link: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}link'],
      ),
      tableLook: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}table_look'],
      ),
      look: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}look'],
      ),
    );
  }

  @override
  $StickerTextsTable createAlias(String alias) {
    return $StickerTextsTable(attachedDatabase, alias);
  }
}

class StickerTextRow extends DataClass implements Insertable<StickerTextRow> {
  final String id;
  final String stickerId;

  /// Orders the sticker's text, bottom first.
  final int position;
  final String content;

  /// The font's key; see FontStore. Null for the app's own font.
  final String? font;
  final double fontSize;

  /// 32-bit ARGB.
  final int color;
  final double x;
  final double y;
  final double width;
  final double height;

  /// How far it's turned clockwise about its middle, in radians.
  final double rotation;

  /// Where a tap on it goes, as `PageLink` writes it; null if it's no link.
  final String? link;

  /// How it looks as a table, as `PageTable` writes it; null if it's none.
  final String? tableLook;

  /// How its letters and lines look, as `TextLook` writes it; null if plain.
  final String? look;
  const StickerTextRow({
    required this.id,
    required this.stickerId,
    required this.position,
    required this.content,
    this.font,
    required this.fontSize,
    required this.color,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.rotation,
    this.link,
    this.tableLook,
    this.look,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['sticker_id'] = Variable<String>(stickerId);
    map['position'] = Variable<int>(position);
    map['content'] = Variable<String>(content);
    if (!nullToAbsent || font != null) {
      map['font'] = Variable<String>(font);
    }
    map['font_size'] = Variable<double>(fontSize);
    map['color'] = Variable<int>(color);
    map['x'] = Variable<double>(x);
    map['y'] = Variable<double>(y);
    map['width'] = Variable<double>(width);
    map['height'] = Variable<double>(height);
    map['rotation'] = Variable<double>(rotation);
    if (!nullToAbsent || link != null) {
      map['link'] = Variable<String>(link);
    }
    if (!nullToAbsent || tableLook != null) {
      map['table_look'] = Variable<String>(tableLook);
    }
    if (!nullToAbsent || look != null) {
      map['look'] = Variable<String>(look);
    }
    return map;
  }

  StickerTextsCompanion toCompanion(bool nullToAbsent) {
    return StickerTextsCompanion(
      id: Value(id),
      stickerId: Value(stickerId),
      position: Value(position),
      content: Value(content),
      font: font == null && nullToAbsent ? const Value.absent() : Value(font),
      fontSize: Value(fontSize),
      color: Value(color),
      x: Value(x),
      y: Value(y),
      width: Value(width),
      height: Value(height),
      rotation: Value(rotation),
      link: link == null && nullToAbsent ? const Value.absent() : Value(link),
      tableLook: tableLook == null && nullToAbsent
          ? const Value.absent()
          : Value(tableLook),
      look: look == null && nullToAbsent ? const Value.absent() : Value(look),
    );
  }

  factory StickerTextRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StickerTextRow(
      id: serializer.fromJson<String>(json['id']),
      stickerId: serializer.fromJson<String>(json['stickerId']),
      position: serializer.fromJson<int>(json['position']),
      content: serializer.fromJson<String>(json['content']),
      font: serializer.fromJson<String?>(json['font']),
      fontSize: serializer.fromJson<double>(json['fontSize']),
      color: serializer.fromJson<int>(json['color']),
      x: serializer.fromJson<double>(json['x']),
      y: serializer.fromJson<double>(json['y']),
      width: serializer.fromJson<double>(json['width']),
      height: serializer.fromJson<double>(json['height']),
      rotation: serializer.fromJson<double>(json['rotation']),
      link: serializer.fromJson<String?>(json['link']),
      tableLook: serializer.fromJson<String?>(json['tableLook']),
      look: serializer.fromJson<String?>(json['look']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'stickerId': serializer.toJson<String>(stickerId),
      'position': serializer.toJson<int>(position),
      'content': serializer.toJson<String>(content),
      'font': serializer.toJson<String?>(font),
      'fontSize': serializer.toJson<double>(fontSize),
      'color': serializer.toJson<int>(color),
      'x': serializer.toJson<double>(x),
      'y': serializer.toJson<double>(y),
      'width': serializer.toJson<double>(width),
      'height': serializer.toJson<double>(height),
      'rotation': serializer.toJson<double>(rotation),
      'link': serializer.toJson<String?>(link),
      'tableLook': serializer.toJson<String?>(tableLook),
      'look': serializer.toJson<String?>(look),
    };
  }

  StickerTextRow copyWith({
    String? id,
    String? stickerId,
    int? position,
    String? content,
    Value<String?> font = const Value.absent(),
    double? fontSize,
    int? color,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    Value<String?> link = const Value.absent(),
    Value<String?> tableLook = const Value.absent(),
    Value<String?> look = const Value.absent(),
  }) => StickerTextRow(
    id: id ?? this.id,
    stickerId: stickerId ?? this.stickerId,
    position: position ?? this.position,
    content: content ?? this.content,
    font: font.present ? font.value : this.font,
    fontSize: fontSize ?? this.fontSize,
    color: color ?? this.color,
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    height: height ?? this.height,
    rotation: rotation ?? this.rotation,
    link: link.present ? link.value : this.link,
    tableLook: tableLook.present ? tableLook.value : this.tableLook,
    look: look.present ? look.value : this.look,
  );
  StickerTextRow copyWithCompanion(StickerTextsCompanion data) {
    return StickerTextRow(
      id: data.id.present ? data.id.value : this.id,
      stickerId: data.stickerId.present ? data.stickerId.value : this.stickerId,
      position: data.position.present ? data.position.value : this.position,
      content: data.content.present ? data.content.value : this.content,
      font: data.font.present ? data.font.value : this.font,
      fontSize: data.fontSize.present ? data.fontSize.value : this.fontSize,
      color: data.color.present ? data.color.value : this.color,
      x: data.x.present ? data.x.value : this.x,
      y: data.y.present ? data.y.value : this.y,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      rotation: data.rotation.present ? data.rotation.value : this.rotation,
      link: data.link.present ? data.link.value : this.link,
      tableLook: data.tableLook.present ? data.tableLook.value : this.tableLook,
      look: data.look.present ? data.look.value : this.look,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StickerTextRow(')
          ..write('id: $id, ')
          ..write('stickerId: $stickerId, ')
          ..write('position: $position, ')
          ..write('content: $content, ')
          ..write('font: $font, ')
          ..write('fontSize: $fontSize, ')
          ..write('color: $color, ')
          ..write('x: $x, ')
          ..write('y: $y, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('rotation: $rotation, ')
          ..write('link: $link, ')
          ..write('tableLook: $tableLook, ')
          ..write('look: $look')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    stickerId,
    position,
    content,
    font,
    fontSize,
    color,
    x,
    y,
    width,
    height,
    rotation,
    link,
    tableLook,
    look,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StickerTextRow &&
          other.id == this.id &&
          other.stickerId == this.stickerId &&
          other.position == this.position &&
          other.content == this.content &&
          other.font == this.font &&
          other.fontSize == this.fontSize &&
          other.color == this.color &&
          other.x == this.x &&
          other.y == this.y &&
          other.width == this.width &&
          other.height == this.height &&
          other.rotation == this.rotation &&
          other.link == this.link &&
          other.tableLook == this.tableLook &&
          other.look == this.look);
}

class StickerTextsCompanion extends UpdateCompanion<StickerTextRow> {
  final Value<String> id;
  final Value<String> stickerId;
  final Value<int> position;
  final Value<String> content;
  final Value<String?> font;
  final Value<double> fontSize;
  final Value<int> color;
  final Value<double> x;
  final Value<double> y;
  final Value<double> width;
  final Value<double> height;
  final Value<double> rotation;
  final Value<String?> link;
  final Value<String?> tableLook;
  final Value<String?> look;
  final Value<int> rowid;
  const StickerTextsCompanion({
    this.id = const Value.absent(),
    this.stickerId = const Value.absent(),
    this.position = const Value.absent(),
    this.content = const Value.absent(),
    this.font = const Value.absent(),
    this.fontSize = const Value.absent(),
    this.color = const Value.absent(),
    this.x = const Value.absent(),
    this.y = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.rotation = const Value.absent(),
    this.link = const Value.absent(),
    this.tableLook = const Value.absent(),
    this.look = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StickerTextsCompanion.insert({
    required String id,
    required String stickerId,
    required int position,
    required String content,
    this.font = const Value.absent(),
    required double fontSize,
    required int color,
    required double x,
    required double y,
    required double width,
    required double height,
    this.rotation = const Value.absent(),
    this.link = const Value.absent(),
    this.tableLook = const Value.absent(),
    this.look = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       stickerId = Value(stickerId),
       position = Value(position),
       content = Value(content),
       fontSize = Value(fontSize),
       color = Value(color),
       x = Value(x),
       y = Value(y),
       width = Value(width),
       height = Value(height);
  static Insertable<StickerTextRow> custom({
    Expression<String>? id,
    Expression<String>? stickerId,
    Expression<int>? position,
    Expression<String>? content,
    Expression<String>? font,
    Expression<double>? fontSize,
    Expression<int>? color,
    Expression<double>? x,
    Expression<double>? y,
    Expression<double>? width,
    Expression<double>? height,
    Expression<double>? rotation,
    Expression<String>? link,
    Expression<String>? tableLook,
    Expression<String>? look,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (stickerId != null) 'sticker_id': stickerId,
      if (position != null) 'position': position,
      if (content != null) 'content': content,
      if (font != null) 'font': font,
      if (fontSize != null) 'font_size': fontSize,
      if (color != null) 'color': color,
      if (x != null) 'x': x,
      if (y != null) 'y': y,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (rotation != null) 'rotation': rotation,
      if (link != null) 'link': link,
      if (tableLook != null) 'table_look': tableLook,
      if (look != null) 'look': look,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StickerTextsCompanion copyWith({
    Value<String>? id,
    Value<String>? stickerId,
    Value<int>? position,
    Value<String>? content,
    Value<String?>? font,
    Value<double>? fontSize,
    Value<int>? color,
    Value<double>? x,
    Value<double>? y,
    Value<double>? width,
    Value<double>? height,
    Value<double>? rotation,
    Value<String?>? link,
    Value<String?>? tableLook,
    Value<String?>? look,
    Value<int>? rowid,
  }) {
    return StickerTextsCompanion(
      id: id ?? this.id,
      stickerId: stickerId ?? this.stickerId,
      position: position ?? this.position,
      content: content ?? this.content,
      font: font ?? this.font,
      fontSize: fontSize ?? this.fontSize,
      color: color ?? this.color,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      rotation: rotation ?? this.rotation,
      link: link ?? this.link,
      tableLook: tableLook ?? this.tableLook,
      look: look ?? this.look,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (stickerId.present) {
      map['sticker_id'] = Variable<String>(stickerId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (font.present) {
      map['font'] = Variable<String>(font.value);
    }
    if (fontSize.present) {
      map['font_size'] = Variable<double>(fontSize.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (x.present) {
      map['x'] = Variable<double>(x.value);
    }
    if (y.present) {
      map['y'] = Variable<double>(y.value);
    }
    if (width.present) {
      map['width'] = Variable<double>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<double>(height.value);
    }
    if (rotation.present) {
      map['rotation'] = Variable<double>(rotation.value);
    }
    if (link.present) {
      map['link'] = Variable<String>(link.value);
    }
    if (tableLook.present) {
      map['table_look'] = Variable<String>(tableLook.value);
    }
    if (look.present) {
      map['look'] = Variable<String>(look.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StickerTextsCompanion(')
          ..write('id: $id, ')
          ..write('stickerId: $stickerId, ')
          ..write('position: $position, ')
          ..write('content: $content, ')
          ..write('font: $font, ')
          ..write('fontSize: $fontSize, ')
          ..write('color: $color, ')
          ..write('x: $x, ')
          ..write('y: $y, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('rotation: $rotation, ')
          ..write('link: $link, ')
          ..write('tableLook: $tableLook, ')
          ..write('look: $look, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SummariesTable extends Summaries
    with TableInfo<$SummariesTable, SummaryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SummariesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES notebooks (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [notebookId, content, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'summaries';
  @override
  VerificationContext validateIntegrity(
    Insertable<SummaryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_notebookIdMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {notebookId};
  @override
  SummaryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SummaryRow(
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $SummariesTable createAlias(String alias) {
    return $SummariesTable(attachedDatabase, alias);
  }
}

class SummaryRow extends DataClass implements Insertable<SummaryRow> {
  final String notebookId;

  /// Its sections as JSON; see NotebookSummary.
  final String content;
  final DateTime createdAt;
  const SummaryRow({
    required this.notebookId,
    required this.content,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['notebook_id'] = Variable<String>(notebookId);
    map['content'] = Variable<String>(content);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  SummariesCompanion toCompanion(bool nullToAbsent) {
    return SummariesCompanion(
      notebookId: Value(notebookId),
      content: Value(content),
      createdAt: Value(createdAt),
    );
  }

  factory SummaryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SummaryRow(
      notebookId: serializer.fromJson<String>(json['notebookId']),
      content: serializer.fromJson<String>(json['content']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'notebookId': serializer.toJson<String>(notebookId),
      'content': serializer.toJson<String>(content),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  SummaryRow copyWith({
    String? notebookId,
    String? content,
    DateTime? createdAt,
  }) => SummaryRow(
    notebookId: notebookId ?? this.notebookId,
    content: content ?? this.content,
    createdAt: createdAt ?? this.createdAt,
  );
  SummaryRow copyWithCompanion(SummariesCompanion data) {
    return SummaryRow(
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      content: data.content.present ? data.content.value : this.content,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SummaryRow(')
          ..write('notebookId: $notebookId, ')
          ..write('content: $content, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(notebookId, content, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SummaryRow &&
          other.notebookId == this.notebookId &&
          other.content == this.content &&
          other.createdAt == this.createdAt);
}

class SummariesCompanion extends UpdateCompanion<SummaryRow> {
  final Value<String> notebookId;
  final Value<String> content;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const SummariesCompanion({
    this.notebookId = const Value.absent(),
    this.content = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SummariesCompanion.insert({
    required String notebookId,
    required String content,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : notebookId = Value(notebookId),
       content = Value(content),
       createdAt = Value(createdAt);
  static Insertable<SummaryRow> custom({
    Expression<String>? notebookId,
    Expression<String>? content,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (notebookId != null) 'notebook_id': notebookId,
      if (content != null) 'content': content,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SummariesCompanion copyWith({
    Value<String>? notebookId,
    Value<String>? content,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return SummariesCompanion(
      notebookId: notebookId ?? this.notebookId,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SummariesCompanion(')
          ..write('notebookId: $notebookId, ')
          ..write('content: $content, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FlashcardsTable extends Flashcards
    with TableInfo<$FlashcardsTable, FlashcardRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FlashcardsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES notebooks (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _frontMeta = const VerificationMeta('front');
  @override
  late final GeneratedColumn<String> front = GeneratedColumn<String>(
    'front',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _backMeta = const VerificationMeta('back');
  @override
  late final GeneratedColumn<String> back = GeneratedColumn<String>(
    'back',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dueMeta = const VerificationMeta('due');
  @override
  late final GeneratedColumn<DateTime> due = GeneratedColumn<DateTime>(
    'due',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scheduleMeta = const VerificationMeta(
    'schedule',
  );
  @override
  late final GeneratedColumn<String> schedule = GeneratedColumn<String>(
    'schedule',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    notebookId,
    front,
    back,
    due,
    schedule,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'flashcards';
  @override
  VerificationContext validateIntegrity(
    Insertable<FlashcardRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_notebookIdMeta);
    }
    if (data.containsKey('front')) {
      context.handle(
        _frontMeta,
        front.isAcceptableOrUnknown(data['front']!, _frontMeta),
      );
    } else if (isInserting) {
      context.missing(_frontMeta);
    }
    if (data.containsKey('back')) {
      context.handle(
        _backMeta,
        back.isAcceptableOrUnknown(data['back']!, _backMeta),
      );
    } else if (isInserting) {
      context.missing(_backMeta);
    }
    if (data.containsKey('due')) {
      context.handle(
        _dueMeta,
        due.isAcceptableOrUnknown(data['due']!, _dueMeta),
      );
    } else if (isInserting) {
      context.missing(_dueMeta);
    }
    if (data.containsKey('schedule')) {
      context.handle(
        _scheduleMeta,
        schedule.isAcceptableOrUnknown(data['schedule']!, _scheduleMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FlashcardRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FlashcardRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      )!,
      front: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}front'],
      )!,
      back: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}back'],
      )!,
      due: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}due'],
      )!,
      schedule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}schedule'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $FlashcardsTable createAlias(String alias) {
    return $FlashcardsTable(attachedDatabase, alias);
  }
}

class FlashcardRow extends DataClass implements Insertable<FlashcardRow> {
  final String id;
  final String notebookId;
  final String front;
  final String back;

  /// When it's next to be reviewed. New cards are due when made.
  final DateTime due;

  /// What the review scheduler knows of it, as JSON; null until its first
  /// review.
  final String? schedule;
  final DateTime createdAt;
  final DateTime updatedAt;
  const FlashcardRow({
    required this.id,
    required this.notebookId,
    required this.front,
    required this.back,
    required this.due,
    this.schedule,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['notebook_id'] = Variable<String>(notebookId);
    map['front'] = Variable<String>(front);
    map['back'] = Variable<String>(back);
    map['due'] = Variable<DateTime>(due);
    if (!nullToAbsent || schedule != null) {
      map['schedule'] = Variable<String>(schedule);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  FlashcardsCompanion toCompanion(bool nullToAbsent) {
    return FlashcardsCompanion(
      id: Value(id),
      notebookId: Value(notebookId),
      front: Value(front),
      back: Value(back),
      due: Value(due),
      schedule: schedule == null && nullToAbsent
          ? const Value.absent()
          : Value(schedule),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory FlashcardRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FlashcardRow(
      id: serializer.fromJson<String>(json['id']),
      notebookId: serializer.fromJson<String>(json['notebookId']),
      front: serializer.fromJson<String>(json['front']),
      back: serializer.fromJson<String>(json['back']),
      due: serializer.fromJson<DateTime>(json['due']),
      schedule: serializer.fromJson<String?>(json['schedule']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'notebookId': serializer.toJson<String>(notebookId),
      'front': serializer.toJson<String>(front),
      'back': serializer.toJson<String>(back),
      'due': serializer.toJson<DateTime>(due),
      'schedule': serializer.toJson<String?>(schedule),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  FlashcardRow copyWith({
    String? id,
    String? notebookId,
    String? front,
    String? back,
    DateTime? due,
    Value<String?> schedule = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => FlashcardRow(
    id: id ?? this.id,
    notebookId: notebookId ?? this.notebookId,
    front: front ?? this.front,
    back: back ?? this.back,
    due: due ?? this.due,
    schedule: schedule.present ? schedule.value : this.schedule,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  FlashcardRow copyWithCompanion(FlashcardsCompanion data) {
    return FlashcardRow(
      id: data.id.present ? data.id.value : this.id,
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      front: data.front.present ? data.front.value : this.front,
      back: data.back.present ? data.back.value : this.back,
      due: data.due.present ? data.due.value : this.due,
      schedule: data.schedule.present ? data.schedule.value : this.schedule,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FlashcardRow(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('front: $front, ')
          ..write('back: $back, ')
          ..write('due: $due, ')
          ..write('schedule: $schedule, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    notebookId,
    front,
    back,
    due,
    schedule,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FlashcardRow &&
          other.id == this.id &&
          other.notebookId == this.notebookId &&
          other.front == this.front &&
          other.back == this.back &&
          other.due == this.due &&
          other.schedule == this.schedule &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class FlashcardsCompanion extends UpdateCompanion<FlashcardRow> {
  final Value<String> id;
  final Value<String> notebookId;
  final Value<String> front;
  final Value<String> back;
  final Value<DateTime> due;
  final Value<String?> schedule;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const FlashcardsCompanion({
    this.id = const Value.absent(),
    this.notebookId = const Value.absent(),
    this.front = const Value.absent(),
    this.back = const Value.absent(),
    this.due = const Value.absent(),
    this.schedule = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FlashcardsCompanion.insert({
    required String id,
    required String notebookId,
    required String front,
    required String back,
    required DateTime due,
    this.schedule = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       notebookId = Value(notebookId),
       front = Value(front),
       back = Value(back),
       due = Value(due),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<FlashcardRow> custom({
    Expression<String>? id,
    Expression<String>? notebookId,
    Expression<String>? front,
    Expression<String>? back,
    Expression<DateTime>? due,
    Expression<String>? schedule,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (notebookId != null) 'notebook_id': notebookId,
      if (front != null) 'front': front,
      if (back != null) 'back': back,
      if (due != null) 'due': due,
      if (schedule != null) 'schedule': schedule,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FlashcardsCompanion copyWith({
    Value<String>? id,
    Value<String>? notebookId,
    Value<String>? front,
    Value<String>? back,
    Value<DateTime>? due,
    Value<String?>? schedule,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return FlashcardsCompanion(
      id: id ?? this.id,
      notebookId: notebookId ?? this.notebookId,
      front: front ?? this.front,
      back: back ?? this.back,
      due: due ?? this.due,
      schedule: schedule ?? this.schedule,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (front.present) {
      map['front'] = Variable<String>(front.value);
    }
    if (back.present) {
      map['back'] = Variable<String>(back.value);
    }
    if (due.present) {
      map['due'] = Variable<DateTime>(due.value);
    }
    if (schedule.present) {
      map['schedule'] = Variable<String>(schedule.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FlashcardsCompanion(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('front: $front, ')
          ..write('back: $back, ')
          ..write('due: $due, ')
          ..write('schedule: $schedule, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QuizzesTable extends Quizzes with TableInfo<$QuizzesTable, QuizRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuizzesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES notebooks (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _questionsMeta = const VerificationMeta(
    'questions',
  );
  @override
  late final GeneratedColumn<String> questions = GeneratedColumn<String>(
    'questions',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastScoreMeta = const VerificationMeta(
    'lastScore',
  );
  @override
  late final GeneratedColumn<int> lastScore = GeneratedColumn<int>(
    'last_score',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    notebookId,
    questions,
    lastScore,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'quizzes';
  @override
  VerificationContext validateIntegrity(
    Insertable<QuizRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_notebookIdMeta);
    }
    if (data.containsKey('questions')) {
      context.handle(
        _questionsMeta,
        questions.isAcceptableOrUnknown(data['questions']!, _questionsMeta),
      );
    } else if (isInserting) {
      context.missing(_questionsMeta);
    }
    if (data.containsKey('last_score')) {
      context.handle(
        _lastScoreMeta,
        lastScore.isAcceptableOrUnknown(data['last_score']!, _lastScoreMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {notebookId};
  @override
  QuizRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuizRow(
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      )!,
      questions: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}questions'],
      )!,
      lastScore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_score'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $QuizzesTable createAlias(String alias) {
    return $QuizzesTable(attachedDatabase, alias);
  }
}

class QuizRow extends DataClass implements Insertable<QuizRow> {
  final String notebookId;

  /// Its questions as JSON; see Quiz.
  final String questions;

  /// How many were answered right the last time it was taken; null if it
  /// hasn't been.
  final int? lastScore;
  final DateTime createdAt;
  const QuizRow({
    required this.notebookId,
    required this.questions,
    this.lastScore,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['notebook_id'] = Variable<String>(notebookId);
    map['questions'] = Variable<String>(questions);
    if (!nullToAbsent || lastScore != null) {
      map['last_score'] = Variable<int>(lastScore);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  QuizzesCompanion toCompanion(bool nullToAbsent) {
    return QuizzesCompanion(
      notebookId: Value(notebookId),
      questions: Value(questions),
      lastScore: lastScore == null && nullToAbsent
          ? const Value.absent()
          : Value(lastScore),
      createdAt: Value(createdAt),
    );
  }

  factory QuizRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuizRow(
      notebookId: serializer.fromJson<String>(json['notebookId']),
      questions: serializer.fromJson<String>(json['questions']),
      lastScore: serializer.fromJson<int?>(json['lastScore']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'notebookId': serializer.toJson<String>(notebookId),
      'questions': serializer.toJson<String>(questions),
      'lastScore': serializer.toJson<int?>(lastScore),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  QuizRow copyWith({
    String? notebookId,
    String? questions,
    Value<int?> lastScore = const Value.absent(),
    DateTime? createdAt,
  }) => QuizRow(
    notebookId: notebookId ?? this.notebookId,
    questions: questions ?? this.questions,
    lastScore: lastScore.present ? lastScore.value : this.lastScore,
    createdAt: createdAt ?? this.createdAt,
  );
  QuizRow copyWithCompanion(QuizzesCompanion data) {
    return QuizRow(
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      questions: data.questions.present ? data.questions.value : this.questions,
      lastScore: data.lastScore.present ? data.lastScore.value : this.lastScore,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuizRow(')
          ..write('notebookId: $notebookId, ')
          ..write('questions: $questions, ')
          ..write('lastScore: $lastScore, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(notebookId, questions, lastScore, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuizRow &&
          other.notebookId == this.notebookId &&
          other.questions == this.questions &&
          other.lastScore == this.lastScore &&
          other.createdAt == this.createdAt);
}

class QuizzesCompanion extends UpdateCompanion<QuizRow> {
  final Value<String> notebookId;
  final Value<String> questions;
  final Value<int?> lastScore;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const QuizzesCompanion({
    this.notebookId = const Value.absent(),
    this.questions = const Value.absent(),
    this.lastScore = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QuizzesCompanion.insert({
    required String notebookId,
    required String questions,
    this.lastScore = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : notebookId = Value(notebookId),
       questions = Value(questions),
       createdAt = Value(createdAt);
  static Insertable<QuizRow> custom({
    Expression<String>? notebookId,
    Expression<String>? questions,
    Expression<int>? lastScore,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (notebookId != null) 'notebook_id': notebookId,
      if (questions != null) 'questions': questions,
      if (lastScore != null) 'last_score': lastScore,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QuizzesCompanion copyWith({
    Value<String>? notebookId,
    Value<String>? questions,
    Value<int?>? lastScore,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return QuizzesCompanion(
      notebookId: notebookId ?? this.notebookId,
      questions: questions ?? this.questions,
      lastScore: lastScore ?? this.lastScore,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (questions.present) {
      map['questions'] = Variable<String>(questions.value);
    }
    if (lastScore.present) {
      map['last_score'] = Variable<int>(lastScore.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuizzesCompanion(')
          ..write('notebookId: $notebookId, ')
          ..write('questions: $questions, ')
          ..write('lastScore: $lastScore, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NotebookVersionsTable extends NotebookVersions
    with TableInfo<$NotebookVersionsTable, NotebookVersionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotebookVersionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageCountMeta = const VerificationMeta(
    'pageCount',
  );
  @override
  late final GeneratedColumn<int> pageCount = GeneratedColumn<int>(
    'page_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notebookUpdatedAtMeta = const VerificationMeta(
    'notebookUpdatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> notebookUpdatedAt =
      GeneratedColumn<DateTime>(
        'notebook_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<Uint8List> data = GeneratedColumn<Uint8List>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pagesMeta = const VerificationMeta('pages');
  @override
  late final GeneratedColumn<String> pages = GeneratedColumn<String>(
    'pages',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _filesMeta = const VerificationMeta('files');
  @override
  late final GeneratedColumn<String> files = GeneratedColumn<String>(
    'files',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    notebookId,
    title,
    pageCount,
    notebookUpdatedAt,
    data,
    pages,
    files,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notebook_versions';
  @override
  VerificationContext validateIntegrity(
    Insertable<NotebookVersionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_notebookIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('page_count')) {
      context.handle(
        _pageCountMeta,
        pageCount.isAcceptableOrUnknown(data['page_count']!, _pageCountMeta),
      );
    } else if (isInserting) {
      context.missing(_pageCountMeta);
    }
    if (data.containsKey('notebook_updated_at')) {
      context.handle(
        _notebookUpdatedAtMeta,
        notebookUpdatedAt.isAcceptableOrUnknown(
          data['notebook_updated_at']!,
          _notebookUpdatedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_notebookUpdatedAtMeta);
    }
    if (data.containsKey('data')) {
      context.handle(
        _dataMeta,
        this.data.isAcceptableOrUnknown(data['data']!, _dataMeta),
      );
    } else if (isInserting) {
      context.missing(_dataMeta);
    }
    if (data.containsKey('pages')) {
      context.handle(
        _pagesMeta,
        pages.isAcceptableOrUnknown(data['pages']!, _pagesMeta),
      );
    }
    if (data.containsKey('files')) {
      context.handle(
        _filesMeta,
        files.isAcceptableOrUnknown(data['files']!, _filesMeta),
      );
    } else if (isInserting) {
      context.missing(_filesMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NotebookVersionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NotebookVersionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      pageCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page_count'],
      )!,
      notebookUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}notebook_updated_at'],
      )!,
      data: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}data'],
      )!,
      pages: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pages'],
      ),
      files: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}files'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $NotebookVersionsTable createAlias(String alias) {
    return $NotebookVersionsTable(attachedDatabase, alias);
  }
}

class NotebookVersionRow extends DataClass
    implements Insertable<NotebookVersionRow> {
  final String id;
  final String notebookId;
  final String title;
  final int pageCount;

  /// When the notebook was last changed before this copy was made.
  final DateTime notebookUpdatedAt;

  /// The notebook as notebook files hold it (see NotebookData), gzipped,
  /// without its pages if [pages] says where they are.
  final Uint8List data;

  /// The IDs of its pages' copies in [VersionPages], in order, as a JSON
  /// list; null for a version from before those, with its pages in [data].
  final String? pages;

  /// The IDs of the PDFs, images and recordings it shows, as a JSON list,
  /// so they're kept while it is.
  final String files;
  final DateTime createdAt;
  const NotebookVersionRow({
    required this.id,
    required this.notebookId,
    required this.title,
    required this.pageCount,
    required this.notebookUpdatedAt,
    required this.data,
    this.pages,
    required this.files,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['notebook_id'] = Variable<String>(notebookId);
    map['title'] = Variable<String>(title);
    map['page_count'] = Variable<int>(pageCount);
    map['notebook_updated_at'] = Variable<DateTime>(notebookUpdatedAt);
    map['data'] = Variable<Uint8List>(data);
    if (!nullToAbsent || pages != null) {
      map['pages'] = Variable<String>(pages);
    }
    map['files'] = Variable<String>(files);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  NotebookVersionsCompanion toCompanion(bool nullToAbsent) {
    return NotebookVersionsCompanion(
      id: Value(id),
      notebookId: Value(notebookId),
      title: Value(title),
      pageCount: Value(pageCount),
      notebookUpdatedAt: Value(notebookUpdatedAt),
      data: Value(data),
      pages: pages == null && nullToAbsent
          ? const Value.absent()
          : Value(pages),
      files: Value(files),
      createdAt: Value(createdAt),
    );
  }

  factory NotebookVersionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NotebookVersionRow(
      id: serializer.fromJson<String>(json['id']),
      notebookId: serializer.fromJson<String>(json['notebookId']),
      title: serializer.fromJson<String>(json['title']),
      pageCount: serializer.fromJson<int>(json['pageCount']),
      notebookUpdatedAt: serializer.fromJson<DateTime>(
        json['notebookUpdatedAt'],
      ),
      data: serializer.fromJson<Uint8List>(json['data']),
      pages: serializer.fromJson<String?>(json['pages']),
      files: serializer.fromJson<String>(json['files']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'notebookId': serializer.toJson<String>(notebookId),
      'title': serializer.toJson<String>(title),
      'pageCount': serializer.toJson<int>(pageCount),
      'notebookUpdatedAt': serializer.toJson<DateTime>(notebookUpdatedAt),
      'data': serializer.toJson<Uint8List>(data),
      'pages': serializer.toJson<String?>(pages),
      'files': serializer.toJson<String>(files),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  NotebookVersionRow copyWith({
    String? id,
    String? notebookId,
    String? title,
    int? pageCount,
    DateTime? notebookUpdatedAt,
    Uint8List? data,
    Value<String?> pages = const Value.absent(),
    String? files,
    DateTime? createdAt,
  }) => NotebookVersionRow(
    id: id ?? this.id,
    notebookId: notebookId ?? this.notebookId,
    title: title ?? this.title,
    pageCount: pageCount ?? this.pageCount,
    notebookUpdatedAt: notebookUpdatedAt ?? this.notebookUpdatedAt,
    data: data ?? this.data,
    pages: pages.present ? pages.value : this.pages,
    files: files ?? this.files,
    createdAt: createdAt ?? this.createdAt,
  );
  NotebookVersionRow copyWithCompanion(NotebookVersionsCompanion data) {
    return NotebookVersionRow(
      id: data.id.present ? data.id.value : this.id,
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      title: data.title.present ? data.title.value : this.title,
      pageCount: data.pageCount.present ? data.pageCount.value : this.pageCount,
      notebookUpdatedAt: data.notebookUpdatedAt.present
          ? data.notebookUpdatedAt.value
          : this.notebookUpdatedAt,
      data: data.data.present ? data.data.value : this.data,
      pages: data.pages.present ? data.pages.value : this.pages,
      files: data.files.present ? data.files.value : this.files,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NotebookVersionRow(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('title: $title, ')
          ..write('pageCount: $pageCount, ')
          ..write('notebookUpdatedAt: $notebookUpdatedAt, ')
          ..write('data: $data, ')
          ..write('pages: $pages, ')
          ..write('files: $files, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    notebookId,
    title,
    pageCount,
    notebookUpdatedAt,
    $driftBlobEquality.hash(data),
    pages,
    files,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NotebookVersionRow &&
          other.id == this.id &&
          other.notebookId == this.notebookId &&
          other.title == this.title &&
          other.pageCount == this.pageCount &&
          other.notebookUpdatedAt == this.notebookUpdatedAt &&
          $driftBlobEquality.equals(other.data, this.data) &&
          other.pages == this.pages &&
          other.files == this.files &&
          other.createdAt == this.createdAt);
}

class NotebookVersionsCompanion extends UpdateCompanion<NotebookVersionRow> {
  final Value<String> id;
  final Value<String> notebookId;
  final Value<String> title;
  final Value<int> pageCount;
  final Value<DateTime> notebookUpdatedAt;
  final Value<Uint8List> data;
  final Value<String?> pages;
  final Value<String> files;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const NotebookVersionsCompanion({
    this.id = const Value.absent(),
    this.notebookId = const Value.absent(),
    this.title = const Value.absent(),
    this.pageCount = const Value.absent(),
    this.notebookUpdatedAt = const Value.absent(),
    this.data = const Value.absent(),
    this.pages = const Value.absent(),
    this.files = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NotebookVersionsCompanion.insert({
    required String id,
    required String notebookId,
    required String title,
    required int pageCount,
    required DateTime notebookUpdatedAt,
    required Uint8List data,
    this.pages = const Value.absent(),
    required String files,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       notebookId = Value(notebookId),
       title = Value(title),
       pageCount = Value(pageCount),
       notebookUpdatedAt = Value(notebookUpdatedAt),
       data = Value(data),
       files = Value(files),
       createdAt = Value(createdAt);
  static Insertable<NotebookVersionRow> custom({
    Expression<String>? id,
    Expression<String>? notebookId,
    Expression<String>? title,
    Expression<int>? pageCount,
    Expression<DateTime>? notebookUpdatedAt,
    Expression<Uint8List>? data,
    Expression<String>? pages,
    Expression<String>? files,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (notebookId != null) 'notebook_id': notebookId,
      if (title != null) 'title': title,
      if (pageCount != null) 'page_count': pageCount,
      if (notebookUpdatedAt != null) 'notebook_updated_at': notebookUpdatedAt,
      if (data != null) 'data': data,
      if (pages != null) 'pages': pages,
      if (files != null) 'files': files,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NotebookVersionsCompanion copyWith({
    Value<String>? id,
    Value<String>? notebookId,
    Value<String>? title,
    Value<int>? pageCount,
    Value<DateTime>? notebookUpdatedAt,
    Value<Uint8List>? data,
    Value<String?>? pages,
    Value<String>? files,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return NotebookVersionsCompanion(
      id: id ?? this.id,
      notebookId: notebookId ?? this.notebookId,
      title: title ?? this.title,
      pageCount: pageCount ?? this.pageCount,
      notebookUpdatedAt: notebookUpdatedAt ?? this.notebookUpdatedAt,
      data: data ?? this.data,
      pages: pages ?? this.pages,
      files: files ?? this.files,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (pageCount.present) {
      map['page_count'] = Variable<int>(pageCount.value);
    }
    if (notebookUpdatedAt.present) {
      map['notebook_updated_at'] = Variable<DateTime>(notebookUpdatedAt.value);
    }
    if (data.present) {
      map['data'] = Variable<Uint8List>(data.value);
    }
    if (pages.present) {
      map['pages'] = Variable<String>(pages.value);
    }
    if (files.present) {
      map['files'] = Variable<String>(files.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotebookVersionsCompanion(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('title: $title, ')
          ..write('pageCount: $pageCount, ')
          ..write('notebookUpdatedAt: $notebookUpdatedAt, ')
          ..write('data: $data, ')
          ..write('pages: $pages, ')
          ..write('files: $files, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $VersionPagesTable extends VersionPages
    with TableInfo<$VersionPagesTable, VersionPageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VersionPagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageIdMeta = const VerificationMeta('pageId');
  @override
  late final GeneratedColumn<String> pageId = GeneratedColumn<String>(
    'page_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageUpdatedAtMeta = const VerificationMeta(
    'pageUpdatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> pageUpdatedAt =
      GeneratedColumn<DateTime>(
        'page_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<Uint8List> data = GeneratedColumn<Uint8List>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    notebookId,
    pageId,
    pageUpdatedAt,
    data,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'version_pages';
  @override
  VerificationContext validateIntegrity(
    Insertable<VersionPageRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_notebookIdMeta);
    }
    if (data.containsKey('page_id')) {
      context.handle(
        _pageIdMeta,
        pageId.isAcceptableOrUnknown(data['page_id']!, _pageIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pageIdMeta);
    }
    if (data.containsKey('page_updated_at')) {
      context.handle(
        _pageUpdatedAtMeta,
        pageUpdatedAt.isAcceptableOrUnknown(
          data['page_updated_at']!,
          _pageUpdatedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_pageUpdatedAtMeta);
    }
    if (data.containsKey('data')) {
      context.handle(
        _dataMeta,
        this.data.isAcceptableOrUnknown(data['data']!, _dataMeta),
      );
    } else if (isInserting) {
      context.missing(_dataMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  VersionPageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VersionPageRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      )!,
      pageId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}page_id'],
      )!,
      pageUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}page_updated_at'],
      )!,
      data: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}data'],
      )!,
    );
  }

  @override
  $VersionPagesTable createAlias(String alias) {
    return $VersionPagesTable(attachedDatabase, alias);
  }
}

class VersionPageRow extends DataClass implements Insertable<VersionPageRow> {
  final int id;
  final String notebookId;
  final String pageId;

  /// When the page was last changed before this copy was made: it has
  /// changed since if this is no longer the same.
  final DateTime pageUpdatedAt;

  /// The page as notebook files hold it (see NotebookData), gzipped.
  final Uint8List data;
  const VersionPageRow({
    required this.id,
    required this.notebookId,
    required this.pageId,
    required this.pageUpdatedAt,
    required this.data,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['notebook_id'] = Variable<String>(notebookId);
    map['page_id'] = Variable<String>(pageId);
    map['page_updated_at'] = Variable<DateTime>(pageUpdatedAt);
    map['data'] = Variable<Uint8List>(data);
    return map;
  }

  VersionPagesCompanion toCompanion(bool nullToAbsent) {
    return VersionPagesCompanion(
      id: Value(id),
      notebookId: Value(notebookId),
      pageId: Value(pageId),
      pageUpdatedAt: Value(pageUpdatedAt),
      data: Value(data),
    );
  }

  factory VersionPageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VersionPageRow(
      id: serializer.fromJson<int>(json['id']),
      notebookId: serializer.fromJson<String>(json['notebookId']),
      pageId: serializer.fromJson<String>(json['pageId']),
      pageUpdatedAt: serializer.fromJson<DateTime>(json['pageUpdatedAt']),
      data: serializer.fromJson<Uint8List>(json['data']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'notebookId': serializer.toJson<String>(notebookId),
      'pageId': serializer.toJson<String>(pageId),
      'pageUpdatedAt': serializer.toJson<DateTime>(pageUpdatedAt),
      'data': serializer.toJson<Uint8List>(data),
    };
  }

  VersionPageRow copyWith({
    int? id,
    String? notebookId,
    String? pageId,
    DateTime? pageUpdatedAt,
    Uint8List? data,
  }) => VersionPageRow(
    id: id ?? this.id,
    notebookId: notebookId ?? this.notebookId,
    pageId: pageId ?? this.pageId,
    pageUpdatedAt: pageUpdatedAt ?? this.pageUpdatedAt,
    data: data ?? this.data,
  );
  VersionPageRow copyWithCompanion(VersionPagesCompanion data) {
    return VersionPageRow(
      id: data.id.present ? data.id.value : this.id,
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      pageId: data.pageId.present ? data.pageId.value : this.pageId,
      pageUpdatedAt: data.pageUpdatedAt.present
          ? data.pageUpdatedAt.value
          : this.pageUpdatedAt,
      data: data.data.present ? data.data.value : this.data,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VersionPageRow(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('pageId: $pageId, ')
          ..write('pageUpdatedAt: $pageUpdatedAt, ')
          ..write('data: $data')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    notebookId,
    pageId,
    pageUpdatedAt,
    $driftBlobEquality.hash(data),
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VersionPageRow &&
          other.id == this.id &&
          other.notebookId == this.notebookId &&
          other.pageId == this.pageId &&
          other.pageUpdatedAt == this.pageUpdatedAt &&
          $driftBlobEquality.equals(other.data, this.data));
}

class VersionPagesCompanion extends UpdateCompanion<VersionPageRow> {
  final Value<int> id;
  final Value<String> notebookId;
  final Value<String> pageId;
  final Value<DateTime> pageUpdatedAt;
  final Value<Uint8List> data;
  const VersionPagesCompanion({
    this.id = const Value.absent(),
    this.notebookId = const Value.absent(),
    this.pageId = const Value.absent(),
    this.pageUpdatedAt = const Value.absent(),
    this.data = const Value.absent(),
  });
  VersionPagesCompanion.insert({
    this.id = const Value.absent(),
    required String notebookId,
    required String pageId,
    required DateTime pageUpdatedAt,
    required Uint8List data,
  }) : notebookId = Value(notebookId),
       pageId = Value(pageId),
       pageUpdatedAt = Value(pageUpdatedAt),
       data = Value(data);
  static Insertable<VersionPageRow> custom({
    Expression<int>? id,
    Expression<String>? notebookId,
    Expression<String>? pageId,
    Expression<DateTime>? pageUpdatedAt,
    Expression<Uint8List>? data,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (notebookId != null) 'notebook_id': notebookId,
      if (pageId != null) 'page_id': pageId,
      if (pageUpdatedAt != null) 'page_updated_at': pageUpdatedAt,
      if (data != null) 'data': data,
    });
  }

  VersionPagesCompanion copyWith({
    Value<int>? id,
    Value<String>? notebookId,
    Value<String>? pageId,
    Value<DateTime>? pageUpdatedAt,
    Value<Uint8List>? data,
  }) {
    return VersionPagesCompanion(
      id: id ?? this.id,
      notebookId: notebookId ?? this.notebookId,
      pageId: pageId ?? this.pageId,
      pageUpdatedAt: pageUpdatedAt ?? this.pageUpdatedAt,
      data: data ?? this.data,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (pageId.present) {
      map['page_id'] = Variable<String>(pageId.value);
    }
    if (pageUpdatedAt.present) {
      map['page_updated_at'] = Variable<DateTime>(pageUpdatedAt.value);
    }
    if (data.present) {
      map['data'] = Variable<Uint8List>(data.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VersionPagesCompanion(')
          ..write('id: $id, ')
          ..write('notebookId: $notebookId, ')
          ..write('pageId: $pageId, ')
          ..write('pageUpdatedAt: $pageUpdatedAt, ')
          ..write('data: $data')
          ..write(')'))
        .toString();
  }
}

class $UndoHistoriesTable extends UndoHistories
    with TableInfo<$UndoHistoriesTable, UndoHistoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UndoHistoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES notebooks (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<Uint8List> data = GeneratedColumn<Uint8List>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filesMeta = const VerificationMeta('files');
  @override
  late final GeneratedColumn<String> files = GeneratedColumn<String>(
    'files',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [notebookId, data, files, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'undo_histories';
  @override
  VerificationContext validateIntegrity(
    Insertable<UndoHistoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_notebookIdMeta);
    }
    if (data.containsKey('data')) {
      context.handle(
        _dataMeta,
        this.data.isAcceptableOrUnknown(data['data']!, _dataMeta),
      );
    } else if (isInserting) {
      context.missing(_dataMeta);
    }
    if (data.containsKey('files')) {
      context.handle(
        _filesMeta,
        files.isAcceptableOrUnknown(data['files']!, _filesMeta),
      );
    } else if (isInserting) {
      context.missing(_filesMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {notebookId};
  @override
  UndoHistoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UndoHistoryRow(
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      )!,
      data: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}data'],
      )!,
      files: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}files'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $UndoHistoriesTable createAlias(String alias) {
    return $UndoHistoriesTable(attachedDatabase, alias);
  }
}

class UndoHistoryRow extends DataClass implements Insertable<UndoHistoryRow> {
  final String notebookId;

  /// The changes as JSON, gzipped (see UndoRepository).
  final Uint8List data;

  /// The IDs of the images the changes can bring back, as a JSON list, so
  /// their files are kept.
  final String files;
  final DateTime updatedAt;
  const UndoHistoryRow({
    required this.notebookId,
    required this.data,
    required this.files,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['notebook_id'] = Variable<String>(notebookId);
    map['data'] = Variable<Uint8List>(data);
    map['files'] = Variable<String>(files);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  UndoHistoriesCompanion toCompanion(bool nullToAbsent) {
    return UndoHistoriesCompanion(
      notebookId: Value(notebookId),
      data: Value(data),
      files: Value(files),
      updatedAt: Value(updatedAt),
    );
  }

  factory UndoHistoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UndoHistoryRow(
      notebookId: serializer.fromJson<String>(json['notebookId']),
      data: serializer.fromJson<Uint8List>(json['data']),
      files: serializer.fromJson<String>(json['files']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'notebookId': serializer.toJson<String>(notebookId),
      'data': serializer.toJson<Uint8List>(data),
      'files': serializer.toJson<String>(files),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  UndoHistoryRow copyWith({
    String? notebookId,
    Uint8List? data,
    String? files,
    DateTime? updatedAt,
  }) => UndoHistoryRow(
    notebookId: notebookId ?? this.notebookId,
    data: data ?? this.data,
    files: files ?? this.files,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  UndoHistoryRow copyWithCompanion(UndoHistoriesCompanion data) {
    return UndoHistoryRow(
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      data: data.data.present ? data.data.value : this.data,
      files: data.files.present ? data.files.value : this.files,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UndoHistoryRow(')
          ..write('notebookId: $notebookId, ')
          ..write('data: $data, ')
          ..write('files: $files, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(notebookId, $driftBlobEquality.hash(data), files, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UndoHistoryRow &&
          other.notebookId == this.notebookId &&
          $driftBlobEquality.equals(other.data, this.data) &&
          other.files == this.files &&
          other.updatedAt == this.updatedAt);
}

class UndoHistoriesCompanion extends UpdateCompanion<UndoHistoryRow> {
  final Value<String> notebookId;
  final Value<Uint8List> data;
  final Value<String> files;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const UndoHistoriesCompanion({
    this.notebookId = const Value.absent(),
    this.data = const Value.absent(),
    this.files = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UndoHistoriesCompanion.insert({
    required String notebookId,
    required Uint8List data,
    required String files,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : notebookId = Value(notebookId),
       data = Value(data),
       files = Value(files),
       updatedAt = Value(updatedAt);
  static Insertable<UndoHistoryRow> custom({
    Expression<String>? notebookId,
    Expression<Uint8List>? data,
    Expression<String>? files,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (notebookId != null) 'notebook_id': notebookId,
      if (data != null) 'data': data,
      if (files != null) 'files': files,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UndoHistoriesCompanion copyWith({
    Value<String>? notebookId,
    Value<Uint8List>? data,
    Value<String>? files,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return UndoHistoriesCompanion(
      notebookId: notebookId ?? this.notebookId,
      data: data ?? this.data,
      files: files ?? this.files,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (data.present) {
      map['data'] = Variable<Uint8List>(data.value);
    }
    if (files.present) {
      map['files'] = Variable<String>(files.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UndoHistoriesCompanion(')
          ..write('notebookId: $notebookId, ')
          ..write('data: $data, ')
          ..write('files: $files, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BinnedNotebooksTable extends BinnedNotebooks
    with TableInfo<$BinnedNotebooksTable, BinnedNotebookRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BinnedNotebooksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES notebooks (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [notebookId, deletedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'binned_notebooks';
  @override
  VerificationContext validateIntegrity(
    Insertable<BinnedNotebookRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_notebookIdMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_deletedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {notebookId};
  @override
  BinnedNotebookRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BinnedNotebookRow(
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      )!,
    );
  }

  @override
  $BinnedNotebooksTable createAlias(String alias) {
    return $BinnedNotebooksTable(attachedDatabase, alias);
  }
}

class BinnedNotebookRow extends DataClass
    implements Insertable<BinnedNotebookRow> {
  final String notebookId;
  final DateTime deletedAt;
  const BinnedNotebookRow({required this.notebookId, required this.deletedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['notebook_id'] = Variable<String>(notebookId);
    map['deleted_at'] = Variable<DateTime>(deletedAt);
    return map;
  }

  BinnedNotebooksCompanion toCompanion(bool nullToAbsent) {
    return BinnedNotebooksCompanion(
      notebookId: Value(notebookId),
      deletedAt: Value(deletedAt),
    );
  }

  factory BinnedNotebookRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BinnedNotebookRow(
      notebookId: serializer.fromJson<String>(json['notebookId']),
      deletedAt: serializer.fromJson<DateTime>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'notebookId': serializer.toJson<String>(notebookId),
      'deletedAt': serializer.toJson<DateTime>(deletedAt),
    };
  }

  BinnedNotebookRow copyWith({String? notebookId, DateTime? deletedAt}) =>
      BinnedNotebookRow(
        notebookId: notebookId ?? this.notebookId,
        deletedAt: deletedAt ?? this.deletedAt,
      );
  BinnedNotebookRow copyWithCompanion(BinnedNotebooksCompanion data) {
    return BinnedNotebookRow(
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BinnedNotebookRow(')
          ..write('notebookId: $notebookId, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(notebookId, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BinnedNotebookRow &&
          other.notebookId == this.notebookId &&
          other.deletedAt == this.deletedAt);
}

class BinnedNotebooksCompanion extends UpdateCompanion<BinnedNotebookRow> {
  final Value<String> notebookId;
  final Value<DateTime> deletedAt;
  final Value<int> rowid;
  const BinnedNotebooksCompanion({
    this.notebookId = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BinnedNotebooksCompanion.insert({
    required String notebookId,
    required DateTime deletedAt,
    this.rowid = const Value.absent(),
  }) : notebookId = Value(notebookId),
       deletedAt = Value(deletedAt);
  static Insertable<BinnedNotebookRow> custom({
    Expression<String>? notebookId,
    Expression<DateTime>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (notebookId != null) 'notebook_id': notebookId,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BinnedNotebooksCompanion copyWith({
    Value<String>? notebookId,
    Value<DateTime>? deletedAt,
    Value<int>? rowid,
  }) {
    return BinnedNotebooksCompanion(
      notebookId: notebookId ?? this.notebookId,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BinnedNotebooksCompanion(')
          ..write('notebookId: $notebookId, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlanItemsTable extends PlanItems
    with TableInfo<$PlanItemsTable, PlanItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlanItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startsAtMeta = const VerificationMeta(
    'startsAt',
  );
  @override
  late final GeneratedColumn<DateTime> startsAt = GeneratedColumn<DateTime>(
    'starts_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endsAtMeta = const VerificationMeta('endsAt');
  @override
  late final GeneratedColumn<DateTime> endsAt = GeneratedColumn<DateTime>(
    'ends_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _allDayMeta = const VerificationMeta('allDay');
  @override
  late final GeneratedColumn<bool> allDay = GeneratedColumn<bool>(
    'all_day',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("all_day" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _repeatsWeeklyMeta = const VerificationMeta(
    'repeatsWeekly',
  );
  @override
  late final GeneratedColumn<bool> repeatsWeekly = GeneratedColumn<bool>(
    'repeats_weekly',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("repeats_weekly" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _repeatRuleMeta = const VerificationMeta(
    'repeatRule',
  );
  @override
  late final GeneratedColumn<String> repeatRule = GeneratedColumn<String>(
    'repeat_rule',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES notebooks (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _doneMeta = const VerificationMeta('done');
  @override
  late final GeneratedColumn<bool> done = GeneratedColumn<bool>(
    'done',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("done" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _remindBeforeMeta = const VerificationMeta(
    'remindBefore',
  );
  @override
  late final GeneratedColumn<int> remindBefore = GeneratedColumn<int>(
    'remind_before',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _alarmMeta = const VerificationMeta('alarm');
  @override
  late final GeneratedColumn<bool> alarm = GeneratedColumn<bool>(
    'alarm',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("alarm" IN (0, 1))',
    ),
  );
  static const VerificationMeta _subjectIdMeta = const VerificationMeta(
    'subjectId',
  );
  @override
  late final GeneratedColumn<String> subjectId = GeneratedColumn<String>(
    'subject_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    kind,
    startsAt,
    endsAt,
    allDay,
    repeatsWeekly,
    repeatRule,
    notebookId,
    done,
    note,
    remindBefore,
    alarm,
    subjectId,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plan_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlanItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('starts_at')) {
      context.handle(
        _startsAtMeta,
        startsAt.isAcceptableOrUnknown(data['starts_at']!, _startsAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startsAtMeta);
    }
    if (data.containsKey('ends_at')) {
      context.handle(
        _endsAtMeta,
        endsAt.isAcceptableOrUnknown(data['ends_at']!, _endsAtMeta),
      );
    }
    if (data.containsKey('all_day')) {
      context.handle(
        _allDayMeta,
        allDay.isAcceptableOrUnknown(data['all_day']!, _allDayMeta),
      );
    }
    if (data.containsKey('repeats_weekly')) {
      context.handle(
        _repeatsWeeklyMeta,
        repeatsWeekly.isAcceptableOrUnknown(
          data['repeats_weekly']!,
          _repeatsWeeklyMeta,
        ),
      );
    }
    if (data.containsKey('repeat_rule')) {
      context.handle(
        _repeatRuleMeta,
        repeatRule.isAcceptableOrUnknown(data['repeat_rule']!, _repeatRuleMeta),
      );
    }
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    }
    if (data.containsKey('done')) {
      context.handle(
        _doneMeta,
        done.isAcceptableOrUnknown(data['done']!, _doneMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('remind_before')) {
      context.handle(
        _remindBeforeMeta,
        remindBefore.isAcceptableOrUnknown(
          data['remind_before']!,
          _remindBeforeMeta,
        ),
      );
    }
    if (data.containsKey('alarm')) {
      context.handle(
        _alarmMeta,
        alarm.isAcceptableOrUnknown(data['alarm']!, _alarmMeta),
      );
    }
    if (data.containsKey('subject_id')) {
      context.handle(
        _subjectIdMeta,
        subjectId.isAcceptableOrUnknown(data['subject_id']!, _subjectIdMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlanItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlanItemRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      startsAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}starts_at'],
      )!,
      endsAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ends_at'],
      ),
      allDay: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}all_day'],
      )!,
      repeatsWeekly: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}repeats_weekly'],
      )!,
      repeatRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repeat_rule'],
      ),
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      ),
      done: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}done'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      remindBefore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}remind_before'],
      ),
      alarm: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}alarm'],
      ),
      subjectId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subject_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PlanItemsTable createAlias(String alias) {
    return $PlanItemsTable(attachedDatabase, alias);
  }
}

class PlanItemRow extends DataClass implements Insertable<PlanItemRow> {
  final String id;
  final String title;

  /// A `PlanKind.id`: the built-in kinds' names, or a kind the user made.
  final String kind;
  final DateTime startsAt;
  final DateTime? endsAt;
  final bool allDay;

  /// Whether it repeats at all. Kept for copies of the app from before
  /// [repeatRule], which read it as every week.
  final bool repeatsWeekly;

  /// When it repeats, as `Repeat.toJson` JSON; null for every week when
  /// [repeatsWeekly] is set, as before there were other choices.
  final String? repeatRule;

  /// Left empty when the notebook is deleted.
  final String? notebookId;
  final bool done;
  final String note;

  /// Minutes before the start to remind; null for none.
  final int? remindBefore;

  /// Whether the reminder is an alarm; null for no, as in entries and
  /// backups from before there were alarms.
  final bool? alarm;

  /// The `Subject.id` it's for, if any.
  final String? subjectId;
  final DateTime createdAt;
  final DateTime updatedAt;
  const PlanItemRow({
    required this.id,
    required this.title,
    required this.kind,
    required this.startsAt,
    this.endsAt,
    required this.allDay,
    required this.repeatsWeekly,
    this.repeatRule,
    this.notebookId,
    required this.done,
    required this.note,
    this.remindBefore,
    this.alarm,
    this.subjectId,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['kind'] = Variable<String>(kind);
    map['starts_at'] = Variable<DateTime>(startsAt);
    if (!nullToAbsent || endsAt != null) {
      map['ends_at'] = Variable<DateTime>(endsAt);
    }
    map['all_day'] = Variable<bool>(allDay);
    map['repeats_weekly'] = Variable<bool>(repeatsWeekly);
    if (!nullToAbsent || repeatRule != null) {
      map['repeat_rule'] = Variable<String>(repeatRule);
    }
    if (!nullToAbsent || notebookId != null) {
      map['notebook_id'] = Variable<String>(notebookId);
    }
    map['done'] = Variable<bool>(done);
    map['note'] = Variable<String>(note);
    if (!nullToAbsent || remindBefore != null) {
      map['remind_before'] = Variable<int>(remindBefore);
    }
    if (!nullToAbsent || alarm != null) {
      map['alarm'] = Variable<bool>(alarm);
    }
    if (!nullToAbsent || subjectId != null) {
      map['subject_id'] = Variable<String>(subjectId);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PlanItemsCompanion toCompanion(bool nullToAbsent) {
    return PlanItemsCompanion(
      id: Value(id),
      title: Value(title),
      kind: Value(kind),
      startsAt: Value(startsAt),
      endsAt: endsAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endsAt),
      allDay: Value(allDay),
      repeatsWeekly: Value(repeatsWeekly),
      repeatRule: repeatRule == null && nullToAbsent
          ? const Value.absent()
          : Value(repeatRule),
      notebookId: notebookId == null && nullToAbsent
          ? const Value.absent()
          : Value(notebookId),
      done: Value(done),
      note: Value(note),
      remindBefore: remindBefore == null && nullToAbsent
          ? const Value.absent()
          : Value(remindBefore),
      alarm: alarm == null && nullToAbsent
          ? const Value.absent()
          : Value(alarm),
      subjectId: subjectId == null && nullToAbsent
          ? const Value.absent()
          : Value(subjectId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory PlanItemRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlanItemRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      kind: serializer.fromJson<String>(json['kind']),
      startsAt: serializer.fromJson<DateTime>(json['startsAt']),
      endsAt: serializer.fromJson<DateTime?>(json['endsAt']),
      allDay: serializer.fromJson<bool>(json['allDay']),
      repeatsWeekly: serializer.fromJson<bool>(json['repeatsWeekly']),
      repeatRule: serializer.fromJson<String?>(json['repeatRule']),
      notebookId: serializer.fromJson<String?>(json['notebookId']),
      done: serializer.fromJson<bool>(json['done']),
      note: serializer.fromJson<String>(json['note']),
      remindBefore: serializer.fromJson<int?>(json['remindBefore']),
      alarm: serializer.fromJson<bool?>(json['alarm']),
      subjectId: serializer.fromJson<String?>(json['subjectId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'kind': serializer.toJson<String>(kind),
      'startsAt': serializer.toJson<DateTime>(startsAt),
      'endsAt': serializer.toJson<DateTime?>(endsAt),
      'allDay': serializer.toJson<bool>(allDay),
      'repeatsWeekly': serializer.toJson<bool>(repeatsWeekly),
      'repeatRule': serializer.toJson<String?>(repeatRule),
      'notebookId': serializer.toJson<String?>(notebookId),
      'done': serializer.toJson<bool>(done),
      'note': serializer.toJson<String>(note),
      'remindBefore': serializer.toJson<int?>(remindBefore),
      'alarm': serializer.toJson<bool?>(alarm),
      'subjectId': serializer.toJson<String?>(subjectId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PlanItemRow copyWith({
    String? id,
    String? title,
    String? kind,
    DateTime? startsAt,
    Value<DateTime?> endsAt = const Value.absent(),
    bool? allDay,
    bool? repeatsWeekly,
    Value<String?> repeatRule = const Value.absent(),
    Value<String?> notebookId = const Value.absent(),
    bool? done,
    String? note,
    Value<int?> remindBefore = const Value.absent(),
    Value<bool?> alarm = const Value.absent(),
    Value<String?> subjectId = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => PlanItemRow(
    id: id ?? this.id,
    title: title ?? this.title,
    kind: kind ?? this.kind,
    startsAt: startsAt ?? this.startsAt,
    endsAt: endsAt.present ? endsAt.value : this.endsAt,
    allDay: allDay ?? this.allDay,
    repeatsWeekly: repeatsWeekly ?? this.repeatsWeekly,
    repeatRule: repeatRule.present ? repeatRule.value : this.repeatRule,
    notebookId: notebookId.present ? notebookId.value : this.notebookId,
    done: done ?? this.done,
    note: note ?? this.note,
    remindBefore: remindBefore.present ? remindBefore.value : this.remindBefore,
    alarm: alarm.present ? alarm.value : this.alarm,
    subjectId: subjectId.present ? subjectId.value : this.subjectId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PlanItemRow copyWithCompanion(PlanItemsCompanion data) {
    return PlanItemRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      kind: data.kind.present ? data.kind.value : this.kind,
      startsAt: data.startsAt.present ? data.startsAt.value : this.startsAt,
      endsAt: data.endsAt.present ? data.endsAt.value : this.endsAt,
      allDay: data.allDay.present ? data.allDay.value : this.allDay,
      repeatsWeekly: data.repeatsWeekly.present
          ? data.repeatsWeekly.value
          : this.repeatsWeekly,
      repeatRule: data.repeatRule.present
          ? data.repeatRule.value
          : this.repeatRule,
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      done: data.done.present ? data.done.value : this.done,
      note: data.note.present ? data.note.value : this.note,
      remindBefore: data.remindBefore.present
          ? data.remindBefore.value
          : this.remindBefore,
      alarm: data.alarm.present ? data.alarm.value : this.alarm,
      subjectId: data.subjectId.present ? data.subjectId.value : this.subjectId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlanItemRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('kind: $kind, ')
          ..write('startsAt: $startsAt, ')
          ..write('endsAt: $endsAt, ')
          ..write('allDay: $allDay, ')
          ..write('repeatsWeekly: $repeatsWeekly, ')
          ..write('repeatRule: $repeatRule, ')
          ..write('notebookId: $notebookId, ')
          ..write('done: $done, ')
          ..write('note: $note, ')
          ..write('remindBefore: $remindBefore, ')
          ..write('alarm: $alarm, ')
          ..write('subjectId: $subjectId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    kind,
    startsAt,
    endsAt,
    allDay,
    repeatsWeekly,
    repeatRule,
    notebookId,
    done,
    note,
    remindBefore,
    alarm,
    subjectId,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlanItemRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.kind == this.kind &&
          other.startsAt == this.startsAt &&
          other.endsAt == this.endsAt &&
          other.allDay == this.allDay &&
          other.repeatsWeekly == this.repeatsWeekly &&
          other.repeatRule == this.repeatRule &&
          other.notebookId == this.notebookId &&
          other.done == this.done &&
          other.note == this.note &&
          other.remindBefore == this.remindBefore &&
          other.alarm == this.alarm &&
          other.subjectId == this.subjectId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PlanItemsCompanion extends UpdateCompanion<PlanItemRow> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> kind;
  final Value<DateTime> startsAt;
  final Value<DateTime?> endsAt;
  final Value<bool> allDay;
  final Value<bool> repeatsWeekly;
  final Value<String?> repeatRule;
  final Value<String?> notebookId;
  final Value<bool> done;
  final Value<String> note;
  final Value<int?> remindBefore;
  final Value<bool?> alarm;
  final Value<String?> subjectId;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PlanItemsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.kind = const Value.absent(),
    this.startsAt = const Value.absent(),
    this.endsAt = const Value.absent(),
    this.allDay = const Value.absent(),
    this.repeatsWeekly = const Value.absent(),
    this.repeatRule = const Value.absent(),
    this.notebookId = const Value.absent(),
    this.done = const Value.absent(),
    this.note = const Value.absent(),
    this.remindBefore = const Value.absent(),
    this.alarm = const Value.absent(),
    this.subjectId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlanItemsCompanion.insert({
    required String id,
    required String title,
    required String kind,
    required DateTime startsAt,
    this.endsAt = const Value.absent(),
    this.allDay = const Value.absent(),
    this.repeatsWeekly = const Value.absent(),
    this.repeatRule = const Value.absent(),
    this.notebookId = const Value.absent(),
    this.done = const Value.absent(),
    this.note = const Value.absent(),
    this.remindBefore = const Value.absent(),
    this.alarm = const Value.absent(),
    this.subjectId = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       kind = Value(kind),
       startsAt = Value(startsAt),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<PlanItemRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? kind,
    Expression<DateTime>? startsAt,
    Expression<DateTime>? endsAt,
    Expression<bool>? allDay,
    Expression<bool>? repeatsWeekly,
    Expression<String>? repeatRule,
    Expression<String>? notebookId,
    Expression<bool>? done,
    Expression<String>? note,
    Expression<int>? remindBefore,
    Expression<bool>? alarm,
    Expression<String>? subjectId,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (kind != null) 'kind': kind,
      if (startsAt != null) 'starts_at': startsAt,
      if (endsAt != null) 'ends_at': endsAt,
      if (allDay != null) 'all_day': allDay,
      if (repeatsWeekly != null) 'repeats_weekly': repeatsWeekly,
      if (repeatRule != null) 'repeat_rule': repeatRule,
      if (notebookId != null) 'notebook_id': notebookId,
      if (done != null) 'done': done,
      if (note != null) 'note': note,
      if (remindBefore != null) 'remind_before': remindBefore,
      if (alarm != null) 'alarm': alarm,
      if (subjectId != null) 'subject_id': subjectId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlanItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String>? kind,
    Value<DateTime>? startsAt,
    Value<DateTime?>? endsAt,
    Value<bool>? allDay,
    Value<bool>? repeatsWeekly,
    Value<String?>? repeatRule,
    Value<String?>? notebookId,
    Value<bool>? done,
    Value<String>? note,
    Value<int?>? remindBefore,
    Value<bool?>? alarm,
    Value<String?>? subjectId,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PlanItemsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      kind: kind ?? this.kind,
      startsAt: startsAt ?? this.startsAt,
      endsAt: endsAt ?? this.endsAt,
      allDay: allDay ?? this.allDay,
      repeatsWeekly: repeatsWeekly ?? this.repeatsWeekly,
      repeatRule: repeatRule ?? this.repeatRule,
      notebookId: notebookId ?? this.notebookId,
      done: done ?? this.done,
      note: note ?? this.note,
      remindBefore: remindBefore ?? this.remindBefore,
      alarm: alarm ?? this.alarm,
      subjectId: subjectId ?? this.subjectId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (startsAt.present) {
      map['starts_at'] = Variable<DateTime>(startsAt.value);
    }
    if (endsAt.present) {
      map['ends_at'] = Variable<DateTime>(endsAt.value);
    }
    if (allDay.present) {
      map['all_day'] = Variable<bool>(allDay.value);
    }
    if (repeatsWeekly.present) {
      map['repeats_weekly'] = Variable<bool>(repeatsWeekly.value);
    }
    if (repeatRule.present) {
      map['repeat_rule'] = Variable<String>(repeatRule.value);
    }
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (done.present) {
      map['done'] = Variable<bool>(done.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (remindBefore.present) {
      map['remind_before'] = Variable<int>(remindBefore.value);
    }
    if (alarm.present) {
      map['alarm'] = Variable<bool>(alarm.value);
    }
    if (subjectId.present) {
      map['subject_id'] = Variable<String>(subjectId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlanItemsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('kind: $kind, ')
          ..write('startsAt: $startsAt, ')
          ..write('endsAt: $endsAt, ')
          ..write('allDay: $allDay, ')
          ..write('repeatsWeekly: $repeatsWeekly, ')
          ..write('repeatRule: $repeatRule, ')
          ..write('notebookId: $notebookId, ')
          ..write('done: $done, ')
          ..write('note: $note, ')
          ..write('remindBefore: $remindBefore, ')
          ..write('alarm: $alarm, ')
          ..write('subjectId: $subjectId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PageWordsTable extends PageWords
    with TableInfo<$PageWordsTable, PageWordsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PageWordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _pageIdMeta = const VerificationMeta('pageId');
  @override
  late final GeneratedColumn<String> pageId = GeneratedColumn<String>(
    'page_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES pages (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _notebookIdMeta = const VerificationMeta(
    'notebookId',
  );
  @override
  late final GeneratedColumn<String> notebookId = GeneratedColumn<String>(
    'notebook_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wordsMeta = const VerificationMeta('words');
  @override
  late final GeneratedColumn<String> words = GeneratedColumn<String>(
    'words',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageUpdatedAtMeta = const VerificationMeta(
    'pageUpdatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> pageUpdatedAt =
      GeneratedColumn<DateTime>(
        'page_updated_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _handwritingReadMeta = const VerificationMeta(
    'handwritingRead',
  );
  @override
  late final GeneratedColumn<bool> handwritingRead = GeneratedColumn<bool>(
    'handwriting_read',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("handwriting_read" IN (0, 1))',
    ),
  );
  static const VerificationMeta _handwritingMeta = const VerificationMeta(
    'handwriting',
  );
  @override
  late final GeneratedColumn<String> handwriting = GeneratedColumn<String>(
    'handwriting',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    pageId,
    notebookId,
    words,
    pageUpdatedAt,
    handwritingRead,
    handwriting,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'page_words';
  @override
  VerificationContext validateIntegrity(
    Insertable<PageWordsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('page_id')) {
      context.handle(
        _pageIdMeta,
        pageId.isAcceptableOrUnknown(data['page_id']!, _pageIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pageIdMeta);
    }
    if (data.containsKey('notebook_id')) {
      context.handle(
        _notebookIdMeta,
        notebookId.isAcceptableOrUnknown(data['notebook_id']!, _notebookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_notebookIdMeta);
    }
    if (data.containsKey('words')) {
      context.handle(
        _wordsMeta,
        words.isAcceptableOrUnknown(data['words']!, _wordsMeta),
      );
    } else if (isInserting) {
      context.missing(_wordsMeta);
    }
    if (data.containsKey('page_updated_at')) {
      context.handle(
        _pageUpdatedAtMeta,
        pageUpdatedAt.isAcceptableOrUnknown(
          data['page_updated_at']!,
          _pageUpdatedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_pageUpdatedAtMeta);
    }
    if (data.containsKey('handwriting_read')) {
      context.handle(
        _handwritingReadMeta,
        handwritingRead.isAcceptableOrUnknown(
          data['handwriting_read']!,
          _handwritingReadMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_handwritingReadMeta);
    }
    if (data.containsKey('handwriting')) {
      context.handle(
        _handwritingMeta,
        handwriting.isAcceptableOrUnknown(
          data['handwriting']!,
          _handwritingMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {pageId};
  @override
  PageWordsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PageWordsRow(
      pageId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}page_id'],
      )!,
      notebookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notebook_id'],
      )!,
      words: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}words'],
      )!,
      pageUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}page_updated_at'],
      )!,
      handwritingRead: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}handwriting_read'],
      )!,
      handwriting: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}handwriting'],
      ),
    );
  }

  @override
  $PageWordsTable createAlias(String alias) {
    return $PageWordsTable(attachedDatabase, alias);
  }
}

class PageWordsRow extends DataClass implements Insertable<PageWordsRow> {
  final String pageId;
  final String notebookId;
  final String words;

  /// The page's updatedAt when its words were read.
  final DateTime pageUpdatedAt;

  /// False if it has handwriting that couldn't be read yet, because its
  /// language wasn't on the phone.
  final bool handwritingRead;

  /// The page's lines of handwriting and where each word is on it, as JSON:
  /// see `SearchRepository`. Null if they couldn't be read yet.
  final String? handwriting;
  const PageWordsRow({
    required this.pageId,
    required this.notebookId,
    required this.words,
    required this.pageUpdatedAt,
    required this.handwritingRead,
    this.handwriting,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['page_id'] = Variable<String>(pageId);
    map['notebook_id'] = Variable<String>(notebookId);
    map['words'] = Variable<String>(words);
    map['page_updated_at'] = Variable<DateTime>(pageUpdatedAt);
    map['handwriting_read'] = Variable<bool>(handwritingRead);
    if (!nullToAbsent || handwriting != null) {
      map['handwriting'] = Variable<String>(handwriting);
    }
    return map;
  }

  PageWordsCompanion toCompanion(bool nullToAbsent) {
    return PageWordsCompanion(
      pageId: Value(pageId),
      notebookId: Value(notebookId),
      words: Value(words),
      pageUpdatedAt: Value(pageUpdatedAt),
      handwritingRead: Value(handwritingRead),
      handwriting: handwriting == null && nullToAbsent
          ? const Value.absent()
          : Value(handwriting),
    );
  }

  factory PageWordsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PageWordsRow(
      pageId: serializer.fromJson<String>(json['pageId']),
      notebookId: serializer.fromJson<String>(json['notebookId']),
      words: serializer.fromJson<String>(json['words']),
      pageUpdatedAt: serializer.fromJson<DateTime>(json['pageUpdatedAt']),
      handwritingRead: serializer.fromJson<bool>(json['handwritingRead']),
      handwriting: serializer.fromJson<String?>(json['handwriting']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pageId': serializer.toJson<String>(pageId),
      'notebookId': serializer.toJson<String>(notebookId),
      'words': serializer.toJson<String>(words),
      'pageUpdatedAt': serializer.toJson<DateTime>(pageUpdatedAt),
      'handwritingRead': serializer.toJson<bool>(handwritingRead),
      'handwriting': serializer.toJson<String?>(handwriting),
    };
  }

  PageWordsRow copyWith({
    String? pageId,
    String? notebookId,
    String? words,
    DateTime? pageUpdatedAt,
    bool? handwritingRead,
    Value<String?> handwriting = const Value.absent(),
  }) => PageWordsRow(
    pageId: pageId ?? this.pageId,
    notebookId: notebookId ?? this.notebookId,
    words: words ?? this.words,
    pageUpdatedAt: pageUpdatedAt ?? this.pageUpdatedAt,
    handwritingRead: handwritingRead ?? this.handwritingRead,
    handwriting: handwriting.present ? handwriting.value : this.handwriting,
  );
  PageWordsRow copyWithCompanion(PageWordsCompanion data) {
    return PageWordsRow(
      pageId: data.pageId.present ? data.pageId.value : this.pageId,
      notebookId: data.notebookId.present
          ? data.notebookId.value
          : this.notebookId,
      words: data.words.present ? data.words.value : this.words,
      pageUpdatedAt: data.pageUpdatedAt.present
          ? data.pageUpdatedAt.value
          : this.pageUpdatedAt,
      handwritingRead: data.handwritingRead.present
          ? data.handwritingRead.value
          : this.handwritingRead,
      handwriting: data.handwriting.present
          ? data.handwriting.value
          : this.handwriting,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PageWordsRow(')
          ..write('pageId: $pageId, ')
          ..write('notebookId: $notebookId, ')
          ..write('words: $words, ')
          ..write('pageUpdatedAt: $pageUpdatedAt, ')
          ..write('handwritingRead: $handwritingRead, ')
          ..write('handwriting: $handwriting')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    pageId,
    notebookId,
    words,
    pageUpdatedAt,
    handwritingRead,
    handwriting,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PageWordsRow &&
          other.pageId == this.pageId &&
          other.notebookId == this.notebookId &&
          other.words == this.words &&
          other.pageUpdatedAt == this.pageUpdatedAt &&
          other.handwritingRead == this.handwritingRead &&
          other.handwriting == this.handwriting);
}

class PageWordsCompanion extends UpdateCompanion<PageWordsRow> {
  final Value<String> pageId;
  final Value<String> notebookId;
  final Value<String> words;
  final Value<DateTime> pageUpdatedAt;
  final Value<bool> handwritingRead;
  final Value<String?> handwriting;
  final Value<int> rowid;
  const PageWordsCompanion({
    this.pageId = const Value.absent(),
    this.notebookId = const Value.absent(),
    this.words = const Value.absent(),
    this.pageUpdatedAt = const Value.absent(),
    this.handwritingRead = const Value.absent(),
    this.handwriting = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PageWordsCompanion.insert({
    required String pageId,
    required String notebookId,
    required String words,
    required DateTime pageUpdatedAt,
    required bool handwritingRead,
    this.handwriting = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : pageId = Value(pageId),
       notebookId = Value(notebookId),
       words = Value(words),
       pageUpdatedAt = Value(pageUpdatedAt),
       handwritingRead = Value(handwritingRead);
  static Insertable<PageWordsRow> custom({
    Expression<String>? pageId,
    Expression<String>? notebookId,
    Expression<String>? words,
    Expression<DateTime>? pageUpdatedAt,
    Expression<bool>? handwritingRead,
    Expression<String>? handwriting,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pageId != null) 'page_id': pageId,
      if (notebookId != null) 'notebook_id': notebookId,
      if (words != null) 'words': words,
      if (pageUpdatedAt != null) 'page_updated_at': pageUpdatedAt,
      if (handwritingRead != null) 'handwriting_read': handwritingRead,
      if (handwriting != null) 'handwriting': handwriting,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PageWordsCompanion copyWith({
    Value<String>? pageId,
    Value<String>? notebookId,
    Value<String>? words,
    Value<DateTime>? pageUpdatedAt,
    Value<bool>? handwritingRead,
    Value<String?>? handwriting,
    Value<int>? rowid,
  }) {
    return PageWordsCompanion(
      pageId: pageId ?? this.pageId,
      notebookId: notebookId ?? this.notebookId,
      words: words ?? this.words,
      pageUpdatedAt: pageUpdatedAt ?? this.pageUpdatedAt,
      handwritingRead: handwritingRead ?? this.handwritingRead,
      handwriting: handwriting ?? this.handwriting,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pageId.present) {
      map['page_id'] = Variable<String>(pageId.value);
    }
    if (notebookId.present) {
      map['notebook_id'] = Variable<String>(notebookId.value);
    }
    if (words.present) {
      map['words'] = Variable<String>(words.value);
    }
    if (pageUpdatedAt.present) {
      map['page_updated_at'] = Variable<DateTime>(pageUpdatedAt.value);
    }
    if (handwritingRead.present) {
      map['handwriting_read'] = Variable<bool>(handwritingRead.value);
    }
    if (handwriting.present) {
      map['handwriting'] = Variable<String>(handwriting.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PageWordsCompanion(')
          ..write('pageId: $pageId, ')
          ..write('notebookId: $notebookId, ')
          ..write('words: $words, ')
          ..write('pageUpdatedAt: $pageUpdatedAt, ')
          ..write('handwritingRead: $handwritingRead, ')
          ..write('handwriting: $handwriting, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PdfScanWordsTable extends PdfScanWords
    with TableInfo<$PdfScanWordsTable, PdfScanWordsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PdfScanWordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _pdfFileIdMeta = const VerificationMeta(
    'pdfFileId',
  );
  @override
  late final GeneratedColumn<String> pdfFileId = GeneratedColumn<String>(
    'pdf_file_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES pdf_files (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _pageIndexMeta = const VerificationMeta(
    'pageIndex',
  );
  @override
  late final GeneratedColumn<int> pageIndex = GeneratedColumn<int>(
    'page_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wordsMeta = const VerificationMeta('words');
  @override
  late final GeneratedColumn<String> words = GeneratedColumn<String>(
    'words',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _placesMeta = const VerificationMeta('places');
  @override
  late final GeneratedColumn<String> places = GeneratedColumn<String>(
    'places',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [pdfFileId, pageIndex, words, places];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pdf_scan_words';
  @override
  VerificationContext validateIntegrity(
    Insertable<PdfScanWordsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('pdf_file_id')) {
      context.handle(
        _pdfFileIdMeta,
        pdfFileId.isAcceptableOrUnknown(data['pdf_file_id']!, _pdfFileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pdfFileIdMeta);
    }
    if (data.containsKey('page_index')) {
      context.handle(
        _pageIndexMeta,
        pageIndex.isAcceptableOrUnknown(data['page_index']!, _pageIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_pageIndexMeta);
    }
    if (data.containsKey('words')) {
      context.handle(
        _wordsMeta,
        words.isAcceptableOrUnknown(data['words']!, _wordsMeta),
      );
    } else if (isInserting) {
      context.missing(_wordsMeta);
    }
    if (data.containsKey('places')) {
      context.handle(
        _placesMeta,
        places.isAcceptableOrUnknown(data['places']!, _placesMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {pdfFileId, pageIndex};
  @override
  PdfScanWordsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PdfScanWordsRow(
      pdfFileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pdf_file_id'],
      )!,
      pageIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page_index'],
      )!,
      words: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}words'],
      )!,
      places: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}places'],
      ),
    );
  }

  @override
  $PdfScanWordsTable createAlias(String alias) {
    return $PdfScanWordsTable(attachedDatabase, alias);
  }
}

class PdfScanWordsRow extends DataClass implements Insertable<PdfScanWordsRow> {
  final String pdfFileId;

  /// Zero-based page number in that file.
  final int pageIndex;

  /// Empty if there's nothing to read on the page.
  final String words;

  /// Where each of [words] is, in points, as JSON: see `PlacedWords`. Null
  /// if they were read before this was kept.
  final String? places;
  const PdfScanWordsRow({
    required this.pdfFileId,
    required this.pageIndex,
    required this.words,
    this.places,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['pdf_file_id'] = Variable<String>(pdfFileId);
    map['page_index'] = Variable<int>(pageIndex);
    map['words'] = Variable<String>(words);
    if (!nullToAbsent || places != null) {
      map['places'] = Variable<String>(places);
    }
    return map;
  }

  PdfScanWordsCompanion toCompanion(bool nullToAbsent) {
    return PdfScanWordsCompanion(
      pdfFileId: Value(pdfFileId),
      pageIndex: Value(pageIndex),
      words: Value(words),
      places: places == null && nullToAbsent
          ? const Value.absent()
          : Value(places),
    );
  }

  factory PdfScanWordsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PdfScanWordsRow(
      pdfFileId: serializer.fromJson<String>(json['pdfFileId']),
      pageIndex: serializer.fromJson<int>(json['pageIndex']),
      words: serializer.fromJson<String>(json['words']),
      places: serializer.fromJson<String?>(json['places']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pdfFileId': serializer.toJson<String>(pdfFileId),
      'pageIndex': serializer.toJson<int>(pageIndex),
      'words': serializer.toJson<String>(words),
      'places': serializer.toJson<String?>(places),
    };
  }

  PdfScanWordsRow copyWith({
    String? pdfFileId,
    int? pageIndex,
    String? words,
    Value<String?> places = const Value.absent(),
  }) => PdfScanWordsRow(
    pdfFileId: pdfFileId ?? this.pdfFileId,
    pageIndex: pageIndex ?? this.pageIndex,
    words: words ?? this.words,
    places: places.present ? places.value : this.places,
  );
  PdfScanWordsRow copyWithCompanion(PdfScanWordsCompanion data) {
    return PdfScanWordsRow(
      pdfFileId: data.pdfFileId.present ? data.pdfFileId.value : this.pdfFileId,
      pageIndex: data.pageIndex.present ? data.pageIndex.value : this.pageIndex,
      words: data.words.present ? data.words.value : this.words,
      places: data.places.present ? data.places.value : this.places,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PdfScanWordsRow(')
          ..write('pdfFileId: $pdfFileId, ')
          ..write('pageIndex: $pageIndex, ')
          ..write('words: $words, ')
          ..write('places: $places')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(pdfFileId, pageIndex, words, places);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PdfScanWordsRow &&
          other.pdfFileId == this.pdfFileId &&
          other.pageIndex == this.pageIndex &&
          other.words == this.words &&
          other.places == this.places);
}

class PdfScanWordsCompanion extends UpdateCompanion<PdfScanWordsRow> {
  final Value<String> pdfFileId;
  final Value<int> pageIndex;
  final Value<String> words;
  final Value<String?> places;
  final Value<int> rowid;
  const PdfScanWordsCompanion({
    this.pdfFileId = const Value.absent(),
    this.pageIndex = const Value.absent(),
    this.words = const Value.absent(),
    this.places = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PdfScanWordsCompanion.insert({
    required String pdfFileId,
    required int pageIndex,
    required String words,
    this.places = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : pdfFileId = Value(pdfFileId),
       pageIndex = Value(pageIndex),
       words = Value(words);
  static Insertable<PdfScanWordsRow> custom({
    Expression<String>? pdfFileId,
    Expression<int>? pageIndex,
    Expression<String>? words,
    Expression<String>? places,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pdfFileId != null) 'pdf_file_id': pdfFileId,
      if (pageIndex != null) 'page_index': pageIndex,
      if (words != null) 'words': words,
      if (places != null) 'places': places,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PdfScanWordsCompanion copyWith({
    Value<String>? pdfFileId,
    Value<int>? pageIndex,
    Value<String>? words,
    Value<String?>? places,
    Value<int>? rowid,
  }) {
    return PdfScanWordsCompanion(
      pdfFileId: pdfFileId ?? this.pdfFileId,
      pageIndex: pageIndex ?? this.pageIndex,
      words: words ?? this.words,
      places: places ?? this.places,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pdfFileId.present) {
      map['pdf_file_id'] = Variable<String>(pdfFileId.value);
    }
    if (pageIndex.present) {
      map['page_index'] = Variable<int>(pageIndex.value);
    }
    if (words.present) {
      map['words'] = Variable<String>(words.value);
    }
    if (places.present) {
      map['places'] = Variable<String>(places.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PdfScanWordsCompanion(')
          ..write('pdfFileId: $pdfFileId, ')
          ..write('pageIndex: $pageIndex, ')
          ..write('words: $words, ')
          ..write('places: $places, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $NotebooksTable notebooks = $NotebooksTable(this);
  late final $PdfFilesTable pdfFiles = $PdfFilesTable(this);
  late final $PagesTable pages = $PagesTable(this);
  late final $StrokesTable strokes = $StrokesTable(this);
  late final $ImageFilesTable imageFiles = $ImageFilesTable(this);
  late final $PageImagesTable pageImages = $PageImagesTable(this);
  late final $PageTextsTable pageTexts = $PageTextsTable(this);
  late final $RecordingsTable recordings = $RecordingsTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  late final $StickersTable stickers = $StickersTable(this);
  late final $StickerStrokesTable stickerStrokes = $StickerStrokesTable(this);
  late final $StickerImagesTable stickerImages = $StickerImagesTable(this);
  late final $StickerTextsTable stickerTexts = $StickerTextsTable(this);
  late final $SummariesTable summaries = $SummariesTable(this);
  late final $FlashcardsTable flashcards = $FlashcardsTable(this);
  late final $QuizzesTable quizzes = $QuizzesTable(this);
  late final $NotebookVersionsTable notebookVersions = $NotebookVersionsTable(
    this,
  );
  late final $VersionPagesTable versionPages = $VersionPagesTable(this);
  late final $UndoHistoriesTable undoHistories = $UndoHistoriesTable(this);
  late final $BinnedNotebooksTable binnedNotebooks = $BinnedNotebooksTable(
    this,
  );
  late final $PlanItemsTable planItems = $PlanItemsTable(this);
  late final $PageWordsTable pageWords = $PageWordsTable(this);
  late final $PdfScanWordsTable pdfScanWords = $PdfScanWordsTable(this);
  late final Index pdfFilesByNotebook = Index(
    'pdf_files_by_notebook',
    'CREATE INDEX pdf_files_by_notebook ON pdf_files (notebook_id)',
  );
  late final Index pagesByNotebook = Index(
    'pages_by_notebook',
    'CREATE INDEX pages_by_notebook ON pages (notebook_id, position)',
  );
  late final Index strokesByPage = Index(
    'strokes_by_page',
    'CREATE INDEX strokes_by_page ON strokes (page_id, started_at)',
  );
  late final Index strokesTape = Index(
    'strokes_tape',
    'CREATE INDEX strokes_tape ON strokes (page_id) WHERE tool = \'tape\'',
  );
  late final Index imageFilesByNotebook = Index(
    'image_files_by_notebook',
    'CREATE INDEX image_files_by_notebook ON image_files (notebook_id)',
  );
  late final Index pageImagesByPage = Index(
    'page_images_by_page',
    'CREATE INDEX page_images_by_page ON page_images (page_id, added_at)',
  );
  late final Index pageTextsByPage = Index(
    'page_texts_by_page',
    'CREATE INDEX page_texts_by_page ON page_texts (page_id, added_at)',
  );
  late final Index recordingsByNotebook = Index(
    'recordings_by_notebook',
    'CREATE INDEX recordings_by_notebook ON recordings (notebook_id, started_at)',
  );
  late final Index stickerStrokesBySticker = Index(
    'sticker_strokes_by_sticker',
    'CREATE INDEX sticker_strokes_by_sticker ON sticker_strokes (sticker_id)',
  );
  late final Index stickerImagesBySticker = Index(
    'sticker_images_by_sticker',
    'CREATE INDEX sticker_images_by_sticker ON sticker_images (sticker_id)',
  );
  late final Index stickerTextsBySticker = Index(
    'sticker_texts_by_sticker',
    'CREATE INDEX sticker_texts_by_sticker ON sticker_texts (sticker_id)',
  );
  late final Index flashcardsByNotebook = Index(
    'flashcards_by_notebook',
    'CREATE INDEX flashcards_by_notebook ON flashcards (notebook_id, due)',
  );
  late final Index versionsByNotebook = Index(
    'versions_by_notebook',
    'CREATE INDEX versions_by_notebook ON notebook_versions (notebook_id, created_at)',
  );
  late final Index versionPagesByNotebook = Index(
    'version_pages_by_notebook',
    'CREATE INDEX version_pages_by_notebook ON version_pages (notebook_id, page_id)',
  );
  late final Index planItemsByStart = Index(
    'plan_items_by_start',
    'CREATE INDEX plan_items_by_start ON plan_items (starts_at)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    notebooks,
    pdfFiles,
    pages,
    strokes,
    imageFiles,
    pageImages,
    pageTexts,
    recordings,
    settings,
    stickers,
    stickerStrokes,
    stickerImages,
    stickerTexts,
    summaries,
    flashcards,
    quizzes,
    notebookVersions,
    versionPages,
    undoHistories,
    binnedNotebooks,
    planItems,
    pageWords,
    pdfScanWords,
    pdfFilesByNotebook,
    pagesByNotebook,
    strokesByPage,
    strokesTape,
    imageFilesByNotebook,
    pageImagesByPage,
    pageTextsByPage,
    recordingsByNotebook,
    stickerStrokesBySticker,
    stickerImagesBySticker,
    stickerTextsBySticker,
    flashcardsByNotebook,
    versionsByNotebook,
    versionPagesByNotebook,
    planItemsByStart,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'notebooks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('pdf_files', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'notebooks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('pages', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'pages',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('strokes', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'notebooks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('image_files', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'pages',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('page_images', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'pages',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('page_texts', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'notebooks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('recordings', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'stickers',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('sticker_strokes', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'stickers',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('sticker_images', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'stickers',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('sticker_texts', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'notebooks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('summaries', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'notebooks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('flashcards', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'notebooks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('quizzes', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'notebooks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('undo_histories', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'notebooks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('binned_notebooks', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'notebooks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('plan_items', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'pages',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('page_words', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'pdf_files',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('pdf_scan_words', kind: UpdateKind.delete)],
    ),
  ]);
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$NotebooksTableCreateCompanionBuilder = NotebooksCompanion Function({
  required String id,
  required String title,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$NotebooksTableUpdateCompanionBuilder = NotebooksCompanion Function({
  Value<String> id,
  Value<String> title,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$NotebooksTableReferences
    extends BaseReferences<_$AppDatabase, $NotebooksTable, NotebookRow> {
  $$NotebooksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$PdfFilesTable, List<PdfFileRow>>
  _pdfFilesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.pdfFiles,
    aliasName: 'notebooks__id__pdf_files__notebook_id',
  );

  $$PdfFilesTableProcessedTableManager get pdfFilesRefs {
    final manager = $$PdfFilesTableTableManager(
      $_db,
      $_db.pdfFiles,
    ).filter((f) => f.notebookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_pdfFilesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PagesTable, List<PageRow>> _pagesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.pages,
    aliasName: 'notebooks__id__pages__notebook_id',
  );

  $$PagesTableProcessedTableManager get pagesRefs {
    final manager = $$PagesTableTableManager(
      $_db,
      $_db.pages,
    ).filter((f) => f.notebookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_pagesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ImageFilesTable, List<ImageFileRow>>
  _imageFilesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.imageFiles,
    aliasName: 'notebooks__id__image_files__notebook_id',
  );

  $$ImageFilesTableProcessedTableManager get imageFilesRefs {
    final manager = $$ImageFilesTableTableManager(
      $_db,
      $_db.imageFiles,
    ).filter((f) => f.notebookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_imageFilesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$RecordingsTable, List<RecordingRow>>
  _recordingsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.recordings,
    aliasName: 'notebooks__id__recordings__notebook_id',
  );

  $$RecordingsTableProcessedTableManager get recordingsRefs {
    final manager = $$RecordingsTableTableManager(
      $_db,
      $_db.recordings,
    ).filter((f) => f.notebookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_recordingsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SummariesTable, List<SummaryRow>>
  _summariesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.summaries,
    aliasName: 'notebooks__id__summaries__notebook_id',
  );

  $$SummariesTableProcessedTableManager get summariesRefs {
    final manager = $$SummariesTableTableManager(
      $_db,
      $_db.summaries,
    ).filter((f) => f.notebookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_summariesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$FlashcardsTable, List<FlashcardRow>>
  _flashcardsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.flashcards,
    aliasName: 'notebooks__id__flashcards__notebook_id',
  );

  $$FlashcardsTableProcessedTableManager get flashcardsRefs {
    final manager = $$FlashcardsTableTableManager(
      $_db,
      $_db.flashcards,
    ).filter((f) => f.notebookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_flashcardsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$QuizzesTable, List<QuizRow>> _quizzesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.quizzes,
    aliasName: 'notebooks__id__quizzes__notebook_id',
  );

  $$QuizzesTableProcessedTableManager get quizzesRefs {
    final manager = $$QuizzesTableTableManager(
      $_db,
      $_db.quizzes,
    ).filter((f) => f.notebookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_quizzesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$UndoHistoriesTable, List<UndoHistoryRow>>
  _undoHistoriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.undoHistories,
    aliasName: 'notebooks__id__undo_histories__notebook_id',
  );

  $$UndoHistoriesTableProcessedTableManager get undoHistoriesRefs {
    final manager = $$UndoHistoriesTableTableManager(
      $_db,
      $_db.undoHistories,
    ).filter((f) => f.notebookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_undoHistoriesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$BinnedNotebooksTable, List<BinnedNotebookRow>>
  _binnedNotebooksRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.binnedNotebooks,
    aliasName: 'notebooks__id__binned_notebooks__notebook_id',
  );

  $$BinnedNotebooksTableProcessedTableManager get binnedNotebooksRefs {
    final manager = $$BinnedNotebooksTableTableManager(
      $_db,
      $_db.binnedNotebooks,
    ).filter((f) => f.notebookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _binnedNotebooksRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PlanItemsTable, List<PlanItemRow>>
  _planItemsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.planItems,
    aliasName: 'notebooks__id__plan_items__notebook_id',
  );

  $$PlanItemsTableProcessedTableManager get planItemsRefs {
    final manager = $$PlanItemsTableTableManager(
      $_db,
      $_db.planItems,
    ).filter((f) => f.notebookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_planItemsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$NotebooksTableFilterComposer
    extends Composer<_$AppDatabase, $NotebooksTable> {
  $$NotebooksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> pdfFilesRefs(
    Expression<bool> Function($$PdfFilesTableFilterComposer f) f,
  ) {
    final $$PdfFilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pdfFiles,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfFilesTableFilterComposer(
            $db: $db,
            $table: $db.pdfFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> pagesRefs(
    Expression<bool> Function($$PagesTableFilterComposer f) f,
  ) {
    final $$PagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableFilterComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> imageFilesRefs(
    Expression<bool> Function($$ImageFilesTableFilterComposer f) f,
  ) {
    final $$ImageFilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.imageFiles,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ImageFilesTableFilterComposer(
            $db: $db,
            $table: $db.imageFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> recordingsRefs(
    Expression<bool> Function($$RecordingsTableFilterComposer f) f,
  ) {
    final $$RecordingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableFilterComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> summariesRefs(
    Expression<bool> Function($$SummariesTableFilterComposer f) f,
  ) {
    final $$SummariesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableFilterComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> flashcardsRefs(
    Expression<bool> Function($$FlashcardsTableFilterComposer f) f,
  ) {
    final $$FlashcardsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.flashcards,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FlashcardsTableFilterComposer(
            $db: $db,
            $table: $db.flashcards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> quizzesRefs(
    Expression<bool> Function($$QuizzesTableFilterComposer f) f,
  ) {
    final $$QuizzesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.quizzes,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$QuizzesTableFilterComposer(
            $db: $db,
            $table: $db.quizzes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> undoHistoriesRefs(
    Expression<bool> Function($$UndoHistoriesTableFilterComposer f) f,
  ) {
    final $$UndoHistoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.undoHistories,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$UndoHistoriesTableFilterComposer(
            $db: $db,
            $table: $db.undoHistories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> binnedNotebooksRefs(
    Expression<bool> Function($$BinnedNotebooksTableFilterComposer f) f,
  ) {
    final $$BinnedNotebooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.binnedNotebooks,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BinnedNotebooksTableFilterComposer(
            $db: $db,
            $table: $db.binnedNotebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> planItemsRefs(
    Expression<bool> Function($$PlanItemsTableFilterComposer f) f,
  ) {
    final $$PlanItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.planItems,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlanItemsTableFilterComposer(
            $db: $db,
            $table: $db.planItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$NotebooksTableOrderingComposer
    extends Composer<_$AppDatabase, $NotebooksTable> {
  $$NotebooksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NotebooksTableAnnotationComposer
    extends Composer<_$AppDatabase, $NotebooksTable> {
  $$NotebooksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> pdfFilesRefs<T extends Object>(
    Expression<T> Function($$PdfFilesTableAnnotationComposer a) f,
  ) {
    final $$PdfFilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pdfFiles,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfFilesTableAnnotationComposer(
            $db: $db,
            $table: $db.pdfFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> pagesRefs<T extends Object>(
    Expression<T> Function($$PagesTableAnnotationComposer a) f,
  ) {
    final $$PagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableAnnotationComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> imageFilesRefs<T extends Object>(
    Expression<T> Function($$ImageFilesTableAnnotationComposer a) f,
  ) {
    final $$ImageFilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.imageFiles,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ImageFilesTableAnnotationComposer(
            $db: $db,
            $table: $db.imageFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> recordingsRefs<T extends Object>(
    Expression<T> Function($$RecordingsTableAnnotationComposer a) f,
  ) {
    final $$RecordingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.recordings,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordingsTableAnnotationComposer(
            $db: $db,
            $table: $db.recordings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> summariesRefs<T extends Object>(
    Expression<T> Function($$SummariesTableAnnotationComposer a) f,
  ) {
    final $$SummariesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.summaries,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SummariesTableAnnotationComposer(
            $db: $db,
            $table: $db.summaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> flashcardsRefs<T extends Object>(
    Expression<T> Function($$FlashcardsTableAnnotationComposer a) f,
  ) {
    final $$FlashcardsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.flashcards,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$FlashcardsTableAnnotationComposer(
            $db: $db,
            $table: $db.flashcards,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> quizzesRefs<T extends Object>(
    Expression<T> Function($$QuizzesTableAnnotationComposer a) f,
  ) {
    final $$QuizzesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.quizzes,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$QuizzesTableAnnotationComposer(
            $db: $db,
            $table: $db.quizzes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> undoHistoriesRefs<T extends Object>(
    Expression<T> Function($$UndoHistoriesTableAnnotationComposer a) f,
  ) {
    final $$UndoHistoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.undoHistories,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$UndoHistoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.undoHistories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> binnedNotebooksRefs<T extends Object>(
    Expression<T> Function($$BinnedNotebooksTableAnnotationComposer a) f,
  ) {
    final $$BinnedNotebooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.binnedNotebooks,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BinnedNotebooksTableAnnotationComposer(
            $db: $db,
            $table: $db.binnedNotebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> planItemsRefs<T extends Object>(
    Expression<T> Function($$PlanItemsTableAnnotationComposer a) f,
  ) {
    final $$PlanItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.planItems,
      getReferencedColumn: (t) => t.notebookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlanItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.planItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$NotebooksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NotebooksTable,
          NotebookRow,
          $$NotebooksTableFilterComposer,
          $$NotebooksTableOrderingComposer,
          $$NotebooksTableAnnotationComposer,
          $$NotebooksTableCreateCompanionBuilder,
          $$NotebooksTableUpdateCompanionBuilder,
          (NotebookRow, $$NotebooksTableReferences),
          NotebookRow,
          PrefetchHooks Function({
            bool pdfFilesRefs,
            bool pagesRefs,
            bool imageFilesRefs,
            bool recordingsRefs,
            bool summariesRefs,
            bool flashcardsRefs,
            bool quizzesRefs,
            bool undoHistoriesRefs,
            bool binnedNotebooksRefs,
            bool planItemsRefs,
          })
        > {
  $$NotebooksTableTableManager(_$AppDatabase db, $NotebooksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotebooksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotebooksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotebooksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotebooksCompanion(
                id: id,
                title: title,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => NotebooksCompanion.insert(
                id: id,
                title: title,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NotebooksTable, NotebookRow>(table),
                  $$NotebooksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                pdfFilesRefs = false,
                pagesRefs = false,
                imageFilesRefs = false,
                recordingsRefs = false,
                summariesRefs = false,
                flashcardsRefs = false,
                quizzesRefs = false,
                undoHistoriesRefs = false,
                binnedNotebooksRefs = false,
                planItemsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (pdfFilesRefs) db.pdfFiles,
                    if (pagesRefs) db.pages,
                    if (imageFilesRefs) db.imageFiles,
                    if (recordingsRefs) db.recordings,
                    if (summariesRefs) db.summaries,
                    if (flashcardsRefs) db.flashcards,
                    if (quizzesRefs) db.quizzes,
                    if (undoHistoriesRefs) db.undoHistories,
                    if (binnedNotebooksRefs) db.binnedNotebooks,
                    if (planItemsRefs) db.planItems,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (pdfFilesRefs)
                        await $_getPrefetchedDataByColumns<
                          NotebookRow,
                          $NotebooksTable,
                          PdfFileRow,
                          $PdfFilesTable
                        >(
                          currentTable: table,
                          referencedTable: $$NotebooksTableReferences
                              ._pdfFilesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NotebooksTableReferences(
                                db,
                                table,
                                p0,
                              ).pdfFilesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'notebook_id',
                          typedResults: items,
                        ),
                      if (pagesRefs)
                        await $_getPrefetchedDataByColumns<
                          NotebookRow,
                          $NotebooksTable,
                          PageRow,
                          $PagesTable
                        >(
                          currentTable: table,
                          referencedTable: $$NotebooksTableReferences
                              ._pagesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NotebooksTableReferences(
                                db,
                                table,
                                p0,
                              ).pagesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'notebook_id',
                          typedResults: items,
                        ),
                      if (imageFilesRefs)
                        await $_getPrefetchedDataByColumns<
                          NotebookRow,
                          $NotebooksTable,
                          ImageFileRow,
                          $ImageFilesTable
                        >(
                          currentTable: table,
                          referencedTable: $$NotebooksTableReferences
                              ._imageFilesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NotebooksTableReferences(
                                db,
                                table,
                                p0,
                              ).imageFilesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'notebook_id',
                          typedResults: items,
                        ),
                      if (recordingsRefs)
                        await $_getPrefetchedDataByColumns<
                          NotebookRow,
                          $NotebooksTable,
                          RecordingRow,
                          $RecordingsTable
                        >(
                          currentTable: table,
                          referencedTable: $$NotebooksTableReferences
                              ._recordingsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NotebooksTableReferences(
                                db,
                                table,
                                p0,
                              ).recordingsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'notebook_id',
                          typedResults: items,
                        ),
                      if (summariesRefs)
                        await $_getPrefetchedDataByColumns<
                          NotebookRow,
                          $NotebooksTable,
                          SummaryRow,
                          $SummariesTable
                        >(
                          currentTable: table,
                          referencedTable: $$NotebooksTableReferences
                              ._summariesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NotebooksTableReferences(
                                db,
                                table,
                                p0,
                              ).summariesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'notebook_id',
                          typedResults: items,
                        ),
                      if (flashcardsRefs)
                        await $_getPrefetchedDataByColumns<
                          NotebookRow,
                          $NotebooksTable,
                          FlashcardRow,
                          $FlashcardsTable
                        >(
                          currentTable: table,
                          referencedTable: $$NotebooksTableReferences
                              ._flashcardsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NotebooksTableReferences(
                                db,
                                table,
                                p0,
                              ).flashcardsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'notebook_id',
                          typedResults: items,
                        ),
                      if (quizzesRefs)
                        await $_getPrefetchedDataByColumns<
                          NotebookRow,
                          $NotebooksTable,
                          QuizRow,
                          $QuizzesTable
                        >(
                          currentTable: table,
                          referencedTable: $$NotebooksTableReferences
                              ._quizzesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NotebooksTableReferences(
                                db,
                                table,
                                p0,
                              ).quizzesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'notebook_id',
                          typedResults: items,
                        ),
                      if (undoHistoriesRefs)
                        await $_getPrefetchedDataByColumns<
                          NotebookRow,
                          $NotebooksTable,
                          UndoHistoryRow,
                          $UndoHistoriesTable
                        >(
                          currentTable: table,
                          referencedTable: $$NotebooksTableReferences
                              ._undoHistoriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NotebooksTableReferences(
                                db,
                                table,
                                p0,
                              ).undoHistoriesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'notebook_id',
                          typedResults: items,
                        ),
                      if (binnedNotebooksRefs)
                        await $_getPrefetchedDataByColumns<
                          NotebookRow,
                          $NotebooksTable,
                          BinnedNotebookRow,
                          $BinnedNotebooksTable
                        >(
                          currentTable: table,
                          referencedTable: $$NotebooksTableReferences
                              ._binnedNotebooksRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NotebooksTableReferences(
                                db,
                                table,
                                p0,
                              ).binnedNotebooksRefs,
                          currentColumn: 'id',
                          referencedColumn: 'notebook_id',
                          typedResults: items,
                        ),
                      if (planItemsRefs)
                        await $_getPrefetchedDataByColumns<
                          NotebookRow,
                          $NotebooksTable,
                          PlanItemRow,
                          $PlanItemsTable
                        >(
                          currentTable: table,
                          referencedTable: $$NotebooksTableReferences
                              ._planItemsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NotebooksTableReferences(
                                db,
                                table,
                                p0,
                              ).planItemsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'notebook_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$NotebooksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NotebooksTable,
      NotebookRow,
      $$NotebooksTableFilterComposer,
      $$NotebooksTableOrderingComposer,
      $$NotebooksTableAnnotationComposer,
      $$NotebooksTableCreateCompanionBuilder,
      $$NotebooksTableUpdateCompanionBuilder,
      (NotebookRow, $$NotebooksTableReferences),
      NotebookRow,
      PrefetchHooks Function({
        bool pdfFilesRefs,
        bool pagesRefs,
        bool imageFilesRefs,
        bool recordingsRefs,
        bool summariesRefs,
        bool flashcardsRefs,
        bool quizzesRefs,
        bool undoHistoriesRefs,
        bool binnedNotebooksRefs,
        bool planItemsRefs,
      })
    >;
typedef $$PdfFilesTableCreateCompanionBuilder = PdfFilesCompanion Function({
  required String id,
  required String notebookId,
  required String name,
  required int pageCount,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$PdfFilesTableUpdateCompanionBuilder = PdfFilesCompanion Function({
  Value<String> id,
  Value<String> notebookId,
  Value<String> name,
  Value<int> pageCount,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$PdfFilesTableReferences
    extends BaseReferences<_$AppDatabase, $PdfFilesTable, PdfFileRow> {
  $$PdfFilesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NotebooksTable _notebookIdTable(_$AppDatabase db) =>
      db.notebooks.createAlias('pdf_files__notebook_id__notebooks__id');

  $$NotebooksTableProcessedTableManager get notebookId {
    final $_column = $_itemColumn<String>('notebook_id')!;

    final manager = $$NotebooksTableTableManager(
      $_db,
      $_db.notebooks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_notebookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$PagesTable, List<PageRow>> _pagesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.pages,
    aliasName: 'pdf_files__id__pages__pdf_file_id',
  );

  $$PagesTableProcessedTableManager get pagesRefs {
    final manager = $$PagesTableTableManager(
      $_db,
      $_db.pages,
    ).filter((f) => f.pdfFileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_pagesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PdfScanWordsTable, List<PdfScanWordsRow>>
  _pdfScanWordsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.pdfScanWords,
    aliasName: 'pdf_files__id__pdf_scan_words__pdf_file_id',
  );

  $$PdfScanWordsTableProcessedTableManager get pdfScanWordsRefs {
    final manager = $$PdfScanWordsTableTableManager(
      $_db,
      $_db.pdfScanWords,
    ).filter((f) => f.pdfFileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_pdfScanWordsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PdfFilesTableFilterComposer
    extends Composer<_$AppDatabase, $PdfFilesTable> {
  $$PdfFilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pageCount => $composableBuilder(
    column: $table.pageCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$NotebooksTableFilterComposer get notebookId {
    final $$NotebooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableFilterComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> pagesRefs(
    Expression<bool> Function($$PagesTableFilterComposer f) f,
  ) {
    final $$PagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.pdfFileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableFilterComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> pdfScanWordsRefs(
    Expression<bool> Function($$PdfScanWordsTableFilterComposer f) f,
  ) {
    final $$PdfScanWordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pdfScanWords,
      getReferencedColumn: (t) => t.pdfFileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfScanWordsTableFilterComposer(
            $db: $db,
            $table: $db.pdfScanWords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PdfFilesTableOrderingComposer
    extends Composer<_$AppDatabase, $PdfFilesTable> {
  $$PdfFilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pageCount => $composableBuilder(
    column: $table.pageCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NotebooksTableOrderingComposer get notebookId {
    final $$NotebooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableOrderingComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PdfFilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PdfFilesTable> {
  $$PdfFilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get pageCount =>
      $composableBuilder(column: $table.pageCount, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$NotebooksTableAnnotationComposer get notebookId {
    final $$NotebooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableAnnotationComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> pagesRefs<T extends Object>(
    Expression<T> Function($$PagesTableAnnotationComposer a) f,
  ) {
    final $$PagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.pdfFileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableAnnotationComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> pdfScanWordsRefs<T extends Object>(
    Expression<T> Function($$PdfScanWordsTableAnnotationComposer a) f,
  ) {
    final $$PdfScanWordsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pdfScanWords,
      getReferencedColumn: (t) => t.pdfFileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfScanWordsTableAnnotationComposer(
            $db: $db,
            $table: $db.pdfScanWords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PdfFilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PdfFilesTable,
          PdfFileRow,
          $$PdfFilesTableFilterComposer,
          $$PdfFilesTableOrderingComposer,
          $$PdfFilesTableAnnotationComposer,
          $$PdfFilesTableCreateCompanionBuilder,
          $$PdfFilesTableUpdateCompanionBuilder,
          (PdfFileRow, $$PdfFilesTableReferences),
          PdfFileRow,
          PrefetchHooks Function({
            bool notebookId,
            bool pagesRefs,
            bool pdfScanWordsRefs,
          })
        > {
  $$PdfFilesTableTableManager(_$AppDatabase db, $PdfFilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PdfFilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PdfFilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PdfFilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> notebookId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> pageCount = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PdfFilesCompanion(
                id: id,
                notebookId: notebookId,
                name: name,
                pageCount: pageCount,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String notebookId,
                required String name,
                required int pageCount,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PdfFilesCompanion.insert(
                id: id,
                notebookId: notebookId,
                name: name,
                pageCount: pageCount,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PdfFilesTable, PdfFileRow>(table),
                  $$PdfFilesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                notebookId = false,
                pagesRefs = false,
                pdfScanWordsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (pagesRefs) db.pages,
                    if (pdfScanWordsRefs) db.pdfScanWords,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (notebookId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.notebookId,
                            referencedTable: $$PdfFilesTableReferences
                                ._notebookIdTable(db),
                            referencedColumn: $$PdfFilesTableReferences
                                ._notebookIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (pagesRefs)
                        await $_getPrefetchedDataByColumns<
                          PdfFileRow,
                          $PdfFilesTable,
                          PageRow,
                          $PagesTable
                        >(
                          currentTable: table,
                          referencedTable: $$PdfFilesTableReferences
                              ._pagesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PdfFilesTableReferences(
                                db,
                                table,
                                p0,
                              ).pagesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'pdf_file_id',
                          typedResults: items,
                        ),
                      if (pdfScanWordsRefs)
                        await $_getPrefetchedDataByColumns<
                          PdfFileRow,
                          $PdfFilesTable,
                          PdfScanWordsRow,
                          $PdfScanWordsTable
                        >(
                          currentTable: table,
                          referencedTable: $$PdfFilesTableReferences
                              ._pdfScanWordsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PdfFilesTableReferences(
                                db,
                                table,
                                p0,
                              ).pdfScanWordsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'pdf_file_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$PdfFilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PdfFilesTable,
      PdfFileRow,
      $$PdfFilesTableFilterComposer,
      $$PdfFilesTableOrderingComposer,
      $$PdfFilesTableAnnotationComposer,
      $$PdfFilesTableCreateCompanionBuilder,
      $$PdfFilesTableUpdateCompanionBuilder,
      (PdfFileRow, $$PdfFilesTableReferences),
      PdfFileRow,
      PrefetchHooks Function({
        bool notebookId,
        bool pagesRefs,
        bool pdfScanWordsRefs,
      })
    >;
typedef $$PagesTableCreateCompanionBuilder = PagesCompanion Function({
  required String id,
  required String notebookId,
  required int position,
  Value<PaperStyle> paper,
  Value<double?> paperSpacing,
  Value<int?> paperColor,
  Value<int?> paperLineColor,
  Value<String?> paperTemplate,
  Value<String?> bookmark,
  Value<double> width,
  Value<double> height,
  Value<String?> pdfFileId,
  Value<int?> pdfPageIndex,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$PagesTableUpdateCompanionBuilder = PagesCompanion Function({
  Value<String> id,
  Value<String> notebookId,
  Value<int> position,
  Value<PaperStyle> paper,
  Value<double?> paperSpacing,
  Value<int?> paperColor,
  Value<int?> paperLineColor,
  Value<String?> paperTemplate,
  Value<String?> bookmark,
  Value<double> width,
  Value<double> height,
  Value<String?> pdfFileId,
  Value<int?> pdfPageIndex,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$PagesTableReferences
    extends BaseReferences<_$AppDatabase, $PagesTable, PageRow> {
  $$PagesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NotebooksTable _notebookIdTable(_$AppDatabase db) =>
      db.notebooks.createAlias('pages__notebook_id__notebooks__id');

  $$NotebooksTableProcessedTableManager get notebookId {
    final $_column = $_itemColumn<String>('notebook_id')!;

    final manager = $$NotebooksTableTableManager(
      $_db,
      $_db.notebooks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_notebookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $PdfFilesTable _pdfFileIdTable(_$AppDatabase db) =>
      db.pdfFiles.createAlias('pages__pdf_file_id__pdf_files__id');

  $$PdfFilesTableProcessedTableManager? get pdfFileId {
    final $_column = $_itemColumn<String>('pdf_file_id');
    if ($_column == null) return null;
    final manager = $$PdfFilesTableTableManager(
      $_db,
      $_db.pdfFiles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_pdfFileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$StrokesTable, List<StrokeRow>> _strokesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.strokes,
    aliasName: 'pages__id__strokes__page_id',
  );

  $$StrokesTableProcessedTableManager get strokesRefs {
    final manager = $$StrokesTableTableManager(
      $_db,
      $_db.strokes,
    ).filter((f) => f.pageId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_strokesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PageImagesTable, List<PageImageRow>>
  _pageImagesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.pageImages,
    aliasName: 'pages__id__page_images__page_id',
  );

  $$PageImagesTableProcessedTableManager get pageImagesRefs {
    final manager = $$PageImagesTableTableManager(
      $_db,
      $_db.pageImages,
    ).filter((f) => f.pageId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_pageImagesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PageTextsTable, List<PageTextRow>>
  _pageTextsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.pageTexts,
    aliasName: 'pages__id__page_texts__page_id',
  );

  $$PageTextsTableProcessedTableManager get pageTextsRefs {
    final manager = $$PageTextsTableTableManager(
      $_db,
      $_db.pageTexts,
    ).filter((f) => f.pageId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_pageTextsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PageWordsTable, List<PageWordsRow>>
  _pageWordsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.pageWords,
    aliasName: 'pages__id__page_words__page_id',
  );

  $$PageWordsTableProcessedTableManager get pageWordsRefs {
    final manager = $$PageWordsTableTableManager(
      $_db,
      $_db.pageWords,
    ).filter((f) => f.pageId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_pageWordsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PagesTableFilterComposer extends Composer<_$AppDatabase, $PagesTable> {
  $$PagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<PaperStyle, PaperStyle, String> get paper =>
      $composableBuilder(
        column: $table.paper,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<double> get paperSpacing => $composableBuilder(
    column: $table.paperSpacing,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get paperColor => $composableBuilder(
    column: $table.paperColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get paperLineColor => $composableBuilder(
    column: $table.paperLineColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paperTemplate => $composableBuilder(
    column: $table.paperTemplate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookmark => $composableBuilder(
    column: $table.bookmark,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pdfPageIndex => $composableBuilder(
    column: $table.pdfPageIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$NotebooksTableFilterComposer get notebookId {
    final $$NotebooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableFilterComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PdfFilesTableFilterComposer get pdfFileId {
    final $$PdfFilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pdfFileId,
      referencedTable: $db.pdfFiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfFilesTableFilterComposer(
            $db: $db,
            $table: $db.pdfFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> strokesRefs(
    Expression<bool> Function($$StrokesTableFilterComposer f) f,
  ) {
    final $$StrokesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.strokes,
      getReferencedColumn: (t) => t.pageId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StrokesTableFilterComposer(
            $db: $db,
            $table: $db.strokes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> pageImagesRefs(
    Expression<bool> Function($$PageImagesTableFilterComposer f) f,
  ) {
    final $$PageImagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pageImages,
      getReferencedColumn: (t) => t.pageId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PageImagesTableFilterComposer(
            $db: $db,
            $table: $db.pageImages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> pageTextsRefs(
    Expression<bool> Function($$PageTextsTableFilterComposer f) f,
  ) {
    final $$PageTextsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pageTexts,
      getReferencedColumn: (t) => t.pageId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PageTextsTableFilterComposer(
            $db: $db,
            $table: $db.pageTexts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> pageWordsRefs(
    Expression<bool> Function($$PageWordsTableFilterComposer f) f,
  ) {
    final $$PageWordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pageWords,
      getReferencedColumn: (t) => t.pageId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PageWordsTableFilterComposer(
            $db: $db,
            $table: $db.pageWords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PagesTableOrderingComposer
    extends Composer<_$AppDatabase, $PagesTable> {
  $$PagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paper => $composableBuilder(
    column: $table.paper,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get paperSpacing => $composableBuilder(
    column: $table.paperSpacing,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get paperColor => $composableBuilder(
    column: $table.paperColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get paperLineColor => $composableBuilder(
    column: $table.paperLineColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paperTemplate => $composableBuilder(
    column: $table.paperTemplate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookmark => $composableBuilder(
    column: $table.bookmark,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pdfPageIndex => $composableBuilder(
    column: $table.pdfPageIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NotebooksTableOrderingComposer get notebookId {
    final $$NotebooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableOrderingComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PdfFilesTableOrderingComposer get pdfFileId {
    final $$PdfFilesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pdfFileId,
      referencedTable: $db.pdfFiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfFilesTableOrderingComposer(
            $db: $db,
            $table: $db.pdfFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PagesTable> {
  $$PagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumnWithTypeConverter<PaperStyle, String> get paper =>
      $composableBuilder(column: $table.paper, builder: (column) => column);

  GeneratedColumn<double> get paperSpacing => $composableBuilder(
    column: $table.paperSpacing,
    builder: (column) => column,
  );

  GeneratedColumn<int> get paperColor => $composableBuilder(
    column: $table.paperColor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get paperLineColor => $composableBuilder(
    column: $table.paperLineColor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get paperTemplate => $composableBuilder(
    column: $table.paperTemplate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookmark =>
      $composableBuilder(column: $table.bookmark, builder: (column) => column);

  GeneratedColumn<double> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<double> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<int> get pdfPageIndex => $composableBuilder(
    column: $table.pdfPageIndex,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$NotebooksTableAnnotationComposer get notebookId {
    final $$NotebooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableAnnotationComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$PdfFilesTableAnnotationComposer get pdfFileId {
    final $$PdfFilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pdfFileId,
      referencedTable: $db.pdfFiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfFilesTableAnnotationComposer(
            $db: $db,
            $table: $db.pdfFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> strokesRefs<T extends Object>(
    Expression<T> Function($$StrokesTableAnnotationComposer a) f,
  ) {
    final $$StrokesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.strokes,
      getReferencedColumn: (t) => t.pageId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StrokesTableAnnotationComposer(
            $db: $db,
            $table: $db.strokes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> pageImagesRefs<T extends Object>(
    Expression<T> Function($$PageImagesTableAnnotationComposer a) f,
  ) {
    final $$PageImagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pageImages,
      getReferencedColumn: (t) => t.pageId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PageImagesTableAnnotationComposer(
            $db: $db,
            $table: $db.pageImages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> pageTextsRefs<T extends Object>(
    Expression<T> Function($$PageTextsTableAnnotationComposer a) f,
  ) {
    final $$PageTextsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pageTexts,
      getReferencedColumn: (t) => t.pageId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PageTextsTableAnnotationComposer(
            $db: $db,
            $table: $db.pageTexts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> pageWordsRefs<T extends Object>(
    Expression<T> Function($$PageWordsTableAnnotationComposer a) f,
  ) {
    final $$PageWordsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pageWords,
      getReferencedColumn: (t) => t.pageId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PageWordsTableAnnotationComposer(
            $db: $db,
            $table: $db.pageWords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PagesTable,
          PageRow,
          $$PagesTableFilterComposer,
          $$PagesTableOrderingComposer,
          $$PagesTableAnnotationComposer,
          $$PagesTableCreateCompanionBuilder,
          $$PagesTableUpdateCompanionBuilder,
          (PageRow, $$PagesTableReferences),
          PageRow,
          PrefetchHooks Function({
            bool notebookId,
            bool pdfFileId,
            bool strokesRefs,
            bool pageImagesRefs,
            bool pageTextsRefs,
            bool pageWordsRefs,
          })
        > {
  $$PagesTableTableManager(_$AppDatabase db, $PagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> notebookId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<PaperStyle> paper = const Value.absent(),
                Value<double?> paperSpacing = const Value.absent(),
                Value<int?> paperColor = const Value.absent(),
                Value<int?> paperLineColor = const Value.absent(),
                Value<String?> paperTemplate = const Value.absent(),
                Value<String?> bookmark = const Value.absent(),
                Value<double> width = const Value.absent(),
                Value<double> height = const Value.absent(),
                Value<String?> pdfFileId = const Value.absent(),
                Value<int?> pdfPageIndex = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PagesCompanion(
                id: id,
                notebookId: notebookId,
                position: position,
                paper: paper,
                paperSpacing: paperSpacing,
                paperColor: paperColor,
                paperLineColor: paperLineColor,
                paperTemplate: paperTemplate,
                bookmark: bookmark,
                width: width,
                height: height,
                pdfFileId: pdfFileId,
                pdfPageIndex: pdfPageIndex,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String notebookId,
                required int position,
                Value<PaperStyle> paper = const Value.absent(),
                Value<double?> paperSpacing = const Value.absent(),
                Value<int?> paperColor = const Value.absent(),
                Value<int?> paperLineColor = const Value.absent(),
                Value<String?> paperTemplate = const Value.absent(),
                Value<String?> bookmark = const Value.absent(),
                Value<double> width = const Value.absent(),
                Value<double> height = const Value.absent(),
                Value<String?> pdfFileId = const Value.absent(),
                Value<int?> pdfPageIndex = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PagesCompanion.insert(
                id: id,
                notebookId: notebookId,
                position: position,
                paper: paper,
                paperSpacing: paperSpacing,
                paperColor: paperColor,
                paperLineColor: paperLineColor,
                paperTemplate: paperTemplate,
                bookmark: bookmark,
                width: width,
                height: height,
                pdfFileId: pdfFileId,
                pdfPageIndex: pdfPageIndex,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PagesTable, PageRow>(table),
                  $$PagesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                notebookId = false,
                pdfFileId = false,
                strokesRefs = false,
                pageImagesRefs = false,
                pageTextsRefs = false,
                pageWordsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (strokesRefs) db.strokes,
                    if (pageImagesRefs) db.pageImages,
                    if (pageTextsRefs) db.pageTexts,
                    if (pageWordsRefs) db.pageWords,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (notebookId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.notebookId,
                            referencedTable: $$PagesTableReferences
                                ._notebookIdTable(db),
                            referencedColumn: $$PagesTableReferences
                                ._notebookIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (pdfFileId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.pdfFileId,
                            referencedTable: $$PagesTableReferences
                                ._pdfFileIdTable(db),
                            referencedColumn: $$PagesTableReferences
                                ._pdfFileIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (strokesRefs)
                        await $_getPrefetchedDataByColumns<
                          PageRow,
                          $PagesTable,
                          StrokeRow,
                          $StrokesTable
                        >(
                          currentTable: table,
                          referencedTable: $$PagesTableReferences
                              ._strokesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PagesTableReferences(db, table, p0).strokesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'page_id',
                          typedResults: items,
                        ),
                      if (pageImagesRefs)
                        await $_getPrefetchedDataByColumns<
                          PageRow,
                          $PagesTable,
                          PageImageRow,
                          $PageImagesTable
                        >(
                          currentTable: table,
                          referencedTable: $$PagesTableReferences
                              ._pageImagesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PagesTableReferences(
                                db,
                                table,
                                p0,
                              ).pageImagesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'page_id',
                          typedResults: items,
                        ),
                      if (pageTextsRefs)
                        await $_getPrefetchedDataByColumns<
                          PageRow,
                          $PagesTable,
                          PageTextRow,
                          $PageTextsTable
                        >(
                          currentTable: table,
                          referencedTable: $$PagesTableReferences
                              ._pageTextsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PagesTableReferences(
                                db,
                                table,
                                p0,
                              ).pageTextsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'page_id',
                          typedResults: items,
                        ),
                      if (pageWordsRefs)
                        await $_getPrefetchedDataByColumns<
                          PageRow,
                          $PagesTable,
                          PageWordsRow,
                          $PageWordsTable
                        >(
                          currentTable: table,
                          referencedTable: $$PagesTableReferences
                              ._pageWordsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PagesTableReferences(
                                db,
                                table,
                                p0,
                              ).pageWordsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'page_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$PagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PagesTable,
      PageRow,
      $$PagesTableFilterComposer,
      $$PagesTableOrderingComposer,
      $$PagesTableAnnotationComposer,
      $$PagesTableCreateCompanionBuilder,
      $$PagesTableUpdateCompanionBuilder,
      (PageRow, $$PagesTableReferences),
      PageRow,
      PrefetchHooks Function({
        bool notebookId,
        bool pdfFileId,
        bool strokesRefs,
        bool pageImagesRefs,
        bool pageTextsRefs,
        bool pageWordsRefs,
      })
    >;
typedef $$StrokesTableCreateCompanionBuilder = StrokesCompanion Function({
  required String id,
  required String pageId,
  required StrokeTool tool,
  required int color,
  required double width,
  required List<StrokePoint> points,
  Value<String?> pattern,
  Value<double> roundEnds,
  required DateTime startedAt,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$StrokesTableUpdateCompanionBuilder = StrokesCompanion Function({
  Value<String> id,
  Value<String> pageId,
  Value<StrokeTool> tool,
  Value<int> color,
  Value<double> width,
  Value<List<StrokePoint>> points,
  Value<String?> pattern,
  Value<double> roundEnds,
  Value<DateTime> startedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$StrokesTableReferences
    extends BaseReferences<_$AppDatabase, $StrokesTable, StrokeRow> {
  $$StrokesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PagesTable _pageIdTable(_$AppDatabase db) =>
      db.pages.createAlias('strokes__page_id__pages__id');

  $$PagesTableProcessedTableManager get pageId {
    final $_column = $_itemColumn<String>('page_id')!;

    final manager = $$PagesTableTableManager(
      $_db,
      $_db.pages,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_pageIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$StrokesTableFilterComposer
    extends Composer<_$AppDatabase, $StrokesTable> {
  $$StrokesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<StrokeTool, StrokeTool, String> get tool =>
      $composableBuilder(
        column: $table.tool,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<
    List<StrokePoint>,
    List<StrokePoint>,
    Uint8List
  >
  get points => $composableBuilder(
    column: $table.points,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get roundEnds => $composableBuilder(
    column: $table.roundEnds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$PagesTableFilterComposer get pageId {
    final $$PagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pageId,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableFilterComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StrokesTableOrderingComposer
    extends Composer<_$AppDatabase, $StrokesTable> {
  $$StrokesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tool => $composableBuilder(
    column: $table.tool,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get points => $composableBuilder(
    column: $table.points,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get roundEnds => $composableBuilder(
    column: $table.roundEnds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$PagesTableOrderingComposer get pageId {
    final $$PagesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pageId,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableOrderingComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StrokesTableAnnotationComposer
    extends Composer<_$AppDatabase, $StrokesTable> {
  $$StrokesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<StrokeTool, String> get tool =>
      $composableBuilder(column: $table.tool, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<double> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumnWithTypeConverter<List<StrokePoint>, Uint8List> get points =>
      $composableBuilder(column: $table.points, builder: (column) => column);

  GeneratedColumn<String> get pattern =>
      $composableBuilder(column: $table.pattern, builder: (column) => column);

  GeneratedColumn<double> get roundEnds =>
      $composableBuilder(column: $table.roundEnds, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$PagesTableAnnotationComposer get pageId {
    final $$PagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pageId,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableAnnotationComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StrokesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StrokesTable,
          StrokeRow,
          $$StrokesTableFilterComposer,
          $$StrokesTableOrderingComposer,
          $$StrokesTableAnnotationComposer,
          $$StrokesTableCreateCompanionBuilder,
          $$StrokesTableUpdateCompanionBuilder,
          (StrokeRow, $$StrokesTableReferences),
          StrokeRow,
          PrefetchHooks Function({bool pageId})
        > {
  $$StrokesTableTableManager(_$AppDatabase db, $StrokesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StrokesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StrokesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StrokesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> pageId = const Value.absent(),
                Value<StrokeTool> tool = const Value.absent(),
                Value<int> color = const Value.absent(),
                Value<double> width = const Value.absent(),
                Value<List<StrokePoint>> points = const Value.absent(),
                Value<String?> pattern = const Value.absent(),
                Value<double> roundEnds = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StrokesCompanion(
                id: id,
                pageId: pageId,
                tool: tool,
                color: color,
                width: width,
                points: points,
                pattern: pattern,
                roundEnds: roundEnds,
                startedAt: startedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String pageId,
                required StrokeTool tool,
                required int color,
                required double width,
                required List<StrokePoint> points,
                Value<String?> pattern = const Value.absent(),
                Value<double> roundEnds = const Value.absent(),
                required DateTime startedAt,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => StrokesCompanion.insert(
                id: id,
                pageId: pageId,
                tool: tool,
                color: color,
                width: width,
                points: points,
                pattern: pattern,
                roundEnds: roundEnds,
                startedAt: startedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StrokesTable, StrokeRow>(table),
                  $$StrokesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({pageId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (pageId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.pageId,
                        referencedTable: $$StrokesTableReferences._pageIdTable(
                          db,
                        ),
                        referencedColumn: $$StrokesTableReferences
                            ._pageIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$StrokesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StrokesTable,
      StrokeRow,
      $$StrokesTableFilterComposer,
      $$StrokesTableOrderingComposer,
      $$StrokesTableAnnotationComposer,
      $$StrokesTableCreateCompanionBuilder,
      $$StrokesTableUpdateCompanionBuilder,
      (StrokeRow, $$StrokesTableReferences),
      StrokeRow,
      PrefetchHooks Function({bool pageId})
    >;
typedef $$ImageFilesTableCreateCompanionBuilder = ImageFilesCompanion Function({
  required String id,
  required String notebookId,
  required String name,
  required ImageFormat format,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$ImageFilesTableUpdateCompanionBuilder = ImageFilesCompanion Function({
  Value<String> id,
  Value<String> notebookId,
  Value<String> name,
  Value<ImageFormat> format,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$ImageFilesTableReferences
    extends BaseReferences<_$AppDatabase, $ImageFilesTable, ImageFileRow> {
  $$ImageFilesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NotebooksTable _notebookIdTable(_$AppDatabase db) =>
      db.notebooks.createAlias('image_files__notebook_id__notebooks__id');

  $$NotebooksTableProcessedTableManager get notebookId {
    final $_column = $_itemColumn<String>('notebook_id')!;

    final manager = $$NotebooksTableTableManager(
      $_db,
      $_db.notebooks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_notebookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$PageImagesTable, List<PageImageRow>>
  _pageImagesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.pageImages,
    aliasName: 'image_files__id__page_images__image_file_id',
  );

  $$PageImagesTableProcessedTableManager get pageImagesRefs {
    final manager = $$PageImagesTableTableManager(
      $_db,
      $_db.pageImages,
    ).filter((f) => f.imageFileId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_pageImagesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ImageFilesTableFilterComposer
    extends Composer<_$AppDatabase, $ImageFilesTable> {
  $$ImageFilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ImageFormat, ImageFormat, String> get format =>
      $composableBuilder(
        column: $table.format,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$NotebooksTableFilterComposer get notebookId {
    final $$NotebooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableFilterComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> pageImagesRefs(
    Expression<bool> Function($$PageImagesTableFilterComposer f) f,
  ) {
    final $$PageImagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pageImages,
      getReferencedColumn: (t) => t.imageFileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PageImagesTableFilterComposer(
            $db: $db,
            $table: $db.pageImages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ImageFilesTableOrderingComposer
    extends Composer<_$AppDatabase, $ImageFilesTable> {
  $$ImageFilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NotebooksTableOrderingComposer get notebookId {
    final $$NotebooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableOrderingComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ImageFilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ImageFilesTable> {
  $$ImageFilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ImageFormat, String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$NotebooksTableAnnotationComposer get notebookId {
    final $$NotebooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableAnnotationComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> pageImagesRefs<T extends Object>(
    Expression<T> Function($$PageImagesTableAnnotationComposer a) f,
  ) {
    final $$PageImagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pageImages,
      getReferencedColumn: (t) => t.imageFileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PageImagesTableAnnotationComposer(
            $db: $db,
            $table: $db.pageImages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ImageFilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ImageFilesTable,
          ImageFileRow,
          $$ImageFilesTableFilterComposer,
          $$ImageFilesTableOrderingComposer,
          $$ImageFilesTableAnnotationComposer,
          $$ImageFilesTableCreateCompanionBuilder,
          $$ImageFilesTableUpdateCompanionBuilder,
          (ImageFileRow, $$ImageFilesTableReferences),
          ImageFileRow,
          PrefetchHooks Function({bool notebookId, bool pageImagesRefs})
        > {
  $$ImageFilesTableTableManager(_$AppDatabase db, $ImageFilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ImageFilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ImageFilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ImageFilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> notebookId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<ImageFormat> format = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ImageFilesCompanion(
                id: id,
                notebookId: notebookId,
                name: name,
                format: format,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String notebookId,
                required String name,
                required ImageFormat format,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ImageFilesCompanion.insert(
                id: id,
                notebookId: notebookId,
                name: name,
                format: format,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ImageFilesTable, ImageFileRow>(table),
                  $$ImageFilesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({notebookId = false, pageImagesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [if (pageImagesRefs) db.pageImages],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (notebookId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.notebookId,
                            referencedTable: $$ImageFilesTableReferences
                                ._notebookIdTable(db),
                            referencedColumn: $$ImageFilesTableReferences
                                ._notebookIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (pageImagesRefs)
                        await $_getPrefetchedDataByColumns<
                          ImageFileRow,
                          $ImageFilesTable,
                          PageImageRow,
                          $PageImagesTable
                        >(
                          currentTable: table,
                          referencedTable: $$ImageFilesTableReferences
                              ._pageImagesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ImageFilesTableReferences(
                                db,
                                table,
                                p0,
                              ).pageImagesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'image_file_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ImageFilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ImageFilesTable,
      ImageFileRow,
      $$ImageFilesTableFilterComposer,
      $$ImageFilesTableOrderingComposer,
      $$ImageFilesTableAnnotationComposer,
      $$ImageFilesTableCreateCompanionBuilder,
      $$ImageFilesTableUpdateCompanionBuilder,
      (ImageFileRow, $$ImageFilesTableReferences),
      ImageFileRow,
      PrefetchHooks Function({bool notebookId, bool pageImagesRefs})
    >;
typedef $$PageImagesTableCreateCompanionBuilder = PageImagesCompanion Function({
  required String id,
  required String pageId,
  required String imageFileId,
  required double x,
  required double y,
  required double width,
  required double height,
  Value<double> cropLeft,
  Value<double> cropTop,
  Value<double> cropRight,
  Value<double> cropBottom,
  Value<double> rotation,
  required DateTime addedAt,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$PageImagesTableUpdateCompanionBuilder = PageImagesCompanion Function({
  Value<String> id,
  Value<String> pageId,
  Value<String> imageFileId,
  Value<double> x,
  Value<double> y,
  Value<double> width,
  Value<double> height,
  Value<double> cropLeft,
  Value<double> cropTop,
  Value<double> cropRight,
  Value<double> cropBottom,
  Value<double> rotation,
  Value<DateTime> addedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$PageImagesTableReferences
    extends BaseReferences<_$AppDatabase, $PageImagesTable, PageImageRow> {
  $$PageImagesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PagesTable _pageIdTable(_$AppDatabase db) =>
      db.pages.createAlias('page_images__page_id__pages__id');

  $$PagesTableProcessedTableManager get pageId {
    final $_column = $_itemColumn<String>('page_id')!;

    final manager = $$PagesTableTableManager(
      $_db,
      $_db.pages,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_pageIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ImageFilesTable _imageFileIdTable(_$AppDatabase db) =>
      db.imageFiles.createAlias('page_images__image_file_id__image_files__id');

  $$ImageFilesTableProcessedTableManager get imageFileId {
    final $_column = $_itemColumn<String>('image_file_id')!;

    final manager = $$ImageFilesTableTableManager(
      $_db,
      $_db.imageFiles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_imageFileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PageImagesTableFilterComposer
    extends Composer<_$AppDatabase, $PageImagesTable> {
  $$PageImagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get x => $composableBuilder(
    column: $table.x,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get y => $composableBuilder(
    column: $table.y,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get cropLeft => $composableBuilder(
    column: $table.cropLeft,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get cropTop => $composableBuilder(
    column: $table.cropTop,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get cropRight => $composableBuilder(
    column: $table.cropRight,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get cropBottom => $composableBuilder(
    column: $table.cropBottom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rotation => $composableBuilder(
    column: $table.rotation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$PagesTableFilterComposer get pageId {
    final $$PagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pageId,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableFilterComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ImageFilesTableFilterComposer get imageFileId {
    final $$ImageFilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.imageFileId,
      referencedTable: $db.imageFiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ImageFilesTableFilterComposer(
            $db: $db,
            $table: $db.imageFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PageImagesTableOrderingComposer
    extends Composer<_$AppDatabase, $PageImagesTable> {
  $$PageImagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get x => $composableBuilder(
    column: $table.x,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get y => $composableBuilder(
    column: $table.y,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get cropLeft => $composableBuilder(
    column: $table.cropLeft,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get cropTop => $composableBuilder(
    column: $table.cropTop,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get cropRight => $composableBuilder(
    column: $table.cropRight,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get cropBottom => $composableBuilder(
    column: $table.cropBottom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rotation => $composableBuilder(
    column: $table.rotation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$PagesTableOrderingComposer get pageId {
    final $$PagesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pageId,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableOrderingComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ImageFilesTableOrderingComposer get imageFileId {
    final $$ImageFilesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.imageFileId,
      referencedTable: $db.imageFiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ImageFilesTableOrderingComposer(
            $db: $db,
            $table: $db.imageFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PageImagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PageImagesTable> {
  $$PageImagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<double> get x =>
      $composableBuilder(column: $table.x, builder: (column) => column);

  GeneratedColumn<double> get y =>
      $composableBuilder(column: $table.y, builder: (column) => column);

  GeneratedColumn<double> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<double> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<double> get cropLeft =>
      $composableBuilder(column: $table.cropLeft, builder: (column) => column);

  GeneratedColumn<double> get cropTop =>
      $composableBuilder(column: $table.cropTop, builder: (column) => column);

  GeneratedColumn<double> get cropRight =>
      $composableBuilder(column: $table.cropRight, builder: (column) => column);

  GeneratedColumn<double> get cropBottom => $composableBuilder(
    column: $table.cropBottom,
    builder: (column) => column,
  );

  GeneratedColumn<double> get rotation =>
      $composableBuilder(column: $table.rotation, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$PagesTableAnnotationComposer get pageId {
    final $$PagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pageId,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableAnnotationComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ImageFilesTableAnnotationComposer get imageFileId {
    final $$ImageFilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.imageFileId,
      referencedTable: $db.imageFiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ImageFilesTableAnnotationComposer(
            $db: $db,
            $table: $db.imageFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PageImagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PageImagesTable,
          PageImageRow,
          $$PageImagesTableFilterComposer,
          $$PageImagesTableOrderingComposer,
          $$PageImagesTableAnnotationComposer,
          $$PageImagesTableCreateCompanionBuilder,
          $$PageImagesTableUpdateCompanionBuilder,
          (PageImageRow, $$PageImagesTableReferences),
          PageImageRow,
          PrefetchHooks Function({bool pageId, bool imageFileId})
        > {
  $$PageImagesTableTableManager(_$AppDatabase db, $PageImagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PageImagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PageImagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PageImagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> pageId = const Value.absent(),
                Value<String> imageFileId = const Value.absent(),
                Value<double> x = const Value.absent(),
                Value<double> y = const Value.absent(),
                Value<double> width = const Value.absent(),
                Value<double> height = const Value.absent(),
                Value<double> cropLeft = const Value.absent(),
                Value<double> cropTop = const Value.absent(),
                Value<double> cropRight = const Value.absent(),
                Value<double> cropBottom = const Value.absent(),
                Value<double> rotation = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PageImagesCompanion(
                id: id,
                pageId: pageId,
                imageFileId: imageFileId,
                x: x,
                y: y,
                width: width,
                height: height,
                cropLeft: cropLeft,
                cropTop: cropTop,
                cropRight: cropRight,
                cropBottom: cropBottom,
                rotation: rotation,
                addedAt: addedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String pageId,
                required String imageFileId,
                required double x,
                required double y,
                required double width,
                required double height,
                Value<double> cropLeft = const Value.absent(),
                Value<double> cropTop = const Value.absent(),
                Value<double> cropRight = const Value.absent(),
                Value<double> cropBottom = const Value.absent(),
                Value<double> rotation = const Value.absent(),
                required DateTime addedAt,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PageImagesCompanion.insert(
                id: id,
                pageId: pageId,
                imageFileId: imageFileId,
                x: x,
                y: y,
                width: width,
                height: height,
                cropLeft: cropLeft,
                cropTop: cropTop,
                cropRight: cropRight,
                cropBottom: cropBottom,
                rotation: rotation,
                addedAt: addedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PageImagesTable, PageImageRow>(table),
                  $$PageImagesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({pageId = false, imageFileId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (pageId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.pageId,
                        referencedTable: $$PageImagesTableReferences
                            ._pageIdTable(db),
                        referencedColumn: $$PageImagesTableReferences
                            ._pageIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (imageFileId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.imageFileId,
                        referencedTable: $$PageImagesTableReferences
                            ._imageFileIdTable(db),
                        referencedColumn: $$PageImagesTableReferences
                            ._imageFileIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PageImagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PageImagesTable,
      PageImageRow,
      $$PageImagesTableFilterComposer,
      $$PageImagesTableOrderingComposer,
      $$PageImagesTableAnnotationComposer,
      $$PageImagesTableCreateCompanionBuilder,
      $$PageImagesTableUpdateCompanionBuilder,
      (PageImageRow, $$PageImagesTableReferences),
      PageImageRow,
      PrefetchHooks Function({bool pageId, bool imageFileId})
    >;
typedef $$PageTextsTableCreateCompanionBuilder = PageTextsCompanion Function({
  required String id,
  required String pageId,
  required String content,
  Value<String?> font,
  required double fontSize,
  required int color,
  required double x,
  required double y,
  required double width,
  required double height,
  Value<double> rotation,
  Value<String?> link,
  Value<String?> tableLook,
  Value<String?> look,
  required DateTime addedAt,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$PageTextsTableUpdateCompanionBuilder = PageTextsCompanion Function({
  Value<String> id,
  Value<String> pageId,
  Value<String> content,
  Value<String?> font,
  Value<double> fontSize,
  Value<int> color,
  Value<double> x,
  Value<double> y,
  Value<double> width,
  Value<double> height,
  Value<double> rotation,
  Value<String?> link,
  Value<String?> tableLook,
  Value<String?> look,
  Value<DateTime> addedAt,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$PageTextsTableReferences
    extends BaseReferences<_$AppDatabase, $PageTextsTable, PageTextRow> {
  $$PageTextsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PagesTable _pageIdTable(_$AppDatabase db) =>
      db.pages.createAlias('page_texts__page_id__pages__id');

  $$PagesTableProcessedTableManager get pageId {
    final $_column = $_itemColumn<String>('page_id')!;

    final manager = $$PagesTableTableManager(
      $_db,
      $_db.pages,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_pageIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PageTextsTableFilterComposer
    extends Composer<_$AppDatabase, $PageTextsTable> {
  $$PageTextsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get font => $composableBuilder(
    column: $table.font,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get fontSize => $composableBuilder(
    column: $table.fontSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get x => $composableBuilder(
    column: $table.x,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get y => $composableBuilder(
    column: $table.y,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rotation => $composableBuilder(
    column: $table.rotation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tableLook => $composableBuilder(
    column: $table.tableLook,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get look => $composableBuilder(
    column: $table.look,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$PagesTableFilterComposer get pageId {
    final $$PagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pageId,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableFilterComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PageTextsTableOrderingComposer
    extends Composer<_$AppDatabase, $PageTextsTable> {
  $$PageTextsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get font => $composableBuilder(
    column: $table.font,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get fontSize => $composableBuilder(
    column: $table.fontSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get x => $composableBuilder(
    column: $table.x,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get y => $composableBuilder(
    column: $table.y,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rotation => $composableBuilder(
    column: $table.rotation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tableLook => $composableBuilder(
    column: $table.tableLook,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get look => $composableBuilder(
    column: $table.look,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$PagesTableOrderingComposer get pageId {
    final $$PagesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pageId,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableOrderingComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PageTextsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PageTextsTable> {
  $$PageTextsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<String> get font =>
      $composableBuilder(column: $table.font, builder: (column) => column);

  GeneratedColumn<double> get fontSize =>
      $composableBuilder(column: $table.fontSize, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<double> get x =>
      $composableBuilder(column: $table.x, builder: (column) => column);

  GeneratedColumn<double> get y =>
      $composableBuilder(column: $table.y, builder: (column) => column);

  GeneratedColumn<double> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<double> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<double> get rotation =>
      $composableBuilder(column: $table.rotation, builder: (column) => column);

  GeneratedColumn<String> get link =>
      $composableBuilder(column: $table.link, builder: (column) => column);

  GeneratedColumn<String> get tableLook =>
      $composableBuilder(column: $table.tableLook, builder: (column) => column);

  GeneratedColumn<String> get look =>
      $composableBuilder(column: $table.look, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$PagesTableAnnotationComposer get pageId {
    final $$PagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pageId,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableAnnotationComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PageTextsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PageTextsTable,
          PageTextRow,
          $$PageTextsTableFilterComposer,
          $$PageTextsTableOrderingComposer,
          $$PageTextsTableAnnotationComposer,
          $$PageTextsTableCreateCompanionBuilder,
          $$PageTextsTableUpdateCompanionBuilder,
          (PageTextRow, $$PageTextsTableReferences),
          PageTextRow,
          PrefetchHooks Function({bool pageId})
        > {
  $$PageTextsTableTableManager(_$AppDatabase db, $PageTextsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PageTextsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PageTextsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PageTextsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> pageId = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<String?> font = const Value.absent(),
                Value<double> fontSize = const Value.absent(),
                Value<int> color = const Value.absent(),
                Value<double> x = const Value.absent(),
                Value<double> y = const Value.absent(),
                Value<double> width = const Value.absent(),
                Value<double> height = const Value.absent(),
                Value<double> rotation = const Value.absent(),
                Value<String?> link = const Value.absent(),
                Value<String?> tableLook = const Value.absent(),
                Value<String?> look = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PageTextsCompanion(
                id: id,
                pageId: pageId,
                content: content,
                font: font,
                fontSize: fontSize,
                color: color,
                x: x,
                y: y,
                width: width,
                height: height,
                rotation: rotation,
                link: link,
                tableLook: tableLook,
                look: look,
                addedAt: addedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String pageId,
                required String content,
                Value<String?> font = const Value.absent(),
                required double fontSize,
                required int color,
                required double x,
                required double y,
                required double width,
                required double height,
                Value<double> rotation = const Value.absent(),
                Value<String?> link = const Value.absent(),
                Value<String?> tableLook = const Value.absent(),
                Value<String?> look = const Value.absent(),
                required DateTime addedAt,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PageTextsCompanion.insert(
                id: id,
                pageId: pageId,
                content: content,
                font: font,
                fontSize: fontSize,
                color: color,
                x: x,
                y: y,
                width: width,
                height: height,
                rotation: rotation,
                link: link,
                tableLook: tableLook,
                look: look,
                addedAt: addedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PageTextsTable, PageTextRow>(table),
                  $$PageTextsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({pageId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (pageId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.pageId,
                        referencedTable: $$PageTextsTableReferences
                            ._pageIdTable(db),
                        referencedColumn: $$PageTextsTableReferences
                            ._pageIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PageTextsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PageTextsTable,
      PageTextRow,
      $$PageTextsTableFilterComposer,
      $$PageTextsTableOrderingComposer,
      $$PageTextsTableAnnotationComposer,
      $$PageTextsTableCreateCompanionBuilder,
      $$PageTextsTableUpdateCompanionBuilder,
      (PageTextRow, $$PageTextsTableReferences),
      PageTextRow,
      PrefetchHooks Function({bool pageId})
    >;
typedef $$RecordingsTableCreateCompanionBuilder = RecordingsCompanion Function({
  required String id,
  required String notebookId,
  required DateTime startedAt,
  Value<int?> durationMs,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$RecordingsTableUpdateCompanionBuilder = RecordingsCompanion Function({
  Value<String> id,
  Value<String> notebookId,
  Value<DateTime> startedAt,
  Value<int?> durationMs,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$RecordingsTableReferences
    extends BaseReferences<_$AppDatabase, $RecordingsTable, RecordingRow> {
  $$RecordingsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NotebooksTable _notebookIdTable(_$AppDatabase db) =>
      db.notebooks.createAlias('recordings__notebook_id__notebooks__id');

  $$NotebooksTableProcessedTableManager get notebookId {
    final $_column = $_itemColumn<String>('notebook_id')!;

    final manager = $$NotebooksTableTableManager(
      $_db,
      $_db.notebooks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_notebookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$RecordingsTableFilterComposer
    extends Composer<_$AppDatabase, $RecordingsTable> {
  $$RecordingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$NotebooksTableFilterComposer get notebookId {
    final $$NotebooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableFilterComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RecordingsTableOrderingComposer
    extends Composer<_$AppDatabase, $RecordingsTable> {
  $$RecordingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NotebooksTableOrderingComposer get notebookId {
    final $$NotebooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableOrderingComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RecordingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecordingsTable> {
  $$RecordingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$NotebooksTableAnnotationComposer get notebookId {
    final $$NotebooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableAnnotationComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RecordingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecordingsTable,
          RecordingRow,
          $$RecordingsTableFilterComposer,
          $$RecordingsTableOrderingComposer,
          $$RecordingsTableAnnotationComposer,
          $$RecordingsTableCreateCompanionBuilder,
          $$RecordingsTableUpdateCompanionBuilder,
          (RecordingRow, $$RecordingsTableReferences),
          RecordingRow,
          PrefetchHooks Function({bool notebookId})
        > {
  $$RecordingsTableTableManager(_$AppDatabase db, $RecordingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> notebookId = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordingsCompanion(
                id: id,
                notebookId: notebookId,
                startedAt: startedAt,
                durationMs: durationMs,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String notebookId,
                required DateTime startedAt,
                Value<int?> durationMs = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => RecordingsCompanion.insert(
                id: id,
                notebookId: notebookId,
                startedAt: startedAt,
                durationMs: durationMs,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecordingsTable, RecordingRow>(table),
                  $$RecordingsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({notebookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (notebookId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.notebookId,
                        referencedTable: $$RecordingsTableReferences
                            ._notebookIdTable(db),
                        referencedColumn: $$RecordingsTableReferences
                            ._notebookIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$RecordingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecordingsTable,
      RecordingRow,
      $$RecordingsTableFilterComposer,
      $$RecordingsTableOrderingComposer,
      $$RecordingsTableAnnotationComposer,
      $$RecordingsTableCreateCompanionBuilder,
      $$RecordingsTableUpdateCompanionBuilder,
      (RecordingRow, $$RecordingsTableReferences),
      RecordingRow,
      PrefetchHooks Function({bool notebookId})
    >;
typedef $$SettingsTableCreateCompanionBuilder = SettingsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$SettingsTableUpdateCompanionBuilder = SettingsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$SettingsTableFilterComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettingsTable,
          SettingRow,
          $$SettingsTableFilterComposer,
          $$SettingsTableOrderingComposer,
          $$SettingsTableAnnotationComposer,
          $$SettingsTableCreateCompanionBuilder,
          $$SettingsTableUpdateCompanionBuilder,
          (
            SettingRow,
            BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>,
          ),
          SettingRow,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableManager(_$AppDatabase db, $SettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => SettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => SettingsCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTable, SettingRow>(table),
                  BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettingsTable,
      SettingRow,
      $$SettingsTableFilterComposer,
      $$SettingsTableOrderingComposer,
      $$SettingsTableAnnotationComposer,
      $$SettingsTableCreateCompanionBuilder,
      $$SettingsTableUpdateCompanionBuilder,
      (SettingRow, BaseReferences<_$AppDatabase, $SettingsTable, SettingRow>),
      SettingRow,
      PrefetchHooks Function()
    >;
typedef $$StickersTableCreateCompanionBuilder = StickersCompanion Function({
  required String id,
  required double width,
  required double height,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$StickersTableUpdateCompanionBuilder = StickersCompanion Function({
  Value<String> id,
  Value<double> width,
  Value<double> height,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$StickersTableReferences
    extends BaseReferences<_$AppDatabase, $StickersTable, StickerRow> {
  $$StickersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$StickerStrokesTable, List<StickerStrokeRow>>
  _stickerStrokesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.stickerStrokes,
    aliasName: 'stickers__id__sticker_strokes__sticker_id',
  );

  $$StickerStrokesTableProcessedTableManager get stickerStrokesRefs {
    final manager = $$StickerStrokesTableTableManager(
      $_db,
      $_db.stickerStrokes,
    ).filter((f) => f.stickerId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_stickerStrokesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$StickerImagesTable, List<StickerImageRow>>
  _stickerImagesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.stickerImages,
    aliasName: 'stickers__id__sticker_images__sticker_id',
  );

  $$StickerImagesTableProcessedTableManager get stickerImagesRefs {
    final manager = $$StickerImagesTableTableManager(
      $_db,
      $_db.stickerImages,
    ).filter((f) => f.stickerId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_stickerImagesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$StickerTextsTable, List<StickerTextRow>>
  _stickerTextsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.stickerTexts,
    aliasName: 'stickers__id__sticker_texts__sticker_id',
  );

  $$StickerTextsTableProcessedTableManager get stickerTextsRefs {
    final manager = $$StickerTextsTableTableManager(
      $_db,
      $_db.stickerTexts,
    ).filter((f) => f.stickerId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_stickerTextsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$StickersTableFilterComposer
    extends Composer<_$AppDatabase, $StickersTable> {
  $$StickersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> stickerStrokesRefs(
    Expression<bool> Function($$StickerStrokesTableFilterComposer f) f,
  ) {
    final $$StickerStrokesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.stickerStrokes,
      getReferencedColumn: (t) => t.stickerId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickerStrokesTableFilterComposer(
            $db: $db,
            $table: $db.stickerStrokes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> stickerImagesRefs(
    Expression<bool> Function($$StickerImagesTableFilterComposer f) f,
  ) {
    final $$StickerImagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.stickerImages,
      getReferencedColumn: (t) => t.stickerId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickerImagesTableFilterComposer(
            $db: $db,
            $table: $db.stickerImages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> stickerTextsRefs(
    Expression<bool> Function($$StickerTextsTableFilterComposer f) f,
  ) {
    final $$StickerTextsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.stickerTexts,
      getReferencedColumn: (t) => t.stickerId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickerTextsTableFilterComposer(
            $db: $db,
            $table: $db.stickerTexts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$StickersTableOrderingComposer
    extends Composer<_$AppDatabase, $StickersTable> {
  $$StickersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StickersTableAnnotationComposer
    extends Composer<_$AppDatabase, $StickersTable> {
  $$StickersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<double> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<double> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> stickerStrokesRefs<T extends Object>(
    Expression<T> Function($$StickerStrokesTableAnnotationComposer a) f,
  ) {
    final $$StickerStrokesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.stickerStrokes,
      getReferencedColumn: (t) => t.stickerId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickerStrokesTableAnnotationComposer(
            $db: $db,
            $table: $db.stickerStrokes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> stickerImagesRefs<T extends Object>(
    Expression<T> Function($$StickerImagesTableAnnotationComposer a) f,
  ) {
    final $$StickerImagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.stickerImages,
      getReferencedColumn: (t) => t.stickerId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickerImagesTableAnnotationComposer(
            $db: $db,
            $table: $db.stickerImages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> stickerTextsRefs<T extends Object>(
    Expression<T> Function($$StickerTextsTableAnnotationComposer a) f,
  ) {
    final $$StickerTextsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.stickerTexts,
      getReferencedColumn: (t) => t.stickerId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickerTextsTableAnnotationComposer(
            $db: $db,
            $table: $db.stickerTexts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$StickersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StickersTable,
          StickerRow,
          $$StickersTableFilterComposer,
          $$StickersTableOrderingComposer,
          $$StickersTableAnnotationComposer,
          $$StickersTableCreateCompanionBuilder,
          $$StickersTableUpdateCompanionBuilder,
          (StickerRow, $$StickersTableReferences),
          StickerRow,
          PrefetchHooks Function({
            bool stickerStrokesRefs,
            bool stickerImagesRefs,
            bool stickerTextsRefs,
          })
        > {
  $$StickersTableTableManager(_$AppDatabase db, $StickersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StickersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StickersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StickersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<double> width = const Value.absent(),
                Value<double> height = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StickersCompanion(
                id: id,
                width: width,
                height: height,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required double width,
                required double height,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => StickersCompanion.insert(
                id: id,
                width: width,
                height: height,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StickersTable, StickerRow>(table),
                  $$StickersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                stickerStrokesRefs = false,
                stickerImagesRefs = false,
                stickerTextsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (stickerStrokesRefs) db.stickerStrokes,
                    if (stickerImagesRefs) db.stickerImages,
                    if (stickerTextsRefs) db.stickerTexts,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (stickerStrokesRefs)
                        await $_getPrefetchedDataByColumns<
                          StickerRow,
                          $StickersTable,
                          StickerStrokeRow,
                          $StickerStrokesTable
                        >(
                          currentTable: table,
                          referencedTable: $$StickersTableReferences
                              ._stickerStrokesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$StickersTableReferences(
                                db,
                                table,
                                p0,
                              ).stickerStrokesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'sticker_id',
                          typedResults: items,
                        ),
                      if (stickerImagesRefs)
                        await $_getPrefetchedDataByColumns<
                          StickerRow,
                          $StickersTable,
                          StickerImageRow,
                          $StickerImagesTable
                        >(
                          currentTable: table,
                          referencedTable: $$StickersTableReferences
                              ._stickerImagesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$StickersTableReferences(
                                db,
                                table,
                                p0,
                              ).stickerImagesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'sticker_id',
                          typedResults: items,
                        ),
                      if (stickerTextsRefs)
                        await $_getPrefetchedDataByColumns<
                          StickerRow,
                          $StickersTable,
                          StickerTextRow,
                          $StickerTextsTable
                        >(
                          currentTable: table,
                          referencedTable: $$StickersTableReferences
                              ._stickerTextsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$StickersTableReferences(
                                db,
                                table,
                                p0,
                              ).stickerTextsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'sticker_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$StickersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StickersTable,
      StickerRow,
      $$StickersTableFilterComposer,
      $$StickersTableOrderingComposer,
      $$StickersTableAnnotationComposer,
      $$StickersTableCreateCompanionBuilder,
      $$StickersTableUpdateCompanionBuilder,
      (StickerRow, $$StickersTableReferences),
      StickerRow,
      PrefetchHooks Function({
        bool stickerStrokesRefs,
        bool stickerImagesRefs,
        bool stickerTextsRefs,
      })
    >;
typedef $$StickerStrokesTableCreateCompanionBuilder =
    StickerStrokesCompanion Function({
      required String id,
      required String stickerId,
      required int position,
      required StrokeTool tool,
      required int color,
      required double width,
      required List<StrokePoint> points,
      Value<String?> pattern,
      Value<double> roundEnds,
      Value<int> rowid,
    });
typedef $$StickerStrokesTableUpdateCompanionBuilder =
    StickerStrokesCompanion Function({
      Value<String> id,
      Value<String> stickerId,
      Value<int> position,
      Value<StrokeTool> tool,
      Value<int> color,
      Value<double> width,
      Value<List<StrokePoint>> points,
      Value<String?> pattern,
      Value<double> roundEnds,
      Value<int> rowid,
    });

final class $$StickerStrokesTableReferences
    extends
        BaseReferences<_$AppDatabase, $StickerStrokesTable, StickerStrokeRow> {
  $$StickerStrokesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $StickersTable _stickerIdTable(_$AppDatabase db) =>
      db.stickers.createAlias('sticker_strokes__sticker_id__stickers__id');

  $$StickersTableProcessedTableManager get stickerId {
    final $_column = $_itemColumn<String>('sticker_id')!;

    final manager = $$StickersTableTableManager(
      $_db,
      $_db.stickers,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_stickerIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$StickerStrokesTableFilterComposer
    extends Composer<_$AppDatabase, $StickerStrokesTable> {
  $$StickerStrokesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<StrokeTool, StrokeTool, String> get tool =>
      $composableBuilder(
        column: $table.tool,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<
    List<StrokePoint>,
    List<StrokePoint>,
    Uint8List
  >
  get points => $composableBuilder(
    column: $table.points,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get roundEnds => $composableBuilder(
    column: $table.roundEnds,
    builder: (column) => ColumnFilters(column),
  );

  $$StickersTableFilterComposer get stickerId {
    final $$StickersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.stickerId,
      referencedTable: $db.stickers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickersTableFilterComposer(
            $db: $db,
            $table: $db.stickers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StickerStrokesTableOrderingComposer
    extends Composer<_$AppDatabase, $StickerStrokesTable> {
  $$StickerStrokesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tool => $composableBuilder(
    column: $table.tool,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get points => $composableBuilder(
    column: $table.points,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get roundEnds => $composableBuilder(
    column: $table.roundEnds,
    builder: (column) => ColumnOrderings(column),
  );

  $$StickersTableOrderingComposer get stickerId {
    final $$StickersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.stickerId,
      referencedTable: $db.stickers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickersTableOrderingComposer(
            $db: $db,
            $table: $db.stickers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StickerStrokesTableAnnotationComposer
    extends Composer<_$AppDatabase, $StickerStrokesTable> {
  $$StickerStrokesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumnWithTypeConverter<StrokeTool, String> get tool =>
      $composableBuilder(column: $table.tool, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<double> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumnWithTypeConverter<List<StrokePoint>, Uint8List> get points =>
      $composableBuilder(column: $table.points, builder: (column) => column);

  GeneratedColumn<String> get pattern =>
      $composableBuilder(column: $table.pattern, builder: (column) => column);

  GeneratedColumn<double> get roundEnds =>
      $composableBuilder(column: $table.roundEnds, builder: (column) => column);

  $$StickersTableAnnotationComposer get stickerId {
    final $$StickersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.stickerId,
      referencedTable: $db.stickers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickersTableAnnotationComposer(
            $db: $db,
            $table: $db.stickers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StickerStrokesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StickerStrokesTable,
          StickerStrokeRow,
          $$StickerStrokesTableFilterComposer,
          $$StickerStrokesTableOrderingComposer,
          $$StickerStrokesTableAnnotationComposer,
          $$StickerStrokesTableCreateCompanionBuilder,
          $$StickerStrokesTableUpdateCompanionBuilder,
          (StickerStrokeRow, $$StickerStrokesTableReferences),
          StickerStrokeRow,
          PrefetchHooks Function({bool stickerId})
        > {
  $$StickerStrokesTableTableManager(
    _$AppDatabase db,
    $StickerStrokesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StickerStrokesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StickerStrokesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StickerStrokesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> stickerId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<StrokeTool> tool = const Value.absent(),
                Value<int> color = const Value.absent(),
                Value<double> width = const Value.absent(),
                Value<List<StrokePoint>> points = const Value.absent(),
                Value<String?> pattern = const Value.absent(),
                Value<double> roundEnds = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StickerStrokesCompanion(
                id: id,
                stickerId: stickerId,
                position: position,
                tool: tool,
                color: color,
                width: width,
                points: points,
                pattern: pattern,
                roundEnds: roundEnds,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String stickerId,
                required int position,
                required StrokeTool tool,
                required int color,
                required double width,
                required List<StrokePoint> points,
                Value<String?> pattern = const Value.absent(),
                Value<double> roundEnds = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StickerStrokesCompanion.insert(
                id: id,
                stickerId: stickerId,
                position: position,
                tool: tool,
                color: color,
                width: width,
                points: points,
                pattern: pattern,
                roundEnds: roundEnds,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StickerStrokesTable, StickerStrokeRow>(table),
                  $$StickerStrokesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({stickerId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (stickerId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.stickerId,
                        referencedTable: $$StickerStrokesTableReferences
                            ._stickerIdTable(db),
                        referencedColumn: $$StickerStrokesTableReferences
                            ._stickerIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$StickerStrokesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StickerStrokesTable,
      StickerStrokeRow,
      $$StickerStrokesTableFilterComposer,
      $$StickerStrokesTableOrderingComposer,
      $$StickerStrokesTableAnnotationComposer,
      $$StickerStrokesTableCreateCompanionBuilder,
      $$StickerStrokesTableUpdateCompanionBuilder,
      (StickerStrokeRow, $$StickerStrokesTableReferences),
      StickerStrokeRow,
      PrefetchHooks Function({bool stickerId})
    >;
typedef $$StickerImagesTableCreateCompanionBuilder =
    StickerImagesCompanion Function({
      required String id,
      required String stickerId,
      required int position,
      required String name,
      required ImageFormat format,
      required double x,
      required double y,
      required double width,
      required double height,
      Value<double> cropLeft,
      Value<double> cropTop,
      Value<double> cropRight,
      Value<double> cropBottom,
      Value<double> rotation,
      Value<int> rowid,
    });
typedef $$StickerImagesTableUpdateCompanionBuilder =
    StickerImagesCompanion Function({
      Value<String> id,
      Value<String> stickerId,
      Value<int> position,
      Value<String> name,
      Value<ImageFormat> format,
      Value<double> x,
      Value<double> y,
      Value<double> width,
      Value<double> height,
      Value<double> cropLeft,
      Value<double> cropTop,
      Value<double> cropRight,
      Value<double> cropBottom,
      Value<double> rotation,
      Value<int> rowid,
    });

final class $$StickerImagesTableReferences
    extends
        BaseReferences<_$AppDatabase, $StickerImagesTable, StickerImageRow> {
  $$StickerImagesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $StickersTable _stickerIdTable(_$AppDatabase db) =>
      db.stickers.createAlias('sticker_images__sticker_id__stickers__id');

  $$StickersTableProcessedTableManager get stickerId {
    final $_column = $_itemColumn<String>('sticker_id')!;

    final manager = $$StickersTableTableManager(
      $_db,
      $_db.stickers,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_stickerIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$StickerImagesTableFilterComposer
    extends Composer<_$AppDatabase, $StickerImagesTable> {
  $$StickerImagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ImageFormat, ImageFormat, String> get format =>
      $composableBuilder(
        column: $table.format,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<double> get x => $composableBuilder(
    column: $table.x,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get y => $composableBuilder(
    column: $table.y,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get cropLeft => $composableBuilder(
    column: $table.cropLeft,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get cropTop => $composableBuilder(
    column: $table.cropTop,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get cropRight => $composableBuilder(
    column: $table.cropRight,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get cropBottom => $composableBuilder(
    column: $table.cropBottom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rotation => $composableBuilder(
    column: $table.rotation,
    builder: (column) => ColumnFilters(column),
  );

  $$StickersTableFilterComposer get stickerId {
    final $$StickersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.stickerId,
      referencedTable: $db.stickers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickersTableFilterComposer(
            $db: $db,
            $table: $db.stickers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StickerImagesTableOrderingComposer
    extends Composer<_$AppDatabase, $StickerImagesTable> {
  $$StickerImagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get x => $composableBuilder(
    column: $table.x,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get y => $composableBuilder(
    column: $table.y,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get cropLeft => $composableBuilder(
    column: $table.cropLeft,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get cropTop => $composableBuilder(
    column: $table.cropTop,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get cropRight => $composableBuilder(
    column: $table.cropRight,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get cropBottom => $composableBuilder(
    column: $table.cropBottom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rotation => $composableBuilder(
    column: $table.rotation,
    builder: (column) => ColumnOrderings(column),
  );

  $$StickersTableOrderingComposer get stickerId {
    final $$StickersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.stickerId,
      referencedTable: $db.stickers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickersTableOrderingComposer(
            $db: $db,
            $table: $db.stickers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StickerImagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $StickerImagesTable> {
  $$StickerImagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ImageFormat, String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<double> get x =>
      $composableBuilder(column: $table.x, builder: (column) => column);

  GeneratedColumn<double> get y =>
      $composableBuilder(column: $table.y, builder: (column) => column);

  GeneratedColumn<double> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<double> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<double> get cropLeft =>
      $composableBuilder(column: $table.cropLeft, builder: (column) => column);

  GeneratedColumn<double> get cropTop =>
      $composableBuilder(column: $table.cropTop, builder: (column) => column);

  GeneratedColumn<double> get cropRight =>
      $composableBuilder(column: $table.cropRight, builder: (column) => column);

  GeneratedColumn<double> get cropBottom => $composableBuilder(
    column: $table.cropBottom,
    builder: (column) => column,
  );

  GeneratedColumn<double> get rotation =>
      $composableBuilder(column: $table.rotation, builder: (column) => column);

  $$StickersTableAnnotationComposer get stickerId {
    final $$StickersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.stickerId,
      referencedTable: $db.stickers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickersTableAnnotationComposer(
            $db: $db,
            $table: $db.stickers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StickerImagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StickerImagesTable,
          StickerImageRow,
          $$StickerImagesTableFilterComposer,
          $$StickerImagesTableOrderingComposer,
          $$StickerImagesTableAnnotationComposer,
          $$StickerImagesTableCreateCompanionBuilder,
          $$StickerImagesTableUpdateCompanionBuilder,
          (StickerImageRow, $$StickerImagesTableReferences),
          StickerImageRow,
          PrefetchHooks Function({bool stickerId})
        > {
  $$StickerImagesTableTableManager(_$AppDatabase db, $StickerImagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StickerImagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StickerImagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StickerImagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> stickerId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<ImageFormat> format = const Value.absent(),
                Value<double> x = const Value.absent(),
                Value<double> y = const Value.absent(),
                Value<double> width = const Value.absent(),
                Value<double> height = const Value.absent(),
                Value<double> cropLeft = const Value.absent(),
                Value<double> cropTop = const Value.absent(),
                Value<double> cropRight = const Value.absent(),
                Value<double> cropBottom = const Value.absent(),
                Value<double> rotation = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StickerImagesCompanion(
                id: id,
                stickerId: stickerId,
                position: position,
                name: name,
                format: format,
                x: x,
                y: y,
                width: width,
                height: height,
                cropLeft: cropLeft,
                cropTop: cropTop,
                cropRight: cropRight,
                cropBottom: cropBottom,
                rotation: rotation,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String stickerId,
                required int position,
                required String name,
                required ImageFormat format,
                required double x,
                required double y,
                required double width,
                required double height,
                Value<double> cropLeft = const Value.absent(),
                Value<double> cropTop = const Value.absent(),
                Value<double> cropRight = const Value.absent(),
                Value<double> cropBottom = const Value.absent(),
                Value<double> rotation = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StickerImagesCompanion.insert(
                id: id,
                stickerId: stickerId,
                position: position,
                name: name,
                format: format,
                x: x,
                y: y,
                width: width,
                height: height,
                cropLeft: cropLeft,
                cropTop: cropTop,
                cropRight: cropRight,
                cropBottom: cropBottom,
                rotation: rotation,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StickerImagesTable, StickerImageRow>(table),
                  $$StickerImagesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({stickerId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (stickerId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.stickerId,
                        referencedTable: $$StickerImagesTableReferences
                            ._stickerIdTable(db),
                        referencedColumn: $$StickerImagesTableReferences
                            ._stickerIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$StickerImagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StickerImagesTable,
      StickerImageRow,
      $$StickerImagesTableFilterComposer,
      $$StickerImagesTableOrderingComposer,
      $$StickerImagesTableAnnotationComposer,
      $$StickerImagesTableCreateCompanionBuilder,
      $$StickerImagesTableUpdateCompanionBuilder,
      (StickerImageRow, $$StickerImagesTableReferences),
      StickerImageRow,
      PrefetchHooks Function({bool stickerId})
    >;
typedef $$StickerTextsTableCreateCompanionBuilder =
    StickerTextsCompanion Function({
      required String id,
      required String stickerId,
      required int position,
      required String content,
      Value<String?> font,
      required double fontSize,
      required int color,
      required double x,
      required double y,
      required double width,
      required double height,
      Value<double> rotation,
      Value<String?> link,
      Value<String?> tableLook,
      Value<String?> look,
      Value<int> rowid,
    });
typedef $$StickerTextsTableUpdateCompanionBuilder =
    StickerTextsCompanion Function({
      Value<String> id,
      Value<String> stickerId,
      Value<int> position,
      Value<String> content,
      Value<String?> font,
      Value<double> fontSize,
      Value<int> color,
      Value<double> x,
      Value<double> y,
      Value<double> width,
      Value<double> height,
      Value<double> rotation,
      Value<String?> link,
      Value<String?> tableLook,
      Value<String?> look,
      Value<int> rowid,
    });

final class $$StickerTextsTableReferences
    extends BaseReferences<_$AppDatabase, $StickerTextsTable, StickerTextRow> {
  $$StickerTextsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $StickersTable _stickerIdTable(_$AppDatabase db) =>
      db.stickers.createAlias('sticker_texts__sticker_id__stickers__id');

  $$StickersTableProcessedTableManager get stickerId {
    final $_column = $_itemColumn<String>('sticker_id')!;

    final manager = $$StickersTableTableManager(
      $_db,
      $_db.stickers,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_stickerIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$StickerTextsTableFilterComposer
    extends Composer<_$AppDatabase, $StickerTextsTable> {
  $$StickerTextsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get font => $composableBuilder(
    column: $table.font,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get fontSize => $composableBuilder(
    column: $table.fontSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get x => $composableBuilder(
    column: $table.x,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get y => $composableBuilder(
    column: $table.y,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rotation => $composableBuilder(
    column: $table.rotation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tableLook => $composableBuilder(
    column: $table.tableLook,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get look => $composableBuilder(
    column: $table.look,
    builder: (column) => ColumnFilters(column),
  );

  $$StickersTableFilterComposer get stickerId {
    final $$StickersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.stickerId,
      referencedTable: $db.stickers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickersTableFilterComposer(
            $db: $db,
            $table: $db.stickers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StickerTextsTableOrderingComposer
    extends Composer<_$AppDatabase, $StickerTextsTable> {
  $$StickerTextsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get font => $composableBuilder(
    column: $table.font,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get fontSize => $composableBuilder(
    column: $table.fontSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get x => $composableBuilder(
    column: $table.x,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get y => $composableBuilder(
    column: $table.y,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rotation => $composableBuilder(
    column: $table.rotation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tableLook => $composableBuilder(
    column: $table.tableLook,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get look => $composableBuilder(
    column: $table.look,
    builder: (column) => ColumnOrderings(column),
  );

  $$StickersTableOrderingComposer get stickerId {
    final $$StickersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.stickerId,
      referencedTable: $db.stickers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickersTableOrderingComposer(
            $db: $db,
            $table: $db.stickers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StickerTextsTableAnnotationComposer
    extends Composer<_$AppDatabase, $StickerTextsTable> {
  $$StickerTextsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<String> get font =>
      $composableBuilder(column: $table.font, builder: (column) => column);

  GeneratedColumn<double> get fontSize =>
      $composableBuilder(column: $table.fontSize, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<double> get x =>
      $composableBuilder(column: $table.x, builder: (column) => column);

  GeneratedColumn<double> get y =>
      $composableBuilder(column: $table.y, builder: (column) => column);

  GeneratedColumn<double> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<double> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<double> get rotation =>
      $composableBuilder(column: $table.rotation, builder: (column) => column);

  GeneratedColumn<String> get link =>
      $composableBuilder(column: $table.link, builder: (column) => column);

  GeneratedColumn<String> get tableLook =>
      $composableBuilder(column: $table.tableLook, builder: (column) => column);

  GeneratedColumn<String> get look =>
      $composableBuilder(column: $table.look, builder: (column) => column);

  $$StickersTableAnnotationComposer get stickerId {
    final $$StickersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.stickerId,
      referencedTable: $db.stickers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StickersTableAnnotationComposer(
            $db: $db,
            $table: $db.stickers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StickerTextsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StickerTextsTable,
          StickerTextRow,
          $$StickerTextsTableFilterComposer,
          $$StickerTextsTableOrderingComposer,
          $$StickerTextsTableAnnotationComposer,
          $$StickerTextsTableCreateCompanionBuilder,
          $$StickerTextsTableUpdateCompanionBuilder,
          (StickerTextRow, $$StickerTextsTableReferences),
          StickerTextRow,
          PrefetchHooks Function({bool stickerId})
        > {
  $$StickerTextsTableTableManager(_$AppDatabase db, $StickerTextsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StickerTextsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StickerTextsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StickerTextsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> stickerId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<String?> font = const Value.absent(),
                Value<double> fontSize = const Value.absent(),
                Value<int> color = const Value.absent(),
                Value<double> x = const Value.absent(),
                Value<double> y = const Value.absent(),
                Value<double> width = const Value.absent(),
                Value<double> height = const Value.absent(),
                Value<double> rotation = const Value.absent(),
                Value<String?> link = const Value.absent(),
                Value<String?> tableLook = const Value.absent(),
                Value<String?> look = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StickerTextsCompanion(
                id: id,
                stickerId: stickerId,
                position: position,
                content: content,
                font: font,
                fontSize: fontSize,
                color: color,
                x: x,
                y: y,
                width: width,
                height: height,
                rotation: rotation,
                link: link,
                tableLook: tableLook,
                look: look,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String stickerId,
                required int position,
                required String content,
                Value<String?> font = const Value.absent(),
                required double fontSize,
                required int color,
                required double x,
                required double y,
                required double width,
                required double height,
                Value<double> rotation = const Value.absent(),
                Value<String?> link = const Value.absent(),
                Value<String?> tableLook = const Value.absent(),
                Value<String?> look = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StickerTextsCompanion.insert(
                id: id,
                stickerId: stickerId,
                position: position,
                content: content,
                font: font,
                fontSize: fontSize,
                color: color,
                x: x,
                y: y,
                width: width,
                height: height,
                rotation: rotation,
                link: link,
                tableLook: tableLook,
                look: look,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StickerTextsTable, StickerTextRow>(table),
                  $$StickerTextsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({stickerId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (stickerId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.stickerId,
                        referencedTable: $$StickerTextsTableReferences
                            ._stickerIdTable(db),
                        referencedColumn: $$StickerTextsTableReferences
                            ._stickerIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$StickerTextsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StickerTextsTable,
      StickerTextRow,
      $$StickerTextsTableFilterComposer,
      $$StickerTextsTableOrderingComposer,
      $$StickerTextsTableAnnotationComposer,
      $$StickerTextsTableCreateCompanionBuilder,
      $$StickerTextsTableUpdateCompanionBuilder,
      (StickerTextRow, $$StickerTextsTableReferences),
      StickerTextRow,
      PrefetchHooks Function({bool stickerId})
    >;
typedef $$SummariesTableCreateCompanionBuilder = SummariesCompanion Function({
  required String notebookId,
  required String content,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$SummariesTableUpdateCompanionBuilder = SummariesCompanion Function({
  Value<String> notebookId,
  Value<String> content,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$SummariesTableReferences
    extends BaseReferences<_$AppDatabase, $SummariesTable, SummaryRow> {
  $$SummariesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NotebooksTable _notebookIdTable(_$AppDatabase db) =>
      db.notebooks.createAlias('summaries__notebook_id__notebooks__id');

  $$NotebooksTableProcessedTableManager get notebookId {
    final $_column = $_itemColumn<String>('notebook_id')!;

    final manager = $$NotebooksTableTableManager(
      $_db,
      $_db.notebooks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_notebookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SummariesTableFilterComposer
    extends Composer<_$AppDatabase, $SummariesTable> {
  $$SummariesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$NotebooksTableFilterComposer get notebookId {
    final $$NotebooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableFilterComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummariesTableOrderingComposer
    extends Composer<_$AppDatabase, $SummariesTable> {
  $$SummariesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NotebooksTableOrderingComposer get notebookId {
    final $$NotebooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableOrderingComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummariesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SummariesTable> {
  $$SummariesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$NotebooksTableAnnotationComposer get notebookId {
    final $$NotebooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableAnnotationComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SummariesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SummariesTable,
          SummaryRow,
          $$SummariesTableFilterComposer,
          $$SummariesTableOrderingComposer,
          $$SummariesTableAnnotationComposer,
          $$SummariesTableCreateCompanionBuilder,
          $$SummariesTableUpdateCompanionBuilder,
          (SummaryRow, $$SummariesTableReferences),
          SummaryRow,
          PrefetchHooks Function({bool notebookId})
        > {
  $$SummariesTableTableManager(_$AppDatabase db, $SummariesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SummariesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SummariesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SummariesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> notebookId = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SummariesCompanion(
                notebookId: notebookId,
                content: content,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String notebookId,
                required String content,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => SummariesCompanion.insert(
                notebookId: notebookId,
                content: content,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SummariesTable, SummaryRow>(table),
                  $$SummariesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({notebookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (notebookId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.notebookId,
                        referencedTable: $$SummariesTableReferences
                            ._notebookIdTable(db),
                        referencedColumn: $$SummariesTableReferences
                            ._notebookIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SummariesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SummariesTable,
      SummaryRow,
      $$SummariesTableFilterComposer,
      $$SummariesTableOrderingComposer,
      $$SummariesTableAnnotationComposer,
      $$SummariesTableCreateCompanionBuilder,
      $$SummariesTableUpdateCompanionBuilder,
      (SummaryRow, $$SummariesTableReferences),
      SummaryRow,
      PrefetchHooks Function({bool notebookId})
    >;
typedef $$FlashcardsTableCreateCompanionBuilder = FlashcardsCompanion Function({
  required String id,
  required String notebookId,
  required String front,
  required String back,
  required DateTime due,
  Value<String?> schedule,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$FlashcardsTableUpdateCompanionBuilder = FlashcardsCompanion Function({
  Value<String> id,
  Value<String> notebookId,
  Value<String> front,
  Value<String> back,
  Value<DateTime> due,
  Value<String?> schedule,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$FlashcardsTableReferences
    extends BaseReferences<_$AppDatabase, $FlashcardsTable, FlashcardRow> {
  $$FlashcardsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NotebooksTable _notebookIdTable(_$AppDatabase db) =>
      db.notebooks.createAlias('flashcards__notebook_id__notebooks__id');

  $$NotebooksTableProcessedTableManager get notebookId {
    final $_column = $_itemColumn<String>('notebook_id')!;

    final manager = $$NotebooksTableTableManager(
      $_db,
      $_db.notebooks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_notebookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$FlashcardsTableFilterComposer
    extends Composer<_$AppDatabase, $FlashcardsTable> {
  $$FlashcardsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get front => $composableBuilder(
    column: $table.front,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get back => $composableBuilder(
    column: $table.back,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get due => $composableBuilder(
    column: $table.due,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get schedule => $composableBuilder(
    column: $table.schedule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$NotebooksTableFilterComposer get notebookId {
    final $$NotebooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableFilterComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$FlashcardsTableOrderingComposer
    extends Composer<_$AppDatabase, $FlashcardsTable> {
  $$FlashcardsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get front => $composableBuilder(
    column: $table.front,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get back => $composableBuilder(
    column: $table.back,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get due => $composableBuilder(
    column: $table.due,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get schedule => $composableBuilder(
    column: $table.schedule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NotebooksTableOrderingComposer get notebookId {
    final $$NotebooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableOrderingComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$FlashcardsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FlashcardsTable> {
  $$FlashcardsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get front =>
      $composableBuilder(column: $table.front, builder: (column) => column);

  GeneratedColumn<String> get back =>
      $composableBuilder(column: $table.back, builder: (column) => column);

  GeneratedColumn<DateTime> get due =>
      $composableBuilder(column: $table.due, builder: (column) => column);

  GeneratedColumn<String> get schedule =>
      $composableBuilder(column: $table.schedule, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$NotebooksTableAnnotationComposer get notebookId {
    final $$NotebooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableAnnotationComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$FlashcardsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FlashcardsTable,
          FlashcardRow,
          $$FlashcardsTableFilterComposer,
          $$FlashcardsTableOrderingComposer,
          $$FlashcardsTableAnnotationComposer,
          $$FlashcardsTableCreateCompanionBuilder,
          $$FlashcardsTableUpdateCompanionBuilder,
          (FlashcardRow, $$FlashcardsTableReferences),
          FlashcardRow,
          PrefetchHooks Function({bool notebookId})
        > {
  $$FlashcardsTableTableManager(_$AppDatabase db, $FlashcardsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FlashcardsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FlashcardsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FlashcardsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> notebookId = const Value.absent(),
                Value<String> front = const Value.absent(),
                Value<String> back = const Value.absent(),
                Value<DateTime> due = const Value.absent(),
                Value<String?> schedule = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FlashcardsCompanion(
                id: id,
                notebookId: notebookId,
                front: front,
                back: back,
                due: due,
                schedule: schedule,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String notebookId,
                required String front,
                required String back,
                required DateTime due,
                Value<String?> schedule = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => FlashcardsCompanion.insert(
                id: id,
                notebookId: notebookId,
                front: front,
                back: back,
                due: due,
                schedule: schedule,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FlashcardsTable, FlashcardRow>(table),
                  $$FlashcardsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({notebookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (notebookId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.notebookId,
                        referencedTable: $$FlashcardsTableReferences
                            ._notebookIdTable(db),
                        referencedColumn: $$FlashcardsTableReferences
                            ._notebookIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$FlashcardsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FlashcardsTable,
      FlashcardRow,
      $$FlashcardsTableFilterComposer,
      $$FlashcardsTableOrderingComposer,
      $$FlashcardsTableAnnotationComposer,
      $$FlashcardsTableCreateCompanionBuilder,
      $$FlashcardsTableUpdateCompanionBuilder,
      (FlashcardRow, $$FlashcardsTableReferences),
      FlashcardRow,
      PrefetchHooks Function({bool notebookId})
    >;
typedef $$QuizzesTableCreateCompanionBuilder = QuizzesCompanion Function({
  required String notebookId,
  required String questions,
  Value<int?> lastScore,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$QuizzesTableUpdateCompanionBuilder = QuizzesCompanion Function({
  Value<String> notebookId,
  Value<String> questions,
  Value<int?> lastScore,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$QuizzesTableReferences
    extends BaseReferences<_$AppDatabase, $QuizzesTable, QuizRow> {
  $$QuizzesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NotebooksTable _notebookIdTable(_$AppDatabase db) =>
      db.notebooks.createAlias('quizzes__notebook_id__notebooks__id');

  $$NotebooksTableProcessedTableManager get notebookId {
    final $_column = $_itemColumn<String>('notebook_id')!;

    final manager = $$NotebooksTableTableManager(
      $_db,
      $_db.notebooks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_notebookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$QuizzesTableFilterComposer
    extends Composer<_$AppDatabase, $QuizzesTable> {
  $$QuizzesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get questions => $composableBuilder(
    column: $table.questions,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastScore => $composableBuilder(
    column: $table.lastScore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$NotebooksTableFilterComposer get notebookId {
    final $$NotebooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableFilterComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QuizzesTableOrderingComposer
    extends Composer<_$AppDatabase, $QuizzesTable> {
  $$QuizzesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get questions => $composableBuilder(
    column: $table.questions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastScore => $composableBuilder(
    column: $table.lastScore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NotebooksTableOrderingComposer get notebookId {
    final $$NotebooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableOrderingComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QuizzesTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuizzesTable> {
  $$QuizzesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get questions =>
      $composableBuilder(column: $table.questions, builder: (column) => column);

  GeneratedColumn<int> get lastScore =>
      $composableBuilder(column: $table.lastScore, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$NotebooksTableAnnotationComposer get notebookId {
    final $$NotebooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableAnnotationComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QuizzesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuizzesTable,
          QuizRow,
          $$QuizzesTableFilterComposer,
          $$QuizzesTableOrderingComposer,
          $$QuizzesTableAnnotationComposer,
          $$QuizzesTableCreateCompanionBuilder,
          $$QuizzesTableUpdateCompanionBuilder,
          (QuizRow, $$QuizzesTableReferences),
          QuizRow,
          PrefetchHooks Function({bool notebookId})
        > {
  $$QuizzesTableTableManager(_$AppDatabase db, $QuizzesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuizzesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuizzesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuizzesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> notebookId = const Value.absent(),
                Value<String> questions = const Value.absent(),
                Value<int?> lastScore = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuizzesCompanion(
                notebookId: notebookId,
                questions: questions,
                lastScore: lastScore,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String notebookId,
                required String questions,
                Value<int?> lastScore = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => QuizzesCompanion.insert(
                notebookId: notebookId,
                questions: questions,
                lastScore: lastScore,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QuizzesTable, QuizRow>(table),
                  $$QuizzesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({notebookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (notebookId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.notebookId,
                        referencedTable: $$QuizzesTableReferences
                            ._notebookIdTable(db),
                        referencedColumn: $$QuizzesTableReferences
                            ._notebookIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$QuizzesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuizzesTable,
      QuizRow,
      $$QuizzesTableFilterComposer,
      $$QuizzesTableOrderingComposer,
      $$QuizzesTableAnnotationComposer,
      $$QuizzesTableCreateCompanionBuilder,
      $$QuizzesTableUpdateCompanionBuilder,
      (QuizRow, $$QuizzesTableReferences),
      QuizRow,
      PrefetchHooks Function({bool notebookId})
    >;
typedef $$NotebookVersionsTableCreateCompanionBuilder =
    NotebookVersionsCompanion Function({
      required String id,
      required String notebookId,
      required String title,
      required int pageCount,
      required DateTime notebookUpdatedAt,
      required Uint8List data,
      Value<String?> pages,
      required String files,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$NotebookVersionsTableUpdateCompanionBuilder =
    NotebookVersionsCompanion Function({
      Value<String> id,
      Value<String> notebookId,
      Value<String> title,
      Value<int> pageCount,
      Value<DateTime> notebookUpdatedAt,
      Value<Uint8List> data,
      Value<String?> pages,
      Value<String> files,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$NotebookVersionsTableFilterComposer
    extends Composer<_$AppDatabase, $NotebookVersionsTable> {
  $$NotebookVersionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notebookId => $composableBuilder(
    column: $table.notebookId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pageCount => $composableBuilder(
    column: $table.pageCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get notebookUpdatedAt => $composableBuilder(
    column: $table.notebookUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pages => $composableBuilder(
    column: $table.pages,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get files => $composableBuilder(
    column: $table.files,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NotebookVersionsTableOrderingComposer
    extends Composer<_$AppDatabase, $NotebookVersionsTable> {
  $$NotebookVersionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notebookId => $composableBuilder(
    column: $table.notebookId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pageCount => $composableBuilder(
    column: $table.pageCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get notebookUpdatedAt => $composableBuilder(
    column: $table.notebookUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pages => $composableBuilder(
    column: $table.pages,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get files => $composableBuilder(
    column: $table.files,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NotebookVersionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $NotebookVersionsTable> {
  $$NotebookVersionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get notebookId => $composableBuilder(
    column: $table.notebookId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get pageCount =>
      $composableBuilder(column: $table.pageCount, builder: (column) => column);

  GeneratedColumn<DateTime> get notebookUpdatedAt => $composableBuilder(
    column: $table.notebookUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);

  GeneratedColumn<String> get pages =>
      $composableBuilder(column: $table.pages, builder: (column) => column);

  GeneratedColumn<String> get files =>
      $composableBuilder(column: $table.files, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$NotebookVersionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NotebookVersionsTable,
          NotebookVersionRow,
          $$NotebookVersionsTableFilterComposer,
          $$NotebookVersionsTableOrderingComposer,
          $$NotebookVersionsTableAnnotationComposer,
          $$NotebookVersionsTableCreateCompanionBuilder,
          $$NotebookVersionsTableUpdateCompanionBuilder,
          (
            NotebookVersionRow,
            BaseReferences<
              _$AppDatabase,
              $NotebookVersionsTable,
              NotebookVersionRow
            >,
          ),
          NotebookVersionRow,
          PrefetchHooks Function()
        > {
  $$NotebookVersionsTableTableManager(
    _$AppDatabase db,
    $NotebookVersionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotebookVersionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotebookVersionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotebookVersionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> notebookId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int> pageCount = const Value.absent(),
                Value<DateTime> notebookUpdatedAt = const Value.absent(),
                Value<Uint8List> data = const Value.absent(),
                Value<String?> pages = const Value.absent(),
                Value<String> files = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotebookVersionsCompanion(
                id: id,
                notebookId: notebookId,
                title: title,
                pageCount: pageCount,
                notebookUpdatedAt: notebookUpdatedAt,
                data: data,
                pages: pages,
                files: files,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String notebookId,
                required String title,
                required int pageCount,
                required DateTime notebookUpdatedAt,
                required Uint8List data,
                Value<String?> pages = const Value.absent(),
                required String files,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => NotebookVersionsCompanion.insert(
                id: id,
                notebookId: notebookId,
                title: title,
                pageCount: pageCount,
                notebookUpdatedAt: notebookUpdatedAt,
                data: data,
                pages: pages,
                files: files,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NotebookVersionsTable, NotebookVersionRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $NotebookVersionsTable,
                    NotebookVersionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NotebookVersionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NotebookVersionsTable,
      NotebookVersionRow,
      $$NotebookVersionsTableFilterComposer,
      $$NotebookVersionsTableOrderingComposer,
      $$NotebookVersionsTableAnnotationComposer,
      $$NotebookVersionsTableCreateCompanionBuilder,
      $$NotebookVersionsTableUpdateCompanionBuilder,
      (
        NotebookVersionRow,
        BaseReferences<
          _$AppDatabase,
          $NotebookVersionsTable,
          NotebookVersionRow
        >,
      ),
      NotebookVersionRow,
      PrefetchHooks Function()
    >;
typedef $$VersionPagesTableCreateCompanionBuilder =
    VersionPagesCompanion Function({
      Value<int> id,
      required String notebookId,
      required String pageId,
      required DateTime pageUpdatedAt,
      required Uint8List data,
    });
typedef $$VersionPagesTableUpdateCompanionBuilder =
    VersionPagesCompanion Function({
      Value<int> id,
      Value<String> notebookId,
      Value<String> pageId,
      Value<DateTime> pageUpdatedAt,
      Value<Uint8List> data,
    });

class $$VersionPagesTableFilterComposer
    extends Composer<_$AppDatabase, $VersionPagesTable> {
  $$VersionPagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notebookId => $composableBuilder(
    column: $table.notebookId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pageId => $composableBuilder(
    column: $table.pageId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get pageUpdatedAt => $composableBuilder(
    column: $table.pageUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VersionPagesTableOrderingComposer
    extends Composer<_$AppDatabase, $VersionPagesTable> {
  $$VersionPagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notebookId => $composableBuilder(
    column: $table.notebookId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pageId => $composableBuilder(
    column: $table.pageId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get pageUpdatedAt => $composableBuilder(
    column: $table.pageUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VersionPagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $VersionPagesTable> {
  $$VersionPagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get notebookId => $composableBuilder(
    column: $table.notebookId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pageId =>
      $composableBuilder(column: $table.pageId, builder: (column) => column);

  GeneratedColumn<DateTime> get pageUpdatedAt => $composableBuilder(
    column: $table.pageUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);
}

class $$VersionPagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $VersionPagesTable,
          VersionPageRow,
          $$VersionPagesTableFilterComposer,
          $$VersionPagesTableOrderingComposer,
          $$VersionPagesTableAnnotationComposer,
          $$VersionPagesTableCreateCompanionBuilder,
          $$VersionPagesTableUpdateCompanionBuilder,
          (
            VersionPageRow,
            BaseReferences<_$AppDatabase, $VersionPagesTable, VersionPageRow>,
          ),
          VersionPageRow,
          PrefetchHooks Function()
        > {
  $$VersionPagesTableTableManager(_$AppDatabase db, $VersionPagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VersionPagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VersionPagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VersionPagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> notebookId = const Value.absent(),
                Value<String> pageId = const Value.absent(),
                Value<DateTime> pageUpdatedAt = const Value.absent(),
                Value<Uint8List> data = const Value.absent(),
              }) => VersionPagesCompanion(
                id: id,
                notebookId: notebookId,
                pageId: pageId,
                pageUpdatedAt: pageUpdatedAt,
                data: data,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String notebookId,
                required String pageId,
                required DateTime pageUpdatedAt,
                required Uint8List data,
              }) => VersionPagesCompanion.insert(
                id: id,
                notebookId: notebookId,
                pageId: pageId,
                pageUpdatedAt: pageUpdatedAt,
                data: data,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$VersionPagesTable, VersionPageRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $VersionPagesTable,
                    VersionPageRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VersionPagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $VersionPagesTable,
      VersionPageRow,
      $$VersionPagesTableFilterComposer,
      $$VersionPagesTableOrderingComposer,
      $$VersionPagesTableAnnotationComposer,
      $$VersionPagesTableCreateCompanionBuilder,
      $$VersionPagesTableUpdateCompanionBuilder,
      (
        VersionPageRow,
        BaseReferences<_$AppDatabase, $VersionPagesTable, VersionPageRow>,
      ),
      VersionPageRow,
      PrefetchHooks Function()
    >;
typedef $$UndoHistoriesTableCreateCompanionBuilder =
    UndoHistoriesCompanion Function({
      required String notebookId,
      required Uint8List data,
      required String files,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$UndoHistoriesTableUpdateCompanionBuilder =
    UndoHistoriesCompanion Function({
      Value<String> notebookId,
      Value<Uint8List> data,
      Value<String> files,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

final class $$UndoHistoriesTableReferences
    extends BaseReferences<_$AppDatabase, $UndoHistoriesTable, UndoHistoryRow> {
  $$UndoHistoriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $NotebooksTable _notebookIdTable(_$AppDatabase db) =>
      db.notebooks.createAlias('undo_histories__notebook_id__notebooks__id');

  $$NotebooksTableProcessedTableManager get notebookId {
    final $_column = $_itemColumn<String>('notebook_id')!;

    final manager = $$NotebooksTableTableManager(
      $_db,
      $_db.notebooks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_notebookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$UndoHistoriesTableFilterComposer
    extends Composer<_$AppDatabase, $UndoHistoriesTable> {
  $$UndoHistoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<Uint8List> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get files => $composableBuilder(
    column: $table.files,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$NotebooksTableFilterComposer get notebookId {
    final $$NotebooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableFilterComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$UndoHistoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $UndoHistoriesTable> {
  $$UndoHistoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<Uint8List> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get files => $composableBuilder(
    column: $table.files,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NotebooksTableOrderingComposer get notebookId {
    final $$NotebooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableOrderingComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$UndoHistoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $UndoHistoriesTable> {
  $$UndoHistoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<Uint8List> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);

  GeneratedColumn<String> get files =>
      $composableBuilder(column: $table.files, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$NotebooksTableAnnotationComposer get notebookId {
    final $$NotebooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableAnnotationComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$UndoHistoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UndoHistoriesTable,
          UndoHistoryRow,
          $$UndoHistoriesTableFilterComposer,
          $$UndoHistoriesTableOrderingComposer,
          $$UndoHistoriesTableAnnotationComposer,
          $$UndoHistoriesTableCreateCompanionBuilder,
          $$UndoHistoriesTableUpdateCompanionBuilder,
          (UndoHistoryRow, $$UndoHistoriesTableReferences),
          UndoHistoryRow,
          PrefetchHooks Function({bool notebookId})
        > {
  $$UndoHistoriesTableTableManager(_$AppDatabase db, $UndoHistoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UndoHistoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UndoHistoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UndoHistoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> notebookId = const Value.absent(),
                Value<Uint8List> data = const Value.absent(),
                Value<String> files = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UndoHistoriesCompanion(
                notebookId: notebookId,
                data: data,
                files: files,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String notebookId,
                required Uint8List data,
                required String files,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => UndoHistoriesCompanion.insert(
                notebookId: notebookId,
                data: data,
                files: files,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UndoHistoriesTable, UndoHistoryRow>(table),
                  $$UndoHistoriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({notebookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (notebookId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.notebookId,
                        referencedTable: $$UndoHistoriesTableReferences
                            ._notebookIdTable(db),
                        referencedColumn: $$UndoHistoriesTableReferences
                            ._notebookIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$UndoHistoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UndoHistoriesTable,
      UndoHistoryRow,
      $$UndoHistoriesTableFilterComposer,
      $$UndoHistoriesTableOrderingComposer,
      $$UndoHistoriesTableAnnotationComposer,
      $$UndoHistoriesTableCreateCompanionBuilder,
      $$UndoHistoriesTableUpdateCompanionBuilder,
      (UndoHistoryRow, $$UndoHistoriesTableReferences),
      UndoHistoryRow,
      PrefetchHooks Function({bool notebookId})
    >;
typedef $$BinnedNotebooksTableCreateCompanionBuilder =
    BinnedNotebooksCompanion Function({
      required String notebookId,
      required DateTime deletedAt,
      Value<int> rowid,
    });
typedef $$BinnedNotebooksTableUpdateCompanionBuilder =
    BinnedNotebooksCompanion Function({
      Value<String> notebookId,
      Value<DateTime> deletedAt,
      Value<int> rowid,
    });

final class $$BinnedNotebooksTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $BinnedNotebooksTable,
          BinnedNotebookRow
        > {
  $$BinnedNotebooksTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $NotebooksTable _notebookIdTable(_$AppDatabase db) =>
      db.notebooks.createAlias('binned_notebooks__notebook_id__notebooks__id');

  $$NotebooksTableProcessedTableManager get notebookId {
    final $_column = $_itemColumn<String>('notebook_id')!;

    final manager = $$NotebooksTableTableManager(
      $_db,
      $_db.notebooks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_notebookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$BinnedNotebooksTableFilterComposer
    extends Composer<_$AppDatabase, $BinnedNotebooksTable> {
  $$BinnedNotebooksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$NotebooksTableFilterComposer get notebookId {
    final $$NotebooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableFilterComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BinnedNotebooksTableOrderingComposer
    extends Composer<_$AppDatabase, $BinnedNotebooksTable> {
  $$BinnedNotebooksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NotebooksTableOrderingComposer get notebookId {
    final $$NotebooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableOrderingComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BinnedNotebooksTableAnnotationComposer
    extends Composer<_$AppDatabase, $BinnedNotebooksTable> {
  $$BinnedNotebooksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  $$NotebooksTableAnnotationComposer get notebookId {
    final $$NotebooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableAnnotationComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BinnedNotebooksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BinnedNotebooksTable,
          BinnedNotebookRow,
          $$BinnedNotebooksTableFilterComposer,
          $$BinnedNotebooksTableOrderingComposer,
          $$BinnedNotebooksTableAnnotationComposer,
          $$BinnedNotebooksTableCreateCompanionBuilder,
          $$BinnedNotebooksTableUpdateCompanionBuilder,
          (BinnedNotebookRow, $$BinnedNotebooksTableReferences),
          BinnedNotebookRow,
          PrefetchHooks Function({bool notebookId})
        > {
  $$BinnedNotebooksTableTableManager(
    _$AppDatabase db,
    $BinnedNotebooksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BinnedNotebooksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BinnedNotebooksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BinnedNotebooksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> notebookId = const Value.absent(),
                Value<DateTime> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BinnedNotebooksCompanion(
                notebookId: notebookId,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String notebookId,
                required DateTime deletedAt,
                Value<int> rowid = const Value.absent(),
              }) => BinnedNotebooksCompanion.insert(
                notebookId: notebookId,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BinnedNotebooksTable, BinnedNotebookRow>(table),
                  $$BinnedNotebooksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({notebookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (notebookId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.notebookId,
                        referencedTable: $$BinnedNotebooksTableReferences
                            ._notebookIdTable(db),
                        referencedColumn: $$BinnedNotebooksTableReferences
                            ._notebookIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$BinnedNotebooksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BinnedNotebooksTable,
      BinnedNotebookRow,
      $$BinnedNotebooksTableFilterComposer,
      $$BinnedNotebooksTableOrderingComposer,
      $$BinnedNotebooksTableAnnotationComposer,
      $$BinnedNotebooksTableCreateCompanionBuilder,
      $$BinnedNotebooksTableUpdateCompanionBuilder,
      (BinnedNotebookRow, $$BinnedNotebooksTableReferences),
      BinnedNotebookRow,
      PrefetchHooks Function({bool notebookId})
    >;
typedef $$PlanItemsTableCreateCompanionBuilder = PlanItemsCompanion Function({
  required String id,
  required String title,
  required String kind,
  required DateTime startsAt,
  Value<DateTime?> endsAt,
  Value<bool> allDay,
  Value<bool> repeatsWeekly,
  Value<String?> repeatRule,
  Value<String?> notebookId,
  Value<bool> done,
  Value<String> note,
  Value<int?> remindBefore,
  Value<bool?> alarm,
  Value<String?> subjectId,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$PlanItemsTableUpdateCompanionBuilder = PlanItemsCompanion Function({
  Value<String> id,
  Value<String> title,
  Value<String> kind,
  Value<DateTime> startsAt,
  Value<DateTime?> endsAt,
  Value<bool> allDay,
  Value<bool> repeatsWeekly,
  Value<String?> repeatRule,
  Value<String?> notebookId,
  Value<bool> done,
  Value<String> note,
  Value<int?> remindBefore,
  Value<bool?> alarm,
  Value<String?> subjectId,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$PlanItemsTableReferences
    extends BaseReferences<_$AppDatabase, $PlanItemsTable, PlanItemRow> {
  $$PlanItemsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NotebooksTable _notebookIdTable(_$AppDatabase db) =>
      db.notebooks.createAlias('plan_items__notebook_id__notebooks__id');

  $$NotebooksTableProcessedTableManager? get notebookId {
    final $_column = $_itemColumn<String>('notebook_id');
    if ($_column == null) return null;
    final manager = $$NotebooksTableTableManager(
      $_db,
      $_db.notebooks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_notebookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PlanItemsTableFilterComposer
    extends Composer<_$AppDatabase, $PlanItemsTable> {
  $$PlanItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startsAt => $composableBuilder(
    column: $table.startsAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endsAt => $composableBuilder(
    column: $table.endsAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get allDay => $composableBuilder(
    column: $table.allDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get repeatsWeekly => $composableBuilder(
    column: $table.repeatsWeekly,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repeatRule => $composableBuilder(
    column: $table.repeatRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get done => $composableBuilder(
    column: $table.done,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get remindBefore => $composableBuilder(
    column: $table.remindBefore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get alarm => $composableBuilder(
    column: $table.alarm,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subjectId => $composableBuilder(
    column: $table.subjectId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$NotebooksTableFilterComposer get notebookId {
    final $$NotebooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableFilterComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlanItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $PlanItemsTable> {
  $$PlanItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startsAt => $composableBuilder(
    column: $table.startsAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endsAt => $composableBuilder(
    column: $table.endsAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get allDay => $composableBuilder(
    column: $table.allDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get repeatsWeekly => $composableBuilder(
    column: $table.repeatsWeekly,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repeatRule => $composableBuilder(
    column: $table.repeatRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get done => $composableBuilder(
    column: $table.done,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get remindBefore => $composableBuilder(
    column: $table.remindBefore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get alarm => $composableBuilder(
    column: $table.alarm,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subjectId => $composableBuilder(
    column: $table.subjectId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NotebooksTableOrderingComposer get notebookId {
    final $$NotebooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableOrderingComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlanItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlanItemsTable> {
  $$PlanItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<DateTime> get startsAt =>
      $composableBuilder(column: $table.startsAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endsAt =>
      $composableBuilder(column: $table.endsAt, builder: (column) => column);

  GeneratedColumn<bool> get allDay =>
      $composableBuilder(column: $table.allDay, builder: (column) => column);

  GeneratedColumn<bool> get repeatsWeekly => $composableBuilder(
    column: $table.repeatsWeekly,
    builder: (column) => column,
  );

  GeneratedColumn<String> get repeatRule => $composableBuilder(
    column: $table.repeatRule,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get done =>
      $composableBuilder(column: $table.done, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<int> get remindBefore => $composableBuilder(
    column: $table.remindBefore,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get alarm =>
      $composableBuilder(column: $table.alarm, builder: (column) => column);

  GeneratedColumn<String> get subjectId =>
      $composableBuilder(column: $table.subjectId, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$NotebooksTableAnnotationComposer get notebookId {
    final $$NotebooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.notebookId,
      referencedTable: $db.notebooks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotebooksTableAnnotationComposer(
            $db: $db,
            $table: $db.notebooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlanItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlanItemsTable,
          PlanItemRow,
          $$PlanItemsTableFilterComposer,
          $$PlanItemsTableOrderingComposer,
          $$PlanItemsTableAnnotationComposer,
          $$PlanItemsTableCreateCompanionBuilder,
          $$PlanItemsTableUpdateCompanionBuilder,
          (PlanItemRow, $$PlanItemsTableReferences),
          PlanItemRow,
          PrefetchHooks Function({bool notebookId})
        > {
  $$PlanItemsTableTableManager(_$AppDatabase db, $PlanItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlanItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlanItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlanItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<DateTime> startsAt = const Value.absent(),
                Value<DateTime?> endsAt = const Value.absent(),
                Value<bool> allDay = const Value.absent(),
                Value<bool> repeatsWeekly = const Value.absent(),
                Value<String?> repeatRule = const Value.absent(),
                Value<String?> notebookId = const Value.absent(),
                Value<bool> done = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<int?> remindBefore = const Value.absent(),
                Value<bool?> alarm = const Value.absent(),
                Value<String?> subjectId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlanItemsCompanion(
                id: id,
                title: title,
                kind: kind,
                startsAt: startsAt,
                endsAt: endsAt,
                allDay: allDay,
                repeatsWeekly: repeatsWeekly,
                repeatRule: repeatRule,
                notebookId: notebookId,
                done: done,
                note: note,
                remindBefore: remindBefore,
                alarm: alarm,
                subjectId: subjectId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required String kind,
                required DateTime startsAt,
                Value<DateTime?> endsAt = const Value.absent(),
                Value<bool> allDay = const Value.absent(),
                Value<bool> repeatsWeekly = const Value.absent(),
                Value<String?> repeatRule = const Value.absent(),
                Value<String?> notebookId = const Value.absent(),
                Value<bool> done = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<int?> remindBefore = const Value.absent(),
                Value<bool?> alarm = const Value.absent(),
                Value<String?> subjectId = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PlanItemsCompanion.insert(
                id: id,
                title: title,
                kind: kind,
                startsAt: startsAt,
                endsAt: endsAt,
                allDay: allDay,
                repeatsWeekly: repeatsWeekly,
                repeatRule: repeatRule,
                notebookId: notebookId,
                done: done,
                note: note,
                remindBefore: remindBefore,
                alarm: alarm,
                subjectId: subjectId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlanItemsTable, PlanItemRow>(table),
                  $$PlanItemsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({notebookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (notebookId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.notebookId,
                        referencedTable: $$PlanItemsTableReferences
                            ._notebookIdTable(db),
                        referencedColumn: $$PlanItemsTableReferences
                            ._notebookIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PlanItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlanItemsTable,
      PlanItemRow,
      $$PlanItemsTableFilterComposer,
      $$PlanItemsTableOrderingComposer,
      $$PlanItemsTableAnnotationComposer,
      $$PlanItemsTableCreateCompanionBuilder,
      $$PlanItemsTableUpdateCompanionBuilder,
      (PlanItemRow, $$PlanItemsTableReferences),
      PlanItemRow,
      PrefetchHooks Function({bool notebookId})
    >;
typedef $$PageWordsTableCreateCompanionBuilder = PageWordsCompanion Function({
  required String pageId,
  required String notebookId,
  required String words,
  required DateTime pageUpdatedAt,
  required bool handwritingRead,
  Value<String?> handwriting,
  Value<int> rowid,
});
typedef $$PageWordsTableUpdateCompanionBuilder = PageWordsCompanion Function({
  Value<String> pageId,
  Value<String> notebookId,
  Value<String> words,
  Value<DateTime> pageUpdatedAt,
  Value<bool> handwritingRead,
  Value<String?> handwriting,
  Value<int> rowid,
});

final class $$PageWordsTableReferences
    extends BaseReferences<_$AppDatabase, $PageWordsTable, PageWordsRow> {
  $$PageWordsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PagesTable _pageIdTable(_$AppDatabase db) =>
      db.pages.createAlias('page_words__page_id__pages__id');

  $$PagesTableProcessedTableManager get pageId {
    final $_column = $_itemColumn<String>('page_id')!;

    final manager = $$PagesTableTableManager(
      $_db,
      $_db.pages,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_pageIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PageWordsTableFilterComposer
    extends Composer<_$AppDatabase, $PageWordsTable> {
  $$PageWordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get notebookId => $composableBuilder(
    column: $table.notebookId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get words => $composableBuilder(
    column: $table.words,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get pageUpdatedAt => $composableBuilder(
    column: $table.pageUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get handwritingRead => $composableBuilder(
    column: $table.handwritingRead,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get handwriting => $composableBuilder(
    column: $table.handwriting,
    builder: (column) => ColumnFilters(column),
  );

  $$PagesTableFilterComposer get pageId {
    final $$PagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pageId,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableFilterComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PageWordsTableOrderingComposer
    extends Composer<_$AppDatabase, $PageWordsTable> {
  $$PageWordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get notebookId => $composableBuilder(
    column: $table.notebookId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get words => $composableBuilder(
    column: $table.words,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get pageUpdatedAt => $composableBuilder(
    column: $table.pageUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get handwritingRead => $composableBuilder(
    column: $table.handwritingRead,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get handwriting => $composableBuilder(
    column: $table.handwriting,
    builder: (column) => ColumnOrderings(column),
  );

  $$PagesTableOrderingComposer get pageId {
    final $$PagesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pageId,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableOrderingComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PageWordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PageWordsTable> {
  $$PageWordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get notebookId => $composableBuilder(
    column: $table.notebookId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get words =>
      $composableBuilder(column: $table.words, builder: (column) => column);

  GeneratedColumn<DateTime> get pageUpdatedAt => $composableBuilder(
    column: $table.pageUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get handwritingRead => $composableBuilder(
    column: $table.handwritingRead,
    builder: (column) => column,
  );

  GeneratedColumn<String> get handwriting => $composableBuilder(
    column: $table.handwriting,
    builder: (column) => column,
  );

  $$PagesTableAnnotationComposer get pageId {
    final $$PagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pageId,
      referencedTable: $db.pages,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PagesTableAnnotationComposer(
            $db: $db,
            $table: $db.pages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PageWordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PageWordsTable,
          PageWordsRow,
          $$PageWordsTableFilterComposer,
          $$PageWordsTableOrderingComposer,
          $$PageWordsTableAnnotationComposer,
          $$PageWordsTableCreateCompanionBuilder,
          $$PageWordsTableUpdateCompanionBuilder,
          (PageWordsRow, $$PageWordsTableReferences),
          PageWordsRow,
          PrefetchHooks Function({bool pageId})
        > {
  $$PageWordsTableTableManager(_$AppDatabase db, $PageWordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PageWordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PageWordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PageWordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> pageId = const Value.absent(),
                Value<String> notebookId = const Value.absent(),
                Value<String> words = const Value.absent(),
                Value<DateTime> pageUpdatedAt = const Value.absent(),
                Value<bool> handwritingRead = const Value.absent(),
                Value<String?> handwriting = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PageWordsCompanion(
                pageId: pageId,
                notebookId: notebookId,
                words: words,
                pageUpdatedAt: pageUpdatedAt,
                handwritingRead: handwritingRead,
                handwriting: handwriting,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String pageId,
                required String notebookId,
                required String words,
                required DateTime pageUpdatedAt,
                required bool handwritingRead,
                Value<String?> handwriting = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PageWordsCompanion.insert(
                pageId: pageId,
                notebookId: notebookId,
                words: words,
                pageUpdatedAt: pageUpdatedAt,
                handwritingRead: handwritingRead,
                handwriting: handwriting,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PageWordsTable, PageWordsRow>(table),
                  $$PageWordsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({pageId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (pageId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.pageId,
                        referencedTable: $$PageWordsTableReferences
                            ._pageIdTable(db),
                        referencedColumn: $$PageWordsTableReferences
                            ._pageIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PageWordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PageWordsTable,
      PageWordsRow,
      $$PageWordsTableFilterComposer,
      $$PageWordsTableOrderingComposer,
      $$PageWordsTableAnnotationComposer,
      $$PageWordsTableCreateCompanionBuilder,
      $$PageWordsTableUpdateCompanionBuilder,
      (PageWordsRow, $$PageWordsTableReferences),
      PageWordsRow,
      PrefetchHooks Function({bool pageId})
    >;
typedef $$PdfScanWordsTableCreateCompanionBuilder =
    PdfScanWordsCompanion Function({
      required String pdfFileId,
      required int pageIndex,
      required String words,
      Value<String?> places,
      Value<int> rowid,
    });
typedef $$PdfScanWordsTableUpdateCompanionBuilder =
    PdfScanWordsCompanion Function({
      Value<String> pdfFileId,
      Value<int> pageIndex,
      Value<String> words,
      Value<String?> places,
      Value<int> rowid,
    });

final class $$PdfScanWordsTableReferences
    extends BaseReferences<_$AppDatabase, $PdfScanWordsTable, PdfScanWordsRow> {
  $$PdfScanWordsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $PdfFilesTable _pdfFileIdTable(_$AppDatabase db) =>
      db.pdfFiles.createAlias('pdf_scan_words__pdf_file_id__pdf_files__id');

  $$PdfFilesTableProcessedTableManager get pdfFileId {
    final $_column = $_itemColumn<String>('pdf_file_id')!;

    final manager = $$PdfFilesTableTableManager(
      $_db,
      $_db.pdfFiles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_pdfFileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PdfScanWordsTableFilterComposer
    extends Composer<_$AppDatabase, $PdfScanWordsTable> {
  $$PdfScanWordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get pageIndex => $composableBuilder(
    column: $table.pageIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get words => $composableBuilder(
    column: $table.words,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get places => $composableBuilder(
    column: $table.places,
    builder: (column) => ColumnFilters(column),
  );

  $$PdfFilesTableFilterComposer get pdfFileId {
    final $$PdfFilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pdfFileId,
      referencedTable: $db.pdfFiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfFilesTableFilterComposer(
            $db: $db,
            $table: $db.pdfFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PdfScanWordsTableOrderingComposer
    extends Composer<_$AppDatabase, $PdfScanWordsTable> {
  $$PdfScanWordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get pageIndex => $composableBuilder(
    column: $table.pageIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get words => $composableBuilder(
    column: $table.words,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get places => $composableBuilder(
    column: $table.places,
    builder: (column) => ColumnOrderings(column),
  );

  $$PdfFilesTableOrderingComposer get pdfFileId {
    final $$PdfFilesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pdfFileId,
      referencedTable: $db.pdfFiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfFilesTableOrderingComposer(
            $db: $db,
            $table: $db.pdfFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PdfScanWordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PdfScanWordsTable> {
  $$PdfScanWordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get pageIndex =>
      $composableBuilder(column: $table.pageIndex, builder: (column) => column);

  GeneratedColumn<String> get words =>
      $composableBuilder(column: $table.words, builder: (column) => column);

  GeneratedColumn<String> get places =>
      $composableBuilder(column: $table.places, builder: (column) => column);

  $$PdfFilesTableAnnotationComposer get pdfFileId {
    final $$PdfFilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pdfFileId,
      referencedTable: $db.pdfFiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PdfFilesTableAnnotationComposer(
            $db: $db,
            $table: $db.pdfFiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PdfScanWordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PdfScanWordsTable,
          PdfScanWordsRow,
          $$PdfScanWordsTableFilterComposer,
          $$PdfScanWordsTableOrderingComposer,
          $$PdfScanWordsTableAnnotationComposer,
          $$PdfScanWordsTableCreateCompanionBuilder,
          $$PdfScanWordsTableUpdateCompanionBuilder,
          (PdfScanWordsRow, $$PdfScanWordsTableReferences),
          PdfScanWordsRow,
          PrefetchHooks Function({bool pdfFileId})
        > {
  $$PdfScanWordsTableTableManager(_$AppDatabase db, $PdfScanWordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PdfScanWordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PdfScanWordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PdfScanWordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> pdfFileId = const Value.absent(),
                Value<int> pageIndex = const Value.absent(),
                Value<String> words = const Value.absent(),
                Value<String?> places = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PdfScanWordsCompanion(
                pdfFileId: pdfFileId,
                pageIndex: pageIndex,
                words: words,
                places: places,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String pdfFileId,
                required int pageIndex,
                required String words,
                Value<String?> places = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PdfScanWordsCompanion.insert(
                pdfFileId: pdfFileId,
                pageIndex: pageIndex,
                words: words,
                places: places,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PdfScanWordsTable, PdfScanWordsRow>(table),
                  $$PdfScanWordsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({pdfFileId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (pdfFileId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.pdfFileId,
                        referencedTable: $$PdfScanWordsTableReferences
                            ._pdfFileIdTable(db),
                        referencedColumn: $$PdfScanWordsTableReferences
                            ._pdfFileIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PdfScanWordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PdfScanWordsTable,
      PdfScanWordsRow,
      $$PdfScanWordsTableFilterComposer,
      $$PdfScanWordsTableOrderingComposer,
      $$PdfScanWordsTableAnnotationComposer,
      $$PdfScanWordsTableCreateCompanionBuilder,
      $$PdfScanWordsTableUpdateCompanionBuilder,
      (PdfScanWordsRow, $$PdfScanWordsTableReferences),
      PdfScanWordsRow,
      PrefetchHooks Function({bool pdfFileId})
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$NotebooksTableTableManager get notebooks =>
      $$NotebooksTableTableManager(_db, _db.notebooks);
  $$PdfFilesTableTableManager get pdfFiles =>
      $$PdfFilesTableTableManager(_db, _db.pdfFiles);
  $$PagesTableTableManager get pages =>
      $$PagesTableTableManager(_db, _db.pages);
  $$StrokesTableTableManager get strokes =>
      $$StrokesTableTableManager(_db, _db.strokes);
  $$ImageFilesTableTableManager get imageFiles =>
      $$ImageFilesTableTableManager(_db, _db.imageFiles);
  $$PageImagesTableTableManager get pageImages =>
      $$PageImagesTableTableManager(_db, _db.pageImages);
  $$PageTextsTableTableManager get pageTexts =>
      $$PageTextsTableTableManager(_db, _db.pageTexts);
  $$RecordingsTableTableManager get recordings =>
      $$RecordingsTableTableManager(_db, _db.recordings);
  $$SettingsTableTableManager get settings =>
      $$SettingsTableTableManager(_db, _db.settings);
  $$StickersTableTableManager get stickers =>
      $$StickersTableTableManager(_db, _db.stickers);
  $$StickerStrokesTableTableManager get stickerStrokes =>
      $$StickerStrokesTableTableManager(_db, _db.stickerStrokes);
  $$StickerImagesTableTableManager get stickerImages =>
      $$StickerImagesTableTableManager(_db, _db.stickerImages);
  $$StickerTextsTableTableManager get stickerTexts =>
      $$StickerTextsTableTableManager(_db, _db.stickerTexts);
  $$SummariesTableTableManager get summaries =>
      $$SummariesTableTableManager(_db, _db.summaries);
  $$FlashcardsTableTableManager get flashcards =>
      $$FlashcardsTableTableManager(_db, _db.flashcards);
  $$QuizzesTableTableManager get quizzes =>
      $$QuizzesTableTableManager(_db, _db.quizzes);
  $$NotebookVersionsTableTableManager get notebookVersions =>
      $$NotebookVersionsTableTableManager(_db, _db.notebookVersions);
  $$VersionPagesTableTableManager get versionPages =>
      $$VersionPagesTableTableManager(_db, _db.versionPages);
  $$UndoHistoriesTableTableManager get undoHistories =>
      $$UndoHistoriesTableTableManager(_db, _db.undoHistories);
  $$BinnedNotebooksTableTableManager get binnedNotebooks =>
      $$BinnedNotebooksTableTableManager(_db, _db.binnedNotebooks);
  $$PlanItemsTableTableManager get planItems =>
      $$PlanItemsTableTableManager(_db, _db.planItems);
  $$PageWordsTableTableManager get pageWords =>
      $$PageWordsTableTableManager(_db, _db.pageWords);
  $$PdfScanWordsTableTableManager get pdfScanWords =>
      $$PdfScanWordsTableTableManager(_db, _db.pdfScanWords);
}
