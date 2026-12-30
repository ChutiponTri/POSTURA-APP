// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'history_db.dart';

// ignore_for_file: type=lint
class $HourBucketsTable extends HourBuckets
    with TableInfo<$HourBucketsTable, HourBucket> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HourBucketsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _hourStartMeta = const VerificationMeta(
    'hourStart',
  );
  @override
  late final GeneratedColumn<int> hourStart = GeneratedColumn<int>(
    'hour_start',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goodSMeta = const VerificationMeta('goodS');
  @override
  late final GeneratedColumn<double> goodS = GeneratedColumn<double>(
    'good_s',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _warnSMeta = const VerificationMeta('warnS');
  @override
  late final GeneratedColumn<double> warnS = GeneratedColumn<double>(
    'warn_s',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _slouchSMeta = const VerificationMeta(
    'slouchS',
  );
  @override
  late final GeneratedColumn<double> slouchS = GeneratedColumn<double>(
    'slouch_s',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _movingSMeta = const VerificationMeta(
    'movingS',
  );
  @override
  late final GeneratedColumn<double> movingS = GeneratedColumn<double>(
    'moving_s',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nocalSMeta = const VerificationMeta('nocalS');
  @override
  late final GeneratedColumn<double> nocalS = GeneratedColumn<double>(
    'nocal_s',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    hourStart,
    goodS,
    warnS,
    slouchS,
    movingS,
    nocalS,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'hour_buckets';
  @override
  VerificationContext validateIntegrity(
    Insertable<HourBucket> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('hour_start')) {
      context.handle(
        _hourStartMeta,
        hourStart.isAcceptableOrUnknown(data['hour_start']!, _hourStartMeta),
      );
    }
    if (data.containsKey('good_s')) {
      context.handle(
        _goodSMeta,
        goodS.isAcceptableOrUnknown(data['good_s']!, _goodSMeta),
      );
    }
    if (data.containsKey('warn_s')) {
      context.handle(
        _warnSMeta,
        warnS.isAcceptableOrUnknown(data['warn_s']!, _warnSMeta),
      );
    }
    if (data.containsKey('slouch_s')) {
      context.handle(
        _slouchSMeta,
        slouchS.isAcceptableOrUnknown(data['slouch_s']!, _slouchSMeta),
      );
    }
    if (data.containsKey('moving_s')) {
      context.handle(
        _movingSMeta,
        movingS.isAcceptableOrUnknown(data['moving_s']!, _movingSMeta),
      );
    }
    if (data.containsKey('nocal_s')) {
      context.handle(
        _nocalSMeta,
        nocalS.isAcceptableOrUnknown(data['nocal_s']!, _nocalSMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {hourStart};
  @override
  HourBucket map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HourBucket(
      hourStart: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hour_start'],
      )!,
      goodS: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}good_s'],
      )!,
      warnS: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}warn_s'],
      )!,
      slouchS: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}slouch_s'],
      )!,
      movingS: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}moving_s'],
      )!,
      nocalS: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}nocal_s'],
      )!,
    );
  }

  @override
  $HourBucketsTable createAlias(String alias) {
    return $HourBucketsTable(attachedDatabase, alias);
  }
}

class HourBucket extends DataClass implements Insertable<HourBucket> {
  /// Unix seconds at the start of the local clock hour.
  final int hourStart;
  final double goodS;
  final double warnS;
  final double slouchS;
  final double movingS;
  final double nocalS;
  const HourBucket({
    required this.hourStart,
    required this.goodS,
    required this.warnS,
    required this.slouchS,
    required this.movingS,
    required this.nocalS,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['hour_start'] = Variable<int>(hourStart);
    map['good_s'] = Variable<double>(goodS);
    map['warn_s'] = Variable<double>(warnS);
    map['slouch_s'] = Variable<double>(slouchS);
    map['moving_s'] = Variable<double>(movingS);
    map['nocal_s'] = Variable<double>(nocalS);
    return map;
  }

  HourBucketsCompanion toCompanion(bool nullToAbsent) {
    return HourBucketsCompanion(
      hourStart: Value(hourStart),
      goodS: Value(goodS),
      warnS: Value(warnS),
      slouchS: Value(slouchS),
      movingS: Value(movingS),
      nocalS: Value(nocalS),
    );
  }

  factory HourBucket.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HourBucket(
      hourStart: serializer.fromJson<int>(json['hourStart']),
      goodS: serializer.fromJson<double>(json['goodS']),
      warnS: serializer.fromJson<double>(json['warnS']),
      slouchS: serializer.fromJson<double>(json['slouchS']),
      movingS: serializer.fromJson<double>(json['movingS']),
      nocalS: serializer.fromJson<double>(json['nocalS']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'hourStart': serializer.toJson<int>(hourStart),
      'goodS': serializer.toJson<double>(goodS),
      'warnS': serializer.toJson<double>(warnS),
      'slouchS': serializer.toJson<double>(slouchS),
      'movingS': serializer.toJson<double>(movingS),
      'nocalS': serializer.toJson<double>(nocalS),
    };
  }

  HourBucket copyWith({
    int? hourStart,
    double? goodS,
    double? warnS,
    double? slouchS,
    double? movingS,
    double? nocalS,
  }) => HourBucket(
    hourStart: hourStart ?? this.hourStart,
    goodS: goodS ?? this.goodS,
    warnS: warnS ?? this.warnS,
    slouchS: slouchS ?? this.slouchS,
    movingS: movingS ?? this.movingS,
    nocalS: nocalS ?? this.nocalS,
  );
  HourBucket copyWithCompanion(HourBucketsCompanion data) {
    return HourBucket(
      hourStart: data.hourStart.present ? data.hourStart.value : this.hourStart,
      goodS: data.goodS.present ? data.goodS.value : this.goodS,
      warnS: data.warnS.present ? data.warnS.value : this.warnS,
      slouchS: data.slouchS.present ? data.slouchS.value : this.slouchS,
      movingS: data.movingS.present ? data.movingS.value : this.movingS,
      nocalS: data.nocalS.present ? data.nocalS.value : this.nocalS,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HourBucket(')
          ..write('hourStart: $hourStart, ')
          ..write('goodS: $goodS, ')
          ..write('warnS: $warnS, ')
          ..write('slouchS: $slouchS, ')
          ..write('movingS: $movingS, ')
          ..write('nocalS: $nocalS')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(hourStart, goodS, warnS, slouchS, movingS, nocalS);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HourBucket &&
          other.hourStart == this.hourStart &&
          other.goodS == this.goodS &&
          other.warnS == this.warnS &&
          other.slouchS == this.slouchS &&
          other.movingS == this.movingS &&
          other.nocalS == this.nocalS);
}

class HourBucketsCompanion extends UpdateCompanion<HourBucket> {
  final Value<int> hourStart;
  final Value<double> goodS;
  final Value<double> warnS;
  final Value<double> slouchS;
  final Value<double> movingS;
  final Value<double> nocalS;
  const HourBucketsCompanion({
    this.hourStart = const Value.absent(),
    this.goodS = const Value.absent(),
    this.warnS = const Value.absent(),
    this.slouchS = const Value.absent(),
    this.movingS = const Value.absent(),
    this.nocalS = const Value.absent(),
  });
  HourBucketsCompanion.insert({
    this.hourStart = const Value.absent(),
    this.goodS = const Value.absent(),
    this.warnS = const Value.absent(),
    this.slouchS = const Value.absent(),
    this.movingS = const Value.absent(),
    this.nocalS = const Value.absent(),
  });
  static Insertable<HourBucket> custom({
    Expression<int>? hourStart,
    Expression<double>? goodS,
    Expression<double>? warnS,
    Expression<double>? slouchS,
    Expression<double>? movingS,
    Expression<double>? nocalS,
  }) {
    return RawValuesInsertable({
      if (hourStart != null) 'hour_start': hourStart,
      if (goodS != null) 'good_s': goodS,
      if (warnS != null) 'warn_s': warnS,
      if (slouchS != null) 'slouch_s': slouchS,
      if (movingS != null) 'moving_s': movingS,
      if (nocalS != null) 'nocal_s': nocalS,
    });
  }

  HourBucketsCompanion copyWith({
    Value<int>? hourStart,
    Value<double>? goodS,
    Value<double>? warnS,
    Value<double>? slouchS,
    Value<double>? movingS,
    Value<double>? nocalS,
  }) {
    return HourBucketsCompanion(
      hourStart: hourStart ?? this.hourStart,
      goodS: goodS ?? this.goodS,
      warnS: warnS ?? this.warnS,
      slouchS: slouchS ?? this.slouchS,
      movingS: movingS ?? this.movingS,
      nocalS: nocalS ?? this.nocalS,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (hourStart.present) {
      map['hour_start'] = Variable<int>(hourStart.value);
    }
    if (goodS.present) {
      map['good_s'] = Variable<double>(goodS.value);
    }
    if (warnS.present) {
      map['warn_s'] = Variable<double>(warnS.value);
    }
    if (slouchS.present) {
      map['slouch_s'] = Variable<double>(slouchS.value);
    }
    if (movingS.present) {
      map['moving_s'] = Variable<double>(movingS.value);
    }
    if (nocalS.present) {
      map['nocal_s'] = Variable<double>(nocalS.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HourBucketsCompanion(')
          ..write('hourStart: $hourStart, ')
          ..write('goodS: $goodS, ')
          ..write('warnS: $warnS, ')
          ..write('slouchS: $slouchS, ')
          ..write('movingS: $movingS, ')
          ..write('nocalS: $nocalS')
          ..write(')'))
        .toString();
  }
}

class $PendantEventsTable extends PendantEvents
    with TableInfo<$PendantEventsTable, StoredEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendantEventsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<int> eventId = GeneratedColumn<int>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timeMeta = const VerificationMeta('time');
  @override
  late final GeneratedColumn<int> time = GeneratedColumn<int>(
    'time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<int> kind = GeneratedColumn<int>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _countMeta = const VerificationMeta('count');
  @override
  late final GeneratedColumn<int> count = GeneratedColumn<int>(
    'count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationSMeta = const VerificationMeta(
    'durationS',
  );
  @override
  late final GeneratedColumn<int> durationS = GeneratedColumn<int>(
    'duration_s',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _peakDegMeta = const VerificationMeta(
    'peakDeg',
  );
  @override
  late final GeneratedColumn<double> peakDeg = GeneratedColumn<double>(
    'peak_deg',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dismissedMeta = const VerificationMeta(
    'dismissed',
  );
  @override
  late final GeneratedColumn<bool> dismissed = GeneratedColumn<bool>(
    'dismissed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dismissed" IN (0, 1))',
    ),
  );
  static const VerificationMeta _reactionSMeta = const VerificationMeta(
    'reactionS',
  );
  @override
  late final GeneratedColumn<int> reactionS = GeneratedColumn<int>(
    'reaction_s',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _batteryMeta = const VerificationMeta(
    'battery',
  );
  @override
  late final GeneratedColumn<int> battery = GeneratedColumn<int>(
    'battery',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    deviceId,
    eventId,
    time,
    kind,
    count,
    durationS,
    peakDeg,
    dismissed,
    reactionS,
    battery,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pendant_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<StoredEvent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('time')) {
      context.handle(
        _timeMeta,
        time.isAcceptableOrUnknown(data['time']!, _timeMeta),
      );
    } else if (isInserting) {
      context.missing(_timeMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('count')) {
      context.handle(
        _countMeta,
        count.isAcceptableOrUnknown(data['count']!, _countMeta),
      );
    } else if (isInserting) {
      context.missing(_countMeta);
    }
    if (data.containsKey('duration_s')) {
      context.handle(
        _durationSMeta,
        durationS.isAcceptableOrUnknown(data['duration_s']!, _durationSMeta),
      );
    } else if (isInserting) {
      context.missing(_durationSMeta);
    }
    if (data.containsKey('peak_deg')) {
      context.handle(
        _peakDegMeta,
        peakDeg.isAcceptableOrUnknown(data['peak_deg']!, _peakDegMeta),
      );
    } else if (isInserting) {
      context.missing(_peakDegMeta);
    }
    if (data.containsKey('dismissed')) {
      context.handle(
        _dismissedMeta,
        dismissed.isAcceptableOrUnknown(data['dismissed']!, _dismissedMeta),
      );
    } else if (isInserting) {
      context.missing(_dismissedMeta);
    }
    if (data.containsKey('reaction_s')) {
      context.handle(
        _reactionSMeta,
        reactionS.isAcceptableOrUnknown(data['reaction_s']!, _reactionSMeta),
      );
    }
    if (data.containsKey('battery')) {
      context.handle(
        _batteryMeta,
        battery.isAcceptableOrUnknown(data['battery']!, _batteryMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {deviceId, eventId, time},
  ];
  @override
  StoredEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredEvent(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}event_id'],
      )!,
      time: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}kind'],
      )!,
      count: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}count'],
      )!,
      durationS: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_s'],
      )!,
      peakDeg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}peak_deg'],
      )!,
      dismissed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dismissed'],
      )!,
      reactionS: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reaction_s'],
      ),
      battery: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}battery'],
      ),
    );
  }

  @override
  $PendantEventsTable createAlias(String alias) {
    return $PendantEventsTable(attachedDatabase, alias);
  }
}

