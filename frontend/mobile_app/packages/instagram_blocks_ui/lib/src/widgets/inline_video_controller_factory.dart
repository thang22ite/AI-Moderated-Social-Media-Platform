import 'dart:io';

import 'package:video_player/video_player.dart';

VideoPlayerController createInlineVideoController({
  required String? videoUrl,
  required Object? videoFile,
  required VideoPlayerOptions? videoPlayerOptions,
}) {
  if (videoFile != null) {
    return VideoPlayerController.file(
      videoFile as File,
      videoPlayerOptions: videoPlayerOptions,
    );
  }

  return VideoPlayerController.networkUrl(
    Uri.parse(videoUrl!),
    videoPlayerOptions: videoPlayerOptions,
  );
}
