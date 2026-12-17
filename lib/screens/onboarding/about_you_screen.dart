import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';
import '../../services/auth_service.dart';
import '../../services/profile_service.dart';
import '../../services/api_client.dart';
import '../../theme/colors.dart';
import '../../theme/js.dart';
import 'onboarding_ui.dart';
import '../../member/widgets/photo_flow.dart';

class AboutYouScreen extends StatefulWidget {
  const AboutYouScreen({super.key});

  @override
  State<AboutYouScreen> createState() => _AboutYouScreenState();
}

class _AboutYouScreenState extends State<AboutYouScreen> {
  final _formKey = GlobalKey<FormState>();
  final AuthService _authService = AuthService();
  final ProfileService _profileService = ProfileService();
  final ApiClient _apiClient = ApiClient();
  final TextEditingController _aboutMeController = TextEditingController();

  File? _selectedFile;
  String? _uploadedFileId; // Store fileId from upload response
  String? _uploadedImageUrl; // Store image URL for preview
  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _isUploadingImage = false;
  bool _uploadModalOpen = false;
  String? _uploadError;

  @override
  void initState() {
    super.initState();
    _checkScreenName();
  }

  @override
  void dispose() {
    _aboutMeController.dispose();
    super.dispose();
  }

  Future<void> _checkScreenName() async {
    try {
      final userResponse = await _authService.getUser();
      final responseStatus = userResponse['status']?.toString() ?? '';
      final userData = userResponse['data'] as Map<String, dynamic>?;
      final screenName = userData?['screenName']
              ?.toString()
              .toLowerCase()
              .replaceAll(RegExp(r'\s+'), '') ??
          '';

      if (responseStatus == 'success' &&
          screenName.isNotEmpty &&
          screenName != 'aboutyou') {
        _navigateToScreen(screenName);
      }
    } catch (e) {
      // Handle error silently
    }
  }

  void _navigateToScreen(String screenName) {
    final routeMap = {
      'personaldetails': '/personal-details',
      'careerdetails': '/career-details',
      'socialdetails': '/social-details',
      'srcmdetails': '/srcm-details',
      'familydetails': '/family-details',
      'partnerpreferences': '/partner-preference',
      'underverification': '/verification-pending',
      'dashboard': '/',
    };
    final route = routeMap[screenName];
    if (route != null && mounted) {
      context.go(route);
    }
  }

