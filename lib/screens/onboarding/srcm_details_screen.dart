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

class SRCMDetailsScreen extends StatefulWidget {
  const SRCMDetailsScreen({super.key});

  @override
  State<SRCMDetailsScreen> createState() => _SRCMDetailsScreenState();
}

class _SRCMDetailsScreenState extends State<SRCMDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final AuthService _authService = AuthService();
  final ProfileService _profileService = ProfileService();
  final ApiClient _apiClient = ApiClient();

  final _srcmIdController = TextEditingController();
  final _satsangCenterController = TextEditingController();
  final _preceptorNameController = TextEditingController();
  final _preceptorMobileController = TextEditingController();
  final _preceptorEmailController = TextEditingController();

  File? _selectedFile;
  String? _uploadedFileName; // Store fileName from upload response
  String? _uploadedImageUrl; // Store image URL for preview
  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _isUploadingImage = false;
  bool _uploadModalOpen = false;
  bool _confirmDialogOpen = false;
  String? _uploadError;

  @override
  void initState() {
    super.initState();
    _checkScreenName();
  }

  @override
  void dispose() {
    _srcmIdController.dispose();
    _satsangCenterController.dispose();
    _preceptorNameController.dispose();
    _preceptorMobileController.dispose();
    _preceptorEmailController.dispose();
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
          screenName != 'srcmdetails') {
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
      'familydetails': '/family-details',
      'partnerpreferences': '/partner-preference',
      'aboutyou': '/about-you',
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
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );

      if (image != null) {
        final file = File(image.path);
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
      // Call POST /srcmDetails/uploadSrcmId with multipart/form-data
      final response =
          await _profileService.uploadSrcmIdImage(_selectedFile!.path);

      // Response format: {"fileName":"1765258323184-school.jpg"}
      final fileName = response['fileName']?.toString() ??
          response['data']?['fileName']?.toString();

      if (fileName != null) {
        // Construct image URL for preview
        // The API returns fileName, we can construct URL: /srcmDetails/file/{fileName}
        // For now, store fileName and show success
        setState(() {
          _uploadedFileName = fileName;
          _uploadedImageUrl = _selectedFile!.path; // Use local file for preview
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
        throw Exception('Upload response missing fileName');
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

  Future<void> _submitDetails() async {
    setState(() => _isSubmitting = true);

    try {
      // Prepare payload (match webapp exactly)
      final payload = <String, dynamic>{};

      if (_srcmIdController.text.trim().isNotEmpty) {
        payload['srcmIdNumber'] = _srcmIdController.text.trim();
      }
      if (_preceptorNameController.text.trim().isNotEmpty) {
        payload['preceptorsName'] = _preceptorNameController.text.trim();
      }
      if (_preceptorMobileController.text.trim().isNotEmpty) {
        // Convert to number if it's a valid number string
        final mobileNum = _preceptorMobileController.text
            .trim()
            .replaceAll(RegExp(r'\D'), '');
        payload['preceptorsContactNumber'] = mobileNum.isNotEmpty
            ? int.tryParse(mobileNum) ?? mobileNum
            : _preceptorMobileController.text.trim();
      }
      if (_preceptorEmailController.text.trim().isNotEmpty) {
        payload['preceptorsEmail'] = _preceptorEmailController.text.trim();
      }
      if (_satsangCenterController.text.trim().isNotEmpty) {
        payload['satsangCenter'] = _satsangCenterController.text.trim();
      }
      // Extract fileName from upload response
      if (_uploadedFileName != null) {
        payload['srcmIdFilename'] = _uploadedFileName;
      }

      // Call PATCH /srcmDetails/updateSrcmDetails (like webapp)
      final response = await _apiClient.patch<Map<String, dynamic>>(
        '/srcmDetails/updateSrcmDetails',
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
                  'SRCM details updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }

        // Update last active screen (like webapp)
        await _authService.updateLastActiveScreen('familydetails');

        // Get user data and navigate (like webapp)
        try {
          final userResponse = await _authService.getUser();
          final responseStatus = userResponse['status']?.toString() ?? '';
          final userData = userResponse['data'] as Map<String, dynamic>?;
          final screenName = userData?['screenName']
                  ?.toString()
                  .toLowerCase()
                  .replaceAll(RegExp(r'\s+'), '') ??
              '';

          if (responseStatus == 'success' && screenName.isNotEmpty && mounted) {
            final routeMap = {
              'personaldetails': '/personal-details',
              'careerdetails': '/career-details',
              'socialdetails': '/social-details',
              'srcmdetails': '/srcm-details',
              'familydetails': '/family-details',
              'partnerpreferences': '/partner-preference',
              'aboutyou': '/about-you',
              'underverification': '/verification-pending',
              'dashboard': '/',
            };

            final route = routeMap[screenName] ?? '/family-details';
            context.go(route);
          } else if (mounted) {
            // Default to family details
            context.go('/family-details');
          }
        } catch (e) {
          // If getUser fails, navigate to family details
          if (mounted) {
            context.go('/family-details');
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message']?.toString() ??
                  'Failed to update SRCM details'),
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
            content: Text(errorMsg.isNotEmpty
                ? errorMsg
                : 'Failed to update SRCM details'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleFormSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    // Validate that image is required
    if (_uploadedFileName == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Please upload SRCM ID Proof image before submitting.'),
            backgroundColor: AppColors.error,
          ),
        );
        setState(() => _uploadModalOpen = true);
      }
      return;
    }

    // Show confirmation dialog
    setState(() => _confirmDialogOpen = true);
  }

  void _openUploadModal() {
    setState(() {
      _uploadModalOpen = true;
      _selectedFile = null;
      _uploadError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        OnboardingFrame(
          step: 4,
          formKey: _formKey,
          loading: _isLoading,
          title: 'Fill in your SRCM / Heartfulness details',
          subtitle: 'Provide additional information about your SRCM journey.',
          onBack: () => context.go('/social-details'),
          busy: _isSubmitting,
          onNext: _handleFormSubmit,
          children: [
            OSection(title: 'ID proof', children: [
              const OLabel('SRCM ID Proof', required: true),
              GestureDetector(
                onTap: _openUploadModal,
                child: Container(
                  height: 160,
                  decoration: BoxDecoration(
                    color: Js.greyBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFD7DBE2), width: 1.2),
                  ),
                  child: _uploadedImageUrl != null
                      ? Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(13),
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
                            Icon(Icons.add_a_photo_outlined, size: 40, color: Js.red),
                            SizedBox(height: 8),
                            Text('Upload', style: TextStyle(fontSize: 15, color: Js.muted)),
                          ],
                        ),
                ),
              ),
              if (_uploadedImageUrl != null) ...[
                const SizedBox(height: 12),
                JsButton('Change image', outlined: true, onPressed: _openUploadModal),
              ],
            ]),
            oGap,
            OSection(title: 'SRCM details', children: [
              const OLabel('SRCM / Heartfulness ID Number', required: true),
              TextFormField(
                controller: _srcmIdController,
                decoration: const InputDecoration(
                  hintText: 'Enter your SRCM or Heartfulness ID number',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter SRCM ID number';
                  }
                  return null;
                },
              ),
              oGap,
              const OLabel('Satsang center name / city', required: true),
              TextFormField(
                controller: _satsangCenterController,
                decoration: const InputDecoration(
                  hintText: 'Enter Satsang center name or city',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter Satsang center name';
                  }
                  return null;
                },
              ),
            ]),
            oGap,
            OSection(title: 'Preceptor', children: [
              const OLabel('Preceptor\'s Name (frequently visited)', required: true),
              TextFormField(
                controller: _preceptorNameController,
                decoration: const InputDecoration(
                  hintText: 'Enter preceptor\'s name',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter preceptor\'s name';
                  }
                  return null;
                },
              ),
              oGap,
              const OLabel('Preceptor\'s Mobile Number', required: true),
              TextFormField(
                controller: _preceptorMobileController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  hintText: 'Enter preceptor\'s mobile number',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter preceptor\'s mobile number';
                  }
                  return null;
                },
              ),
              oGap,
              const OLabel('Preceptor\'s Email'),
              TextFormField(
                controller: _preceptorEmailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  hintText: 'Enter preceptor\'s email',
                ),
              ),
            ]),
          ],
        ),
        // Upload Modal
        if (!_isLoading && _uploadModalOpen) _buildUploadModal(),
        // Confirmation Dialog
        if (!_isLoading && _confirmDialogOpen) _buildConfirmDialog(),
      ],
    );
  }

  Widget _dialogCard({required List<Widget> children}) {
    return Positioned.fill(
      child: Material(
        color: Colors.black54,
        child: Center(
          child: SingleChildScrollView(
            child: Container(
              margin: const EdgeInsets.all(20),
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUploadModal() {
    return _dialogCard(children: [
      const Text(
        'Image Upload',
        style: Js.h2,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 16),
      // Preview area
      Container(
        height: 160,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Js.greyBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Js.line),
        ),
        child: _selectedFile != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Image.file(
                  _selectedFile!,
                  fit: BoxFit.cover,
                ),
              )
            : const Center(
                child: Icon(Icons.image_outlined, size: 40, color: Js.chipLine),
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
        onPressed: _selectedFile == null ? null : _uploadImage,
      ),
      const SizedBox(height: 4),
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
    ]);
  }

  Widget _buildConfirmDialog() {
    return _dialogCard(children: [
      const Text(
        'Confirmation',
        style: Js.h2,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 12),
      const Text(
        'Data submitted cannot be changed. Please ensure the information is correct before proceeding.',
        style: Js.body,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 24),
      Row(
        children: [
          Expanded(
            child: JsButton(
              'Back to edit',
              outlined: true,
              onPressed: () {
                setState(() => _confirmDialogOpen = false);
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: JsButton(
              'Confirm',
              onPressed: () {
                setState(() => _confirmDialogOpen = false);
                _submitDetails();
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
    ]);
  }
}
