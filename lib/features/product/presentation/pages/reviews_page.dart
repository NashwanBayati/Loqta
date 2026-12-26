import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/review.dart';
import '../../../../core/providers/firebase_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/review_card.dart';
import '../../../../core/widgets/review_form.dart';

class ReviewsPage extends StatefulWidget {
  final String productId;
  final String productName;

  const ReviewsPage({
    super.key,
    required this.productId,
    required this.productName,
  });

  @override
  State<ReviewsPage> createState() => _ReviewsPageState();
}

class _ReviewsPageState extends State<ReviewsPage> {
  List<Review> _reviews = [];
  bool _isLoading = true;
  Review? _userReview;
  String _tr(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: _tr('التقييمات', 'Reviews'),
        actions: [
          Consumer<FirebaseProvider>(
            builder: (context, firebaseProvider, child) {
              if (!firebaseProvider.isAuthenticated) {
                return const SizedBox.shrink();
              }

              return IconButton(
                onPressed: () => _showReviewForm(),
                icon: const Icon(Icons.add),
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _buildContent(),
    );
  }

  @override
  void initState() {
    super.initState();
    // Use post-frame callback to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadReviews();
    });
  }

  Widget _buildContent() {
    return Column(
      children: [
        // Reviews summary
        _buildReviewsSummary(),

        // User's review (if exists)
        if (_userReview != null) ...[
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _tr('تقييمك', 'Your Review'),
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ReviewCard(
                  review: _userReview!,
                  onEdit: () => _showReviewForm(review: _userReview),
                  onDelete: () => _deleteReview(_userReview!),
                ),
              ],
            ),
          ),
        ],

        // All reviews
        Expanded(
          child: _reviews.isEmpty ? _buildEmptyState() : _buildReviewsList(),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.rate_review_outlined,
              size: 80,
              color: AppColors.textSecondary.withOpacity(0.5),
            ),
            const SizedBox(height: 24),
            Text(
              _tr('لا توجد تقييمات بعد', 'No reviews yet'),
              style: AppTextStyles.headlineSmall.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _tr('كن أول من يشارك تجربته مع هذا المنتج!', 'Be the first to share your experience with this product!'),
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            Consumer<FirebaseProvider>(
              builder: (context, firebaseProvider, child) {
                if (!firebaseProvider.isAuthenticated) {
                  return const SizedBox.shrink();
                }

                return CustomButton(
                  text: _tr('اكتب تقييماً', 'Write a Review'),
                  onPressed: () => _showReviewForm(),
                  width: 200,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRatingStars(double rating) {
    return Row(
      children: List.generate(5, (index) {
        if (index < rating.floor()) {
          return const Icon(
            Icons.star,
            size: 20,
            color: Colors.amber,
          );
        } else if (index < rating) {
          return const Icon(
            Icons.star_half,
            size: 20,
            color: Colors.amber,
          );
        } else {
          return const Icon(
            Icons.star_border,
            size: 20,
            color: Colors.amber,
          );
        }
      }),
    );
  }

  Widget _buildReviewsList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _reviews.length,
      itemBuilder: (context, index) {
        final review = _reviews[index];
        // Don't show user's own review in the list if it exists
        if (_userReview != null && review.id == _userReview!.id) {
          return const SizedBox.shrink();
        }

        return ReviewCard(review: review);
      },
    );
  }

  Widget _buildReviewsSummary() {
    if (_reviews.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              _tr('لا توجد تقييمات بعد', 'No reviews yet'),
              style: AppTextStyles.titleMedium.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _tr('كن أول من يقيّم هذا المنتج!', 'Be the first to review this product!'),
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    final averageRating =
        _reviews.fold<double>(0, (sum, review) => sum + review.rating) /
            _reviews.length;
    final ratingCounts = List.generate(5, (index) {
      return _reviews.where((review) => review.rating == index + 1).length;
    });

    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Average rating
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    averageRating.toStringAsFixed(1),
                    style: AppTextStyles.headlineMedium.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  _buildRatingStars(averageRating),
                  Text(
                    _tr('${_reviews.length} تقييم', '${_reviews.length} review${_reviews.length == 1 ? '' : 's'}'),
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 32),
              // Rating breakdown
              Expanded(
                child: Column(
                  children: List.generate(5, (index) {
                    final rating = 5 - index;
                    final count = ratingCounts[rating - 1];
                    final percentage =
                        _reviews.isEmpty ? 0.0 : count / _reviews.length;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Text(
                            '$rating',
                            style: AppTextStyles.bodySmall,
                            textAlign: TextAlign.center,
                            textWidthBasis: TextWidthBasis.longestLine,
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.star, size: 12, color: Colors.amber),
                          const SizedBox(width: 8),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: percentage,
                              backgroundColor: Colors.grey[300],
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                  Colors.amber),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$count',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _deleteReview(Review review) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr('حذف التقييم', 'Delete Review')),
        content: Text(_tr('هل تريد حذف تقييمك؟ لا يمكن التراجع عن هذا الإجراء.', 'Are you sure you want to delete your review? This action cannot be undone.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_tr('إلغاء', 'Cancel')),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);

              final firebaseProvider =
                  Provider.of<FirebaseProvider>(context, listen: false);

              try {
                await firebaseProvider.deleteReview(
                    review.id, review.productId);

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(_tr('تم حذف التقييم', 'Review deleted successfully!')),
                      backgroundColor: AppColors.success,
                    ),
                  );
                }

                _loadReviews();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(_tr('تعذر حذف التقييم', 'Could not delete the review')),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              }
            },
            child: Text(
              _tr('حذف', 'Delete'),
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  void _loadReviews() async {
    final firebaseProvider =
        Provider.of<FirebaseProvider>(context, listen: false);

    setState(() {
      _isLoading = true;
    });

    try {
      final reviews =
          await firebaseProvider.getProductReviews(widget.productId);

      // Find user's review if authenticated
      Review? userReview;
      if (firebaseProvider.isAuthenticated) {
        userReview = reviews.firstWhere(
          (review) => review.userId == firebaseProvider.user!.uid,
          orElse: () => Review(
            id: '',
            productId: '',
            userId: '',
            userName: '',
            rating: 0,
            title: '',
            comment: '',
            createdAt: DateTime.now(),
          ),
        );

        if (userReview.id.isEmpty) {
          userReview = null;
        }
      }

      setState(() {
        _reviews = reviews;
        _userReview = userReview;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _reviews = [];
        _userReview = null;
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_tr('تعذر تحميل التقييمات', 'Could not load reviews')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _showReviewForm({Review? review}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.8,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Header
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Text(
                    review != null ? _tr('تعديل التقييم', 'Edit Review') : _tr('اكتب تقييماً', 'Write a Review'),
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            // Form
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ReviewForm(
                  review: review,
                  productId: widget.productId,
                  productName: widget.productName,
                  onCancel: () => Navigator.pop(context),
                  onSubmit: (review) => _submitReview(review),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _submitReview(Review review) async {
    final firebaseProvider =
        Provider.of<FirebaseProvider>(context, listen: false);

    try {
      if (review.id.isEmpty) {
        // Add new review
        final newReview = review.copyWith(
          userId: firebaseProvider.user!.uid,
          userName: firebaseProvider.user!.displayName ?? _tr('مستخدم', 'Anonymous'),
          userPhotoUrl: firebaseProvider.user!.photoURL,
        );
        await firebaseProvider.addReview(newReview);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_tr('تم إضافة التقييم', 'Review added successfully!')),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } else {
        // Update existing review
        final updatedReview = review.copyWith(
          userId: firebaseProvider.user!.uid,
          userName: firebaseProvider.user!.displayName ?? _tr('مستخدم', 'Anonymous'),
          userPhotoUrl: firebaseProvider.user!.photoURL,
        );
        await firebaseProvider.updateReview(review.id, updatedReview);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_tr('تم تعديل التقييم', 'Review updated successfully!')),
              backgroundColor: AppColors.success,
            ),
          );
        }
      }

      Navigator.pop(context);
      _loadReviews();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_tr('تعذر حفظ التقييم', 'Could not submit the review')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }
}