  Future<void> _pickImage({required ImageSource source}) async {
    try {
      final file = await pickProfilePhoto(context, source: source);

      if (file != null) {
        final fileSize = await file.length();

        // Check file size (5MB limit)
        if (fileSize > 5 * 1024 * 1024) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('File size should be less than 5MB'),
                backgroundColor: AppColors.error,
              ),
            );
          }
          return;
        }

        setState(() {
          _selectedFile = file;
          _uploadError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to pick image: ${e.toString()}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _uploadImage() async {
    if (_selectedFile == null) {
      setState(() => _uploadError = 'Please choose a file to upload.');
      return;
    }

    setState(() {
      _isUploadingImage = true;
      _uploadError = null;
    });

    try {
      // Call POST /profile/uploadProfilePic with multipart/form-data (profilePhoto, primary: true)
      final response =
          await _profileService.uploadProfileImage(_selectedFile!.path);

      // Response format: {"fileName":"1765187534896-blob","id":1765187535026}
      final fileId = response['id']?.toString() ??
          response['data']?['id']?.toString() ??
          response['fileName']?.toString();

      if (fileId != null) {
        // Get userId for constructing image URL
        try {
          final userResponse = await _authService.getUser();
          final userData = userResponse['data'] as Map<String, dynamic>?;
          final userId =
              userData?['_id']?.toString() ?? userData?['id']?.toString();

          if (userId != null) {
            setState(() {
              _uploadedFileId = fileId;
              _uploadedImageUrl =
                  _selectedFile!.path; // Use local file for preview
              _uploadModalOpen = false;
              _selectedFile = null;
              _uploadError = null;
            });

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Image uploaded successfully!'),
                  backgroundColor: Colors.green,
                ),
              );
            }
          } else {
            throw Exception('User ID not found');
          }
        } catch (e) {
          throw Exception('Failed to get user ID: ${e.toString()}');
        }
      } else {
        throw Exception('Upload response missing file ID');
      }
    } catch (e) {
      String errorMsg = e.toString().replaceAll(RegExp(r'^Exception:\s*'), '');
      setState(() => _uploadError =
          errorMsg.isNotEmpty ? errorMsg : 'Failed to upload image');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_uploadError ?? 'Failed to upload image'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    // Validate that image is required
    if (_uploadedFileId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Profile picture is required. Please upload an image before submitting.'),
            backgroundColor: AppColors.error,
          ),
        );
        setState(() => _uploadModalOpen = true);
      }
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Prepare payload (match webapp - PATCH /personalDetails)
      final payload = <String, dynamic>{
        if (_aboutMeController.text.trim().isNotEmpty)
          'description': _aboutMeController.text.trim(),
      };

      // Call PATCH /personalDetails (like webapp)
      final response = await _apiClient.patch<Map<String, dynamic>>(
        '/personalDetails',
        body: payload,
      );

      // Check response
      final status = response['status']?.toString() ?? '';
      final code = response['code']?.toString() ?? '';

      if (status == 'success' || code == 'CH200') {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message']?.toString() ??
                  'About you updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }

        // Update last active screen (like webapp)
        await _authService.updateLastActiveScreen('underVerification');

        // Navigate to verification pending (like webapp)
        if (mounted) {
          context.go('/verification-pending');
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message']?.toString() ??
                  'Failed to update about you'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        String errorMsg =
            e.toString().replaceAll(RegExp(r'^Exception:\s*'), '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                errorMsg.isNotEmpty ? errorMsg : 'Failed to update about you'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _openUploadModal() {
    setState(() {
      _uploadModalOpen = true;
      _selectedFile = null;
      _uploadError = null;
    });
  }

  Widget _buildPhotoBox() {
    return GestureDetector(
      onTap: _openUploadModal,
      child: Container(
        height: 192,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Js.greyBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: _uploadedImageUrl != null
            ? Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.file(
                      File(_uploadedImageUrl!),
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.edit, color: Colors.white, size: 16),
                    ),
                  ),
                ],
              )
            : const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_a_photo_outlined, size: 44, color: Js.muted),
                  SizedBox(height: 10),
                  Text('Add a photo to get more responses', style: Js.small),
                ],
              ),
      ),
    );
  }

  Widget _buildUploadModal() {
    return Positioned.fill(
      child: Material(
        color: Colors.black54,
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Image Upload', style: Js.h2, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                // Preview area
                Container(
                  height: 192,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Js.greyBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: _selectedFile != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.file(_selectedFile!, fit: BoxFit.cover),
                        )
                      : const Center(
                          child: Icon(Icons.person_outline, size: 56, color: Js.muted),
                        ),
                ),
                const SizedBox(height: 16),
                // Image source selection buttons
                Row(
                  children: [
                    Expanded(
                      child: JsButton(
                        'Gallery',
                        outlined: true,
                        onPressed: () => _pickImage(source: ImageSource.gallery),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: JsButton(
                        'Camera',
                        outlined: true,
                        onPressed: () => _pickImage(source: ImageSource.camera),
                      ),
                    ),
                  ],
                ),
                if (_selectedFile != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _selectedFile!.path.split('/').last,
                    style: Js.small,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 16),
                // Upload button
                JsButton(
                  'Upload Image',
                  busy: _isUploadingImage,
                  onPressed: _isUploadingImage || _selectedFile == null ? null : _uploadImage,
                ),
                const SizedBox(height: 8),
                // Cancel button
                TextButton(
                  onPressed: () {
                    setState(() {
                      _uploadModalOpen = false;
                      _selectedFile = null;
                      _uploadError = null;
                    });
                  },
                  style: TextButton.styleFrom(foregroundColor: Js.muted),
                  child: const Text('Cancel'),
                ),
                if (_uploadError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _uploadError!,
                    style: const TextStyle(color: AppColors.error, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        OnboardingFrame(
          step: 7,
          formKey: _formKey,
          loading: _isLoading,
          title: 'About you',
          subtitle: 'Complete your profile by adding a photo and a short bio.',
          onBack: () => context.go('/partner-preference'),
          nextLabel: 'Create my profile',
          busy: _isSubmitting,
          onNext: _handleSubmit,
          children: [
            OSection(title: 'Profile photo', children: [
              const OLabel('Profile picture', required: true),
              _buildPhotoBox(),
              const SizedBox(height: 12),
              JsButton(
                _uploadedImageUrl != null ? 'Change image' : 'Add photo',
                outlined: true,
                onPressed: _openUploadModal,
              ),
            ]),
            oGap,
            OSection(title: 'About me', children: [
              const OLabel('Tell us about yourself'),
              TextFormField(
                controller: _aboutMeController,
                maxLines: 4,
                maxLength: 125,
                decoration: InputDecoration(
                  hintText: 'Tell us about yourself',
                  counterText: '${_aboutMeController.text.length}/125',
                ),
                style: const TextStyle(color: Js.ink, fontSize: 16),
                onChanged: (value) {
                  setState(() {}); // Update counter
                },
              ),
            ]),
          ],
        ),
        // Upload Modal
        if (!_isLoading && _uploadModalOpen) _buildUploadModal(),
      ],
    );
  }
}
