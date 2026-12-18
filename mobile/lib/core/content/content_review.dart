import 'content_json.dart';
import '../curriculum/curriculum_metadata.dart';

enum ContentReviewState { draft, approved, rejected }

/// An evidence record, not reviewer authentication or proof of educational quality.
final class ContentReview {
  const ContentReview.draft()
      : state = ContentReviewState.draft,
        reviewer = null,
        reference = null,
        reviewedAt = null,
        contentHash = null,
        reason = null;
  ContentReview._(this.state, this.reviewer, this.reference, this.reviewedAt,
      this.contentHash, this.reason);
  final ContentReviewState state;
  final String? reviewer, reference, contentHash, reason;
  final DateTime? reviewedAt;
  bool get approved => state == ContentReviewState.approved;
  factory ContentReview.fromJson(Object? value,
      {required String expectedHash}) {
    final map = contentObject(value);
    final state = ContentReviewState.values
        .where((v) => v.name == map['status'])
        .firstOrNull;
    if (state == null) {
      throw const FormatException('Unknown content review state');
    }
    if (state == ContentReviewState.draft) {
      contentObject(map, {'status'});
      return const ContentReview.draft();
    }
    contentObject(map, {
      'status',
      'reviewer',
      'reference',
      'reviewedAt',
      'contentHash',
      if (state == ContentReviewState.rejected) 'reason'
    });
    final reviewer = contentText(map['reviewer'], maximum: 160);
    final reference = contentText(map['reference'], maximum: 1000);
    final hash = contentText(map['contentHash'], maximum: 64);
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash) || hash != expectedHash) {
      throw const FormatException('Stale content review hash');
    }
    return ContentReview._(
        state,
        reviewer,
        reference,
        contentUtc(map['reviewedAt']),
        hash,
        state == ContentReviewState.rejected
            ? contentText(map['reason'], maximum: 2000)
            : null);
  }
  Map<String, Object?> toJson() => {
        'status': state.name,
        if (state != ContentReviewState.draft) ...{
          'reviewer': reviewer,
          'reference': reference,
          'reviewedAt': reviewedAt!.toIso8601String(),
          'contentHash': contentHash,
          if (reason != null) 'reason': reason,
        },
      };
  CurriculumReviewMetadata toCurriculumMetadata(List<ContentSource> sources,
          {required String version, required String evidenceId}) =>
      CurriculumReviewMetadata(
        status: approved
            ? CurriculumReviewStatus.approved
            : CurriculumReviewStatus.draft,
        provenance: sources.map((s) => CurriculumProvenance(
            sourceId: s.id,
            sourceReference: s.reference,
            sourceRevision: s.revision)),
        reviewEvidence: approved
            ? [
                CurriculumReviewEvidence(
                    evidenceId: evidenceId,
                    reviewerId: reviewer!,
                    evidenceReference: reference!,
                    contentVersion: version,
                    reviewedAt: reviewedAt!)
              ]
            : const [],
      );
}

final class ContentSource {
  ContentSource._(this.id, this.reference, this.revision);
  final String id, reference, revision;
  factory ContentSource.fromJson(Object? value) {
    final map = contentObject(value, {'id', 'reference', 'revision'});
    return ContentSource._(
        contentIdentifier(map['id']),
        contentText(map['reference'], maximum: 1000),
        contentText(map['revision'], maximum: 160));
  }
  Map<String, Object?> toJson() =>
      {'id': id, 'reference': reference, 'revision': revision};
  static List<ContentSource> list(Object? value) {
    final result = contentList(value, minimum: 1, maximum: 16)
        .map(ContentSource.fromJson)
        .toList();
    if (result.map((s) => s.id).toSet().length != result.length) {
      throw const FormatException('Duplicate provenance source');
    }
    return List.unmodifiable(result);
  }
}
