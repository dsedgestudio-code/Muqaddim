// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audit_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$auditLogHash() => r'4b11314ec41b4c8dc5c63e852c0aa8dd70129c2a';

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

abstract class _$AuditLog
    extends BuildlessAutoDisposeAsyncNotifier<Paged<AuditEntry>> {
  late final String filter;

  FutureOr<Paged<AuditEntry>> build({
    String filter = 'all',
  });
}

/// The audit log, newest first, one page at a time.
///
/// A notifier rather than a plain future so the screen can reach the end of the
/// list and pull the next page — `audit_log` is a ledger that grows with time
/// and never shrinks, so it must be bounded (see `core/paged.dart`).
///
/// Copied from [AuditLog].
@ProviderFor(AuditLog)
const auditLogProvider = AuditLogFamily();

/// The audit log, newest first, one page at a time.
///
/// A notifier rather than a plain future so the screen can reach the end of the
/// list and pull the next page — `audit_log` is a ledger that grows with time
/// and never shrinks, so it must be bounded (see `core/paged.dart`).
///
/// Copied from [AuditLog].
class AuditLogFamily extends Family<AsyncValue<Paged<AuditEntry>>> {
  /// The audit log, newest first, one page at a time.
  ///
  /// A notifier rather than a plain future so the screen can reach the end of the
  /// list and pull the next page — `audit_log` is a ledger that grows with time
  /// and never shrinks, so it must be bounded (see `core/paged.dart`).
  ///
  /// Copied from [AuditLog].
  const AuditLogFamily();

  /// The audit log, newest first, one page at a time.
  ///
  /// A notifier rather than a plain future so the screen can reach the end of the
  /// list and pull the next page — `audit_log` is a ledger that grows with time
  /// and never shrinks, so it must be bounded (see `core/paged.dart`).
  ///
  /// Copied from [AuditLog].
  AuditLogProvider call({
    String filter = 'all',
  }) {
    return AuditLogProvider(
      filter: filter,
    );
  }

  @override
  AuditLogProvider getProviderOverride(
    covariant AuditLogProvider provider,
  ) {
    return call(
      filter: provider.filter,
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
  String? get name => r'auditLogProvider';
}

/// The audit log, newest first, one page at a time.
///
/// A notifier rather than a plain future so the screen can reach the end of the
/// list and pull the next page — `audit_log` is a ledger that grows with time
/// and never shrinks, so it must be bounded (see `core/paged.dart`).
///
/// Copied from [AuditLog].
class AuditLogProvider
    extends AutoDisposeAsyncNotifierProviderImpl<AuditLog, Paged<AuditEntry>> {
  /// The audit log, newest first, one page at a time.
  ///
  /// A notifier rather than a plain future so the screen can reach the end of the
  /// list and pull the next page — `audit_log` is a ledger that grows with time
  /// and never shrinks, so it must be bounded (see `core/paged.dart`).
  ///
  /// Copied from [AuditLog].
  AuditLogProvider({
    String filter = 'all',
  }) : this._internal(
          () => AuditLog()..filter = filter,
          from: auditLogProvider,
          name: r'auditLogProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$auditLogHash,
          dependencies: AuditLogFamily._dependencies,
          allTransitiveDependencies: AuditLogFamily._allTransitiveDependencies,
          filter: filter,
        );

  AuditLogProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.filter,
  }) : super.internal();

  final String filter;

  @override
  FutureOr<Paged<AuditEntry>> runNotifierBuild(
    covariant AuditLog notifier,
  ) {
    return notifier.build(
      filter: filter,
    );
  }

  @override
  Override overrideWith(AuditLog Function() create) {
    return ProviderOverride(
      origin: this,
      override: AuditLogProvider._internal(
        () => create()..filter = filter,
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        filter: filter,
      ),
    );
  }

  @override
  AutoDisposeAsyncNotifierProviderElement<AuditLog, Paged<AuditEntry>>
      createElement() {
    return _AuditLogProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is AuditLogProvider && other.filter == filter;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, filter.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin AuditLogRef on AutoDisposeAsyncNotifierProviderRef<Paged<AuditEntry>> {
  /// The parameter `filter` of this provider.
  String get filter;
}

class _AuditLogProviderElement
    extends AutoDisposeAsyncNotifierProviderElement<AuditLog, Paged<AuditEntry>>
    with AuditLogRef {
  _AuditLogProviderElement(super.provider);

  @override
  String get filter => (origin as AuditLogProvider).filter;
}
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
