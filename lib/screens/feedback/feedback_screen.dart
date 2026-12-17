import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../theme/colors.dart';
import '../../services/api_client.dart';
import '../../member/widgets/js_form.dart';
import '../../theme/js.dart';

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _feedbackController = TextEditingController();
  int _rating = 0;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  Future<void> _submitFeedback() async {
    if (_rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a rating'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final apiClient = ApiClient();
      final response = await apiClient.post<Map<String, dynamic>>(
        '/dashboard/submitReview',
        body: {
          'rating': _rating,
          'comment': _feedbackController.text.trim().isNotEmpty
              ? _feedbackController.text.trim()
              : '',
        },
      );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              response['message'] ?? 'Thank you for your feedback!',
            ),
          backgroundColor: AppColors.success,
        ),
      );
        _feedbackController.clear();
        setState(() => _rating = 0);
        // Redirect to dashboard after a brief delay
        await Future.delayed(const Duration(milliseconds: 1500));
        if (mounted) {
      if (Navigator.canPop(context)) {
        context.pop();
      } else {
        context.go('/');
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('API ', '')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return JsEditFrame(
      title: 'Feedback',
      saveLabel: 'SUBMIT',
      onSave: _submitFeedback,
      saving: _isSubmitting,
      onBack: () {
        if (Navigator.canPop(context)) {
          context.pop();
        } else {
          context.go('/');
        }
      },
      children: [
        const Text('How was your experience?', style: Js.h2),
        const SizedBox(height: 6),
        const Text('We would love to hear your feedback to improve our service.', style: Js.body),
        const SizedBox(height: 28),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(5, (index) {
            final on = index < _rating;
            return InkResponse(
              onTap: () => setState(() => _rating = index + 1),
              radius: 26,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Icon(
                  on ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 44,
                  color: on ? Js.red : Js.chipLine,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            _getRatingText(),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _rating == 0 ? Js.muted : Js.red,
            ),
          ),
        ),
        const SizedBox(height: 30),
        JsTextField(
          controller: _feedbackController,
          label: 'Your Feedback',
          hint: 'Tell us what you liked or what we can improve...',
          maxLines: 5,
        ),
      ],
    );
  }

  String _getRatingText() {
    switch (_rating) {
      case 1:
        return 'Poor';
      case 2:
        return 'Fair';
      case 3:
        return 'Good';
      case 4:
        return 'Very Good';
      case 5:
        return 'Excellent';
      default:
        return 'Tap to rate';
    }
  }
}