class StoredEvent extends DataClass implements Insertable<StoredEvent> {
  final int id;
  final String deviceId;
  final int eventId;

  /// Unix seconds (pendant uptime converted with the session start when the pendant clock was not set).
  final int time;
  final int kind;
  final int count;
  final int durationS;
  final double peakDeg;
  final bool dismissed;
  final int? reactionS;
  final int? battery;
  const StoredEvent({
    required this.id,
    required this.deviceId,
    required this.eventId,
    required this.time,
    required this.kind,
    required this.count,
    required this.durationS,
    required this.peakDeg,
    required this.dismissed,
    this.reactionS,
    this.battery,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['device_id'] = Variable<String>(deviceId);
    map['event_id'] = Variable<int>(eventId);
    map['time'] = Variable<int>(time);
    map['kind'] = Variable<int>(kind);
    map['count'] = Variable<int>(count);
    map['duration_s'] = Variable<int>(durationS);
    map['peak_deg'] = Variable<double>(peakDeg);
    map['dismissed'] = Variable<bool>(dismissed);
    if (!nullToAbsent || reactionS != null) {
      map['reaction_s'] = Variable<int>(reactionS);
    }
    if (!nullToAbsent || battery != null) {
      map['battery'] = Variable<int>(battery);
    }
    return map;
  }

  PendantEventsCompanion toCompanion(bool nullToAbsent) {
    return PendantEventsCompanion(
      id: Value(id),
      deviceId: Value(deviceId),
      eventId: Value(eventId),
      time: Value(time),
      kind: Value(kind),
      count: Value(count),
      durationS: Value(durationS),
      peakDeg: Value(peakDeg),
      dismissed: Value(dismissed),
      reactionS: reactionS == null && nullToAbsent
          ? const Value.absent()
          : Value(reactionS),
      battery: battery == null && nullToAbsent
          ? const Value.absent()
          : Value(battery),
    );
  }

  factory StoredEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredEvent(
      id: serializer.fromJson<int>(json['id']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      eventId: serializer.fromJson<int>(json['eventId']),
      time: serializer.fromJson<int>(json['time']),
      kind: serializer.fromJson<int>(json['kind']),
      count: serializer.fromJson<int>(json['count']),
      durationS: serializer.fromJson<int>(json['durationS']),
      peakDeg: serializer.fromJson<double>(json['peakDeg']),
      dismissed: serializer.fromJson<bool>(json['dismissed']),
      reactionS: serializer.fromJson<int?>(json['reactionS']),
      battery: serializer.fromJson<int?>(json['battery']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'deviceId': serializer.toJson<String>(deviceId),
      'eventId': serializer.toJson<int>(eventId),
      'time': serializer.toJson<int>(time),
      'kind': serializer.toJson<int>(kind),
      'count': serializer.toJson<int>(count),
      'durationS': serializer.toJson<int>(durationS),
      'peakDeg': serializer.toJson<double>(peakDeg),
      'dismissed': serializer.toJson<bool>(dismissed),
      'reactionS': serializer.toJson<int?>(reactionS),
      'battery': serializer.toJson<int?>(battery),
    };
  }

  StoredEvent copyWith({
    int? id,
    String? deviceId,
    int? eventId,
    int? time,
    int? kind,
    int? count,
    int? durationS,
    double? peakDeg,
    bool? dismissed,
    Value<int?> reactionS = const Value.absent(),
    Value<int?> battery = const Value.absent(),
  }) => StoredEvent(
    id: id ?? this.id,
    deviceId: deviceId ?? this.deviceId,
    eventId: eventId ?? this.eventId,
    time: time ?? this.time,
    kind: kind ?? this.kind,
    count: count ?? this.count,
    durationS: durationS ?? this.durationS,
    peakDeg: peakDeg ?? this.peakDeg,
    dismissed: dismissed ?? this.dismissed,
    reactionS: reactionS.present ? reactionS.value : this.reactionS,
    battery: battery.present ? battery.value : this.battery,
  );
  StoredEvent copyWithCompanion(PendantEventsCompanion data) {
    return StoredEvent(
      id: data.id.present ? data.id.value : this.id,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      time: data.time.present ? data.time.value : this.time,
      kind: data.kind.present ? data.kind.value : this.kind,
      count: data.count.present ? data.count.value : this.count,
      durationS: data.durationS.present ? data.durationS.value : this.durationS,
      peakDeg: data.peakDeg.present ? data.peakDeg.value : this.peakDeg,
      dismissed: data.dismissed.present ? data.dismissed.value : this.dismissed,
      reactionS: data.reactionS.present ? data.reactionS.value : this.reactionS,
      battery: data.battery.present ? data.battery.value : this.battery,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredEvent(')
          ..write('id: $id, ')
          ..write('deviceId: $deviceId, ')
          ..write('eventId: $eventId, ')
          ..write('time: $time, ')
          ..write('kind: $kind, ')
          ..write('count: $count, ')
          ..write('durationS: $durationS, ')
          ..write('peakDeg: $peakDeg, ')
          ..write('dismissed: $dismissed, ')
          ..write('reactionS: $reactionS, ')
          ..write('battery: $battery')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    deviceId,
    eventId,
    time,
    kind,
    count,
    durationS,
    peakDeg,
    dismissed,
    reactionS,
    battery,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredEvent &&
          other.id == this.id &&
          other.deviceId == this.deviceId &&
          other.eventId == this.eventId &&
          other.time == this.time &&
          other.kind == this.kind &&
          other.count == this.count &&
          other.durationS == this.durationS &&
          other.peakDeg == this.peakDeg &&
          other.dismissed == this.dismissed &&
          other.reactionS == this.reactionS &&
          other.battery == this.battery);
}

class PendantEventsCompanion extends UpdateCompanion<StoredEvent> {
  final Value<int> id;
  final Value<String> deviceId;
  final Value<int> eventId;
  final Value<int> time;
  final Value<int> kind;
  final Value<int> count;
  final Value<int> durationS;
  final Value<double> peakDeg;
  final Value<bool> dismissed;
  final Value<int?> reactionS;
  final Value<int?> battery;
  const PendantEventsCompanion({
    this.id = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.eventId = const Value.absent(),
    this.time = const Value.absent(),
    this.kind = const Value.absent(),
    this.count = const Value.absent(),
    this.durationS = const Value.absent(),
    this.peakDeg = const Value.absent(),
    this.dismissed = const Value.absent(),
    this.reactionS = const Value.absent(),
    this.battery = const Value.absent(),
  });
  PendantEventsCompanion.insert({
    this.id = const Value.absent(),
    required String deviceId,
    required int eventId,
    required int time,
    required int kind,
    required int count,
    required int durationS,
    required double peakDeg,
    required bool dismissed,
    this.reactionS = const Value.absent(),
    this.battery = const Value.absent(),
  }) : deviceId = Value(deviceId),
       eventId = Value(eventId),
       time = Value(time),
       kind = Value(kind),
       count = Value(count),
       durationS = Value(durationS),
       peakDeg = Value(peakDeg),
       dismissed = Value(dismissed);
  static Insertable<StoredEvent> custom({
    Expression<int>? id,
    Expression<String>? deviceId,
    Expression<int>? eventId,
    Expression<int>? time,
    Expression<int>? kind,
    Expression<int>? count,
    Expression<int>? durationS,
    Expression<double>? peakDeg,
    Expression<bool>? dismissed,
    Expression<int>? reactionS,
    Expression<int>? battery,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (deviceId != null) 'device_id': deviceId,
      if (eventId != null) 'event_id': eventId,
      if (time != null) 'time': time,
      if (kind != null) 'kind': kind,
      if (count != null) 'count': count,
      if (durationS != null) 'duration_s': durationS,
      if (peakDeg != null) 'peak_deg': peakDeg,
      if (dismissed != null) 'dismissed': dismissed,
      if (reactionS != null) 'reaction_s': reactionS,
      if (battery != null) 'battery': battery,
    });
  }

  PendantEventsCompanion copyWith({
    Value<int>? id,
    Value<String>? deviceId,
    Value<int>? eventId,
    Value<int>? time,
    Value<int>? kind,
    Value<int>? count,
    Value<int>? durationS,
    Value<double>? peakDeg,
    Value<bool>? dismissed,
    Value<int?>? reactionS,
    Value<int?>? battery,
  }) {
    return PendantEventsCompanion(
      id: id ?? this.id,
      deviceId: deviceId ?? this.deviceId,
      eventId: eventId ?? this.eventId,
      time: time ?? this.time,
      kind: kind ?? this.kind,
      count: count ?? this.count,
      durationS: durationS ?? this.durationS,
      peakDeg: peakDeg ?? this.peakDeg,
      dismissed: dismissed ?? this.dismissed,
      reactionS: reactionS ?? this.reactionS,
      battery: battery ?? this.battery,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (eventId.present) {
      map['event_id'] = Variable<int>(eventId.value);
    }
    if (time.present) {
      map['time'] = Variable<int>(time.value);
    }
    if (kind.present) {
      map['kind'] = Variable<int>(kind.value);
    }
    if (count.present) {
      map['count'] = Variable<int>(count.value);
    }
    if (durationS.present) {
      map['duration_s'] = Variable<int>(durationS.value);
    }
    if (peakDeg.present) {
      map['peak_deg'] = Variable<double>(peakDeg.value);
    }
    if (dismissed.present) {
      map['dismissed'] = Variable<bool>(dismissed.value);
    }
    if (reactionS.present) {
      map['reaction_s'] = Variable<int>(reactionS.value);
    }
    if (battery.present) {
      map['battery'] = Variable<int>(battery.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendantEventsCompanion(')
          ..write('id: $id, ')
          ..write('deviceId: $deviceId, ')
          ..write('eventId: $eventId, ')
          ..write('time: $time, ')
          ..write('kind: $kind, ')
          ..write('count: $count, ')
          ..write('durationS: $durationS, ')
          ..write('peakDeg: $peakDeg, ')
          ..write('dismissed: $dismissed, ')
          ..write('reactionS: $reactionS, ')
          ..write('battery: $battery')
          ..write(')'))
        .toString();
  }
}

class $SessionsTable extends Sessions with TableInfo<$SessionsTable, Session> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceNameMeta = const VerificationMeta(
    'deviceName',
  );
  @override
  late final GeneratedColumn<String> deviceName = GeneratedColumn<String>(
    'device_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startMeta = const VerificationMeta('start');
  @override
  late final GeneratedColumn<int> start = GeneratedColumn<int>(
    'start',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endMeta = const VerificationMeta('end');
  @override
  late final GeneratedColumn<int> end = GeneratedColumn<int>(
    'end',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _upSMeta = const VerificationMeta('upS');
  @override
  late final GeneratedColumn<int> upS = GeneratedColumn<int>(
    'up_s',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _goodSMeta = const VerificationMeta('goodS');
  @override
  late final GeneratedColumn<double> goodS = GeneratedColumn<double>(
    'good_s',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _warnSMeta = const VerificationMeta('warnS');
  @override
  late final GeneratedColumn<double> warnS = GeneratedColumn<double>(
    'warn_s',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _slouchSMeta = const VerificationMeta(
    'slouchS',
  );
  @override
  late final GeneratedColumn<double> slouchS = GeneratedColumn<double>(
    'slouch_s',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _movingSMeta = const VerificationMeta(
    'movingS',
  );
  @override
  late final GeneratedColumn<double> movingS = GeneratedColumn<double>(
    'moving_s',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nocalSMeta = const VerificationMeta('nocalS');
  @override
  late final GeneratedColumn<double> nocalS = GeneratedColumn<double>(
    'nocal_s',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _episodesMeta = const VerificationMeta(
    'episodes',
  );
  @override
  late final GeneratedColumn<int> episodes = GeneratedColumn<int>(
    'episodes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _alertsMeta = const VerificationMeta('alerts');
  @override
  late final GeneratedColumn<int> alerts = GeneratedColumn<int>(
    'alerts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _acksMeta = const VerificationMeta('acks');
  @override
  late final GeneratedColumn<int> acks = GeneratedColumn<int>(
    'acks',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _batteryStartMeta = const VerificationMeta(
    'batteryStart',
  );
  @override
  late final GeneratedColumn<int> batteryStart = GeneratedColumn<int>(
    'battery_start',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _batteryEndMeta = const VerificationMeta(
    'batteryEnd',
  );
  @override
  late final GeneratedColumn<int> batteryEnd = GeneratedColumn<int>(
    'battery_end',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ratingMeta = const VerificationMeta('rating');
  @override
  late final GeneratedColumn<int> rating = GeneratedColumn<int>(
    'rating',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    deviceId,
    deviceName,
    start,
    end,
    upS,
    goodS,
    warnS,
    slouchS,
    movingS,
    nocalS,
    episodes,
    alerts,
    acks,
    batteryStart,
    batteryEnd,
    rating,
    label,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<Session> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('device_name')) {
      context.handle(
        _deviceNameMeta,
        deviceName.isAcceptableOrUnknown(data['device_name']!, _deviceNameMeta),
      );
    }
    if (data.containsKey('start')) {
      context.handle(
        _startMeta,
        start.isAcceptableOrUnknown(data['start']!, _startMeta),
      );
    } else if (isInserting) {
      context.missing(_startMeta);
    }
    if (data.containsKey('end')) {
      context.handle(
        _endMeta,
        end.isAcceptableOrUnknown(data['end']!, _endMeta),
      );
    } else if (isInserting) {
      context.missing(_endMeta);
    }
    if (data.containsKey('up_s')) {
      context.handle(
        _upSMeta,
        upS.isAcceptableOrUnknown(data['up_s']!, _upSMeta),
      );
    } else if (isInserting) {
      context.missing(_upSMeta);
    }
    if (data.containsKey('good_s')) {
      context.handle(
        _goodSMeta,
        goodS.isAcceptableOrUnknown(data['good_s']!, _goodSMeta),
      );
    }
    if (data.containsKey('warn_s')) {
      context.handle(
        _warnSMeta,
        warnS.isAcceptableOrUnknown(data['warn_s']!, _warnSMeta),
      );
    }
    if (data.containsKey('slouch_s')) {
      context.handle(
        _slouchSMeta,
        slouchS.isAcceptableOrUnknown(data['slouch_s']!, _slouchSMeta),
      );
    }
    if (data.containsKey('moving_s')) {
      context.handle(
        _movingSMeta,
        movingS.isAcceptableOrUnknown(data['moving_s']!, _movingSMeta),
      );
    }
    if (data.containsKey('nocal_s')) {
      context.handle(
        _nocalSMeta,
        nocalS.isAcceptableOrUnknown(data['nocal_s']!, _nocalSMeta),
      );
    }
    if (data.containsKey('episodes')) {
      context.handle(
        _episodesMeta,
        episodes.isAcceptableOrUnknown(data['episodes']!, _episodesMeta),
      );
    }
    if (data.containsKey('alerts')) {
      context.handle(
        _alertsMeta,
        alerts.isAcceptableOrUnknown(data['alerts']!, _alertsMeta),
      );
    }
    if (data.containsKey('acks')) {
      context.handle(
        _acksMeta,
        acks.isAcceptableOrUnknown(data['acks']!, _acksMeta),
      );
    }
    if (data.containsKey('battery_start')) {
      context.handle(
        _batteryStartMeta,
        batteryStart.isAcceptableOrUnknown(
          data['battery_start']!,
          _batteryStartMeta,
        ),
      );
    }
    if (data.containsKey('battery_end')) {
      context.handle(
        _batteryEndMeta,
        batteryEnd.isAcceptableOrUnknown(data['battery_end']!, _batteryEndMeta),
      );
    }
    if (data.containsKey('rating')) {
      context.handle(
        _ratingMeta,
        rating.isAcceptableOrUnknown(data['rating']!, _ratingMeta),
      );
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Session map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Session(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      deviceName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_name'],
      ),
      start: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start'],
      )!,
      end: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end'],
      )!,
      upS: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}up_s'],
      )!,
      goodS: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}good_s'],
      )!,
      warnS: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}warn_s'],
      )!,
      slouchS: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}slouch_s'],
      )!,
      movingS: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}moving_s'],
      )!,
      nocalS: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}nocal_s'],
      )!,
      episodes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}episodes'],
      )!,
      alerts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}alerts'],
      )!,
      acks: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}acks'],
      )!,
      batteryStart: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}battery_start'],
      ),
      batteryEnd: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}battery_end'],
      ),
      rating: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rating'],
      ),
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      ),
    );
  }

  @override
  $SessionsTable createAlias(String alias) {
    return $SessionsTable(attachedDatabase, alias);
  }
}

