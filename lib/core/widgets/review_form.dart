import 'package:flutter/material.dart';

import '../models/review.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'custom_button.dart';
import 'custom_text_field.dart';

class ReviewForm extends StatefulWidget {
  final Review? review;
  final String productId;
  final String productName;
  final VoidCallback? onCancel;
  final Function(Review) onSubmit;

  const ReviewForm({
    Key? key,
    this.review,
    required this.productId,
    required this.productName,
    this.onCancel,
    required this.onSubmit,
  }) : super(key: key);

  @override
  State<ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<ReviewForm> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _commentController = TextEditingController();
  
  int _rating = 0;
  bool _isLoading = false;
  String _tr(String ar, String en) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Product info
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.shopping_bag,
                  color: AppColors.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _tr('تقييم: ${widget.productName}', 'Reviewing: ${widget.productName}'),
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          
          // Rating
          Text(
            _tr('التقييم *', 'Rating *'),
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          _buildRatingSelector(),
          const SizedBox(height: 24),
          
          // Title
          CustomTextField(
            controller: _titleController,
            label: _tr('عنوان التقييم *', 'Review title *'),
            hint: _tr('اكتب عنواناً لتقييمك', 'Give your review a title'),
            maxLines: 1,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return _tr('أدخل عنوان التقييم', 'Please enter a title for your review');
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          
          // Comment
          CustomTextField(
            controller: _commentController,
            label: _tr('تقييمك *', 'Your Review *'),
            hint: _tr('شارك تجربتك مع هذا المنتج…', 'Share your experience with this product…'),
            maxLines: 5,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return _tr('اكتب تقييمك', 'Please write your review');
              }
              if (value.trim().length < 10) {
                return _tr('يجب ألا يقل التقييم عن 10 أحرف', 'Review must be at least 10 characters long');
              }
              return null;
            },
          ),
          const SizedBox(height: 24),
          
          // Action buttons
          Row(
            children: [
              if (widget.onCancel != null) ...[
                Expanded(
                  child: CustomButton(
                    text: _tr('إلغاء', 'Cancel'),
                    onPressed: _isLoading ? null : widget.onCancel,
                    type: ButtonType.outline,
                  ),
                ),
                const SizedBox(width: 16),
              ],
              Expanded(
                child: CustomButton(
                  text: widget.review != null ? _tr('تعديل التقييم', 'Update Review') : _tr('إرسال التقييم', 'Submit Review'),
                  onPressed: _isLoading ? null : _submitReview,
                  isLoading: _isLoading,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.review != null) {
      _titleController.text = widget.review!.title;
      _commentController.text = widget.review!.comment;
      _rating = widget.review!.rating;
    }
  }

  Widget _buildRatingSelector() {
    return Row(
      children: List.generate(5, (index) {
        return GestureDetector(
          onTap: () {
            setState(() {
              _rating = index + 1;
            });
          },
          child: Container(
            padding: const EdgeInsets.all(4),
            child: Icon(
              index < _rating ? Icons.star : Icons.star_border,
              size: 32,
              color: index < _rating ? Colors.amber : Colors.grey[400],
            ),
          ),
        );
      }),
    );
  }

  void _submitReview() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_tr('اختر عدد النجوم', 'Please select a rating')),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final review = Review(
      id: widget.review?.id ?? '',
      productId: widget.productId,
      userId: '', // Will be set by the provider
      userName: '', // Will be set by the provider
      rating: _rating,
      title: _titleController.text.trim(),
      comment: _commentController.text.trim(),
      createdAt: widget.review?.createdAt ?? DateTime.now(),
      updatedAt: widget.review != null ? DateTime.now() : null,
      isVerified: widget.review?.isVerified ?? false,
    );

    widget.onSubmit(review);
  }
}
