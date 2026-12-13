import 'package:app_ui/app_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class PostCaption extends StatelessWidget {
  const PostCaption({
    required this.username,
    required this.caption,
    required this.onUserProfileAvatarTap,
    super.key,
  });

  final String username;
  final String caption;
  final VoidCallback onUserProfileAvatarTap;

  @override
  Widget build(BuildContext context) {
    if (caption.isEmpty) return const SizedBox.shrink();

    final defaultStyle = context.bodyMedium;
    final linkStyle = const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold);

    final List<InlineSpan> spans = [
      TextSpan(
        text: '$username ',
        style: context.titleMedium,
        recognizer: TapGestureRecognizer()..onTap = onUserProfileAvatarTap,
      ),
    ];

    final regex = RegExp(r'(#\w+)');
    final matches = regex.allMatches(caption);

    int start = 0;
    for (final match in matches) {
      if (match.start > start) {
        spans.add(TextSpan(
          text: caption.substring(start, match.start),
          style: defaultStyle,
        ));
      }

      final tag = match.group(0)!;
      spans.add(TextSpan(
        text: tag,
        style: linkStyle,
        recognizer: TapGestureRecognizer()
          ..onTap = () {
            context.pushNamed(
              'search',
              queryParameters: {'query': tag},
            );
          },
      ));

      start = match.end;
    }

    if (start < caption.length) {
      spans.add(TextSpan(
        text: caption.substring(start),
        style: defaultStyle,
      ));
    }

    return Text.rich(
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      TextSpan(children: spans),
    );
  }
}