class Session extends DataClass implements Insertable<Session> {
  final int id;
  final String deviceId;
  final String? deviceName;

  /// Unix seconds when the pendant was switched on (now − uptime).
  final int start;

  /// Last time the app saw it running.
  final int end;
  final int upS;
  final double goodS;
  final double warnS;
  final double slouchS;
  final double movingS;
  final double nocalS;
  final int episodes;
  final int alerts;
  final int acks;
  final int? batteryStart;
  final int? batteryEnd;

  /// User's rating 1..5 (SRS "session rating"), null = not rated.
  final int? rating;
  final String? label;
  const Session({
    required this.id,
    required this.deviceId,
    this.deviceName,
    required this.start,
    required this.end,
    required this.upS,
    required this.goodS,
    required this.warnS,
    required this.slouchS,
    required this.movingS,
    required this.nocalS,
    required this.episodes,
    required this.alerts,
    required this.acks,
    this.batteryStart,
    this.batteryEnd,
    this.rating,
    this.label,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['device_id'] = Variable<String>(deviceId);
    if (!nullToAbsent || deviceName != null) {
      map['device_name'] = Variable<String>(deviceName);
    }
    map['start'] = Variable<int>(start);
    map['end'] = Variable<int>(end);
    map['up_s'] = Variable<int>(upS);
    map['good_s'] = Variable<double>(goodS);
    map['warn_s'] = Variable<double>(warnS);
    map['slouch_s'] = Variable<double>(slouchS);
    map['moving_s'] = Variable<double>(movingS);
    map['nocal_s'] = Variable<double>(nocalS);
    map['episodes'] = Variable<int>(episodes);
    map['alerts'] = Variable<int>(alerts);
    map['acks'] = Variable<int>(acks);
    if (!nullToAbsent || batteryStart != null) {
      map['battery_start'] = Variable<int>(batteryStart);
    }
    if (!nullToAbsent || batteryEnd != null) {
      map['battery_end'] = Variable<int>(batteryEnd);
    }
    if (!nullToAbsent || rating != null) {
      map['rating'] = Variable<int>(rating);
    }
    if (!nullToAbsent || label != null) {
      map['label'] = Variable<String>(label);
    }
    return map;
  }

  SessionsCompanion toCompanion(bool nullToAbsent) {
    return SessionsCompanion(
      id: Value(id),
      deviceId: Value(deviceId),
      deviceName: deviceName == null && nullToAbsent
          ? const Value.absent()
          : Value(deviceName),
      start: Value(start),
      end: Value(end),
      upS: Value(upS),
      goodS: Value(goodS),
      warnS: Value(warnS),
      slouchS: Value(slouchS),
      movingS: Value(movingS),
      nocalS: Value(nocalS),
      episodes: Value(episodes),
      alerts: Value(alerts),
      acks: Value(acks),
      batteryStart: batteryStart == null && nullToAbsent
          ? const Value.absent()
          : Value(batteryStart),
      batteryEnd: batteryEnd == null && nullToAbsent
          ? const Value.absent()
          : Value(batteryEnd),
      rating: rating == null && nullToAbsent
          ? const Value.absent()
          : Value(rating),
      label: label == null && nullToAbsent
          ? const Value.absent()
          : Value(label),
    );
  }

  factory Session.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Session(
      id: serializer.fromJson<int>(json['id']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      deviceName: serializer.fromJson<String?>(json['deviceName']),
      start: serializer.fromJson<int>(json['start']),
      end: serializer.fromJson<int>(json['end']),
      upS: serializer.fromJson<int>(json['upS']),
      goodS: serializer.fromJson<double>(json['goodS']),
      warnS: serializer.fromJson<double>(json['warnS']),
      slouchS: serializer.fromJson<double>(json['slouchS']),
      movingS: serializer.fromJson<double>(json['movingS']),
      nocalS: serializer.fromJson<double>(json['nocalS']),
      episodes: serializer.fromJson<int>(json['episodes']),
      alerts: serializer.fromJson<int>(json['alerts']),
      acks: serializer.fromJson<int>(json['acks']),
      batteryStart: serializer.fromJson<int?>(json['batteryStart']),
      batteryEnd: serializer.fromJson<int?>(json['batteryEnd']),
      rating: serializer.fromJson<int?>(json['rating']),
      label: serializer.fromJson<String?>(json['label']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'deviceId': serializer.toJson<String>(deviceId),
      'deviceName': serializer.toJson<String?>(deviceName),
      'start': serializer.toJson<int>(start),
      'end': serializer.toJson<int>(end),
      'upS': serializer.toJson<int>(upS),
      'goodS': serializer.toJson<double>(goodS),
      'warnS': serializer.toJson<double>(warnS),
      'slouchS': serializer.toJson<double>(slouchS),
      'movingS': serializer.toJson<double>(movingS),
      'nocalS': serializer.toJson<double>(nocalS),
      'episodes': serializer.toJson<int>(episodes),
      'alerts': serializer.toJson<int>(alerts),
      'acks': serializer.toJson<int>(acks),
      'batteryStart': serializer.toJson<int?>(batteryStart),
      'batteryEnd': serializer.toJson<int?>(batteryEnd),
      'rating': serializer.toJson<int?>(rating),
      'label': serializer.toJson<String?>(label),
    };
  }

  Session copyWith({
    int? id,
    String? deviceId,
    Value<String?> deviceName = const Value.absent(),
    int? start,
    int? end,
    int? upS,
    double? goodS,
    double? warnS,
    double? slouchS,
    double? movingS,
    double? nocalS,
    int? episodes,
    int? alerts,
    int? acks,
    Value<int?> batteryStart = const Value.absent(),
    Value<int?> batteryEnd = const Value.absent(),
    Value<int?> rating = const Value.absent(),
    Value<String?> label = const Value.absent(),
  }) => Session(
    id: id ?? this.id,
    deviceId: deviceId ?? this.deviceId,
    deviceName: deviceName.present ? deviceName.value : this.deviceName,
    start: start ?? this.start,
    end: end ?? this.end,
    upS: upS ?? this.upS,
    goodS: goodS ?? this.goodS,
    warnS: warnS ?? this.warnS,
    slouchS: slouchS ?? this.slouchS,
    movingS: movingS ?? this.movingS,
    nocalS: nocalS ?? this.nocalS,
    episodes: episodes ?? this.episodes,
    alerts: alerts ?? this.alerts,
    acks: acks ?? this.acks,
    batteryStart: batteryStart.present ? batteryStart.value : this.batteryStart,
    batteryEnd: batteryEnd.present ? batteryEnd.value : this.batteryEnd,
    rating: rating.present ? rating.value : this.rating,
    label: label.present ? label.value : this.label,
  );
  Session copyWithCompanion(SessionsCompanion data) {
    return Session(
      id: data.id.present ? data.id.value : this.id,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      deviceName: data.deviceName.present
          ? data.deviceName.value
          : this.deviceName,
      start: data.start.present ? data.start.value : this.start,
      end: data.end.present ? data.end.value : this.end,
      upS: data.upS.present ? data.upS.value : this.upS,
      goodS: data.goodS.present ? data.goodS.value : this.goodS,
      warnS: data.warnS.present ? data.warnS.value : this.warnS,
      slouchS: data.slouchS.present ? data.slouchS.value : this.slouchS,
      movingS: data.movingS.present ? data.movingS.value : this.movingS,
      nocalS: data.nocalS.present ? data.nocalS.value : this.nocalS,
      episodes: data.episodes.present ? data.episodes.value : this.episodes,
      alerts: data.alerts.present ? data.alerts.value : this.alerts,
      acks: data.acks.present ? data.acks.value : this.acks,
      batteryStart: data.batteryStart.present
          ? data.batteryStart.value
          : this.batteryStart,
      batteryEnd: data.batteryEnd.present
          ? data.batteryEnd.value
          : this.batteryEnd,
      rating: data.rating.present ? data.rating.value : this.rating,
      label: data.label.present ? data.label.value : this.label,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Session(')
          ..write('id: $id, ')
          ..write('deviceId: $deviceId, ')
          ..write('deviceName: $deviceName, ')
          ..write('start: $start, ')
          ..write('end: $end, ')
          ..write('upS: $upS, ')
          ..write('goodS: $goodS, ')
          ..write('warnS: $warnS, ')
          ..write('slouchS: $slouchS, ')
          ..write('movingS: $movingS, ')
          ..write('nocalS: $nocalS, ')
          ..write('episodes: $episodes, ')
          ..write('alerts: $alerts, ')
          ..write('acks: $acks, ')
          ..write('batteryStart: $batteryStart, ')
          ..write('batteryEnd: $batteryEnd, ')
          ..write('rating: $rating, ')
          ..write('label: $label')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    deviceId,
    deviceName,
    start,
    end,
    upS,
    goodS,
    warnS,
    slouchS,
    movingS,
    nocalS,
    episodes,
    alerts,
    acks,
    batteryStart,
    batteryEnd,
    rating,
    label,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Session &&
          other.id == this.id &&
          other.deviceId == this.deviceId &&
          other.deviceName == this.deviceName &&
          other.start == this.start &&
          other.end == this.end &&
          other.upS == this.upS &&
          other.goodS == this.goodS &&
          other.warnS == this.warnS &&
          other.slouchS == this.slouchS &&
          other.movingS == this.movingS &&
          other.nocalS == this.nocalS &&
          other.episodes == this.episodes &&
          other.alerts == this.alerts &&
          other.acks == this.acks &&
          other.batteryStart == this.batteryStart &&
          other.batteryEnd == this.batteryEnd &&
          other.rating == this.rating &&
          other.label == this.label);
}

class SessionsCompanion extends UpdateCompanion<Session> {
  final Value<int> id;
  final Value<String> deviceId;
  final Value<String?> deviceName;
  final Value<int> start;
  final Value<int> end;
  final Value<int> upS;
  final Value<double> goodS;
  final Value<double> warnS;
  final Value<double> slouchS;
  final Value<double> movingS;
  final Value<double> nocalS;
  final Value<int> episodes;
  final Value<int> alerts;
  final Value<int> acks;
  final Value<int?> batteryStart;
  final Value<int?> batteryEnd;
  final Value<int?> rating;
  final Value<String?> label;
  const SessionsCompanion({
    this.id = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.deviceName = const Value.absent(),
    this.start = const Value.absent(),
    this.end = const Value.absent(),
    this.upS = const Value.absent(),
    this.goodS = const Value.absent(),
    this.warnS = const Value.absent(),
    this.slouchS = const Value.absent(),
    this.movingS = const Value.absent(),
    this.nocalS = const Value.absent(),
    this.episodes = const Value.absent(),
    this.alerts = const Value.absent(),
    this.acks = const Value.absent(),
    this.batteryStart = const Value.absent(),
    this.batteryEnd = const Value.absent(),
    this.rating = const Value.absent(),
    this.label = const Value.absent(),
  });
  SessionsCompanion.insert({
    this.id = const Value.absent(),
    required String deviceId,
    this.deviceName = const Value.absent(),
    required int start,
    required int end,
    required int upS,
    this.goodS = const Value.absent(),
    this.warnS = const Value.absent(),
    this.slouchS = const Value.absent(),
    this.movingS = const Value.absent(),
    this.nocalS = const Value.absent(),
    this.episodes = const Value.absent(),
    this.alerts = const Value.absent(),
    this.acks = const Value.absent(),
    this.batteryStart = const Value.absent(),
    this.batteryEnd = const Value.absent(),
    this.rating = const Value.absent(),
    this.label = const Value.absent(),
  }) : deviceId = Value(deviceId),
       start = Value(start),
       end = Value(end),
       upS = Value(upS);
  static Insertable<Session> custom({
    Expression<int>? id,
    Expression<String>? deviceId,
    Expression<String>? deviceName,
    Expression<int>? start,
    Expression<int>? end,
    Expression<int>? upS,
    Expression<double>? goodS,
    Expression<double>? warnS,
    Expression<double>? slouchS,
    Expression<double>? movingS,
    Expression<double>? nocalS,
    Expression<int>? episodes,
    Expression<int>? alerts,
    Expression<int>? acks,
    Expression<int>? batteryStart,
    Expression<int>? batteryEnd,
    Expression<int>? rating,
    Expression<String>? label,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (deviceId != null) 'device_id': deviceId,
      if (deviceName != null) 'device_name': deviceName,
      if (start != null) 'start': start,
      if (end != null) 'end': end,
      if (upS != null) 'up_s': upS,
      if (goodS != null) 'good_s': goodS,
      if (warnS != null) 'warn_s': warnS,
      if (slouchS != null) 'slouch_s': slouchS,
      if (movingS != null) 'moving_s': movingS,
      if (nocalS != null) 'nocal_s': nocalS,
      if (episodes != null) 'episodes': episodes,
      if (alerts != null) 'alerts': alerts,
      if (acks != null) 'acks': acks,
      if (batteryStart != null) 'battery_start': batteryStart,
      if (batteryEnd != null) 'battery_end': batteryEnd,
      if (rating != null) 'rating': rating,
      if (label != null) 'label': label,
    });
  }

  SessionsCompanion copyWith({
    Value<int>? id,
    Value<String>? deviceId,
    Value<String?>? deviceName,
    Value<int>? start,
    Value<int>? end,
    Value<int>? upS,
    Value<double>? goodS,
    Value<double>? warnS,
    Value<double>? slouchS,
    Value<double>? movingS,
    Value<double>? nocalS,
    Value<int>? episodes,
    Value<int>? alerts,
    Value<int>? acks,
    Value<int?>? batteryStart,
    Value<int?>? batteryEnd,
    Value<int?>? rating,
    Value<String?>? label,
  }) {
    return SessionsCompanion(
      id: id ?? this.id,
      deviceId: deviceId ?? this.deviceId,
      deviceName: deviceName ?? this.deviceName,
      start: start ?? this.start,
      end: end ?? this.end,
      upS: upS ?? this.upS,
      goodS: goodS ?? this.goodS,
      warnS: warnS ?? this.warnS,
      slouchS: slouchS ?? this.slouchS,
      movingS: movingS ?? this.movingS,
      nocalS: nocalS ?? this.nocalS,
      episodes: episodes ?? this.episodes,
      alerts: alerts ?? this.alerts,
      acks: acks ?? this.acks,
      batteryStart: batteryStart ?? this.batteryStart,
      batteryEnd: batteryEnd ?? this.batteryEnd,
      rating: rating ?? this.rating,
      label: label ?? this.label,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (deviceName.present) {
      map['device_name'] = Variable<String>(deviceName.value);
    }
    if (start.present) {
      map['start'] = Variable<int>(start.value);
    }
    if (end.present) {
      map['end'] = Variable<int>(end.value);
    }
    if (upS.present) {
      map['up_s'] = Variable<int>(upS.value);
    }
    if (goodS.present) {
      map['good_s'] = Variable<double>(goodS.value);
    }
    if (warnS.present) {
      map['warn_s'] = Variable<double>(warnS.value);
    }
    if (slouchS.present) {
      map['slouch_s'] = Variable<double>(slouchS.value);
    }
    if (movingS.present) {
      map['moving_s'] = Variable<double>(movingS.value);
    }
    if (nocalS.present) {
      map['nocal_s'] = Variable<double>(nocalS.value);
    }
    if (episodes.present) {
      map['episodes'] = Variable<int>(episodes.value);
    }
    if (alerts.present) {
      map['alerts'] = Variable<int>(alerts.value);
    }
    if (acks.present) {
      map['acks'] = Variable<int>(acks.value);
    }
    if (batteryStart.present) {
      map['battery_start'] = Variable<int>(batteryStart.value);
    }
    if (batteryEnd.present) {
      map['battery_end'] = Variable<int>(batteryEnd.value);
    }
    if (rating.present) {
      map['rating'] = Variable<int>(rating.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionsCompanion(')
          ..write('id: $id, ')
          ..write('deviceId: $deviceId, ')
          ..write('deviceName: $deviceName, ')
          ..write('start: $start, ')
          ..write('end: $end, ')
          ..write('upS: $upS, ')
          ..write('goodS: $goodS, ')
          ..write('warnS: $warnS, ')
          ..write('slouchS: $slouchS, ')
          ..write('movingS: $movingS, ')
          ..write('nocalS: $nocalS, ')
          ..write('episodes: $episodes, ')
          ..write('alerts: $alerts, ')
          ..write('acks: $acks, ')
          ..write('batteryStart: $batteryStart, ')
          ..write('batteryEnd: $batteryEnd, ')
          ..write('rating: $rating, ')
          ..write('label: $label')
          ..write(')'))
        .toString();
  }
}

class $ReflectionsTable extends Reflections
    with TableInfo<$ReflectionsTable, Reflection> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReflectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _factorsMeta = const VerificationMeta(
    'factors',
  );
  @override
  late final GeneratedColumn<String> factors = GeneratedColumn<String>(
    'factors',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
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
  @override
  List<GeneratedColumn> get $columns => [day, factors, note];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reflections';
  @override
  VerificationContext validateIntegrity(
    Insertable<Reflection> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('factors')) {
      context.handle(
        _factorsMeta,
        factors.isAcceptableOrUnknown(data['factors']!, _factorsMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day};
  @override
  Reflection map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Reflection(
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      )!,
      factors: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}factors'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
    );
  }

  @override
  $ReflectionsTable createAlias(String alias) {
    return $ReflectionsTable(attachedDatabase, alias);
  }
}

class Reflection extends DataClass implements Insertable<Reflection> {
  /// Local date yyyy-mm-dd.
  final String day;

  /// Comma-separated factor labels.
  final String factors;
  final String note;
  const Reflection({
    required this.day,
    required this.factors,
    required this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<String>(day);
    map['factors'] = Variable<String>(factors);
    map['note'] = Variable<String>(note);
    return map;
  }

  ReflectionsCompanion toCompanion(bool nullToAbsent) {
    return ReflectionsCompanion(
      day: Value(day),
      factors: Value(factors),
      note: Value(note),
    );
  }

  factory Reflection.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Reflection(
      day: serializer.fromJson<String>(json['day']),
      factors: serializer.fromJson<String>(json['factors']),
      note: serializer.fromJson<String>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<String>(day),
      'factors': serializer.toJson<String>(factors),
      'note': serializer.toJson<String>(note),
    };
  }

  Reflection copyWith({String? day, String? factors, String? note}) =>
      Reflection(
        day: day ?? this.day,
        factors: factors ?? this.factors,
        note: note ?? this.note,
      );
  Reflection copyWithCompanion(ReflectionsCompanion data) {
    return Reflection(
      day: data.day.present ? data.day.value : this.day,
      factors: data.factors.present ? data.factors.value : this.factors,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Reflection(')
          ..write('day: $day, ')
          ..write('factors: $factors, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(day, factors, note);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Reflection &&
          other.day == this.day &&
          other.factors == this.factors &&
          other.note == this.note);
}

class ReflectionsCompanion extends UpdateCompanion<Reflection> {
  final Value<String> day;
  final Value<String> factors;
  final Value<String> note;
  final Value<int> rowid;
  const ReflectionsCompanion({
    this.day = const Value.absent(),
    this.factors = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReflectionsCompanion.insert({
    required String day,
    this.factors = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : day = Value(day);
  static Insertable<Reflection> custom({
    Expression<String>? day,
    Expression<String>? factors,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (factors != null) 'factors': factors,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReflectionsCompanion copyWith({
    Value<String>? day,
    Value<String>? factors,
    Value<String>? note,
    Value<int>? rowid,
  }) {
    return ReflectionsCompanion(
      day: day ?? this.day,
      factors: factors ?? this.factors,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (factors.present) {
      map['factors'] = Variable<String>(factors.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReflectionsCompanion(')
          ..write('day: $day, ')
          ..write('factors: $factors, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$HistoryDb extends GeneratedDatabase {
  _$HistoryDb(QueryExecutor e) : super(e);
  $HistoryDbManager get managers => $HistoryDbManager(this);
  late final $HourBucketsTable hourBuckets = $HourBucketsTable(this);
  late final $PendantEventsTable pendantEvents = $PendantEventsTable(this);
  late final $SessionsTable sessions = $SessionsTable(this);
  late final $ReflectionsTable reflections = $ReflectionsTable(this);
  late final Index eventsTime = Index(
    'events_time',
    'CREATE INDEX events_time ON pendant_events (time)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    hourBuckets,
    pendantEvents,
    sessions,
    reflections,
    eventsTime,
  ];
}

typedef $$HourBucketsTableCreateCompanionBuilder =
    HourBucketsCompanion Function({
      Value<int> hourStart,
      Value<double> goodS,
      Value<double> warnS,
      Value<double> slouchS,
      Value<double> movingS,
      Value<double> nocalS,
    });
typedef $$HourBucketsTableUpdateCompanionBuilder =
    HourBucketsCompanion Function({
      Value<int> hourStart,
      Value<double> goodS,
      Value<double> warnS,
      Value<double> slouchS,
      Value<double> movingS,
      Value<double> nocalS,
    });

class $$HourBucketsTableFilterComposer
    extends Composer<_$HistoryDb, $HourBucketsTable> {
  $$HourBucketsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get hourStart => $composableBuilder(
    column: $table.hourStart,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get goodS => $composableBuilder(
    column: $table.goodS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get warnS => $composableBuilder(
    column: $table.warnS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get slouchS => $composableBuilder(
    column: $table.slouchS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get movingS => $composableBuilder(
    column: $table.movingS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get nocalS => $composableBuilder(
    column: $table.nocalS,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HourBucketsTableOrderingComposer
    extends Composer<_$HistoryDb, $HourBucketsTable> {
  $$HourBucketsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get hourStart => $composableBuilder(
    column: $table.hourStart,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get goodS => $composableBuilder(
    column: $table.goodS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get warnS => $composableBuilder(
    column: $table.warnS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get slouchS => $composableBuilder(
    column: $table.slouchS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get movingS => $composableBuilder(
    column: $table.movingS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get nocalS => $composableBuilder(
    column: $table.nocalS,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HourBucketsTableAnnotationComposer
    extends Composer<_$HistoryDb, $HourBucketsTable> {
  $$HourBucketsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get hourStart =>
      $composableBuilder(column: $table.hourStart, builder: (column) => column);

  GeneratedColumn<double> get goodS =>
      $composableBuilder(column: $table.goodS, builder: (column) => column);

  GeneratedColumn<double> get warnS =>
      $composableBuilder(column: $table.warnS, builder: (column) => column);

  GeneratedColumn<double> get slouchS =>
      $composableBuilder(column: $table.slouchS, builder: (column) => column);

  GeneratedColumn<double> get movingS =>
      $composableBuilder(column: $table.movingS, builder: (column) => column);

  GeneratedColumn<double> get nocalS =>
      $composableBuilder(column: $table.nocalS, builder: (column) => column);
}

class $$HourBucketsTableTableManager
    extends
        RootTableManager<
          _$HistoryDb,
          $HourBucketsTable,
          HourBucket,
          $$HourBucketsTableFilterComposer,
          $$HourBucketsTableOrderingComposer,
          $$HourBucketsTableAnnotationComposer,
          $$HourBucketsTableCreateCompanionBuilder,
          $$HourBucketsTableUpdateCompanionBuilder,
          (
            HourBucket,
            BaseReferences<_$HistoryDb, $HourBucketsTable, HourBucket>,
          ),
          HourBucket,
          PrefetchHooks Function()
        > {
  $$HourBucketsTableTableManager(_$HistoryDb db, $HourBucketsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HourBucketsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HourBucketsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HourBucketsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> hourStart = const Value.absent(),
                Value<double> goodS = const Value.absent(),
                Value<double> warnS = const Value.absent(),
                Value<double> slouchS = const Value.absent(),
                Value<double> movingS = const Value.absent(),
                Value<double> nocalS = const Value.absent(),
              }) => HourBucketsCompanion(
                hourStart: hourStart,
                goodS: goodS,
                warnS: warnS,
                slouchS: slouchS,
                movingS: movingS,
                nocalS: nocalS,
              ),
          createCompanionCallback:
              ({
                Value<int> hourStart = const Value.absent(),
                Value<double> goodS = const Value.absent(),
                Value<double> warnS = const Value.absent(),
                Value<double> slouchS = const Value.absent(),
                Value<double> movingS = const Value.absent(),
                Value<double> nocalS = const Value.absent(),
              }) => HourBucketsCompanion.insert(
                hourStart: hourStart,
                goodS: goodS,
                warnS: warnS,
                slouchS: slouchS,
                movingS: movingS,
                nocalS: nocalS,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$HourBucketsTableProcessedTableManager =
    ProcessedTableManager<
      _$HistoryDb,
      $HourBucketsTable,
      HourBucket,
      $$HourBucketsTableFilterComposer,
      $$HourBucketsTableOrderingComposer,
      $$HourBucketsTableAnnotationComposer,
      $$HourBucketsTableCreateCompanionBuilder,
      $$HourBucketsTableUpdateCompanionBuilder,
      (HourBucket, BaseReferences<_$HistoryDb, $HourBucketsTable, HourBucket>),
      HourBucket,
      PrefetchHooks Function()
    >;
typedef $$PendantEventsTableCreateCompanionBuilder =
    PendantEventsCompanion Function({
      Value<int> id,
      required String deviceId,
      required int eventId,
      required int time,
      required int kind,
      required int count,
      required int durationS,
      required double peakDeg,
      required bool dismissed,
      Value<int?> reactionS,
      Value<int?> battery,
    });
typedef $$PendantEventsTableUpdateCompanionBuilder =
    PendantEventsCompanion Function({
      Value<int> id,
      Value<String> deviceId,
      Value<int> eventId,
      Value<int> time,
      Value<int> kind,
      Value<int> count,
      Value<int> durationS,
      Value<double> peakDeg,
      Value<bool> dismissed,
      Value<int?> reactionS,
      Value<int?> battery,
    });

class $$PendantEventsTableFilterComposer
    extends Composer<_$HistoryDb, $PendantEventsTable> {
  $$PendantEventsTableFilterComposer({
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

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationS => $composableBuilder(
    column: $table.durationS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get peakDeg => $composableBuilder(
    column: $table.peakDeg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dismissed => $composableBuilder(
    column: $table.dismissed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reactionS => $composableBuilder(
    column: $table.reactionS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get battery => $composableBuilder(
    column: $table.battery,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PendantEventsTableOrderingComposer
    extends Composer<_$HistoryDb, $PendantEventsTable> {
  $$PendantEventsTableOrderingComposer({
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

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get count => $composableBuilder(
    column: $table.count,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationS => $composableBuilder(
    column: $table.durationS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get peakDeg => $composableBuilder(
    column: $table.peakDeg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dismissed => $composableBuilder(
    column: $table.dismissed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reactionS => $composableBuilder(
    column: $table.reactionS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get battery => $composableBuilder(
    column: $table.battery,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PendantEventsTableAnnotationComposer
    extends Composer<_$HistoryDb, $PendantEventsTable> {
  $$PendantEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<int> get time =>
      $composableBuilder(column: $table.time, builder: (column) => column);

  GeneratedColumn<int> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get count =>
      $composableBuilder(column: $table.count, builder: (column) => column);

  GeneratedColumn<int> get durationS =>
      $composableBuilder(column: $table.durationS, builder: (column) => column);

  GeneratedColumn<double> get peakDeg =>
      $composableBuilder(column: $table.peakDeg, builder: (column) => column);

  GeneratedColumn<bool> get dismissed =>
      $composableBuilder(column: $table.dismissed, builder: (column) => column);

  GeneratedColumn<int> get reactionS =>
      $composableBuilder(column: $table.reactionS, builder: (column) => column);

  GeneratedColumn<int> get battery =>
      $composableBuilder(column: $table.battery, builder: (column) => column);
}

class $$PendantEventsTableTableManager
    extends
        RootTableManager<
          _$HistoryDb,
          $PendantEventsTable,
          StoredEvent,
          $$PendantEventsTableFilterComposer,
          $$PendantEventsTableOrderingComposer,
          $$PendantEventsTableAnnotationComposer,
          $$PendantEventsTableCreateCompanionBuilder,
          $$PendantEventsTableUpdateCompanionBuilder,
          (
            StoredEvent,
            BaseReferences<_$HistoryDb, $PendantEventsTable, StoredEvent>,
          ),
          StoredEvent,
          PrefetchHooks Function()
        > {
  $$PendantEventsTableTableManager(_$HistoryDb db, $PendantEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendantEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PendantEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PendantEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> eventId = const Value.absent(),
                Value<int> time = const Value.absent(),
                Value<int> kind = const Value.absent(),
                Value<int> count = const Value.absent(),
                Value<int> durationS = const Value.absent(),
                Value<double> peakDeg = const Value.absent(),
                Value<bool> dismissed = const Value.absent(),
                Value<int?> reactionS = const Value.absent(),
                Value<int?> battery = const Value.absent(),
              }) => PendantEventsCompanion(
                id: id,
                deviceId: deviceId,
                eventId: eventId,
                time: time,
                kind: kind,
                count: count,
                durationS: durationS,
                peakDeg: peakDeg,
                dismissed: dismissed,
                reactionS: reactionS,
                battery: battery,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String deviceId,
                required int eventId,
                required int time,
                required int kind,
                required int count,
                required int durationS,
                required double peakDeg,
                required bool dismissed,
                Value<int?> reactionS = const Value.absent(),
                Value<int?> battery = const Value.absent(),
              }) => PendantEventsCompanion.insert(
                id: id,
                deviceId: deviceId,
                eventId: eventId,
                time: time,
                kind: kind,
                count: count,
                durationS: durationS,
                peakDeg: peakDeg,
                dismissed: dismissed,
                reactionS: reactionS,
                battery: battery,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PendantEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$HistoryDb,
      $PendantEventsTable,
      StoredEvent,
      $$PendantEventsTableFilterComposer,
      $$PendantEventsTableOrderingComposer,
      $$PendantEventsTableAnnotationComposer,
      $$PendantEventsTableCreateCompanionBuilder,
      $$PendantEventsTableUpdateCompanionBuilder,
      (
        StoredEvent,
        BaseReferences<_$HistoryDb, $PendantEventsTable, StoredEvent>,
      ),
      StoredEvent,
      PrefetchHooks Function()
    >;
typedef $$SessionsTableCreateCompanionBuilder =
    SessionsCompanion Function({
      Value<int> id,
      required String deviceId,
      Value<String?> deviceName,
      required int start,
      required int end,
      required int upS,
      Value<double> goodS,
      Value<double> warnS,
      Value<double> slouchS,
      Value<double> movingS,
      Value<double> nocalS,
      Value<int> episodes,
      Value<int> alerts,
      Value<int> acks,
      Value<int?> batteryStart,
      Value<int?> batteryEnd,
      Value<int?> rating,
      Value<String?> label,
    });
typedef $$SessionsTableUpdateCompanionBuilder =
    SessionsCompanion Function({
      Value<int> id,
      Value<String> deviceId,
      Value<String?> deviceName,
      Value<int> start,
      Value<int> end,
      Value<int> upS,
      Value<double> goodS,
      Value<double> warnS,
      Value<double> slouchS,
      Value<double> movingS,
      Value<double> nocalS,
      Value<int> episodes,
      Value<int> alerts,
      Value<int> acks,
      Value<int?> batteryStart,
      Value<int?> batteryEnd,
      Value<int?> rating,
      Value<String?> label,
    });

class $$SessionsTableFilterComposer
    extends Composer<_$HistoryDb, $SessionsTable> {
  $$SessionsTableFilterComposer({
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

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceName => $composableBuilder(
    column: $table.deviceName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get start => $composableBuilder(
    column: $table.start,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get end => $composableBuilder(
    column: $table.end,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get upS => $composableBuilder(
    column: $table.upS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get goodS => $composableBuilder(
    column: $table.goodS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get warnS => $composableBuilder(
    column: $table.warnS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get slouchS => $composableBuilder(
    column: $table.slouchS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get movingS => $composableBuilder(
    column: $table.movingS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get nocalS => $composableBuilder(
    column: $table.nocalS,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get episodes => $composableBuilder(
    column: $table.episodes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get alerts => $composableBuilder(
    column: $table.alerts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get acks => $composableBuilder(
    column: $table.acks,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get batteryStart => $composableBuilder(
    column: $table.batteryStart,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get batteryEnd => $composableBuilder(
    column: $table.batteryEnd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionsTableOrderingComposer
    extends Composer<_$HistoryDb, $SessionsTable> {
  $$SessionsTableOrderingComposer({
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

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceName => $composableBuilder(
    column: $table.deviceName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get start => $composableBuilder(
    column: $table.start,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get end => $composableBuilder(
    column: $table.end,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get upS => $composableBuilder(
    column: $table.upS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get goodS => $composableBuilder(
    column: $table.goodS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get warnS => $composableBuilder(
    column: $table.warnS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get slouchS => $composableBuilder(
    column: $table.slouchS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get movingS => $composableBuilder(
    column: $table.movingS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get nocalS => $composableBuilder(
    column: $table.nocalS,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get episodes => $composableBuilder(
    column: $table.episodes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get alerts => $composableBuilder(
    column: $table.alerts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get acks => $composableBuilder(
    column: $table.acks,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get batteryStart => $composableBuilder(
    column: $table.batteryStart,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get batteryEnd => $composableBuilder(
    column: $table.batteryEnd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionsTableAnnotationComposer
    extends Composer<_$HistoryDb, $SessionsTable> {
  $$SessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<String> get deviceName => $composableBuilder(
    column: $table.deviceName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get start =>
      $composableBuilder(column: $table.start, builder: (column) => column);

  GeneratedColumn<int> get end =>
      $composableBuilder(column: $table.end, builder: (column) => column);

  GeneratedColumn<int> get upS =>
      $composableBuilder(column: $table.upS, builder: (column) => column);

  GeneratedColumn<double> get goodS =>
      $composableBuilder(column: $table.goodS, builder: (column) => column);

  GeneratedColumn<double> get warnS =>
      $composableBuilder(column: $table.warnS, builder: (column) => column);

  GeneratedColumn<double> get slouchS =>
      $composableBuilder(column: $table.slouchS, builder: (column) => column);

  GeneratedColumn<double> get movingS =>
      $composableBuilder(column: $table.movingS, builder: (column) => column);

  GeneratedColumn<double> get nocalS =>
      $composableBuilder(column: $table.nocalS, builder: (column) => column);

  GeneratedColumn<int> get episodes =>
      $composableBuilder(column: $table.episodes, builder: (column) => column);

  GeneratedColumn<int> get alerts =>
      $composableBuilder(column: $table.alerts, builder: (column) => column);

  GeneratedColumn<int> get acks =>
      $composableBuilder(column: $table.acks, builder: (column) => column);

  GeneratedColumn<int> get batteryStart => $composableBuilder(
    column: $table.batteryStart,
    builder: (column) => column,
  );

  GeneratedColumn<int> get batteryEnd => $composableBuilder(
    column: $table.batteryEnd,
    builder: (column) => column,
  );

  GeneratedColumn<int> get rating =>
      $composableBuilder(column: $table.rating, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);
}

class $$SessionsTableTableManager
    extends
        RootTableManager<
          _$HistoryDb,
          $SessionsTable,
          Session,
          $$SessionsTableFilterComposer,
          $$SessionsTableOrderingComposer,
          $$SessionsTableAnnotationComposer,
          $$SessionsTableCreateCompanionBuilder,
          $$SessionsTableUpdateCompanionBuilder,
          (Session, BaseReferences<_$HistoryDb, $SessionsTable, Session>),
          Session,
          PrefetchHooks Function()
        > {
  $$SessionsTableTableManager(_$HistoryDb db, $SessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<String?> deviceName = const Value.absent(),
                Value<int> start = const Value.absent(),
                Value<int> end = const Value.absent(),
                Value<int> upS = const Value.absent(),
                Value<double> goodS = const Value.absent(),
                Value<double> warnS = const Value.absent(),
                Value<double> slouchS = const Value.absent(),
                Value<double> movingS = const Value.absent(),
                Value<double> nocalS = const Value.absent(),
                Value<int> episodes = const Value.absent(),
                Value<int> alerts = const Value.absent(),
                Value<int> acks = const Value.absent(),
                Value<int?> batteryStart = const Value.absent(),
                Value<int?> batteryEnd = const Value.absent(),
                Value<int?> rating = const Value.absent(),
                Value<String?> label = const Value.absent(),
              }) => SessionsCompanion(
                id: id,
                deviceId: deviceId,
                deviceName: deviceName,
                start: start,
                end: end,
                upS: upS,
                goodS: goodS,
                warnS: warnS,
                slouchS: slouchS,
                movingS: movingS,
                nocalS: nocalS,
                episodes: episodes,
                alerts: alerts,
                acks: acks,
                batteryStart: batteryStart,
                batteryEnd: batteryEnd,
                rating: rating,
                label: label,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String deviceId,
                Value<String?> deviceName = const Value.absent(),
                required int start,
                required int end,
                required int upS,
                Value<double> goodS = const Value.absent(),
                Value<double> warnS = const Value.absent(),
                Value<double> slouchS = const Value.absent(),
                Value<double> movingS = const Value.absent(),
                Value<double> nocalS = const Value.absent(),
                Value<int> episodes = const Value.absent(),
                Value<int> alerts = const Value.absent(),
                Value<int> acks = const Value.absent(),
                Value<int?> batteryStart = const Value.absent(),
                Value<int?> batteryEnd = const Value.absent(),
                Value<int?> rating = const Value.absent(),
                Value<String?> label = const Value.absent(),
              }) => SessionsCompanion.insert(
                id: id,
                deviceId: deviceId,
                deviceName: deviceName,
                start: start,
                end: end,
                upS: upS,
                goodS: goodS,
                warnS: warnS,
                slouchS: slouchS,
                movingS: movingS,
                nocalS: nocalS,
                episodes: episodes,
                alerts: alerts,
                acks: acks,
                batteryStart: batteryStart,
                batteryEnd: batteryEnd,
                rating: rating,
                label: label,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$HistoryDb,
      $SessionsTable,
      Session,
      $$SessionsTableFilterComposer,
      $$SessionsTableOrderingComposer,
      $$SessionsTableAnnotationComposer,
      $$SessionsTableCreateCompanionBuilder,
      $$SessionsTableUpdateCompanionBuilder,
      (Session, BaseReferences<_$HistoryDb, $SessionsTable, Session>),
      Session,
      PrefetchHooks Function()
    >;
typedef $$ReflectionsTableCreateCompanionBuilder =
    ReflectionsCompanion Function({
      required String day,
      Value<String> factors,
      Value<String> note,
      Value<int> rowid,
    });
typedef $$ReflectionsTableUpdateCompanionBuilder =
    ReflectionsCompanion Function({
      Value<String> day,
      Value<String> factors,
      Value<String> note,
      Value<int> rowid,
    });

class $$ReflectionsTableFilterComposer
    extends Composer<_$HistoryDb, $ReflectionsTable> {
  $$ReflectionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get factors => $composableBuilder(
    column: $table.factors,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReflectionsTableOrderingComposer
    extends Composer<_$HistoryDb, $ReflectionsTable> {
  $$ReflectionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get factors => $composableBuilder(
    column: $table.factors,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReflectionsTableAnnotationComposer
    extends Composer<_$HistoryDb, $ReflectionsTable> {
  $$ReflectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get factors =>
      $composableBuilder(column: $table.factors, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$ReflectionsTableTableManager
    extends
        RootTableManager<
          _$HistoryDb,
          $ReflectionsTable,
          Reflection,
          $$ReflectionsTableFilterComposer,
          $$ReflectionsTableOrderingComposer,
          $$ReflectionsTableAnnotationComposer,
          $$ReflectionsTableCreateCompanionBuilder,
          $$ReflectionsTableUpdateCompanionBuilder,
          (
            Reflection,
            BaseReferences<_$HistoryDb, $ReflectionsTable, Reflection>,
          ),
          Reflection,
          PrefetchHooks Function()
        > {
  $$ReflectionsTableTableManager(_$HistoryDb db, $ReflectionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReflectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReflectionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReflectionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> day = const Value.absent(),
                Value<String> factors = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReflectionsCompanion(
                day: day,
                factors: factors,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String day,
                Value<String> factors = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReflectionsCompanion.insert(
                day: day,
                factors: factors,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReflectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$HistoryDb,
      $ReflectionsTable,
      Reflection,
      $$ReflectionsTableFilterComposer,
      $$ReflectionsTableOrderingComposer,
      $$ReflectionsTableAnnotationComposer,
      $$ReflectionsTableCreateCompanionBuilder,
      $$ReflectionsTableUpdateCompanionBuilder,
      (Reflection, BaseReferences<_$HistoryDb, $ReflectionsTable, Reflection>),
      Reflection,
      PrefetchHooks Function()
    >;

class $HistoryDbManager {
  final _$HistoryDb _db;
  $HistoryDbManager(this._db);
  $$HourBucketsTableTableManager get hourBuckets =>
      $$HourBucketsTableTableManager(_db, _db.hourBuckets);
  $$PendantEventsTableTableManager get pendantEvents =>
      $$PendantEventsTableTableManager(_db, _db.pendantEvents);
  $$SessionsTableTableManager get sessions =>
      $$SessionsTableTableManager(_db, _db.sessions);
  $$ReflectionsTableTableManager get reflections =>
      $$ReflectionsTableTableManager(_db, _db.reflections);
}
