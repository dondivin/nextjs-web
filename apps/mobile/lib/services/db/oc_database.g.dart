// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'oc_database.dart';

// ignore_for_file: type=lint
class $MessagesTable extends Messages
    with TableInfo<$MessagesTable, OcMessageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _roomMeta = const VerificationMeta('room');
  @override
  late final GeneratedColumn<String> room = GeneratedColumn<String>(
    'room',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tsMeta = const VerificationMeta('ts');
  @override
  late final GeneratedColumn<int> ts = GeneratedColumn<int>(
    'ts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _upMeta = const VerificationMeta('up');
  @override
  late final GeneratedColumn<int> up = GeneratedColumn<int>(
    'up',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _jsonMeta = const VerificationMeta('json');
  @override
  late final GeneratedColumn<String> json = GeneratedColumn<String>(
    'json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, room, ts, up, json];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'messages';
  @override
  VerificationContext validateIntegrity(
    Insertable<OcMessageRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('room')) {
      context.handle(
        _roomMeta,
        room.isAcceptableOrUnknown(data['room']!, _roomMeta),
      );
    } else if (isInserting) {
      context.missing(_roomMeta);
    }
    if (data.containsKey('ts')) {
      context.handle(_tsMeta, ts.isAcceptableOrUnknown(data['ts']!, _tsMeta));
    } else if (isInserting) {
      context.missing(_tsMeta);
    }
    if (data.containsKey('up')) {
      context.handle(_upMeta, up.isAcceptableOrUnknown(data['up']!, _upMeta));
    }
    if (data.containsKey('json')) {
      context.handle(
        _jsonMeta,
        json.isAcceptableOrUnknown(data['json']!, _jsonMeta),
      );
    } else if (isInserting) {
      context.missing(_jsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OcMessageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OcMessageRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      room: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}room'],
      )!,
      ts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ts'],
      )!,
      up: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}up'],
      )!,
      json: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}json'],
      )!,
    );
  }

  @override
  $MessagesTable createAlias(String alias) {
    return $MessagesTable(attachedDatabase, alias);
  }
}

class OcMessageRow extends DataClass implements Insertable<OcMessageRow> {
  final String id;
  final String room;
  final int ts;

