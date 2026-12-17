/// These records describe review evidence; they cannot authenticate a reviewer
/// or establish that the referenced evidence is educationally sufficient.
enum CurriculumReviewStatus { draft, approved }

final class CurriculumProvenance {
  const CurriculumProvenance({
    required this.sourceId,
    required this.sourceReference,
    required this.sourceRevision,
  });

  final String sourceId;
  final String sourceReference;
  final String sourceRevision;
}

final class CurriculumReviewEvidence {
  const CurriculumReviewEvidence({
    required this.evidenceId,
    required this.reviewerId,
    required this.evidenceReference,
    required this.contentVersion,
    required this.reviewedAt,
  });

  final String evidenceId;
  final String reviewerId;
  final String evidenceReference;
  final String contentVersion;
  final DateTime reviewedAt;
}

final class CurriculumReviewMetadata {
  CurriculumReviewMetadata({
    required this.status,
    required Iterable<CurriculumProvenance> provenance,
    Iterable<CurriculumReviewEvidence> reviewEvidence = const [],
  })  : provenance = List.unmodifiable(provenance),
        reviewEvidence = List.unmodifiable(reviewEvidence);

  final CurriculumReviewStatus status;
  final List<CurriculumProvenance> provenance;
  final List<CurriculumReviewEvidence> reviewEvidence;
}
