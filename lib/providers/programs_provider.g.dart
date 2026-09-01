// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'programs_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$orgProgramsHash() => r'f246d6dc93555d0c929999ee0c82284c034d0d51';

/// Programmes the Nazim holds for the whole Jamiyat.
///
/// Both scope columns NULL — the third case `programs_one_source` allows since
/// 99v §1. Before that a CHECK required circle XOR pocket, so the Nazim could
/// not log a gathering at all.
///
/// Copied from [orgPrograms].
@ProviderFor(orgPrograms)
final orgProgramsProvider = AutoDisposeFutureProvider<List<Program>>.internal(
  orgPrograms,
  name: r'orgProgramsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$orgProgramsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef OrgProgramsRef = AutoDisposeFutureProviderRef<List<Program>>;
String _$programByIdHash() => r'f2daefc22a53d638e98e303610f9c1cf843b06be';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  }
}

/// One programme, so a screen that was opened by id does not have to load
/// every programme in the organisation to find it.
///
/// Copied from [programById].
@ProviderFor(programById)
const programByIdProvider = ProgramByIdFamily();

/// One programme, so a screen that was opened by id does not have to load
/// every programme in the organisation to find it.
///
/// Copied from [programById].
class ProgramByIdFamily extends Family<AsyncValue<Program?>> {
  /// One programme, so a screen that was opened by id does not have to load
  /// every programme in the organisation to find it.
  ///
  /// Copied from [programById].
  const ProgramByIdFamily();

  /// One programme, so a screen that was opened by id does not have to load
  /// every programme in the organisation to find it.
  ///
  /// Copied from [programById].
  ProgramByIdProvider call(
    String programId,
  ) {
    return ProgramByIdProvider(
      programId,
    );
  }

  @override
  ProgramByIdProvider getProviderOverride(
    covariant ProgramByIdProvider provider,
  ) {
    return call(
      provider.programId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'programByIdProvider';
}

/// One programme, so a screen that was opened by id does not have to load
/// every programme in the organisation to find it.
///
/// Copied from [programById].
class ProgramByIdProvider extends AutoDisposeFutureProvider<Program?> {
  /// One programme, so a screen that was opened by id does not have to load
  /// every programme in the organisation to find it.
  ///
  /// Copied from [programById].
  ProgramByIdProvider(
    String programId,
  ) : this._internal(
          (ref) => programById(
            ref as ProgramByIdRef,
            programId,
          ),
          from: programByIdProvider,
          name: r'programByIdProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$programByIdHash,
          dependencies: ProgramByIdFamily._dependencies,
          allTransitiveDependencies:
              ProgramByIdFamily._allTransitiveDependencies,
          programId: programId,
        );

  ProgramByIdProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.programId,
  }) : super.internal();

  final String programId;

