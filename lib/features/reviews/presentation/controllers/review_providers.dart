import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/reviews/data/review_data_providers.dart';
import 'package:tutoring/features/reviews/domain/entities/review_item.dart';

export 'package:tutoring/features/reviews/data/review_data_providers.dart'
    show reviewRepositoryProvider;

typedef ClassReviewKey = ({String userId, String classId});

/// Review items of the signed-in user for one class, newest first.
final classReviewsProvider =
    StreamProvider.family<List<ReviewItem>, ClassReviewKey>((ref, key) {
  return ref
      .watch(reviewRepositoryProvider)
      .watchReviews(userId: key.userId, classId: key.classId);
});