  /// the server's last change of it (`up`, ms; 0 = unknown): an older copy never replaces a newer one
  final int up;
  final String json;
  const OcMessageRow({
    required this.id,
    required this.room,
    required this.ts,
    required this.up,
    required this.json,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['room'] = Variable<String>(room);
    map['ts'] = Variable<int>(ts);
    map['up'] = Variable<int>(up);
    map['json'] = Variable<String>(json);
    return map;
  }

  MessagesCompanion toCompanion(bool nullToAbsent) {
    return MessagesCompanion(
      id: Value(id),
      room: Value(room),
      ts: Value(ts),
      up: Value(up),
      json: Value(json),
    );
  }

  factory OcMessageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OcMessageRow(
      id: serializer.fromJson<String>(json['id']),
      room: serializer.fromJson<String>(json['room']),
      ts: serializer.fromJson<int>(json['ts']),
      up: serializer.fromJson<int>(json['up']),
      json: serializer.fromJson<String>(json['json']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'room': serializer.toJson<String>(room),
      'ts': serializer.toJson<int>(ts),
      'up': serializer.toJson<int>(up),
      'json': serializer.toJson<String>(json),
    };
  }

  OcMessageRow copyWith({
    String? id,
    String? room,
    int? ts,
    int? up,
    String? json,
  }) => OcMessageRow(
    id: id ?? this.id,
    room: room ?? this.room,
    ts: ts ?? this.ts,
    up: up ?? this.up,
    json: json ?? this.json,
  );
  OcMessageRow copyWithCompanion(MessagesCompanion data) {
    return OcMessageRow(
      id: data.id.present ? data.id.value : this.id,
      room: data.room.present ? data.room.value : this.room,
      ts: data.ts.present ? data.ts.value : this.ts,
      up: data.up.present ? data.up.value : this.up,
      json: data.json.present ? data.json.value : this.json,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OcMessageRow(')
          ..write('id: $id, ')
          ..write('room: $room, ')
          ..write('ts: $ts, ')
          ..write('up: $up, ')
          ..write('json: $json')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, room, ts, up, json);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OcMessageRow &&
          other.id == this.id &&
          other.room == this.room &&
          other.ts == this.ts &&
          other.up == this.up &&
          other.json == this.json);
}

class MessagesCompanion extends UpdateCompanion<OcMessageRow> {
  final Value<String> id;
  final Value<String> room;
  final Value<int> ts;
  final Value<int> up;
  final Value<String> json;
  final Value<int> rowid;
  const MessagesCompanion({
    this.id = const Value.absent(),
    this.room = const Value.absent(),
    this.ts = const Value.absent(),
    this.up = const Value.absent(),
    this.json = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MessagesCompanion.insert({
    required String id,
    required String room,
    required int ts,
    this.up = const Value.absent(),
    required String json,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       room = Value(room),
       ts = Value(ts),
       json = Value(json);
  static Insertable<OcMessageRow> custom({
    Expression<String>? id,
    Expression<String>? room,
    Expression<int>? ts,
    Expression<int>? up,
    Expression<String>? json,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (room != null) 'room': room,
      if (ts != null) 'ts': ts,
      if (up != null) 'up': up,
      if (json != null) 'json': json,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MessagesCompanion copyWith({
    Value<String>? id,
    Value<String>? room,
    Value<int>? ts,
    Value<int>? up,
    Value<String>? json,
    Value<int>? rowid,
  }) {
    return MessagesCompanion(
      id: id ?? this.id,
      room: room ?? this.room,
      ts: ts ?? this.ts,
      up: up ?? this.up,
      json: json ?? this.json,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (room.present) {
      map['room'] = Variable<String>(room.value);
    }
    if (ts.present) {
      map['ts'] = Variable<int>(ts.value);
    }
    if (up.present) {
      map['up'] = Variable<int>(up.value);
    }
    if (json.present) {
      map['json'] = Variable<String>(json.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MessagesCompanion(')
          ..write('id: $id, ')
          ..write('room: $room, ')
          ..write('ts: $ts, ')
          ..write('up: $up, ')
          ..write('json: $json, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OutboxTable extends Outbox with TableInfo<$OutboxTable, OcOutboxRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _opIdMeta = const VerificationMeta('opId');
  @override
  late final GeneratedColumn<String> opId = GeneratedColumn<String>(
    'op_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _clientIdMeta = const VerificationMeta(
    'clientId',
  );
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
    'client_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _roomMeta = const VerificationMeta('room');
  @override
  late final GeneratedColumn<String> room = GeneratedColumn<String>(
    'room',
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
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileMeta = const VerificationMeta('file');
  @override
  late final GeneratedColumn<Uint8List> file = GeneratedColumn<Uint8List>(
    'file',
    aliasedName,
    true,
    type: DriftSqlType.blob,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _localMeta = const VerificationMeta('local');
  @override
  late final GeneratedColumn<String> local = GeneratedColumn<String>(
    'local',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nextAtMeta = const VerificationMeta('nextAt');
  @override
  late final GeneratedColumn<int> nextAt = GeneratedColumn<int>(
    'next_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    opId,
    clientId,
    room,
    kind,
    payload,
    file,
    local,
    state,
    attempts,
    nextAt,
    lastError,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<OcOutboxRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('op_id')) {
      context.handle(
        _opIdMeta,
        opId.isAcceptableOrUnknown(data['op_id']!, _opIdMeta),
      );
    } else if (isInserting) {
      context.missing(_opIdMeta);
    }
    if (data.containsKey('client_id')) {
      context.handle(
        _clientIdMeta,
        clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta),
      );
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('room')) {
      context.handle(
        _roomMeta,
        room.isAcceptableOrUnknown(data['room']!, _roomMeta),
      );
    } else if (isInserting) {
      context.missing(_roomMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('file')) {
      context.handle(
        _fileMeta,
        file.isAcceptableOrUnknown(data['file']!, _fileMeta),
      );
    }
    if (data.containsKey('local')) {
      context.handle(
        _localMeta,
        local.isAcceptableOrUnknown(data['local']!, _localMeta),
      );
    } else if (isInserting) {
      context.missing(_localMeta);
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('next_at')) {
      context.handle(
        _nextAtMeta,
        nextAt.isAcceptableOrUnknown(data['next_at']!, _nextAtMeta),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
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
  Set<GeneratedColumn> get $primaryKey => {opId};
  @override
  OcOutboxRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OcOutboxRow(
      opId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op_id'],
      )!,
      clientId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_id'],
      )!,
      room: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}room'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      file: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}file'],
      ),
      local: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      nextAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_at'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $OutboxTable createAlias(String alias) {
    return $OutboxTable(attachedDatabase, alias);
  }
}

class OcOutboxRow extends DataClass implements Insertable<OcOutboxRow> {
  final String opId;
  final String clientId;

  /// the app's room id (`pm:<other>`, `g:<id>`, `support`, `sup:<member>`, `lounge`, a match)
  final String room;

  /// text · photo · voice · sticker
  final String kind;

  /// what to send (JSON): text, replyTo, batch, sticker, w, h, seconds, peaks, filename, contentType
  final String payload;
  final Uint8List? file;
  final String local;

  /// pending (waiting or on its way) · failed (refused: Retry or Discard)
  final String state;
  final int attempts;

  /// not before (ms); 0 = now
  final int nextAt;
  final String? lastError;
  final int createdAt;
  const OcOutboxRow({
    required this.opId,
    required this.clientId,
    required this.room,
    required this.kind,
    required this.payload,
    this.file,
    required this.local,
    required this.state,
    required this.attempts,
    required this.nextAt,
    this.lastError,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['op_id'] = Variable<String>(opId);
    map['client_id'] = Variable<String>(clientId);
    map['room'] = Variable<String>(room);
    map['kind'] = Variable<String>(kind);
    map['payload'] = Variable<String>(payload);
    if (!nullToAbsent || file != null) {
      map['file'] = Variable<Uint8List>(file);
    }
    map['local'] = Variable<String>(local);
    map['state'] = Variable<String>(state);
    map['attempts'] = Variable<int>(attempts);
    map['next_at'] = Variable<int>(nextAt);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  OutboxCompanion toCompanion(bool nullToAbsent) {
    return OutboxCompanion(
      opId: Value(opId),
      clientId: Value(clientId),
      room: Value(room),
      kind: Value(kind),
      payload: Value(payload),
      file: file == null && nullToAbsent ? const Value.absent() : Value(file),
      local: Value(local),
      state: Value(state),
      attempts: Value(attempts),
      nextAt: Value(nextAt),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAt: Value(createdAt),
    );
  }

  factory OcOutboxRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OcOutboxRow(
      opId: serializer.fromJson<String>(json['opId']),
      clientId: serializer.fromJson<String>(json['clientId']),
      room: serializer.fromJson<String>(json['room']),
      kind: serializer.fromJson<String>(json['kind']),
      payload: serializer.fromJson<String>(json['payload']),
      file: serializer.fromJson<Uint8List?>(json['file']),
      local: serializer.fromJson<String>(json['local']),
      state: serializer.fromJson<String>(json['state']),
      attempts: serializer.fromJson<int>(json['attempts']),
      nextAt: serializer.fromJson<int>(json['nextAt']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'opId': serializer.toJson<String>(opId),
      'clientId': serializer.toJson<String>(clientId),
      'room': serializer.toJson<String>(room),
      'kind': serializer.toJson<String>(kind),
      'payload': serializer.toJson<String>(payload),
      'file': serializer.toJson<Uint8List?>(file),
      'local': serializer.toJson<String>(local),
      'state': serializer.toJson<String>(state),
      'attempts': serializer.toJson<int>(attempts),
      'nextAt': serializer.toJson<int>(nextAt),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  OcOutboxRow copyWith({
    String? opId,
    String? clientId,
    String? room,
    String? kind,
    String? payload,
    Value<Uint8List?> file = const Value.absent(),
    String? local,
    String? state,
    int? attempts,
    int? nextAt,
    Value<String?> lastError = const Value.absent(),
    int? createdAt,
  }) => OcOutboxRow(
    opId: opId ?? this.opId,
    clientId: clientId ?? this.clientId,
    room: room ?? this.room,
    kind: kind ?? this.kind,
    payload: payload ?? this.payload,
    file: file.present ? file.value : this.file,
    local: local ?? this.local,
    state: state ?? this.state,
    attempts: attempts ?? this.attempts,
    nextAt: nextAt ?? this.nextAt,
    lastError: lastError.present ? lastError.value : this.lastError,
    createdAt: createdAt ?? this.createdAt,
  );
  OcOutboxRow copyWithCompanion(OutboxCompanion data) {
    return OcOutboxRow(
      opId: data.opId.present ? data.opId.value : this.opId,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      room: data.room.present ? data.room.value : this.room,
      kind: data.kind.present ? data.kind.value : this.kind,
      payload: data.payload.present ? data.payload.value : this.payload,
      file: data.file.present ? data.file.value : this.file,
      local: data.local.present ? data.local.value : this.local,
      state: data.state.present ? data.state.value : this.state,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      nextAt: data.nextAt.present ? data.nextAt.value : this.nextAt,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OcOutboxRow(')
          ..write('opId: $opId, ')
          ..write('clientId: $clientId, ')
          ..write('room: $room, ')
          ..write('kind: $kind, ')
          ..write('payload: $payload, ')
          ..write('file: $file, ')
          ..write('local: $local, ')
          ..write('state: $state, ')
          ..write('attempts: $attempts, ')
          ..write('nextAt: $nextAt, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    opId,
    clientId,
    room,
    kind,
    payload,
    $driftBlobEquality.hash(file),
    local,
    state,
    attempts,
    nextAt,
    lastError,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OcOutboxRow &&
          other.opId == this.opId &&
          other.clientId == this.clientId &&
          other.room == this.room &&
          other.kind == this.kind &&
          other.payload == this.payload &&
          $driftBlobEquality.equals(other.file, this.file) &&
          other.local == this.local &&
          other.state == this.state &&
          other.attempts == this.attempts &&
          other.nextAt == this.nextAt &&
          other.lastError == this.lastError &&
          other.createdAt == this.createdAt);
}

class OutboxCompanion extends UpdateCompanion<OcOutboxRow> {
  final Value<String> opId;
  final Value<String> clientId;
  final Value<String> room;
  final Value<String> kind;
  final Value<String> payload;
  final Value<Uint8List?> file;
  final Value<String> local;
  final Value<String> state;
  final Value<int> attempts;
  final Value<int> nextAt;
  final Value<String?> lastError;
  final Value<int> createdAt;
  final Value<int> rowid;
  const OutboxCompanion({
    this.opId = const Value.absent(),
    this.clientId = const Value.absent(),
    this.room = const Value.absent(),
    this.kind = const Value.absent(),
    this.payload = const Value.absent(),
    this.file = const Value.absent(),
    this.local = const Value.absent(),
    this.state = const Value.absent(),
    this.attempts = const Value.absent(),
    this.nextAt = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OutboxCompanion.insert({
    required String opId,
    required String clientId,
    required String room,
    required String kind,
    required String payload,
    this.file = const Value.absent(),
    required String local,
    this.state = const Value.absent(),
    this.attempts = const Value.absent(),
    this.nextAt = const Value.absent(),
    this.lastError = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : opId = Value(opId),
       clientId = Value(clientId),
       room = Value(room),
       kind = Value(kind),
       payload = Value(payload),
       local = Value(local),
       createdAt = Value(createdAt);
  static Insertable<OcOutboxRow> custom({
    Expression<String>? opId,
    Expression<String>? clientId,
    Expression<String>? room,
    Expression<String>? kind,
    Expression<String>? payload,
    Expression<Uint8List>? file,
    Expression<String>? local,
    Expression<String>? state,
    Expression<int>? attempts,
    Expression<int>? nextAt,
    Expression<String>? lastError,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (opId != null) 'op_id': opId,
      if (clientId != null) 'client_id': clientId,
      if (room != null) 'room': room,
      if (kind != null) 'kind': kind,
      if (payload != null) 'payload': payload,
      if (file != null) 'file': file,
      if (local != null) 'local': local,
      if (state != null) 'state': state,
      if (attempts != null) 'attempts': attempts,
      if (nextAt != null) 'next_at': nextAt,
      if (lastError != null) 'last_error': lastError,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OutboxCompanion copyWith({
    Value<String>? opId,
    Value<String>? clientId,
    Value<String>? room,
    Value<String>? kind,
    Value<String>? payload,
    Value<Uint8List?>? file,
    Value<String>? local,
    Value<String>? state,
    Value<int>? attempts,
    Value<int>? nextAt,
    Value<String?>? lastError,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return OutboxCompanion(
      opId: opId ?? this.opId,
      clientId: clientId ?? this.clientId,
      room: room ?? this.room,
      kind: kind ?? this.kind,
      payload: payload ?? this.payload,
      file: file ?? this.file,
      local: local ?? this.local,
      state: state ?? this.state,
      attempts: attempts ?? this.attempts,
      nextAt: nextAt ?? this.nextAt,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (opId.present) {
      map['op_id'] = Variable<String>(opId.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (room.present) {
      map['room'] = Variable<String>(room.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (file.present) {
      map['file'] = Variable<Uint8List>(file.value);
    }
    if (local.present) {
      map['local'] = Variable<String>(local.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (nextAt.present) {
      map['next_at'] = Variable<int>(nextAt.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxCompanion(')
          ..write('opId: $opId, ')
          ..write('clientId: $clientId, ')
          ..write('room: $room, ')
          ..write('kind: $kind, ')
          ..write('payload: $payload, ')
          ..write('file: $file, ')
          ..write('local: $local, ')
          ..write('state: $state, ')
          ..write('attempts: $attempts, ')
          ..write('nextAt: $nextAt, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProfilesTable extends Profiles
    with TableInfo<$ProfilesTable, OcProfileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jsonMeta = const VerificationMeta('json');
  @override
  late final GeneratedColumn<String> json = GeneratedColumn<String>(
    'json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, json];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<OcProfileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('json')) {
      context.handle(
        _jsonMeta,
        json.isAcceptableOrUnknown(data['json']!, _jsonMeta),
      );
    } else if (isInserting) {
      context.missing(_jsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OcProfileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OcProfileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      json: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}json'],
      )!,
    );
  }

  @override
  $ProfilesTable createAlias(String alias) {
    return $ProfilesTable(attachedDatabase, alias);
  }
}

class OcProfileRow extends DataClass implements Insertable<OcProfileRow> {
  final String id;
  final String json;
  const OcProfileRow({required this.id, required this.json});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['json'] = Variable<String>(json);
    return map;
  }

  ProfilesCompanion toCompanion(bool nullToAbsent) {
    return ProfilesCompanion(id: Value(id), json: Value(json));
  }

  factory OcProfileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OcProfileRow(
      id: serializer.fromJson<String>(json['id']),
      json: serializer.fromJson<String>(json['json']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'json': serializer.toJson<String>(json),
    };
  }

  OcProfileRow copyWith({String? id, String? json}) =>
      OcProfileRow(id: id ?? this.id, json: json ?? this.json);
  OcProfileRow copyWithCompanion(ProfilesCompanion data) {
    return OcProfileRow(
      id: data.id.present ? data.id.value : this.id,
      json: data.json.present ? data.json.value : this.json,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OcProfileRow(')
          ..write('id: $id, ')
          ..write('json: $json')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, json);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OcProfileRow && other.id == this.id && other.json == this.json);
}

class ProfilesCompanion extends UpdateCompanion<OcProfileRow> {
  final Value<String> id;
  final Value<String> json;
  final Value<int> rowid;
  const ProfilesCompanion({
    this.id = const Value.absent(),
    this.json = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProfilesCompanion.insert({
    required String id,
    required String json,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       json = Value(json);
  static Insertable<OcProfileRow> custom({
    Expression<String>? id,
    Expression<String>? json,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (json != null) 'json': json,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProfilesCompanion copyWith({
    Value<String>? id,
    Value<String>? json,
    Value<int>? rowid,
  }) {
    return ProfilesCompanion(
      id: id ?? this.id,
      json: json ?? this.json,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (json.present) {
      map['json'] = Variable<String>(json.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProfilesCompanion(')
          ..write('id: $id, ')
          ..write('json: $json, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $KeyValuesTable extends KeyValues
    with TableInfo<$KeyValuesTable, OcValueRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyValuesTable(this.attachedDatabase, [this._alias]);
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
  static const String $name = 'key_values';
  @override
  VerificationContext validateIntegrity(
    Insertable<OcValueRow> instance, {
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
  OcValueRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OcValueRow(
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
  $KeyValuesTable createAlias(String alias) {
    return $KeyValuesTable(attachedDatabase, alias);
  }
}

class OcValueRow extends DataClass implements Insertable<OcValueRow> {
  final String key;
  final String value;
  const OcValueRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  KeyValuesCompanion toCompanion(bool nullToAbsent) {
    return KeyValuesCompanion(key: Value(key), value: Value(value));
  }

  factory OcValueRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OcValueRow(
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

  OcValueRow copyWith({String? key, String? value}) =>
      OcValueRow(key: key ?? this.key, value: value ?? this.value);
  OcValueRow copyWithCompanion(KeyValuesCompanion data) {
    return OcValueRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OcValueRow(')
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
      (other is OcValueRow &&
          other.key == this.key &&
          other.value == this.value);
}

class KeyValuesCompanion extends UpdateCompanion<OcValueRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const KeyValuesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KeyValuesCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<OcValueRow> custom({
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

  KeyValuesCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return KeyValuesCompanion(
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
    return (StringBuffer('KeyValuesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HiddenMessagesTable extends HiddenMessages
    with TableInfo<$HiddenMessagesTable, OcHiddenRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HiddenMessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _roomMeta = const VerificationMeta('room');
  @override
  late final GeneratedColumn<String> room = GeneratedColumn<String>(
    'room',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, room, at];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'hidden_messages';
  @override
  VerificationContext validateIntegrity(
    Insertable<OcHiddenRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('room')) {
      context.handle(
        _roomMeta,
        room.isAcceptableOrUnknown(data['room']!, _roomMeta),
      );
    } else if (isInserting) {
      context.missing(_roomMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OcHiddenRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OcHiddenRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      room: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}room'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}at'],
      )!,
    );
  }

  @override
  $HiddenMessagesTable createAlias(String alias) {
    return $HiddenMessagesTable(attachedDatabase, alias);
  }
}

class OcHiddenRow extends DataClass implements Insertable<OcHiddenRow> {
  final String id;
  final String room;
  final int at;
  const OcHiddenRow({required this.id, required this.room, required this.at});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['room'] = Variable<String>(room);
    map['at'] = Variable<int>(at);
    return map;
  }

  HiddenMessagesCompanion toCompanion(bool nullToAbsent) {
    return HiddenMessagesCompanion(
      id: Value(id),
      room: Value(room),
      at: Value(at),
    );
  }

  factory OcHiddenRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OcHiddenRow(
      id: serializer.fromJson<String>(json['id']),
      room: serializer.fromJson<String>(json['room']),
      at: serializer.fromJson<int>(json['at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'room': serializer.toJson<String>(room),
      'at': serializer.toJson<int>(at),
    };
  }

  OcHiddenRow copyWith({String? id, String? room, int? at}) => OcHiddenRow(
    id: id ?? this.id,
    room: room ?? this.room,
    at: at ?? this.at,
  );
  OcHiddenRow copyWithCompanion(HiddenMessagesCompanion data) {
    return OcHiddenRow(
      id: data.id.present ? data.id.value : this.id,
      room: data.room.present ? data.room.value : this.room,
      at: data.at.present ? data.at.value : this.at,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OcHiddenRow(')
          ..write('id: $id, ')
          ..write('room: $room, ')
          ..write('at: $at')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, room, at);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OcHiddenRow &&
          other.id == this.id &&
          other.room == this.room &&
          other.at == this.at);
}

class HiddenMessagesCompanion extends UpdateCompanion<OcHiddenRow> {
  final Value<String> id;
  final Value<String> room;
  final Value<int> at;
  final Value<int> rowid;
  const HiddenMessagesCompanion({
    this.id = const Value.absent(),
    this.room = const Value.absent(),
    this.at = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HiddenMessagesCompanion.insert({
    required String id,
    required String room,
    required int at,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       room = Value(room),
       at = Value(at);
  static Insertable<OcHiddenRow> custom({
    Expression<String>? id,
    Expression<String>? room,
    Expression<int>? at,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (room != null) 'room': room,
      if (at != null) 'at': at,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HiddenMessagesCompanion copyWith({
    Value<String>? id,
    Value<String>? room,
    Value<int>? at,
    Value<int>? rowid,
  }) {
    return HiddenMessagesCompanion(
      id: id ?? this.id,
      room: room ?? this.room,
      at: at ?? this.at,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (room.present) {
      map['room'] = Variable<String>(room.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HiddenMessagesCompanion(')
          ..write('id: $id, ')
          ..write('room: $room, ')
          ..write('at: $at, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $E2eeStoreTable extends E2eeStore
    with TableInfo<$E2eeStoreTable, OcE2eeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $E2eeStoreTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<Uint8List> value = GeneratedColumn<Uint8List>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [kind, id, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'e2ee_store';
  @override
  VerificationContext validateIntegrity(
    Insertable<OcE2eeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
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
  Set<GeneratedColumn> get $primaryKey => {kind, id};
  @override
  OcE2eeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OcE2eeRow(
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $E2eeStoreTable createAlias(String alias) {
    return $E2eeStoreTable(attachedDatabase, alias);
  }
}

class OcE2eeRow extends DataClass implements Insertable<OcE2eeRow> {
  final String kind;
  final String id;
  final Uint8List value;
  const OcE2eeRow({required this.kind, required this.id, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['kind'] = Variable<String>(kind);
    map['id'] = Variable<String>(id);
    map['value'] = Variable<Uint8List>(value);
    return map;
  }

  E2eeStoreCompanion toCompanion(bool nullToAbsent) {
    return E2eeStoreCompanion(
      kind: Value(kind),
      id: Value(id),
      value: Value(value),
    );
  }

  factory OcE2eeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OcE2eeRow(
      kind: serializer.fromJson<String>(json['kind']),
      id: serializer.fromJson<String>(json['id']),
      value: serializer.fromJson<Uint8List>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'kind': serializer.toJson<String>(kind),
      'id': serializer.toJson<String>(id),
      'value': serializer.toJson<Uint8List>(value),
    };
  }

  OcE2eeRow copyWith({String? kind, String? id, Uint8List? value}) => OcE2eeRow(
    kind: kind ?? this.kind,
    id: id ?? this.id,
    value: value ?? this.value,
  );
  OcE2eeRow copyWithCompanion(E2eeStoreCompanion data) {
    return OcE2eeRow(
      kind: data.kind.present ? data.kind.value : this.kind,
      id: data.id.present ? data.id.value : this.id,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OcE2eeRow(')
          ..write('kind: $kind, ')
          ..write('id: $id, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(kind, id, $driftBlobEquality.hash(value));
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OcE2eeRow &&
          other.kind == this.kind &&
          other.id == this.id &&
          $driftBlobEquality.equals(other.value, this.value));
}

class E2eeStoreCompanion extends UpdateCompanion<OcE2eeRow> {
  final Value<String> kind;
  final Value<String> id;
  final Value<Uint8List> value;
  final Value<int> rowid;
  const E2eeStoreCompanion({
    this.kind = const Value.absent(),
    this.id = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  E2eeStoreCompanion.insert({
    required String kind,
    required String id,
    required Uint8List value,
    this.rowid = const Value.absent(),
  }) : kind = Value(kind),
       id = Value(id),
       value = Value(value);
  static Insertable<OcE2eeRow> custom({
    Expression<String>? kind,
    Expression<String>? id,
    Expression<Uint8List>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (kind != null) 'kind': kind,
      if (id != null) 'id': id,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  E2eeStoreCompanion copyWith({
    Value<String>? kind,
    Value<String>? id,
    Value<Uint8List>? value,
    Value<int>? rowid,
  }) {
    return E2eeStoreCompanion(
      kind: kind ?? this.kind,
      id: id ?? this.id,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (value.present) {
      map['value'] = Variable<Uint8List>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('E2eeStoreCompanion(')
          ..write('kind: $kind, ')
          ..write('id: $id, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $E2eePlainTable extends E2eePlain
    with TableInfo<$E2eePlainTable, OcPlainRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $E2eePlainTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jsonMeta = const VerificationMeta('json');
  @override
  late final GeneratedColumn<String> json = GeneratedColumn<String>(
    'json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, id, state, json, at];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'e2ee_plain';
  @override
  VerificationContext validateIntegrity(
    Insertable<OcPlainRow> instance, {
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
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    } else if (isInserting) {
      context.missing(_stateMeta);
    }
    if (data.containsKey('json')) {
      context.handle(
        _jsonMeta,
        json.isAcceptableOrUnknown(data['json']!, _jsonMeta),
      );
    } else if (isInserting) {
      context.missing(_jsonMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  OcPlainRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OcPlainRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      json: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}json'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}at'],
      )!,
    );
  }

  @override
  $E2eePlainTable createAlias(String alias) {
    return $E2eePlainTable(attachedDatabase, alias);
  }
}

class OcPlainRow extends DataClass implements Insertable<OcPlainRow> {
  final String key;
  final String id;
  final String state;
  final String json;
  final int at;
  const OcPlainRow({
    required this.key,
    required this.id,
    required this.state,
    required this.json,
    required this.at,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['id'] = Variable<String>(id);
    map['state'] = Variable<String>(state);
    map['json'] = Variable<String>(json);
    map['at'] = Variable<int>(at);
    return map;
  }

  E2eePlainCompanion toCompanion(bool nullToAbsent) {
    return E2eePlainCompanion(
      key: Value(key),
      id: Value(id),
      state: Value(state),
      json: Value(json),
      at: Value(at),
    );
  }

  factory OcPlainRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OcPlainRow(
      key: serializer.fromJson<String>(json['key']),
      id: serializer.fromJson<String>(json['id']),
      state: serializer.fromJson<String>(json['state']),
      json: serializer.fromJson<String>(json['json']),
      at: serializer.fromJson<int>(json['at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'id': serializer.toJson<String>(id),
      'state': serializer.toJson<String>(state),
      'json': serializer.toJson<String>(json),
      'at': serializer.toJson<int>(at),
    };
  }

  OcPlainRow copyWith({
    String? key,
    String? id,
    String? state,
    String? json,
    int? at,
  }) => OcPlainRow(
    key: key ?? this.key,
    id: id ?? this.id,
    state: state ?? this.state,
    json: json ?? this.json,
    at: at ?? this.at,
  );
  OcPlainRow copyWithCompanion(E2eePlainCompanion data) {
    return OcPlainRow(
      key: data.key.present ? data.key.value : this.key,
      id: data.id.present ? data.id.value : this.id,
      state: data.state.present ? data.state.value : this.state,
      json: data.json.present ? data.json.value : this.json,
      at: data.at.present ? data.at.value : this.at,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OcPlainRow(')
          ..write('key: $key, ')
          ..write('id: $id, ')
          ..write('state: $state, ')
          ..write('json: $json, ')
          ..write('at: $at')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, id, state, json, at);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OcPlainRow &&
          other.key == this.key &&
          other.id == this.id &&
          other.state == this.state &&
          other.json == this.json &&
          other.at == this.at);
}

class E2eePlainCompanion extends UpdateCompanion<OcPlainRow> {
  final Value<String> key;
  final Value<String> id;
  final Value<String> state;
  final Value<String> json;
  final Value<int> at;
  final Value<int> rowid;
  const E2eePlainCompanion({
    this.key = const Value.absent(),
    this.id = const Value.absent(),
    this.state = const Value.absent(),
    this.json = const Value.absent(),
    this.at = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  E2eePlainCompanion.insert({
    required String key,
    required String id,
    required String state,
    required String json,
    required int at,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       id = Value(id),
       state = Value(state),
       json = Value(json),
       at = Value(at);
  static Insertable<OcPlainRow> custom({
    Expression<String>? key,
    Expression<String>? id,
    Expression<String>? state,
    Expression<String>? json,
    Expression<int>? at,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (id != null) 'id': id,
      if (state != null) 'state': state,
      if (json != null) 'json': json,
      if (at != null) 'at': at,
      if (rowid != null) 'rowid': rowid,
    });
  }

  E2eePlainCompanion copyWith({
    Value<String>? key,
    Value<String>? id,
    Value<String>? state,
    Value<String>? json,
    Value<int>? at,
    Value<int>? rowid,
  }) {
    return E2eePlainCompanion(
      key: key ?? this.key,
      id: id ?? this.id,
      state: state ?? this.state,
      json: json ?? this.json,
      at: at ?? this.at,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (json.present) {
      map['json'] = Variable<String>(json.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('E2eePlainCompanion(')
          ..write('key: $key, ')
          ..write('id: $id, ')
          ..write('state: $state, ')
          ..write('json: $json, ')
          ..write('at: $at, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $VoiceTextsTable extends VoiceTexts
    with TableInfo<$VoiceTextsTable, OcVoiceTextRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VoiceTextsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _langMeta = const VerificationMeta('lang');
  @override
  late final GeneratedColumn<String> lang = GeneratedColumn<String>(
    'lang',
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
  static const VerificationMeta _openMeta = const VerificationMeta('open');
  @override
  late final GeneratedColumn<bool> open = GeneratedColumn<bool>(
    'open',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("open" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [id, lang, words, open];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'voice_texts';
  @override
  VerificationContext validateIntegrity(
    Insertable<OcVoiceTextRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('lang')) {
      context.handle(
        _langMeta,
        lang.isAcceptableOrUnknown(data['lang']!, _langMeta),
      );
    } else if (isInserting) {
      context.missing(_langMeta);
    }
    if (data.containsKey('words')) {
      context.handle(
        _wordsMeta,
        words.isAcceptableOrUnknown(data['words']!, _wordsMeta),
      );
    } else if (isInserting) {
      context.missing(_wordsMeta);
    }
    if (data.containsKey('open')) {
      context.handle(
        _openMeta,
        open.isAcceptableOrUnknown(data['open']!, _openMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OcVoiceTextRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OcVoiceTextRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      lang: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lang'],
      )!,
      words: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}words'],
      )!,
      open: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}open'],
      )!,
    );
  }

  @override
  $VoiceTextsTable createAlias(String alias) {
    return $VoiceTextsTable(attachedDatabase, alias);
  }
}

class OcVoiceTextRow extends DataClass implements Insertable<OcVoiceTextRow> {
  final String id;
  final String lang;
  final String words;

  /// shown under the voice message
  final bool open;
  const OcVoiceTextRow({
    required this.id,
    required this.lang,
    required this.words,
    required this.open,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['lang'] = Variable<String>(lang);
    map['words'] = Variable<String>(words);
    map['open'] = Variable<bool>(open);
    return map;
  }

  VoiceTextsCompanion toCompanion(bool nullToAbsent) {
    return VoiceTextsCompanion(
      id: Value(id),
      lang: Value(lang),
      words: Value(words),
      open: Value(open),
    );
  }

  factory OcVoiceTextRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OcVoiceTextRow(
      id: serializer.fromJson<String>(json['id']),
      lang: serializer.fromJson<String>(json['lang']),
      words: serializer.fromJson<String>(json['words']),
      open: serializer.fromJson<bool>(json['open']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'lang': serializer.toJson<String>(lang),
      'words': serializer.toJson<String>(words),
      'open': serializer.toJson<bool>(open),
    };
  }

  OcVoiceTextRow copyWith({
    String? id,
    String? lang,
    String? words,
    bool? open,
  }) => OcVoiceTextRow(
    id: id ?? this.id,
    lang: lang ?? this.lang,
    words: words ?? this.words,
    open: open ?? this.open,
  );
  OcVoiceTextRow copyWithCompanion(VoiceTextsCompanion data) {
    return OcVoiceTextRow(
      id: data.id.present ? data.id.value : this.id,
      lang: data.lang.present ? data.lang.value : this.lang,
      words: data.words.present ? data.words.value : this.words,
      open: data.open.present ? data.open.value : this.open,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OcVoiceTextRow(')
          ..write('id: $id, ')
          ..write('lang: $lang, ')
          ..write('words: $words, ')
          ..write('open: $open')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, lang, words, open);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OcVoiceTextRow &&
          other.id == this.id &&
          other.lang == this.lang &&
          other.words == this.words &&
          other.open == this.open);
}

class VoiceTextsCompanion extends UpdateCompanion<OcVoiceTextRow> {
  final Value<String> id;
  final Value<String> lang;
  final Value<String> words;
  final Value<bool> open;
  final Value<int> rowid;
  const VoiceTextsCompanion({
    this.id = const Value.absent(),
    this.lang = const Value.absent(),
    this.words = const Value.absent(),
    this.open = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VoiceTextsCompanion.insert({
    required String id,
    required String lang,
    required String words,
    this.open = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       lang = Value(lang),
       words = Value(words);
  static Insertable<OcVoiceTextRow> custom({
    Expression<String>? id,
    Expression<String>? lang,
    Expression<String>? words,
    Expression<bool>? open,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (lang != null) 'lang': lang,
      if (words != null) 'words': words,
      if (open != null) 'open': open,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VoiceTextsCompanion copyWith({
    Value<String>? id,
    Value<String>? lang,
    Value<String>? words,
    Value<bool>? open,
    Value<int>? rowid,
  }) {
    return VoiceTextsCompanion(
      id: id ?? this.id,
      lang: lang ?? this.lang,
      words: words ?? this.words,
      open: open ?? this.open,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (lang.present) {
      map['lang'] = Variable<String>(lang.value);
    }
    if (words.present) {
      map['words'] = Variable<String>(words.value);
    }
    if (open.present) {
      map['open'] = Variable<bool>(open.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VoiceTextsCompanion(')
          ..write('id: $id, ')
          ..write('lang: $lang, ')
          ..write('words: $words, ')
          ..write('open: $open, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MessageTranslationsTable extends MessageTranslations
    with TableInfo<$MessageTranslationsTable, OcTranslationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MessageTranslationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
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
  static const VerificationMeta _langMeta = const VerificationMeta('lang');
  @override
  late final GeneratedColumn<String> lang = GeneratedColumn<String>(
    'lang',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wasInMeta = const VerificationMeta('wasIn');
  @override
  late final GeneratedColumn<String> wasIn = GeneratedColumn<String>(
    'was_in',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _googleMeta = const VerificationMeta('google');
  @override
  late final GeneratedColumn<bool> google = GeneratedColumn<bool>(
    'google',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("google" IN (0, 1))',
    ),
  );
  static const VerificationMeta _openMeta = const VerificationMeta('open');
  @override
  late final GeneratedColumn<bool> open = GeneratedColumn<bool>(
    'open',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("open" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    source,
    words,
    lang,
    wasIn,
    google,
    open,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'message_translations';
  @override
  VerificationContext validateIntegrity(
    Insertable<OcTranslationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('words')) {
      context.handle(
        _wordsMeta,
        words.isAcceptableOrUnknown(data['words']!, _wordsMeta),
      );
    } else if (isInserting) {
      context.missing(_wordsMeta);
    }
    if (data.containsKey('lang')) {
      context.handle(
        _langMeta,
        lang.isAcceptableOrUnknown(data['lang']!, _langMeta),
      );
    } else if (isInserting) {
      context.missing(_langMeta);
    }
    if (data.containsKey('was_in')) {
      context.handle(
        _wasInMeta,
        wasIn.isAcceptableOrUnknown(data['was_in']!, _wasInMeta),
      );
    } else if (isInserting) {
      context.missing(_wasInMeta);
    }
    if (data.containsKey('google')) {
      context.handle(
        _googleMeta,
        google.isAcceptableOrUnknown(data['google']!, _googleMeta),
      );
    } else if (isInserting) {
      context.missing(_googleMeta);
    }
    if (data.containsKey('open')) {
      context.handle(
        _openMeta,
        open.isAcceptableOrUnknown(data['open']!, _openMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OcTranslationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OcTranslationRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      words: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}words'],
      )!,
      lang: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lang'],
      )!,
      wasIn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}was_in'],
      )!,
      google: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}google'],
      )!,
      open: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}open'],
      )!,
    );
  }

  @override
  $MessageTranslationsTable createAlias(String alias) {
    return $MessageTranslationsTable(attachedDatabase, alias);
  }
}

class OcTranslationRow extends DataClass
    implements Insertable<OcTranslationRow> {
  final String id;

  /// what the message said when it was translated
  final String source;
  final String words;
  final String lang;

  /// the name of the language it was in
  final String wasIn;

  /// by Google Translate
  final bool google;

  /// shown in place of the message
  final bool open;
  const OcTranslationRow({
    required this.id,
    required this.source,
    required this.words,
    required this.lang,
    required this.wasIn,
    required this.google,
    required this.open,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source'] = Variable<String>(source);
    map['words'] = Variable<String>(words);
    map['lang'] = Variable<String>(lang);
    map['was_in'] = Variable<String>(wasIn);
    map['google'] = Variable<bool>(google);
    map['open'] = Variable<bool>(open);
    return map;
  }

  MessageTranslationsCompanion toCompanion(bool nullToAbsent) {
    return MessageTranslationsCompanion(
      id: Value(id),
      source: Value(source),
      words: Value(words),
      lang: Value(lang),
      wasIn: Value(wasIn),
      google: Value(google),
      open: Value(open),
    );
  }

  factory OcTranslationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OcTranslationRow(
      id: serializer.fromJson<String>(json['id']),
      source: serializer.fromJson<String>(json['source']),
      words: serializer.fromJson<String>(json['words']),
      lang: serializer.fromJson<String>(json['lang']),
      wasIn: serializer.fromJson<String>(json['wasIn']),
      google: serializer.fromJson<bool>(json['google']),
      open: serializer.fromJson<bool>(json['open']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'source': serializer.toJson<String>(source),
      'words': serializer.toJson<String>(words),
      'lang': serializer.toJson<String>(lang),
      'wasIn': serializer.toJson<String>(wasIn),
      'google': serializer.toJson<bool>(google),
      'open': serializer.toJson<bool>(open),
    };
  }

  OcTranslationRow copyWith({
    String? id,
    String? source,
    String? words,
    String? lang,
    String? wasIn,
    bool? google,
    bool? open,
  }) => OcTranslationRow(
    id: id ?? this.id,
    source: source ?? this.source,
    words: words ?? this.words,
    lang: lang ?? this.lang,
    wasIn: wasIn ?? this.wasIn,
    google: google ?? this.google,
    open: open ?? this.open,
  );
  OcTranslationRow copyWithCompanion(MessageTranslationsCompanion data) {
    return OcTranslationRow(
      id: data.id.present ? data.id.value : this.id,
      source: data.source.present ? data.source.value : this.source,
      words: data.words.present ? data.words.value : this.words,
      lang: data.lang.present ? data.lang.value : this.lang,
      wasIn: data.wasIn.present ? data.wasIn.value : this.wasIn,
      google: data.google.present ? data.google.value : this.google,
      open: data.open.present ? data.open.value : this.open,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OcTranslationRow(')
          ..write('id: $id, ')
          ..write('source: $source, ')
          ..write('words: $words, ')
          ..write('lang: $lang, ')
          ..write('wasIn: $wasIn, ')
          ..write('google: $google, ')
          ..write('open: $open')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, source, words, lang, wasIn, google, open);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OcTranslationRow &&
          other.id == this.id &&
          other.source == this.source &&
          other.words == this.words &&
          other.lang == this.lang &&
          other.wasIn == this.wasIn &&
          other.google == this.google &&
          other.open == this.open);
}

class MessageTranslationsCompanion extends UpdateCompanion<OcTranslationRow> {
  final Value<String> id;
  final Value<String> source;
  final Value<String> words;
  final Value<String> lang;
  final Value<String> wasIn;
  final Value<bool> google;
  final Value<bool> open;
  final Value<int> rowid;
  const MessageTranslationsCompanion({
    this.id = const Value.absent(),
    this.source = const Value.absent(),
    this.words = const Value.absent(),
    this.lang = const Value.absent(),
    this.wasIn = const Value.absent(),
    this.google = const Value.absent(),
    this.open = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MessageTranslationsCompanion.insert({
    required String id,
    required String source,
    required String words,
    required String lang,
    required String wasIn,
    required bool google,
    this.open = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       source = Value(source),
       words = Value(words),
       lang = Value(lang),
       wasIn = Value(wasIn),
       google = Value(google);
  static Insertable<OcTranslationRow> custom({
    Expression<String>? id,
    Expression<String>? source,
    Expression<String>? words,
    Expression<String>? lang,
    Expression<String>? wasIn,
    Expression<bool>? google,
    Expression<bool>? open,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (source != null) 'source': source,
      if (words != null) 'words': words,
      if (lang != null) 'lang': lang,
      if (wasIn != null) 'was_in': wasIn,
      if (google != null) 'google': google,
      if (open != null) 'open': open,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MessageTranslationsCompanion copyWith({
    Value<String>? id,
    Value<String>? source,
    Value<String>? words,
    Value<String>? lang,
    Value<String>? wasIn,
    Value<bool>? google,
    Value<bool>? open,
    Value<int>? rowid,
  }) {
    return MessageTranslationsCompanion(
      id: id ?? this.id,
      source: source ?? this.source,
      words: words ?? this.words,
      lang: lang ?? this.lang,
      wasIn: wasIn ?? this.wasIn,
      google: google ?? this.google,
      open: open ?? this.open,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (words.present) {
      map['words'] = Variable<String>(words.value);
    }
    if (lang.present) {
      map['lang'] = Variable<String>(lang.value);
    }
    if (wasIn.present) {
      map['was_in'] = Variable<String>(wasIn.value);
    }
    if (google.present) {
      map['google'] = Variable<bool>(google.value);
    }
    if (open.present) {
      map['open'] = Variable<bool>(open.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MessageTranslationsCompanion(')
          ..write('id: $id, ')
          ..write('source: $source, ')
          ..write('words: $words, ')
          ..write('lang: $lang, ')
          ..write('wasIn: $wasIn, ')
          ..write('google: $google, ')
          ..write('open: $open, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SavedMessagesTable extends SavedMessages
    with TableInfo<$SavedMessagesTable, OcSavedRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SavedMessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _uidMeta = const VerificationMeta('uid');
  @override
  late final GeneratedColumn<String> uid = GeneratedColumn<String>(
    'uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jsonMeta = const VerificationMeta('json');
  @override
  late final GeneratedColumn<String> json = GeneratedColumn<String>(
    'json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [uid, id, at, json];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'saved_messages';
  @override
  VerificationContext validateIntegrity(
    Insertable<OcSavedRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('uid')) {
      context.handle(
        _uidMeta,
        uid.isAcceptableOrUnknown(data['uid']!, _uidMeta),
      );
    } else if (isInserting) {
      context.missing(_uidMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('json')) {
      context.handle(
        _jsonMeta,
        json.isAcceptableOrUnknown(data['json']!, _jsonMeta),
      );
    } else if (isInserting) {
      context.missing(_jsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {uid, id};
  @override
  OcSavedRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OcSavedRow(
      uid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}uid'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}at'],
      )!,
      json: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}json'],
      )!,
    );
  }

  @override
  $SavedMessagesTable createAlias(String alias) {
    return $SavedMessagesTable(attachedDatabase, alias);
  }
}

class OcSavedRow extends DataClass implements Insertable<OcSavedRow> {
  final String uid;
  final String id;
  final int at;
  final String json;
  const OcSavedRow({
    required this.uid,
    required this.id,
    required this.at,
    required this.json,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['uid'] = Variable<String>(uid);
    map['id'] = Variable<String>(id);
    map['at'] = Variable<int>(at);
    map['json'] = Variable<String>(json);
    return map;
  }

  SavedMessagesCompanion toCompanion(bool nullToAbsent) {
    return SavedMessagesCompanion(
      uid: Value(uid),
      id: Value(id),
      at: Value(at),
      json: Value(json),
    );
  }

  factory OcSavedRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OcSavedRow(
      uid: serializer.fromJson<String>(json['uid']),
      id: serializer.fromJson<String>(json['id']),
      at: serializer.fromJson<int>(json['at']),
      json: serializer.fromJson<String>(json['json']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'uid': serializer.toJson<String>(uid),
      'id': serializer.toJson<String>(id),
      'at': serializer.toJson<int>(at),
      'json': serializer.toJson<String>(json),
    };
  }

  OcSavedRow copyWith({String? uid, String? id, int? at, String? json}) =>
      OcSavedRow(
        uid: uid ?? this.uid,
        id: id ?? this.id,
        at: at ?? this.at,
        json: json ?? this.json,
      );
  OcSavedRow copyWithCompanion(SavedMessagesCompanion data) {
    return OcSavedRow(
      uid: data.uid.present ? data.uid.value : this.uid,
      id: data.id.present ? data.id.value : this.id,
      at: data.at.present ? data.at.value : this.at,
      json: data.json.present ? data.json.value : this.json,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OcSavedRow(')
          ..write('uid: $uid, ')
          ..write('id: $id, ')
          ..write('at: $at, ')
          ..write('json: $json')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(uid, id, at, json);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OcSavedRow &&
          other.uid == this.uid &&
          other.id == this.id &&
          other.at == this.at &&
          other.json == this.json);
}

class SavedMessagesCompanion extends UpdateCompanion<OcSavedRow> {
  final Value<String> uid;
  final Value<String> id;
  final Value<int> at;
  final Value<String> json;
  final Value<int> rowid;
  const SavedMessagesCompanion({
    this.uid = const Value.absent(),
    this.id = const Value.absent(),
    this.at = const Value.absent(),
    this.json = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SavedMessagesCompanion.insert({
    required String uid,
    required String id,
    required int at,
    required String json,
    this.rowid = const Value.absent(),
  }) : uid = Value(uid),
       id = Value(id),
       at = Value(at),
       json = Value(json);
  static Insertable<OcSavedRow> custom({
    Expression<String>? uid,
    Expression<String>? id,
    Expression<int>? at,
    Expression<String>? json,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (uid != null) 'uid': uid,
      if (id != null) 'id': id,
      if (at != null) 'at': at,
      if (json != null) 'json': json,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SavedMessagesCompanion copyWith({
    Value<String>? uid,
    Value<String>? id,
    Value<int>? at,
    Value<String>? json,
    Value<int>? rowid,
  }) {
    return SavedMessagesCompanion(
      uid: uid ?? this.uid,
      id: id ?? this.id,
      at: at ?? this.at,
      json: json ?? this.json,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (uid.present) {
      map['uid'] = Variable<String>(uid.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    if (json.present) {
      map['json'] = Variable<String>(json.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavedMessagesCompanion(')
          ..write('uid: $uid, ')
          ..write('id: $id, ')
          ..write('at: $at, ')
          ..write('json: $json, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$OcDatabase extends GeneratedDatabase {
  _$OcDatabase(QueryExecutor e) : super(e);
  $OcDatabaseManager get managers => $OcDatabaseManager(this);
  late final $MessagesTable messages = $MessagesTable(this);
  late final $OutboxTable outbox = $OutboxTable(this);
  late final $ProfilesTable profiles = $ProfilesTable(this);
  late final $KeyValuesTable keyValues = $KeyValuesTable(this);
  late final $HiddenMessagesTable hiddenMessages = $HiddenMessagesTable(this);
  late final $E2eeStoreTable e2eeStore = $E2eeStoreTable(this);
  late final $E2eePlainTable e2eePlain = $E2eePlainTable(this);
  late final $VoiceTextsTable voiceTexts = $VoiceTextsTable(this);
  late final $MessageTranslationsTable messageTranslations =
      $MessageTranslationsTable(this);
  late final $SavedMessagesTable savedMessages = $SavedMessagesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    messages,
    outbox,
    profiles,
    keyValues,
    hiddenMessages,
    e2eeStore,
    e2eePlain,
    voiceTexts,
    messageTranslations,
    savedMessages,
  ];
}

typedef $$MessagesTableCreateCompanionBuilder =
    MessagesCompanion Function({
      required String id,
      required String room,
      required int ts,
      Value<int> up,
      required String json,
      Value<int> rowid,
    });
typedef $$MessagesTableUpdateCompanionBuilder =
    MessagesCompanion Function({
      Value<String> id,
      Value<String> room,
      Value<int> ts,
      Value<int> up,
      Value<String> json,
      Value<int> rowid,
    });

class $$MessagesTableFilterComposer
    extends Composer<_$OcDatabase, $MessagesTable> {
  $$MessagesTableFilterComposer({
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

  ColumnFilters<String> get room => $composableBuilder(
    column: $table.room,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ts => $composableBuilder(
    column: $table.ts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get up => $composableBuilder(
    column: $table.up,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MessagesTableOrderingComposer
    extends Composer<_$OcDatabase, $MessagesTable> {
  $$MessagesTableOrderingComposer({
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

  ColumnOrderings<String> get room => $composableBuilder(
    column: $table.room,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ts => $composableBuilder(
    column: $table.ts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get up => $composableBuilder(
    column: $table.up,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MessagesTableAnnotationComposer
    extends Composer<_$OcDatabase, $MessagesTable> {
  $$MessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get room =>
      $composableBuilder(column: $table.room, builder: (column) => column);

  GeneratedColumn<int> get ts =>
      $composableBuilder(column: $table.ts, builder: (column) => column);

  GeneratedColumn<int> get up =>
      $composableBuilder(column: $table.up, builder: (column) => column);

  GeneratedColumn<String> get json =>
      $composableBuilder(column: $table.json, builder: (column) => column);
}

class $$MessagesTableTableManager
    extends
        RootTableManager<
          _$OcDatabase,
          $MessagesTable,
          OcMessageRow,
          $$MessagesTableFilterComposer,
          $$MessagesTableOrderingComposer,
          $$MessagesTableAnnotationComposer,
          $$MessagesTableCreateCompanionBuilder,
          $$MessagesTableUpdateCompanionBuilder,
          (
            OcMessageRow,
            BaseReferences<_$OcDatabase, $MessagesTable, OcMessageRow>,
          ),
          OcMessageRow,
          PrefetchHooks Function()
        > {
  $$MessagesTableTableManager(_$OcDatabase db, $MessagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> room = const Value.absent(),
                Value<int> ts = const Value.absent(),
                Value<int> up = const Value.absent(),
                Value<String> json = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MessagesCompanion(
                id: id,
                room: room,
                ts: ts,
                up: up,
                json: json,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String room,
                required int ts,
                Value<int> up = const Value.absent(),
                required String json,
                Value<int> rowid = const Value.absent(),
              }) => MessagesCompanion.insert(
                id: id,
                room: room,
                ts: ts,
                up: up,
                json: json,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$OcDatabase,
      $MessagesTable,
      OcMessageRow,
      $$MessagesTableFilterComposer,
      $$MessagesTableOrderingComposer,
      $$MessagesTableAnnotationComposer,
      $$MessagesTableCreateCompanionBuilder,
      $$MessagesTableUpdateCompanionBuilder,
      (
        OcMessageRow,
        BaseReferences<_$OcDatabase, $MessagesTable, OcMessageRow>,
      ),
      OcMessageRow,
      PrefetchHooks Function()
    >;
typedef $$OutboxTableCreateCompanionBuilder =
    OutboxCompanion Function({
      required String opId,
      required String clientId,
      required String room,
      required String kind,
      required String payload,
      Value<Uint8List?> file,
      required String local,
      Value<String> state,
      Value<int> attempts,
      Value<int> nextAt,
      Value<String?> lastError,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$OutboxTableUpdateCompanionBuilder =
    OutboxCompanion Function({
      Value<String> opId,
      Value<String> clientId,
      Value<String> room,
      Value<String> kind,
      Value<String> payload,
      Value<Uint8List?> file,
      Value<String> local,
      Value<String> state,
      Value<int> attempts,
      Value<int> nextAt,
      Value<String?> lastError,
      Value<int> createdAt,
      Value<int> rowid,
    });

class $$OutboxTableFilterComposer extends Composer<_$OcDatabase, $OutboxTable> {
  $$OutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get room => $composableBuilder(
    column: $table.room,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get file => $composableBuilder(
    column: $table.file,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get local => $composableBuilder(
    column: $table.local,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextAt => $composableBuilder(
    column: $table.nextAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OutboxTableOrderingComposer
    extends Composer<_$OcDatabase, $OutboxTable> {
  $$OutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clientId => $composableBuilder(
    column: $table.clientId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get room => $composableBuilder(
    column: $table.room,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get file => $composableBuilder(
    column: $table.file,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get local => $composableBuilder(
    column: $table.local,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextAt => $composableBuilder(
    column: $table.nextAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OutboxTableAnnotationComposer
    extends Composer<_$OcDatabase, $OutboxTable> {
  $$OutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get opId =>
      $composableBuilder(column: $table.opId, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<String> get room =>
      $composableBuilder(column: $table.room, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<Uint8List> get file =>
      $composableBuilder(column: $table.file, builder: (column) => column);

  GeneratedColumn<String> get local =>
      $composableBuilder(column: $table.local, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<int> get nextAt =>
      $composableBuilder(column: $table.nextAt, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$OutboxTableTableManager
    extends
        RootTableManager<
          _$OcDatabase,
          $OutboxTable,
          OcOutboxRow,
          $$OutboxTableFilterComposer,
          $$OutboxTableOrderingComposer,
          $$OutboxTableAnnotationComposer,
          $$OutboxTableCreateCompanionBuilder,
          $$OutboxTableUpdateCompanionBuilder,
          (
            OcOutboxRow,
            BaseReferences<_$OcDatabase, $OutboxTable, OcOutboxRow>,
          ),
          OcOutboxRow,
          PrefetchHooks Function()
        > {
  $$OutboxTableTableManager(_$OcDatabase db, $OutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> opId = const Value.absent(),
                Value<String> clientId = const Value.absent(),
                Value<String> room = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<Uint8List?> file = const Value.absent(),
                Value<String> local = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<int> nextAt = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OutboxCompanion(
                opId: opId,
                clientId: clientId,
                room: room,
                kind: kind,
                payload: payload,
                file: file,
                local: local,
                state: state,
                attempts: attempts,
                nextAt: nextAt,
                lastError: lastError,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String opId,
                required String clientId,
                required String room,
                required String kind,
                required String payload,
                Value<Uint8List?> file = const Value.absent(),
                required String local,
                Value<String> state = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<int> nextAt = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => OutboxCompanion.insert(
                opId: opId,
                clientId: clientId,
                room: room,
                kind: kind,
                payload: payload,
                file: file,
                local: local,
                state: state,
                attempts: attempts,
                nextAt: nextAt,
                lastError: lastError,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$OcDatabase,
      $OutboxTable,
      OcOutboxRow,
      $$OutboxTableFilterComposer,
      $$OutboxTableOrderingComposer,
      $$OutboxTableAnnotationComposer,
      $$OutboxTableCreateCompanionBuilder,
      $$OutboxTableUpdateCompanionBuilder,
      (OcOutboxRow, BaseReferences<_$OcDatabase, $OutboxTable, OcOutboxRow>),
      OcOutboxRow,
      PrefetchHooks Function()
    >;
typedef $$ProfilesTableCreateCompanionBuilder =
    ProfilesCompanion Function({
      required String id,
      required String json,
      Value<int> rowid,
    });
typedef $$ProfilesTableUpdateCompanionBuilder =
    ProfilesCompanion Function({
      Value<String> id,
      Value<String> json,
      Value<int> rowid,
    });

class $$ProfilesTableFilterComposer
    extends Composer<_$OcDatabase, $ProfilesTable> {
  $$ProfilesTableFilterComposer({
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

  ColumnFilters<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProfilesTableOrderingComposer
    extends Composer<_$OcDatabase, $ProfilesTable> {
  $$ProfilesTableOrderingComposer({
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

  ColumnOrderings<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProfilesTableAnnotationComposer
    extends Composer<_$OcDatabase, $ProfilesTable> {
  $$ProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get json =>
      $composableBuilder(column: $table.json, builder: (column) => column);
}

class $$ProfilesTableTableManager
    extends
        RootTableManager<
          _$OcDatabase,
          $ProfilesTable,
          OcProfileRow,
          $$ProfilesTableFilterComposer,
          $$ProfilesTableOrderingComposer,
          $$ProfilesTableAnnotationComposer,
          $$ProfilesTableCreateCompanionBuilder,
          $$ProfilesTableUpdateCompanionBuilder,
          (
            OcProfileRow,
            BaseReferences<_$OcDatabase, $ProfilesTable, OcProfileRow>,
          ),
          OcProfileRow,
          PrefetchHooks Function()
        > {
  $$ProfilesTableTableManager(_$OcDatabase db, $ProfilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> json = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfilesCompanion(id: id, json: json, rowid: rowid),
          createCompanionCallback:
              ({
                required String id,
                required String json,
                Value<int> rowid = const Value.absent(),
              }) => ProfilesCompanion.insert(id: id, json: json, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$OcDatabase,
      $ProfilesTable,
      OcProfileRow,
      $$ProfilesTableFilterComposer,
      $$ProfilesTableOrderingComposer,
      $$ProfilesTableAnnotationComposer,
      $$ProfilesTableCreateCompanionBuilder,
      $$ProfilesTableUpdateCompanionBuilder,
      (
        OcProfileRow,
        BaseReferences<_$OcDatabase, $ProfilesTable, OcProfileRow>,
      ),
      OcProfileRow,
      PrefetchHooks Function()
    >;
typedef $$KeyValuesTableCreateCompanionBuilder =
    KeyValuesCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$KeyValuesTableUpdateCompanionBuilder =
    KeyValuesCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$KeyValuesTableFilterComposer
    extends Composer<_$OcDatabase, $KeyValuesTable> {
  $$KeyValuesTableFilterComposer({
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

class $$KeyValuesTableOrderingComposer
    extends Composer<_$OcDatabase, $KeyValuesTable> {
  $$KeyValuesTableOrderingComposer({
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

class $$KeyValuesTableAnnotationComposer
    extends Composer<_$OcDatabase, $KeyValuesTable> {
  $$KeyValuesTableAnnotationComposer({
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

class $$KeyValuesTableTableManager
    extends
        RootTableManager<
          _$OcDatabase,
          $KeyValuesTable,
          OcValueRow,
          $$KeyValuesTableFilterComposer,
          $$KeyValuesTableOrderingComposer,
          $$KeyValuesTableAnnotationComposer,
          $$KeyValuesTableCreateCompanionBuilder,
          $$KeyValuesTableUpdateCompanionBuilder,
          (
            OcValueRow,
            BaseReferences<_$OcDatabase, $KeyValuesTable, OcValueRow>,
          ),
          OcValueRow,
          PrefetchHooks Function()
        > {
  $$KeyValuesTableTableManager(_$OcDatabase db, $KeyValuesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KeyValuesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KeyValuesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KeyValuesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => KeyValuesCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => KeyValuesCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$KeyValuesTableProcessedTableManager =
    ProcessedTableManager<
      _$OcDatabase,
      $KeyValuesTable,
      OcValueRow,
      $$KeyValuesTableFilterComposer,
      $$KeyValuesTableOrderingComposer,
      $$KeyValuesTableAnnotationComposer,
      $$KeyValuesTableCreateCompanionBuilder,
      $$KeyValuesTableUpdateCompanionBuilder,
      (OcValueRow, BaseReferences<_$OcDatabase, $KeyValuesTable, OcValueRow>),
      OcValueRow,
      PrefetchHooks Function()
    >;
typedef $$HiddenMessagesTableCreateCompanionBuilder =
    HiddenMessagesCompanion Function({
      required String id,
      required String room,
      required int at,
      Value<int> rowid,
    });
typedef $$HiddenMessagesTableUpdateCompanionBuilder =
    HiddenMessagesCompanion Function({
      Value<String> id,
      Value<String> room,
      Value<int> at,
      Value<int> rowid,
    });

class $$HiddenMessagesTableFilterComposer
    extends Composer<_$OcDatabase, $HiddenMessagesTable> {
  $$HiddenMessagesTableFilterComposer({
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

  ColumnFilters<String> get room => $composableBuilder(
    column: $table.room,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HiddenMessagesTableOrderingComposer
    extends Composer<_$OcDatabase, $HiddenMessagesTable> {
  $$HiddenMessagesTableOrderingComposer({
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

  ColumnOrderings<String> get room => $composableBuilder(
    column: $table.room,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HiddenMessagesTableAnnotationComposer
    extends Composer<_$OcDatabase, $HiddenMessagesTable> {
  $$HiddenMessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get room =>
      $composableBuilder(column: $table.room, builder: (column) => column);

  GeneratedColumn<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);
}

class $$HiddenMessagesTableTableManager
    extends
        RootTableManager<
          _$OcDatabase,
          $HiddenMessagesTable,
          OcHiddenRow,
          $$HiddenMessagesTableFilterComposer,
          $$HiddenMessagesTableOrderingComposer,
          $$HiddenMessagesTableAnnotationComposer,
          $$HiddenMessagesTableCreateCompanionBuilder,
          $$HiddenMessagesTableUpdateCompanionBuilder,
          (
            OcHiddenRow,
            BaseReferences<_$OcDatabase, $HiddenMessagesTable, OcHiddenRow>,
          ),
          OcHiddenRow,
          PrefetchHooks Function()
        > {
  $$HiddenMessagesTableTableManager(_$OcDatabase db, $HiddenMessagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HiddenMessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HiddenMessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HiddenMessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> room = const Value.absent(),
                Value<int> at = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HiddenMessagesCompanion(
                id: id,
                room: room,
                at: at,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String room,
                required int at,
                Value<int> rowid = const Value.absent(),
              }) => HiddenMessagesCompanion.insert(
                id: id,
                room: room,
                at: at,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$HiddenMessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$OcDatabase,
      $HiddenMessagesTable,
      OcHiddenRow,
      $$HiddenMessagesTableFilterComposer,
      $$HiddenMessagesTableOrderingComposer,
      $$HiddenMessagesTableAnnotationComposer,
      $$HiddenMessagesTableCreateCompanionBuilder,
      $$HiddenMessagesTableUpdateCompanionBuilder,
      (
        OcHiddenRow,
        BaseReferences<_$OcDatabase, $HiddenMessagesTable, OcHiddenRow>,
      ),
      OcHiddenRow,
      PrefetchHooks Function()
    >;
typedef $$E2eeStoreTableCreateCompanionBuilder =
    E2eeStoreCompanion Function({
      required String kind,
      required String id,
      required Uint8List value,
      Value<int> rowid,
    });
typedef $$E2eeStoreTableUpdateCompanionBuilder =
    E2eeStoreCompanion Function({
      Value<String> kind,
      Value<String> id,
      Value<Uint8List> value,
      Value<int> rowid,
    });

class $$E2eeStoreTableFilterComposer
    extends Composer<_$OcDatabase, $E2eeStoreTable> {
  $$E2eeStoreTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$E2eeStoreTableOrderingComposer
    extends Composer<_$OcDatabase, $E2eeStoreTable> {
  $$E2eeStoreTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$E2eeStoreTableAnnotationComposer
    extends Composer<_$OcDatabase, $E2eeStoreTable> {
  $$E2eeStoreTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<Uint8List> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$E2eeStoreTableTableManager
    extends
        RootTableManager<
          _$OcDatabase,
          $E2eeStoreTable,
          OcE2eeRow,
          $$E2eeStoreTableFilterComposer,
          $$E2eeStoreTableOrderingComposer,
          $$E2eeStoreTableAnnotationComposer,
          $$E2eeStoreTableCreateCompanionBuilder,
          $$E2eeStoreTableUpdateCompanionBuilder,
          (OcE2eeRow, BaseReferences<_$OcDatabase, $E2eeStoreTable, OcE2eeRow>),
          OcE2eeRow,
          PrefetchHooks Function()
        > {
  $$E2eeStoreTableTableManager(_$OcDatabase db, $E2eeStoreTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$E2eeStoreTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$E2eeStoreTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$E2eeStoreTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> kind = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<Uint8List> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => E2eeStoreCompanion(
                kind: kind,
                id: id,
                value: value,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String kind,
                required String id,
                required Uint8List value,
                Value<int> rowid = const Value.absent(),
              }) => E2eeStoreCompanion.insert(
                kind: kind,
                id: id,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$E2eeStoreTableProcessedTableManager =
    ProcessedTableManager<
      _$OcDatabase,
      $E2eeStoreTable,
      OcE2eeRow,
      $$E2eeStoreTableFilterComposer,
      $$E2eeStoreTableOrderingComposer,
      $$E2eeStoreTableAnnotationComposer,
      $$E2eeStoreTableCreateCompanionBuilder,
      $$E2eeStoreTableUpdateCompanionBuilder,
      (OcE2eeRow, BaseReferences<_$OcDatabase, $E2eeStoreTable, OcE2eeRow>),
      OcE2eeRow,
      PrefetchHooks Function()
    >;
typedef $$E2eePlainTableCreateCompanionBuilder =
    E2eePlainCompanion Function({
      required String key,
      required String id,
      required String state,
      required String json,
      required int at,
      Value<int> rowid,
    });
typedef $$E2eePlainTableUpdateCompanionBuilder =
    E2eePlainCompanion Function({
      Value<String> key,
      Value<String> id,
      Value<String> state,
      Value<String> json,
      Value<int> at,
      Value<int> rowid,
    });

class $$E2eePlainTableFilterComposer
    extends Composer<_$OcDatabase, $E2eePlainTable> {
  $$E2eePlainTableFilterComposer({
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

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );
}

class $$E2eePlainTableOrderingComposer
    extends Composer<_$OcDatabase, $E2eePlainTable> {
  $$E2eePlainTableOrderingComposer({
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

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$E2eePlainTableAnnotationComposer
    extends Composer<_$OcDatabase, $E2eePlainTable> {
  $$E2eePlainTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<String> get json =>
      $composableBuilder(column: $table.json, builder: (column) => column);

  GeneratedColumn<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);
}

class $$E2eePlainTableTableManager
    extends
        RootTableManager<
          _$OcDatabase,
          $E2eePlainTable,
          OcPlainRow,
          $$E2eePlainTableFilterComposer,
          $$E2eePlainTableOrderingComposer,
          $$E2eePlainTableAnnotationComposer,
          $$E2eePlainTableCreateCompanionBuilder,
          $$E2eePlainTableUpdateCompanionBuilder,
          (
            OcPlainRow,
            BaseReferences<_$OcDatabase, $E2eePlainTable, OcPlainRow>,
          ),
          OcPlainRow,
          PrefetchHooks Function()
        > {
  $$E2eePlainTableTableManager(_$OcDatabase db, $E2eePlainTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$E2eePlainTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$E2eePlainTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$E2eePlainTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<String> json = const Value.absent(),
                Value<int> at = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => E2eePlainCompanion(
                key: key,
                id: id,
                state: state,
                json: json,
                at: at,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String id,
                required String state,
                required String json,
                required int at,
                Value<int> rowid = const Value.absent(),
              }) => E2eePlainCompanion.insert(
                key: key,
                id: id,
                state: state,
                json: json,
                at: at,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$E2eePlainTableProcessedTableManager =
    ProcessedTableManager<
      _$OcDatabase,
      $E2eePlainTable,
      OcPlainRow,
      $$E2eePlainTableFilterComposer,
      $$E2eePlainTableOrderingComposer,
      $$E2eePlainTableAnnotationComposer,
      $$E2eePlainTableCreateCompanionBuilder,
      $$E2eePlainTableUpdateCompanionBuilder,
      (OcPlainRow, BaseReferences<_$OcDatabase, $E2eePlainTable, OcPlainRow>),
      OcPlainRow,
      PrefetchHooks Function()
    >;
typedef $$VoiceTextsTableCreateCompanionBuilder =
    VoiceTextsCompanion Function({
      required String id,
      required String lang,
      required String words,
      Value<bool> open,
      Value<int> rowid,
    });
typedef $$VoiceTextsTableUpdateCompanionBuilder =
    VoiceTextsCompanion Function({
      Value<String> id,
      Value<String> lang,
      Value<String> words,
      Value<bool> open,
      Value<int> rowid,
    });

class $$VoiceTextsTableFilterComposer
    extends Composer<_$OcDatabase, $VoiceTextsTable> {
  $$VoiceTextsTableFilterComposer({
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

  ColumnFilters<String> get lang => $composableBuilder(
    column: $table.lang,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get words => $composableBuilder(
    column: $table.words,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get open => $composableBuilder(
    column: $table.open,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VoiceTextsTableOrderingComposer
    extends Composer<_$OcDatabase, $VoiceTextsTable> {
  $$VoiceTextsTableOrderingComposer({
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

  ColumnOrderings<String> get lang => $composableBuilder(
    column: $table.lang,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get words => $composableBuilder(
    column: $table.words,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get open => $composableBuilder(
    column: $table.open,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VoiceTextsTableAnnotationComposer
    extends Composer<_$OcDatabase, $VoiceTextsTable> {
  $$VoiceTextsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get lang =>
      $composableBuilder(column: $table.lang, builder: (column) => column);

  GeneratedColumn<String> get words =>
      $composableBuilder(column: $table.words, builder: (column) => column);

  GeneratedColumn<bool> get open =>
      $composableBuilder(column: $table.open, builder: (column) => column);
}

class $$VoiceTextsTableTableManager
    extends
        RootTableManager<
          _$OcDatabase,
          $VoiceTextsTable,
          OcVoiceTextRow,
          $$VoiceTextsTableFilterComposer,
          $$VoiceTextsTableOrderingComposer,
          $$VoiceTextsTableAnnotationComposer,
          $$VoiceTextsTableCreateCompanionBuilder,
          $$VoiceTextsTableUpdateCompanionBuilder,
          (
            OcVoiceTextRow,
            BaseReferences<_$OcDatabase, $VoiceTextsTable, OcVoiceTextRow>,
          ),
          OcVoiceTextRow,
          PrefetchHooks Function()
        > {
  $$VoiceTextsTableTableManager(_$OcDatabase db, $VoiceTextsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VoiceTextsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VoiceTextsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VoiceTextsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> lang = const Value.absent(),
                Value<String> words = const Value.absent(),
                Value<bool> open = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VoiceTextsCompanion(
                id: id,
                lang: lang,
                words: words,
                open: open,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String lang,
                required String words,
                Value<bool> open = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VoiceTextsCompanion.insert(
                id: id,
                lang: lang,
                words: words,
                open: open,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VoiceTextsTableProcessedTableManager =
    ProcessedTableManager<
      _$OcDatabase,
      $VoiceTextsTable,
      OcVoiceTextRow,
      $$VoiceTextsTableFilterComposer,
      $$VoiceTextsTableOrderingComposer,
      $$VoiceTextsTableAnnotationComposer,
      $$VoiceTextsTableCreateCompanionBuilder,
      $$VoiceTextsTableUpdateCompanionBuilder,
      (
        OcVoiceTextRow,
        BaseReferences<_$OcDatabase, $VoiceTextsTable, OcVoiceTextRow>,
      ),
      OcVoiceTextRow,
      PrefetchHooks Function()
    >;
typedef $$MessageTranslationsTableCreateCompanionBuilder =
    MessageTranslationsCompanion Function({
      required String id,
      required String source,
      required String words,
      required String lang,
      required String wasIn,
      required bool google,
      Value<bool> open,
      Value<int> rowid,
    });
typedef $$MessageTranslationsTableUpdateCompanionBuilder =
    MessageTranslationsCompanion Function({
      Value<String> id,
      Value<String> source,
      Value<String> words,
      Value<String> lang,
      Value<String> wasIn,
      Value<bool> google,
      Value<bool> open,
      Value<int> rowid,
    });

class $$MessageTranslationsTableFilterComposer
    extends Composer<_$OcDatabase, $MessageTranslationsTable> {
  $$MessageTranslationsTableFilterComposer({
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

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get words => $composableBuilder(
    column: $table.words,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lang => $composableBuilder(
    column: $table.lang,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get wasIn => $composableBuilder(
    column: $table.wasIn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get google => $composableBuilder(
    column: $table.google,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get open => $composableBuilder(
    column: $table.open,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MessageTranslationsTableOrderingComposer
    extends Composer<_$OcDatabase, $MessageTranslationsTable> {
  $$MessageTranslationsTableOrderingComposer({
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

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get words => $composableBuilder(
    column: $table.words,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lang => $composableBuilder(
    column: $table.lang,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get wasIn => $composableBuilder(
    column: $table.wasIn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get google => $composableBuilder(
    column: $table.google,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get open => $composableBuilder(
    column: $table.open,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MessageTranslationsTableAnnotationComposer
    extends Composer<_$OcDatabase, $MessageTranslationsTable> {
  $$MessageTranslationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get words =>
      $composableBuilder(column: $table.words, builder: (column) => column);

  GeneratedColumn<String> get lang =>
      $composableBuilder(column: $table.lang, builder: (column) => column);

  GeneratedColumn<String> get wasIn =>
      $composableBuilder(column: $table.wasIn, builder: (column) => column);

  GeneratedColumn<bool> get google =>
      $composableBuilder(column: $table.google, builder: (column) => column);

  GeneratedColumn<bool> get open =>
      $composableBuilder(column: $table.open, builder: (column) => column);
}

class $$MessageTranslationsTableTableManager
    extends
        RootTableManager<
          _$OcDatabase,
          $MessageTranslationsTable,
          OcTranslationRow,
          $$MessageTranslationsTableFilterComposer,
          $$MessageTranslationsTableOrderingComposer,
          $$MessageTranslationsTableAnnotationComposer,
          $$MessageTranslationsTableCreateCompanionBuilder,
          $$MessageTranslationsTableUpdateCompanionBuilder,
          (
            OcTranslationRow,
            BaseReferences<
              _$OcDatabase,
              $MessageTranslationsTable,
              OcTranslationRow
            >,
          ),
          OcTranslationRow,
          PrefetchHooks Function()
        > {
  $$MessageTranslationsTableTableManager(
    _$OcDatabase db,
    $MessageTranslationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MessageTranslationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MessageTranslationsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$MessageTranslationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String> words = const Value.absent(),
                Value<String> lang = const Value.absent(),
                Value<String> wasIn = const Value.absent(),
                Value<bool> google = const Value.absent(),
                Value<bool> open = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MessageTranslationsCompanion(
                id: id,
                source: source,
                words: words,
                lang: lang,
                wasIn: wasIn,
                google: google,
                open: open,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String source,
                required String words,
                required String lang,
                required String wasIn,
                required bool google,
                Value<bool> open = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MessageTranslationsCompanion.insert(
                id: id,
                source: source,
                words: words,
                lang: lang,
                wasIn: wasIn,
                google: google,
                open: open,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MessageTranslationsTableProcessedTableManager =
    ProcessedTableManager<
      _$OcDatabase,
      $MessageTranslationsTable,
      OcTranslationRow,
      $$MessageTranslationsTableFilterComposer,
      $$MessageTranslationsTableOrderingComposer,
      $$MessageTranslationsTableAnnotationComposer,
      $$MessageTranslationsTableCreateCompanionBuilder,
      $$MessageTranslationsTableUpdateCompanionBuilder,
      (
        OcTranslationRow,
        BaseReferences<
          _$OcDatabase,
          $MessageTranslationsTable,
          OcTranslationRow
        >,
      ),
      OcTranslationRow,
      PrefetchHooks Function()
    >;
typedef $$SavedMessagesTableCreateCompanionBuilder =
    SavedMessagesCompanion Function({
      required String uid,
      required String id,
      required int at,
      required String json,
      Value<int> rowid,
    });
typedef $$SavedMessagesTableUpdateCompanionBuilder =
    SavedMessagesCompanion Function({
      Value<String> uid,
      Value<String> id,
      Value<int> at,
      Value<String> json,
      Value<int> rowid,
    });

class $$SavedMessagesTableFilterComposer
    extends Composer<_$OcDatabase, $SavedMessagesTable> {
  $$SavedMessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SavedMessagesTableOrderingComposer
    extends Composer<_$OcDatabase, $SavedMessagesTable> {
  $$SavedMessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get json => $composableBuilder(
    column: $table.json,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SavedMessagesTableAnnotationComposer
    extends Composer<_$OcDatabase, $SavedMessagesTable> {
  $$SavedMessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get uid =>
      $composableBuilder(column: $table.uid, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<String> get json =>
      $composableBuilder(column: $table.json, builder: (column) => column);
}

class $$SavedMessagesTableTableManager
    extends
        RootTableManager<
          _$OcDatabase,
          $SavedMessagesTable,
          OcSavedRow,
          $$SavedMessagesTableFilterComposer,
          $$SavedMessagesTableOrderingComposer,
          $$SavedMessagesTableAnnotationComposer,
          $$SavedMessagesTableCreateCompanionBuilder,
          $$SavedMessagesTableUpdateCompanionBuilder,
          (
            OcSavedRow,
            BaseReferences<_$OcDatabase, $SavedMessagesTable, OcSavedRow>,
          ),
          OcSavedRow,
          PrefetchHooks Function()
        > {
  $$SavedMessagesTableTableManager(_$OcDatabase db, $SavedMessagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SavedMessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SavedMessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SavedMessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> uid = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<int> at = const Value.absent(),
                Value<String> json = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavedMessagesCompanion(
                uid: uid,
                id: id,
                at: at,
                json: json,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String uid,
                required String id,
                required int at,
                required String json,
                Value<int> rowid = const Value.absent(),
              }) => SavedMessagesCompanion.insert(
                uid: uid,
                id: id,
                at: at,
                json: json,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SavedMessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$OcDatabase,
      $SavedMessagesTable,
      OcSavedRow,
      $$SavedMessagesTableFilterComposer,
      $$SavedMessagesTableOrderingComposer,
      $$SavedMessagesTableAnnotationComposer,
      $$SavedMessagesTableCreateCompanionBuilder,
      $$SavedMessagesTableUpdateCompanionBuilder,
      (
        OcSavedRow,
        BaseReferences<_$OcDatabase, $SavedMessagesTable, OcSavedRow>,
      ),
      OcSavedRow,
      PrefetchHooks Function()
    >;

class $OcDatabaseManager {
  final _$OcDatabase _db;
  $OcDatabaseManager(this._db);
  $$MessagesTableTableManager get messages =>
      $$MessagesTableTableManager(_db, _db.messages);
  $$OutboxTableTableManager get outbox =>
      $$OutboxTableTableManager(_db, _db.outbox);
  $$ProfilesTableTableManager get profiles =>
      $$ProfilesTableTableManager(_db, _db.profiles);
  $$KeyValuesTableTableManager get keyValues =>
      $$KeyValuesTableTableManager(_db, _db.keyValues);
  $$HiddenMessagesTableTableManager get hiddenMessages =>
      $$HiddenMessagesTableTableManager(_db, _db.hiddenMessages);
  $$E2eeStoreTableTableManager get e2eeStore =>
      $$E2eeStoreTableTableManager(_db, _db.e2eeStore);
  $$E2eePlainTableTableManager get e2eePlain =>
      $$E2eePlainTableTableManager(_db, _db.e2eePlain);
  $$VoiceTextsTableTableManager get voiceTexts =>
      $$VoiceTextsTableTableManager(_db, _db.voiceTexts);
  $$MessageTranslationsTableTableManager get messageTranslations =>
      $$MessageTranslationsTableTableManager(_db, _db.messageTranslations);
  $$SavedMessagesTableTableManager get savedMessages =>
      $$SavedMessagesTableTableManager(_db, _db.savedMessages);
}