  @override
  Override overrideWith(
    FutureOr<Program?> Function(ProgramByIdRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ProgramByIdProvider._internal(
        (ref) => create(ref as ProgramByIdRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        programId: programId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Program?> createElement() {
    return _ProgramByIdProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ProgramByIdProvider && other.programId == programId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, programId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin ProgramByIdRef on AutoDisposeFutureProviderRef<Program?> {
  /// The parameter `programId` of this provider.
  String get programId;
}

class _ProgramByIdProviderElement
    extends AutoDisposeFutureProviderElement<Program?> with ProgramByIdRef {
  _ProgramByIdProviderElement(super.provider);

  @override
  String get programId => (origin as ProgramByIdProvider).programId;
}

String _$programRosterHash() => r'9a3cfe46a335b5c765af2a69a50e0df657e2fe4f';

/// Who can be marked present at this programme.
///
/// ⚠️ THE ROSTER FOLLOWS THE PROGRAMME'S SCOPE, and this is the whole reason
/// attendance only ever worked on pockets. The old provider was hardcoded to
/// `entity_type = 'org_member'` — correct for a pocket, wrong for a circle
/// (whose members are app profiles) and impossible for an organisation-wide
/// gathering. A Circle In-Charge was left typing a headcount instead.
///
/// Roster, not ledger: bounded by how many people are in the scope, so it
/// loads whole rather than paging.
///
/// Copied from [programRoster].
@ProviderFor(programRoster)
const programRosterProvider = ProgramRosterFamily();

/// Who can be marked present at this programme.
///
/// ⚠️ THE ROSTER FOLLOWS THE PROGRAMME'S SCOPE, and this is the whole reason
/// attendance only ever worked on pockets. The old provider was hardcoded to
/// `entity_type = 'org_member'` — correct for a pocket, wrong for a circle
/// (whose members are app profiles) and impossible for an organisation-wide
/// gathering. A Circle In-Charge was left typing a headcount instead.
///
/// Roster, not ledger: bounded by how many people are in the scope, so it
/// loads whole rather than paging.
///
/// Copied from [programRoster].
class ProgramRosterFamily extends Family<AsyncValue<List<MarkTarget>>> {
  /// Who can be marked present at this programme.
  ///
  /// ⚠️ THE ROSTER FOLLOWS THE PROGRAMME'S SCOPE, and this is the whole reason
  /// attendance only ever worked on pockets. The old provider was hardcoded to
  /// `entity_type = 'org_member'` — correct for a pocket, wrong for a circle
  /// (whose members are app profiles) and impossible for an organisation-wide
  /// gathering. A Circle In-Charge was left typing a headcount instead.
  ///
  /// Roster, not ledger: bounded by how many people are in the scope, so it
  /// loads whole rather than paging.
  ///
  /// Copied from [programRoster].
  const ProgramRosterFamily();

  /// Who can be marked present at this programme.
  ///
  /// ⚠️ THE ROSTER FOLLOWS THE PROGRAMME'S SCOPE, and this is the whole reason
  /// attendance only ever worked on pockets. The old provider was hardcoded to
  /// `entity_type = 'org_member'` — correct for a pocket, wrong for a circle
  /// (whose members are app profiles) and impossible for an organisation-wide
  /// gathering. A Circle In-Charge was left typing a headcount instead.
  ///
  /// Roster, not ledger: bounded by how many people are in the scope, so it
  /// loads whole rather than paging.
  ///
  /// Copied from [programRoster].
  ProgramRosterProvider call(
    String programId,
  ) {
    return ProgramRosterProvider(
      programId,
    );
  }

  @override
  ProgramRosterProvider getProviderOverride(
    covariant ProgramRosterProvider provider,
  ) {
    return call(
      provider.programId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'programRosterProvider';
}

/// Who can be marked present at this programme.
///
/// ⚠️ THE ROSTER FOLLOWS THE PROGRAMME'S SCOPE, and this is the whole reason
/// attendance only ever worked on pockets. The old provider was hardcoded to
/// `entity_type = 'org_member'` — correct for a pocket, wrong for a circle
/// (whose members are app profiles) and impossible for an organisation-wide
/// gathering. A Circle In-Charge was left typing a headcount instead.
///
/// Roster, not ledger: bounded by how many people are in the scope, so it
/// loads whole rather than paging.
///
/// Copied from [programRoster].
class ProgramRosterProvider
    extends AutoDisposeFutureProvider<List<MarkTarget>> {
  /// Who can be marked present at this programme.
  ///
  /// ⚠️ THE ROSTER FOLLOWS THE PROGRAMME'S SCOPE, and this is the whole reason
  /// attendance only ever worked on pockets. The old provider was hardcoded to
  /// `entity_type = 'org_member'` — correct for a pocket, wrong for a circle
  /// (whose members are app profiles) and impossible for an organisation-wide
  /// gathering. A Circle In-Charge was left typing a headcount instead.
  ///
  /// Roster, not ledger: bounded by how many people are in the scope, so it
  /// loads whole rather than paging.
  ///
  /// Copied from [programRoster].
  ProgramRosterProvider(
    String programId,
  ) : this._internal(
          (ref) => programRoster(
            ref as ProgramRosterRef,
            programId,
          ),
          from: programRosterProvider,
          name: r'programRosterProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$programRosterHash,
          dependencies: ProgramRosterFamily._dependencies,
          allTransitiveDependencies:
              ProgramRosterFamily._allTransitiveDependencies,
          programId: programId,
        );

  ProgramRosterProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.programId,
  }) : super.internal();

  final String programId;

  @override
  Override overrideWith(
    FutureOr<List<MarkTarget>> Function(ProgramRosterRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ProgramRosterProvider._internal(
        (ref) => create(ref as ProgramRosterRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        programId: programId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<MarkTarget>> createElement() {
    return _ProgramRosterProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ProgramRosterProvider && other.programId == programId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, programId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin ProgramRosterRef on AutoDisposeFutureProviderRef<List<MarkTarget>> {
  /// The parameter `programId` of this provider.
  String get programId;
}

class _ProgramRosterProviderElement
    extends AutoDisposeFutureProviderElement<List<MarkTarget>>
    with ProgramRosterRef {
  _ProgramRosterProviderElement(super.provider);

  @override
  String get programId => (origin as ProgramRosterProvider).programId;
}

String _$programMarksHash() => r'1f52de77965aafb4b1b29ffe55ecd0131faf0dce';

/// Who is already marked present, whatever kind of entity they are.
///
/// Copied from [programMarks].
@ProviderFor(programMarks)
const programMarksProvider = ProgramMarksFamily();

/// Who is already marked present, whatever kind of entity they are.
///
/// Copied from [programMarks].
class ProgramMarksFamily extends Family<AsyncValue<Set<String>>> {
  /// Who is already marked present, whatever kind of entity they are.
  ///
  /// Copied from [programMarks].
  const ProgramMarksFamily();

  /// Who is already marked present, whatever kind of entity they are.
  ///
  /// Copied from [programMarks].
  ProgramMarksProvider call(
    String programId,
  ) {
    return ProgramMarksProvider(
      programId,
    );
  }

  @override
  ProgramMarksProvider getProviderOverride(
    covariant ProgramMarksProvider provider,
  ) {
    return call(
      provider.programId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'programMarksProvider';
}

/// Who is already marked present, whatever kind of entity they are.
///
/// Copied from [programMarks].
class ProgramMarksProvider extends AutoDisposeFutureProvider<Set<String>> {
  /// Who is already marked present, whatever kind of entity they are.
  ///
  /// Copied from [programMarks].
  ProgramMarksProvider(
    String programId,
  ) : this._internal(
          (ref) => programMarks(
            ref as ProgramMarksRef,
            programId,
          ),
          from: programMarksProvider,
          name: r'programMarksProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$programMarksHash,
          dependencies: ProgramMarksFamily._dependencies,
          allTransitiveDependencies:
              ProgramMarksFamily._allTransitiveDependencies,
          programId: programId,
        );

  ProgramMarksProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.programId,
  }) : super.internal();

  final String programId;

  @override
  Override overrideWith(
    FutureOr<Set<String>> Function(ProgramMarksRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ProgramMarksProvider._internal(
        (ref) => create(ref as ProgramMarksRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        programId: programId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Set<String>> createElement() {
    return _ProgramMarksProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ProgramMarksProvider && other.programId == programId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, programId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin ProgramMarksRef on AutoDisposeFutureProviderRef<Set<String>> {
  /// The parameter `programId` of this provider.
  String get programId;
}

class _ProgramMarksProviderElement
    extends AutoDisposeFutureProviderElement<Set<String>> with ProgramMarksRef {
  _ProgramMarksProviderElement(super.provider);

  @override
  String get programId => (origin as ProgramMarksProvider).programId;
}

String _$programRsvpsHash() => r'ef2390ec6d312d3f12edc703e15f5dbe5fbd5b1d';

/// Who answered the wall post announcing this programme, and how.
///
/// The point of the whole RSVP feature: ten people said they were coming, and
/// the In-Charge needs to know which five actually did. Comes back pre-ticked
/// on the attendance screen so the work is UNticking the no-shows rather than
/// remembering who had promised.
///
/// Copied from [programRsvps].
@ProviderFor(programRsvps)
const programRsvpsProvider = ProgramRsvpsFamily();

/// Who answered the wall post announcing this programme, and how.
///
/// The point of the whole RSVP feature: ten people said they were coming, and
/// the In-Charge needs to know which five actually did. Comes back pre-ticked
/// on the attendance screen so the work is UNticking the no-shows rather than
/// remembering who had promised.
///
/// Copied from [programRsvps].
class ProgramRsvpsFamily extends Family<AsyncValue<Map<String, String>>> {
  /// Who answered the wall post announcing this programme, and how.
  ///
  /// The point of the whole RSVP feature: ten people said they were coming, and
  /// the In-Charge needs to know which five actually did. Comes back pre-ticked
  /// on the attendance screen so the work is UNticking the no-shows rather than
  /// remembering who had promised.
  ///
  /// Copied from [programRsvps].
  const ProgramRsvpsFamily();

  /// Who answered the wall post announcing this programme, and how.
  ///
  /// The point of the whole RSVP feature: ten people said they were coming, and
  /// the In-Charge needs to know which five actually did. Comes back pre-ticked
  /// on the attendance screen so the work is UNticking the no-shows rather than
  /// remembering who had promised.
  ///
  /// Copied from [programRsvps].
  ProgramRsvpsProvider call(
    String programId,
  ) {
    return ProgramRsvpsProvider(
      programId,
    );
  }

  @override
  ProgramRsvpsProvider getProviderOverride(
    covariant ProgramRsvpsProvider provider,
  ) {
    return call(
      provider.programId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'programRsvpsProvider';
}

/// Who answered the wall post announcing this programme, and how.
///
/// The point of the whole RSVP feature: ten people said they were coming, and
/// the In-Charge needs to know which five actually did. Comes back pre-ticked
/// on the attendance screen so the work is UNticking the no-shows rather than
/// remembering who had promised.
///
/// Copied from [programRsvps].
class ProgramRsvpsProvider
    extends AutoDisposeFutureProvider<Map<String, String>> {
  /// Who answered the wall post announcing this programme, and how.
  ///
  /// The point of the whole RSVP feature: ten people said they were coming, and
  /// the In-Charge needs to know which five actually did. Comes back pre-ticked
  /// on the attendance screen so the work is UNticking the no-shows rather than
  /// remembering who had promised.
  ///
  /// Copied from [programRsvps].
  ProgramRsvpsProvider(
    String programId,
  ) : this._internal(
          (ref) => programRsvps(
            ref as ProgramRsvpsRef,
            programId,
          ),
          from: programRsvpsProvider,
          name: r'programRsvpsProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$programRsvpsHash,
          dependencies: ProgramRsvpsFamily._dependencies,
          allTransitiveDependencies:
              ProgramRsvpsFamily._allTransitiveDependencies,
          programId: programId,
        );

  ProgramRsvpsProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.programId,
  }) : super.internal();

  final String programId;

  @override
  Override overrideWith(
    FutureOr<Map<String, String>> Function(ProgramRsvpsRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ProgramRsvpsProvider._internal(
        (ref) => create(ref as ProgramRsvpsRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        programId: programId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Map<String, String>> createElement() {
    return _ProgramRsvpsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ProgramRsvpsProvider && other.programId == programId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, programId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin ProgramRsvpsRef on AutoDisposeFutureProviderRef<Map<String, String>> {
  /// The parameter `programId` of this provider.
  String get programId;
}

class _ProgramRsvpsProviderElement
    extends AutoDisposeFutureProviderElement<Map<String, String>>
    with ProgramRsvpsRef {
  _ProgramRsvpsProviderElement(super.provider);

  @override
  String get programId => (origin as ProgramRsvpsProvider).programId;
}

String _$programsInYearHash() => r'41f6a9112e11a4f5252adc012297cf66060953e7';

/// One year of one scope's programmes — the browser's whole query.
///
/// ⚠️ [ProgramsNotifier.forPeriod] had NO CALLERS. It was written for the Rudad
/// canvas, does exactly what every detail screen needed, and every one of them
/// instead pulled the scope's entire history and filtered a month out in Dart.
/// The method that already existed is the fix for the screens that ignored it.
///
/// Keyed by year rather than by month on purpose — see `forPeriod`. Twelve
/// months come back in one request, so stepping through them is instant and
/// the chip row can say which ones are worth opening.
///
/// Exactly one of [circleId] and [pocketId] is set. RLS still applies on top:
/// asking for a scope you cannot see returns nothing rather than an error.
///
/// Copied from [programsInYear].
@ProviderFor(programsInYear)
const programsInYearProvider = ProgramsInYearFamily();

/// One year of one scope's programmes — the browser's whole query.
///
/// ⚠️ [ProgramsNotifier.forPeriod] had NO CALLERS. It was written for the Rudad
/// canvas, does exactly what every detail screen needed, and every one of them
/// instead pulled the scope's entire history and filtered a month out in Dart.
/// The method that already existed is the fix for the screens that ignored it.
///
/// Keyed by year rather than by month on purpose — see `forPeriod`. Twelve
/// months come back in one request, so stepping through them is instant and
/// the chip row can say which ones are worth opening.
///
/// Exactly one of [circleId] and [pocketId] is set. RLS still applies on top:
/// asking for a scope you cannot see returns nothing rather than an error.
///
/// Copied from [programsInYear].
class ProgramsInYearFamily extends Family<AsyncValue<List<Program>>> {
  /// One year of one scope's programmes — the browser's whole query.
  ///
  /// ⚠️ [ProgramsNotifier.forPeriod] had NO CALLERS. It was written for the Rudad
  /// canvas, does exactly what every detail screen needed, and every one of them
  /// instead pulled the scope's entire history and filtered a month out in Dart.
  /// The method that already existed is the fix for the screens that ignored it.
  ///
  /// Keyed by year rather than by month on purpose — see `forPeriod`. Twelve
  /// months come back in one request, so stepping through them is instant and
  /// the chip row can say which ones are worth opening.
  ///
  /// Exactly one of [circleId] and [pocketId] is set. RLS still applies on top:
  /// asking for a scope you cannot see returns nothing rather than an error.
  ///
  /// Copied from [programsInYear].
  const ProgramsInYearFamily();

  /// One year of one scope's programmes — the browser's whole query.
  ///
  /// ⚠️ [ProgramsNotifier.forPeriod] had NO CALLERS. It was written for the Rudad
  /// canvas, does exactly what every detail screen needed, and every one of them
  /// instead pulled the scope's entire history and filtered a month out in Dart.
  /// The method that already existed is the fix for the screens that ignored it.
  ///
  /// Keyed by year rather than by month on purpose — see `forPeriod`. Twelve
  /// months come back in one request, so stepping through them is instant and
  /// the chip row can say which ones are worth opening.
  ///
  /// Exactly one of [circleId] and [pocketId] is set. RLS still applies on top:
  /// asking for a scope you cannot see returns nothing rather than an error.
  ///
  /// Copied from [programsInYear].
  ProgramsInYearProvider call({
    required int year,
    String? circleId,
    String? pocketId,
  }) {
    return ProgramsInYearProvider(
      year: year,
      circleId: circleId,
      pocketId: pocketId,
    );
  }

  @override
  ProgramsInYearProvider getProviderOverride(
    covariant ProgramsInYearProvider provider,
  ) {
    return call(
      year: provider.year,
      circleId: provider.circleId,
      pocketId: provider.pocketId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'programsInYearProvider';
}

/// One year of one scope's programmes — the browser's whole query.
///
/// ⚠️ [ProgramsNotifier.forPeriod] had NO CALLERS. It was written for the Rudad
/// canvas, does exactly what every detail screen needed, and every one of them
/// instead pulled the scope's entire history and filtered a month out in Dart.
/// The method that already existed is the fix for the screens that ignored it.
///
/// Keyed by year rather than by month on purpose — see `forPeriod`. Twelve
/// months come back in one request, so stepping through them is instant and
/// the chip row can say which ones are worth opening.
///
/// Exactly one of [circleId] and [pocketId] is set. RLS still applies on top:
/// asking for a scope you cannot see returns nothing rather than an error.
///
/// Copied from [programsInYear].
class ProgramsInYearProvider extends AutoDisposeFutureProvider<List<Program>> {
  /// One year of one scope's programmes — the browser's whole query.
  ///
  /// ⚠️ [ProgramsNotifier.forPeriod] had NO CALLERS. It was written for the Rudad
  /// canvas, does exactly what every detail screen needed, and every one of them
  /// instead pulled the scope's entire history and filtered a month out in Dart.
  /// The method that already existed is the fix for the screens that ignored it.
  ///
  /// Keyed by year rather than by month on purpose — see `forPeriod`. Twelve
  /// months come back in one request, so stepping through them is instant and
  /// the chip row can say which ones are worth opening.
  ///
  /// Exactly one of [circleId] and [pocketId] is set. RLS still applies on top:
  /// asking for a scope you cannot see returns nothing rather than an error.
  ///
  /// Copied from [programsInYear].
  ProgramsInYearProvider({
    required int year,
    String? circleId,
    String? pocketId,
  }) : this._internal(
          (ref) => programsInYear(
            ref as ProgramsInYearRef,
            year: year,
            circleId: circleId,
            pocketId: pocketId,
          ),
          from: programsInYearProvider,
          name: r'programsInYearProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$programsInYearHash,
          dependencies: ProgramsInYearFamily._dependencies,
          allTransitiveDependencies:
              ProgramsInYearFamily._allTransitiveDependencies,
          year: year,
          circleId: circleId,
          pocketId: pocketId,
        );

  ProgramsInYearProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.year,
    required this.circleId,
    required this.pocketId,
  }) : super.internal();

  final int year;
  final String? circleId;
  final String? pocketId;

  @override
  Override overrideWith(
    FutureOr<List<Program>> Function(ProgramsInYearRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ProgramsInYearProvider._internal(
        (ref) => create(ref as ProgramsInYearRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        year: year,
        circleId: circleId,
        pocketId: pocketId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<Program>> createElement() {
    return _ProgramsInYearProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ProgramsInYearProvider &&
        other.year == year &&
        other.circleId == circleId &&
        other.pocketId == pocketId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, year.hashCode);
    hash = _SystemHash.combine(hash, circleId.hashCode);
    hash = _SystemHash.combine(hash, pocketId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin ProgramsInYearRef on AutoDisposeFutureProviderRef<List<Program>> {
  /// The parameter `year` of this provider.
  int get year;

  /// The parameter `circleId` of this provider.
  String? get circleId;

  /// The parameter `pocketId` of this provider.
  String? get pocketId;
}

class _ProgramsInYearProviderElement
    extends AutoDisposeFutureProviderElement<List<Program>>
    with ProgramsInYearRef {
  _ProgramsInYearProviderElement(super.provider);

  @override
  int get year => (origin as ProgramsInYearProvider).year;
  @override
  String? get circleId => (origin as ProgramsInYearProvider).circleId;
  @override
  String? get pocketId => (origin as ProgramsInYearProvider).pocketId;
}

String _$pocketProgramsHash() => r'29ce8b68daf8267678df33f708eb9c8ed7d37f5a';

/// Programs for one pocket. RLS still applies on top — asking for a pocket you
/// cannot see simply returns nothing.
///
/// Copied from [pocketPrograms].
@ProviderFor(pocketPrograms)
const pocketProgramsProvider = PocketProgramsFamily();

/// Programs for one pocket. RLS still applies on top — asking for a pocket you
/// cannot see simply returns nothing.
///
/// Copied from [pocketPrograms].
class PocketProgramsFamily extends Family<AsyncValue<List<Program>>> {
  /// Programs for one pocket. RLS still applies on top — asking for a pocket you
  /// cannot see simply returns nothing.
  ///
  /// Copied from [pocketPrograms].
  const PocketProgramsFamily();

  /// Programs for one pocket. RLS still applies on top — asking for a pocket you
  /// cannot see simply returns nothing.
  ///
  /// Copied from [pocketPrograms].
  PocketProgramsProvider call(
    String pocketId,
  ) {
    return PocketProgramsProvider(
      pocketId,
    );
  }

  @override
  PocketProgramsProvider getProviderOverride(
    covariant PocketProgramsProvider provider,
  ) {
    return call(
      provider.pocketId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'pocketProgramsProvider';
}

/// Programs for one pocket. RLS still applies on top — asking for a pocket you
/// cannot see simply returns nothing.
///
/// Copied from [pocketPrograms].
class PocketProgramsProvider extends AutoDisposeFutureProvider<List<Program>> {
  /// Programs for one pocket. RLS still applies on top — asking for a pocket you
  /// cannot see simply returns nothing.
  ///
  /// Copied from [pocketPrograms].
  PocketProgramsProvider(
    String pocketId,
  ) : this._internal(
          (ref) => pocketPrograms(
            ref as PocketProgramsRef,
            pocketId,
          ),
          from: pocketProgramsProvider,
          name: r'pocketProgramsProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$pocketProgramsHash,
          dependencies: PocketProgramsFamily._dependencies,
          allTransitiveDependencies:
              PocketProgramsFamily._allTransitiveDependencies,
          pocketId: pocketId,
        );

  PocketProgramsProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.pocketId,
  }) : super.internal();

  final String pocketId;

  @override
  Override overrideWith(
    FutureOr<List<Program>> Function(PocketProgramsRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: PocketProgramsProvider._internal(
        (ref) => create(ref as PocketProgramsRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        pocketId: pocketId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<Program>> createElement() {
    return _PocketProgramsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is PocketProgramsProvider && other.pocketId == pocketId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, pocketId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin PocketProgramsRef on AutoDisposeFutureProviderRef<List<Program>> {
  /// The parameter `pocketId` of this provider.
  String get pocketId;
}

class _PocketProgramsProviderElement
    extends AutoDisposeFutureProviderElement<List<Program>>
    with PocketProgramsRef {
  _PocketProgramsProviderElement(super.provider);

  @override
  String get pocketId => (origin as PocketProgramsProvider).pocketId;
}

String _$circleProgramsHash() => r'6732245e9072f7b5cd1875908be62c88fae08f33';

/// Programs for one circle.
///
/// Copied from [circlePrograms].
@ProviderFor(circlePrograms)
const circleProgramsProvider = CircleProgramsFamily();

/// Programs for one circle.
///
/// Copied from [circlePrograms].
class CircleProgramsFamily extends Family<AsyncValue<List<Program>>> {
  /// Programs for one circle.
  ///
  /// Copied from [circlePrograms].
  const CircleProgramsFamily();

  /// Programs for one circle.
  ///
  /// Copied from [circlePrograms].
  CircleProgramsProvider call(
    String circleId,
  ) {
    return CircleProgramsProvider(
      circleId,
    );
  }

  @override
  CircleProgramsProvider getProviderOverride(
    covariant CircleProgramsProvider provider,
  ) {
    return call(
      provider.circleId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'circleProgramsProvider';
}

/// Programs for one circle.
///
/// Copied from [circlePrograms].
class CircleProgramsProvider extends AutoDisposeFutureProvider<List<Program>> {
  /// Programs for one circle.
  ///
  /// Copied from [circlePrograms].
  CircleProgramsProvider(
    String circleId,
  ) : this._internal(
          (ref) => circlePrograms(
            ref as CircleProgramsRef,
            circleId,
          ),
          from: circleProgramsProvider,
          name: r'circleProgramsProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$circleProgramsHash,
          dependencies: CircleProgramsFamily._dependencies,
          allTransitiveDependencies:
              CircleProgramsFamily._allTransitiveDependencies,
          circleId: circleId,
        );

  CircleProgramsProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.circleId,
  }) : super.internal();

  final String circleId;

  @override
  Override overrideWith(
    FutureOr<List<Program>> Function(CircleProgramsRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: CircleProgramsProvider._internal(
        (ref) => create(ref as CircleProgramsRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        circleId: circleId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<Program>> createElement() {
    return _CircleProgramsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is CircleProgramsProvider && other.circleId == circleId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, circleId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin CircleProgramsRef on AutoDisposeFutureProviderRef<List<Program>> {
  /// The parameter `circleId` of this provider.
  String get circleId;
}

class _CircleProgramsProviderElement
    extends AutoDisposeFutureProviderElement<List<Program>>
    with CircleProgramsRef {
  _CircleProgramsProviderElement(super.provider);

  @override
  String get circleId => (origin as CircleProgramsProvider).circleId;
}

String _$programsByDayHash() => r'03719d688e9ca420238b46258cbf78981a2ec7d3';

/// Programs grouped by the day they were held, for the activity heatmap.
///
/// [scope] filters to 'circle' or 'pocket' programs; null means everything the
/// caller may see.
///
/// Copied from [programsByDay].
@ProviderFor(programsByDay)
const programsByDayProvider = ProgramsByDayFamily();

/// Programs grouped by the day they were held, for the activity heatmap.
///
/// [scope] filters to 'circle' or 'pocket' programs; null means everything the
/// caller may see.
///
/// Copied from [programsByDay].
class ProgramsByDayFamily
    extends Family<AsyncValue<Map<DateTime, List<Program>>>> {
  /// Programs grouped by the day they were held, for the activity heatmap.
  ///
  /// [scope] filters to 'circle' or 'pocket' programs; null means everything the
  /// caller may see.
  ///
  /// Copied from [programsByDay].
  const ProgramsByDayFamily();

  /// Programs grouped by the day they were held, for the activity heatmap.
  ///
  /// [scope] filters to 'circle' or 'pocket' programs; null means everything the
  /// caller may see.
  ///
  /// Copied from [programsByDay].
  ProgramsByDayProvider call({
    String? scope,
  }) {
    return ProgramsByDayProvider(
      scope: scope,
    );
  }

  @override
  ProgramsByDayProvider getProviderOverride(
    covariant ProgramsByDayProvider provider,
  ) {
    return call(
      scope: provider.scope,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'programsByDayProvider';
}

/// Programs grouped by the day they were held, for the activity heatmap.
///
/// [scope] filters to 'circle' or 'pocket' programs; null means everything the
/// caller may see.
///
/// Copied from [programsByDay].
class ProgramsByDayProvider
    extends AutoDisposeFutureProvider<Map<DateTime, List<Program>>> {
  /// Programs grouped by the day they were held, for the activity heatmap.
  ///
  /// [scope] filters to 'circle' or 'pocket' programs; null means everything the
  /// caller may see.
  ///
  /// Copied from [programsByDay].
  ProgramsByDayProvider({
    String? scope,
  }) : this._internal(
          (ref) => programsByDay(
            ref as ProgramsByDayRef,
            scope: scope,
          ),
          from: programsByDayProvider,
          name: r'programsByDayProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$programsByDayHash,
          dependencies: ProgramsByDayFamily._dependencies,
          allTransitiveDependencies:
              ProgramsByDayFamily._allTransitiveDependencies,
          scope: scope,
        );

  ProgramsByDayProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.scope,
  }) : super.internal();

  final String? scope;

  @override
  Override overrideWith(
    FutureOr<Map<DateTime, List<Program>>> Function(ProgramsByDayRef provider)
        create,
  ) {
    return ProviderOverride(
      origin: this,
      override: ProgramsByDayProvider._internal(
        (ref) => create(ref as ProgramsByDayRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        scope: scope,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<Map<DateTime, List<Program>>>
      createElement() {
    return _ProgramsByDayProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is ProgramsByDayProvider && other.scope == scope;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, scope.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin ProgramsByDayRef
    on AutoDisposeFutureProviderRef<Map<DateTime, List<Program>>> {
  /// The parameter `scope` of this provider.
  String? get scope;
}

class _ProgramsByDayProviderElement
    extends AutoDisposeFutureProviderElement<Map<DateTime, List<Program>>>
    with ProgramsByDayRef {
  _ProgramsByDayProviderElement(super.provider);

  @override
  String? get scope => (origin as ProgramsByDayProvider).scope;
}

String _$programsNotifierHash() => r'd0877e8dedde72affc9657f9e89556fbcd0533bc';

/// Programs, scoped by RLS.
///
/// The `profiles(full_name)` embed is verified against the live schema:
/// `programs.logged_by` is a real foreign key, so PostgREST resolves it.
/// (Unlike `member_engagement`, which is polymorphic and cannot be embedded.)
///
/// Copied from [ProgramsNotifier].
@ProviderFor(ProgramsNotifier)
final programsNotifierProvider =
    AutoDisposeAsyncNotifierProvider<ProgramsNotifier, List<Program>>.internal(
  ProgramsNotifier.new,
  name: r'programsNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$programsNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$ProgramsNotifier = AutoDisposeAsyncNotifier<List<Program>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
