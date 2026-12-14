import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:user_repository/user_repository.dart';
import 'package:stories_repository/stories_repository.dart';
import 'package:shared/shared.dart';
import 'package:image_picker/image_picker.dart' as img_picker;
import 'package:uuid/uuid.dart';
import 'dart:typed_data';

class CreateStoryDialog extends StatefulWidget {
  const CreateStoryDialog({super.key});

  @override
  State<CreateStoryDialog> createState() => _CreateStoryDialogState();
}

class _CreateStoryDialogState extends State<CreateStoryDialog> {
  img_picker.XFile? _pickedFile;
  Uint8List? _imageBytes;
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _pickImage() async {
    try {
      final picker = img_picker.ImagePicker();
      final file = await picker.pickImage(source: img_picker.ImageSource.gallery, imageQuality: 85);
      if (file != null) {
        final bytes = await file.readAsBytes();
        setState(() {
          _pickedFile = file;
          _imageBytes = bytes;
          _errorMessage = null;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Không thể chọn ảnh: $e';
      });
    }
  }

  Future<void> _submit() async {
    if (_imageBytes == null || _pickedFile == null) {
      setState(() {
        _errorMessage = 'Vui lòng chọn ảnh.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userRepository = context.read<UserRepository>();
      final storiesRepository = context.read<StoriesRepository>();
      final currentUser = await userRepository.profile(id: userRepository.currentUserId!).first;

      final storyId = const Uuid().v4();
      final fileExtension = _pickedFile!.name.split('.').last.toLowerCase();

      // 1. Upload to Go API Gateway Media Storage
      final contentUrl = await storiesRepository.uploadMediaBytes(
        bytes: _imageBytes!,
        filename: 'story_${DateTime.now().millisecondsSinceEpoch}.$fileExtension',
      );

      // 2. Create Story in Database
      await storiesRepository.createStory(
        id: storyId,
        author: currentUser,
        contentType: StoryContentType.image,
        contentUrl: contentUrl,
      );

      if (mounted) {
        Navigator.pop(context, true); // Success
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Lỗi tạo tin: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Thêm vào tin của bạn', style: TextStyle(fontWeight: FontWeight.bold)),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_errorMessage != null) ...[
              Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.red, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
            ],
            
            // Image Preview area
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                height: 250,
                decoration: BoxDecoration(
                  color: theme.brightness == Brightness.dark ? Colors.grey[900] : Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: theme.dividerColor),
                ),
                child: _imageBytes != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(_imageBytes!, fit: BoxFit.cover),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_photo_alternate_outlined, size: 48, color: theme.iconTheme.color?.withOpacity(0.5)),
                          const SizedBox(height: 8),
                          const Text('Chọn ảnh từ máy tính', style: TextStyle(color: Colors.grey)),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFbc1888),
            foregroundColor: Colors.white,
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white)),
                )
              : const Text('Chia sẻ lên Tin'),
        ),
      ],
    );
  }
}
