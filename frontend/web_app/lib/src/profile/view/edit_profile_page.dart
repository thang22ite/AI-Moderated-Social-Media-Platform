import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:user_repository/user_repository.dart';
import 'package:image_picker/image_picker.dart' as img_picker;

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _usernameController = TextEditingController();
  
  bool _isInit = false;
  bool _isSaving = false;
  String? _errorMessage;
  String? _successMessage;

  img_picker.XFile? _pickedFile;
  Uint8List? _avatarBytes;
  String? _currentAvatarUrl;

  late final StreamSubscription<User> _profileSubscription;

  @override
  void initState() {
    super.initState();
    final userRepository = context.read<UserRepository>();
    _profileSubscription = userRepository.profile(id: userRepository.currentUserId!).listen((user) {
      if (!mounted) return;
      if (!_isInit) {
        _fullNameController.text = user.fullName ?? '';
        _usernameController.text = user.username ?? '';
        _currentAvatarUrl = user.avatarUrl;
        setState(() {
          _isInit = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _usernameController.dispose();
    _profileSubscription.cancel();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      final picker = img_picker.ImagePicker();
      final file = await picker.pickImage(source: img_picker.ImageSource.gallery, imageQuality: 80);
      if (file != null) {
        final bytes = await file.readAsBytes();
        setState(() {
          _pickedFile = file;
          _avatarBytes = bytes;
          _errorMessage = null;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Không thể chọn ảnh: $e';
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final userRepository = context.read<UserRepository>();
      String? avatarUrl = _currentAvatarUrl;

      // 1. Upload avatar if selected
      if (_avatarBytes != null && _pickedFile != null) {
        final rawName = _pickedFile!.name;
        final fileExtension = rawName.contains('.') ? rawName.split('.').last.toLowerCase() : 'jpg';
        avatarUrl = await userRepository.uploadAvatarBytes(
          bytes: _avatarBytes!,
          filename: 'avatar_${DateTime.now().millisecondsSinceEpoch}.$fileExtension',
        );
      }

      // 2. Save changes to DB
      await userRepository.updateUser(
        fullName: _fullNameController.text.trim(),
        username: _usernameController.text.trim(),
        avatarUrl: avatarUrl,
      );

      setState(() {
        _successMessage = 'Cập nhật hồ sơ thành công!';
        _currentAvatarUrl = avatarUrl;
        _avatarBytes = null;
        _pickedFile = null;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Lỗi cập nhật: $e';
      });
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userRepository = context.read<UserRepository>();
    final currentUserId = userRepository.currentUserId!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chỉnh sửa trang cá nhân', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: StreamBuilder<User>(
        stream: userRepository.profile(id: currentUserId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting || !_isInit) {
            return const Center(child: CircularProgressIndicator());
          }

          final user = snapshot.data;
          if (user == null || user.isAnonymous) {
            return const Center(child: Text('Không thể tải thông tin cá nhân.'));
          }

          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 600),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.dividerColor),
                ),
                padding: const EdgeInsets.all(32),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Chỉnh sửa hồ sơ',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),

                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red.withOpacity(0.3)),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(color: Colors.red),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],

                      if (_successMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green.withOpacity(0.3)),
                          ),
                          child: Text(
                            _successMessage!,
                            style: const TextStyle(color: Colors.green),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // Avatar Change section
                      Center(
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 54,
                              backgroundImage: _avatarBytes != null
                                  ? MemoryImage(_avatarBytes!)
                                  : (_currentAvatarUrl != null && _currentAvatarUrl!.isNotEmpty)
                                      ? NetworkImage(_currentAvatarUrl!) as ImageProvider
                                      : null,
                              child: (_avatarBytes == null && (_currentAvatarUrl == null || _currentAvatarUrl!.isEmpty))
                                  ? Text(
                                      user.username?.substring(0, 1).toUpperCase() ?? 'U',
                                      style: const TextStyle(fontSize: 32),
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: _pickAvatar,
                              child: const Text(
                                'Thay đổi ảnh đại diện',
                                style: TextStyle(
                                  color: Color(0xFFbc1888),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Full name input
                      TextFormField(
                        controller: _fullNameController,
                        decoration: InputDecoration(
                          labelText: 'Tên đầy đủ',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Vui lòng nhập tên đầy đủ';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // Username input
                      TextFormField(
                        controller: _usernameController,
                        decoration: InputDecoration(
                          labelText: 'Tên người dùng',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Vui lòng nhập tên người dùng';
                          }
                          if (value.trim().length < 3 || value.trim().length > 16) {
                            return 'Độ dài tên người dùng phải từ 3 đến 16 ký tự';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 32),

                      // Save button
                      ElevatedButton(
                        onPressed: _isSaving ? null : _save,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: const Color(0xFFbc1888),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation(Colors.white),
                                ),
                              )
                            : const Text(
                                'Lưu thay đổi',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
