// SPDX-License-Identifier: AGPL-3.0-or-later

/// The kinds of things the family keeps and uses in its stories (ADR-0020). Each kind is owned by
/// one module, which keeps its entity, data and rules; this list only names them.
enum ResourceKind {
  /// A scanned or imported drawing (`drawings`).
  drawing,

  /// A figure cut out of a drawing (`drawings`).
  figure,

  /// A background plate: a drawing with figures painted out (`drawings`).
  plate,

  /// A stage set (`stories`).
  stageSet,

  /// One screen of a stage set (`stories`).
  screen,

  /// A story (`stories`).
  story,

  /// A recorded line or sound (`audio`, later).
  recording,
}

/// A reference to one resource across modules: its [kind] and its owner's [id] as a string (the
/// owner maps it to its own id type, e.g. `FigureId` with the same string). A value type.
final class ResourceRef {
  const ResourceRef(this.kind, this.id);

  final ResourceKind kind;
  final String id;

  @override
  bool operator ==(Object other) =>
      other is ResourceRef && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);

  @override
  String toString() => 'ResourceRef(${kind.name}, $id)';
}

/// Where a resource came from (ADR-0020, ADR-0022): made on this device ([madeHere]), imported
/// from a shared file ([imported]), or one of the app's samples ([demo]). Stories record it first
/// (storage format v2); drawings and recordings follow with their import.
enum ResourceOrigin { madeHere, imported, demo }
