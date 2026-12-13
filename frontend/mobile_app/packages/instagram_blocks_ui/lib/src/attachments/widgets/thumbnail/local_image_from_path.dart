import 'dart:io';

import 'package:flutter/material.dart';

Widget? localImageFromPath({
  required String? path,
  required double? width,
  required double? height,
  required BoxFit? fit,
}) {
  if (path == null) return null;

  return Image.file(
    File(path),
    width: width,
    height: height,
    cacheHeight: height?.toInt(),
    cacheWidth: width?.toInt(),
    fit: fit,
  );
}
