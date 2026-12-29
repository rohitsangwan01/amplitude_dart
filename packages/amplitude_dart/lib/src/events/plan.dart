/// Tracking plan information attached to events (Ampli).
class Plan {
  const Plan({this.branch, this.source, this.version, this.versionId});

  final String? branch;
  final String? source;
  final String? version;
  final String? versionId;

  Map<String, Object?> toJson() => {
        if (branch?.isNotEmpty ?? false) 'branch': branch,
        if (source?.isNotEmpty ?? false) 'source': source,
        if (version?.isNotEmpty ?? false) 'version': version,
        if (versionId?.isNotEmpty ?? false) 'versionId': versionId,
      };

  factory Plan.fromJson(Map<String, Object?> json) => Plan(
        branch: json['branch'] as String?,
        source: json['source'] as String?,
        version: json['version'] as String?,
        versionId: json['versionId'] as String?,
      );

  Plan clone() => Plan(branch: branch, source: source, version: version, versionId: versionId);
}

/// Ingestion metadata attached to events.
class IngestionMetadata {
  const IngestionMetadata({this.sourceName, this.sourceVersion});

  final String? sourceName;
  final String? sourceVersion;

  Map<String, Object?> toJson() => {
        if (sourceName?.isNotEmpty ?? false) 'source_name': sourceName,
        if (sourceVersion?.isNotEmpty ?? false) 'source_version': sourceVersion,
      };

  factory IngestionMetadata.fromJson(Map<String, Object?> json) => IngestionMetadata(
        sourceName: json['source_name'] as String?,
        sourceVersion: json['source_version'] as String?,
      );

  IngestionMetadata clone() => IngestionMetadata(sourceName: sourceName, sourceVersion: sourceVersion);
}
