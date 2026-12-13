import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_instagram_clone/app/app.dart';
import 'package:flutter_instagram_clone/l10n/l10n.dart';
import 'package:flutter_instagram_clone/user_profile/user_profile.dart';
import 'package:go_router/go_router.dart';
import 'package:instagram_blocks_ui/instagram_blocks_ui.dart';
import 'package:posts_repository/posts_repository.dart';
import 'package:user_repository/user_repository.dart';

class UserProfileEdit extends StatelessWidget {
  const UserProfileEdit({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => UserProfileBloc(
        userRepository: context.read<UserRepository>(),
        postsRepository: context.read<PostsRepository>(),
      )..add(const UserProfileSubscriptionRequested()),
      child: const UserProfileEditView(),
    );
  }
}

class UserProfileEditView extends StatefulWidget {
  const UserProfileEditView({super.key});

  @override
  State<UserProfileEditView> createState() => _UserProfileEditViewState();
}

class _UserProfileEditViewState extends State<UserProfileEditView> {
  late ScrollController _scrollController;
  late TextEditingController _fullNameController;
  late TextEditingController _usernameController;
  late TextEditingController _bioController;
  String? _pendingAvatarPath;
  bool _isSaving = false;
  bool _initializedFromProfile = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    final appUser = context.read<AppBloc>().state.user;
    _fullNameController = TextEditingController(text: appUser.fullName ?? '');
    _usernameController = TextEditingController(text: appUser.username ?? '');
    _bioController = TextEditingController(text: appUser.bio ?? '');
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _fullNameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _saveProfile() {
    if (_isSaving) return;
    final fullName = _fullNameController.text.trim();
    final username = _usernameController.text.trim();
    final bio = _bioController.text.trim();

    if (username.isEmpty) {
      openSnackbar(
        const SnackbarMessage.error(title: 'Username cannot be empty'),
        clearIfQueue: true,
      );
      return;
    }

    setState(() => _isSaving = true);
    context.read<UserProfileBloc>().add(
      UserProfileUpdateRequested(
        fullName: fullName,
        username: username,
        bio: bio,
        avatarUrl: _pendingAvatarPath,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appUser = context.select((AppBloc bloc) => bloc.state.user);
    final profileUser = context.select(
      (UserProfileBloc bloc) => bloc.state.user,
    );
    final avatarUrl = _pendingAvatarPath ?? profileUser.avatarUrl ?? appUser.avatarUrl;

    return BlocListener<UserProfileBloc, UserProfileState>(
      listener: (context, state) {
        if (!_initializedFromProfile && !state.user.isAnonymous) {
          _initializedFromProfile = true;
          if ((state.user.fullName ?? '').isNotEmpty) {
            _fullNameController.text = state.user.fullName!;
          }
          if ((state.user.username ?? '').isNotEmpty) {
            _usernameController.text = state.user.username!;
          }
          if (state.user.bio != null) {
            _bioController.text = state.user.bio!;
          }
        }
        if (_isSaving && state.status == UserProfileStatus.userUpdated) {
          setState(() => _isSaving = false);
          openSnackbar(
            const SnackbarMessage.success(title: 'Profile updated'),
            clearIfQueue: true,
          );
          context.pop();
        } else if (_isSaving && state.status == UserProfileStatus.userUpdateFailed) {
          setState(() => _isSaving = false);
          openSnackbar(
            const SnackbarMessage.error(
              title: 'Failed to update profile',
              description: 'Please check your inputs and try again.',
            ),
            clearIfQueue: true,
          );
        }
      },
      child: AppScaffold(
        releaseFocus: true,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          elevation: 0,
          title: Text(context.l10n.editProfileText),
          centerTitle: false,
          actions: [
            if (_isSaving)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              IconButton(
                icon: const Icon(Icons.check, size: AppSize.iconSize),
                color: AppColors.blue,
                onPressed: _saveProfile,
              ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: AppConstrainedScrollView(
            withScrollBar: true,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Column(
              children: [
                UserProfileAvatar(
                  avatarUrl: avatarUrl,
                  onTapPickImage: true,
                  tappableVariant: TappableVariant.scaled,
                  scaleStrength: ScaleStrength.xxs,
                  onImagePick: (imageUrl) {
                    setState(() => _pendingAvatarPath = imageUrl);
                  },
                ),
                gapH12,
                Text(
                  context.l10n.changePhotoText,
                  style: context.bodyLarge?.apply(color: AppColors.blue),
                ),
                gapH12,
                Column(
                  children: <Widget>[
                    ProfileInfoInput(
                      readOnly: false,
                      value: _fullNameController.text,
                      textController: _fullNameController,
                      label: context.l10n.nameText,
                      description: context.l10n.fullNameEditDescription,
                      infoType: ProfileEditInfoType.fullName,
                    ),
                    gapH12,
                    ProfileInfoInput(
                      readOnly: false,
                      value: _usernameController.text,
                      textController: _usernameController,
                      label: context.l10n.usernameText,
                      description: context.l10n.usernameEditDescription(
                        _usernameController.text,
                      ),
                      infoType: ProfileEditInfoType.username,
                    ),
                    gapH12,
                    ProfileInfoInput(
                      readOnly: false,
                      value: _bioController.text,
                      textController: _bioController,
                      label: context.l10n.bioText,
                      infoType: ProfileEditInfoType.bio,
                      inputType: TextInputType.multiline,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProfileInfoInput extends StatefulWidget {
  const ProfileInfoInput({
    required this.value,
    required this.label,
    this.infoType,
    this.description,
    this.readOnly = true,
    this.autofocus = false,
    this.onTap,
    this.onFieldSubmitted,
    this.onChanged,
    this.inputType = TextInputType.name,
    this.textController,
    super.key,
  });

  final String? value;
  final String? description;
  final String label;
  final bool readOnly;
  final bool autofocus;
  final VoidCallback? onTap;
  final ValueSetter<String>? onChanged;
  final ValueSetter<String?>? onFieldSubmitted;
  final TextInputType inputType;
  final TextEditingController? textController;
  final ProfileEditInfoType? infoType;

  @override
  State<ProfileInfoInput> createState() => _ProfileInfoInputState();
}

class _ProfileInfoInputState extends State<ProfileInfoInput> {
  late TextEditingController _textController;
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _textController =
        (widget.textController?..text = widget.value ?? '') ??
        TextEditingController(text: widget.value);
    _focusNode = FocusNode();
  }

  @override
  void didUpdateWidget(covariant ProfileInfoInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && widget.value != null) {
      _textController.text = widget.value!;
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppTextField.underlineBorder(
      textController: _textController,
      focusNode: _focusNode,
      filled: false,
      readOnly: widget.readOnly,
      autofocus: widget.autofocus,
      textInputAction: TextInputAction.done,
      textInputType: widget.readOnly ? null : widget.inputType,
      autofillHints: const [AutofillHints.nickname],
      onFieldSubmitted: widget.onFieldSubmitted,
      maxLength: widget.readOnly
          ? null
          : widget.infoType == ProfileEditInfoType.bio
          ? 150
          : widget.infoType == ProfileEditInfoType.fullName
          ? 40
          : 30,
      onTap: !widget.readOnly
          ? null
          : () => context.pushNamed(
              AppRoutes.editProfileInfo.name,
              pathParameters: {'label': widget.label},
              queryParameters: {
                'title': widget.label,
                'value': widget.value,
                'description': widget.description,
              },
              extra: widget.infoType,
            ),
      labelText: widget.label,
      labelStyle: context.bodyLarge?.apply(color: AppColors.grey),
      contentPadding: EdgeInsets.zero,
      onChanged: widget.onChanged,
      floatingLabelBehaviour: FloatingLabelBehavior.auto,
    );
  }
}

enum ProfileEditInfoType { username, fullName, bio }

class ProfileInfoEditPage extends StatelessWidget {
  const ProfileInfoEditPage({
    required this.appBarTitle,
    required this.infoLabel,
    required this.infoType,
    super.key,
    this.description,
    this.infoValue,
  });

  final String appBarTitle;
  final String? description;
  final String? infoValue;
  final String infoLabel;
  final ProfileEditInfoType infoType;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => UserProfileBloc(
        userRepository: context.read<UserRepository>(),
        postsRepository: context.read<PostsRepository>(),
      ),
      child: ProfileInfoEditView(
        appBarTitle: appBarTitle,
        infoLabel: infoLabel,
        infoType: infoType,
        infoValue: infoValue,
        description: description,
      ),
    );
  }
}

class ProfileInfoEditView extends StatefulWidget {
  const ProfileInfoEditView({
    required this.appBarTitle,
    required this.infoValue,
    required this.infoLabel,
    required this.infoType,
    this.description,
    super.key,
  });

  final String appBarTitle;
  final String? description;
  final String? infoValue;
  final String infoLabel;
  final ProfileEditInfoType infoType;

  @override
  State<ProfileInfoEditView> createState() => _ProfileInfoEditViewState();
}

class _ProfileInfoEditViewState extends State<ProfileInfoEditView> {
  late ValueNotifier<String> _initialValue;
  late TextEditingController _valueController;

  late String _infoChangeType;

  @override
  void initState() {
    super.initState();
    _initialValue = ValueNotifier(widget.infoValue ?? '');
    _valueController = TextEditingController(text: widget.infoValue);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _infoChangeType = widget.infoType == ProfileEditInfoType.fullName
          ? context.l10n.nameText.toLowerCase()
          : context.l10n.usernameText.toLowerCase();
    });
  }

  @override
  void dispose() {
    _initialValue.dispose();
    _valueController.dispose();
    super.dispose();
  }

  void _confirmInfoEditing() {
    late VoidCallback fn;
    late final value = _valueController.text.trim();
    if (value.isEmpty) return;
    if (widget.infoType == ProfileEditInfoType.fullName) {
      fn = () => context.read<UserProfileBloc>().add(
        UserProfileUpdateRequested(fullName: value),
      );
    } else if (widget.infoType == ProfileEditInfoType.username) {
      fn = () => context.read<UserProfileBloc>().add(
        UserProfileUpdateRequested(username: value),
      );
    }
    context.confirmAction(
      fn: () {
        fn();
        context.pop();
      },
      title: context.l10n.profileInfoEditConfirmationText(
        value,
        _infoChangeType,
      ),
      content: context.l10n.profileInfoChangePeriodText(_infoChangeType, 14),
      yesText: context.l10n.changeText,
      noText: context.l10n.cancelText,
      yesTextStyle: context.labelLarge?.apply(color: AppColors.blue),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: AppBar(
        title: Text(widget.appBarTitle),
        centerTitle: false,
        elevation: 0,
        actions: [
          AnimatedBuilder(
            animation: Listenable.merge([_initialValue, _valueController]),
            builder: (context, _) {
              final empty = _valueController.text.trim().isEmpty;

              return IconButton(
                icon: const Icon(Icons.check, size: AppSize.iconSize),
                onPressed: empty
                    ? null
                    : _valueController.text.trim() == _initialValue.value
                    ? () => context.pop()
                    : _confirmInfoEditing,
                color: AppColors.blue,
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: AppConstrainedScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            children: <Widget>[
              ProfileInfoInput(
                autofocus: true,
                readOnly: false,
                value: widget.infoValue,
                label: widget.infoLabel,
                infoType: widget.infoType,
                textController: _valueController,
              ),
              gapH12,
              if (widget.description != null)
                Text(
                  widget.description!,
                  style: context.bodySmall?.apply(color: AppColors.grey),
                ),
            ],
          ),
        ),
      ),
    );
  }
}