import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../journey/journey_controller.dart';
import '../storage/profile_providers.dart';
import 'evidence_game_driver.dart';
import 'evidence_write_lock.dart';
import 'learning_evidence_repository.dart';

export 'evidence_write_lock.dart';

/// Uses the same durable connection as profiles and matching aggregates.
/// Unsupported test/adaptor capabilities fail visibly; there is no memory store.
final learningEvidenceRepositoryProvider =
    FutureProvider<LearningEvidenceRepository>((ref) async {
  final repository = await ref.watch(profileRepositoryProvider.future);
  if (repository is! LearningEvidenceRepository) {
    throw StateError(
        'This repository does not support durable learning evidence');
  }
  return repository as LearningEvidenceRepository;
});

final learningStorageBusyProvider = Provider<bool>((ref) =>
    ref.watch(journeyProvider.select((state) => state.busy)) ||
    ref.watch(evidenceMutationCountProvider) != 0);

/// Guard synchronously before closing the shared connection. The caller then
/// reads its provider's future to open the replacement connection.
final learningStorageReopenerProvider = Provider<bool Function()>((ref) => () {
      if (ref.read(learningStorageBusyProvider)) return false;
      ref.invalidate(profileRepositoryProvider);
      return true;
    });

final _storageAvailabilityProvider = Provider<ValueNotifier<bool>>((ref) {
  final availability = ValueNotifier(ref.read(learningStorageBusyProvider));
  ref.listen<bool>(learningStorageBusyProvider, (_, busy) {
    availability.value = busy;
  });
  ref.onDispose(availability.dispose);
  return availability;
});

final evidenceGameDriverFactoryProvider =
    Provider<EvidenceGameDriver Function()>((ref) => () {
          final mutations = ref.read(evidenceMutationCountProvider.notifier);
          final summary = ref.read(matchingSummaryRevisionProvider.notifier);
          final clock = ref.read(journeyClockProvider);
          return EvidenceGameDriver(
            load: () => ref.read(learningEvidenceRepositoryProvider.future),
            canMutate: () => !ref.read(learningStorageBusyProvider),
            reopen: ref.read(learningStorageReopenerProvider),
            clock: () => clock().toUtc(),
            beginWrite: () {
              if (mutations.mounted) mutations.state++;
              return () {
                if (mutations.mounted) mutations.state--;
              };
            },
            onPracticeCommit: () {},
            onEvidenceCommit: () {
              if (summary.mounted) summary.state++;
            },
            availability: ref.read(_storageAvailabilityProvider),
            binding: WidgetsBinding.instance,
          );
        });
