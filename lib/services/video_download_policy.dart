class VideoDownloadPolicy {
  static const videoExtensions = {
    '.mp4', '.mov', '.m4v', '.webm', '.mkv', '.avi', '.3gp', '.mpeg',
    '.mpg', '.ts', '.m2ts', '.ogv', '.flv', '.wmv',
  };

  static const _platformHosts = {
    'youtube.com', 'youtu.be', 'tiktok.com', 'instagram.com',
    'facebook.com', 'x.com', 'twitter.com',
  };

  static const _mimeExtensions = {
    'video/mp4': '.mp4',
    'video/quicktime': '.mov',
    'video/x-m4v': '.m4v',
    'video/webm': '.webm',
    'video/x-matroska': '.mkv',
    'video/x-msvideo': '.avi',
    'video/3gpp': '.3gp',
    'video/mpeg': '.mpeg',
    'video/mp2t': '.ts',
    'video/ogg': '.ogv',
    'video/x-flv': '.flv',
    'video/x-ms-wmv': '.wmv',
  };

  static String? validateUri(Uri? uri) {
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return 'أدخل رابط HTTPS صالحاً لملف فيديو مباشر.';
    }
    final host = uri.host.toLowerCase();
    if (_platformHosts.any((domain) => host == domain || host.endsWith('.$domain'))) {
      return 'هذا رابط صفحة من منصة فيديو وليس ملفاً مباشراً. لا يمكن تنزيله من داخل التطبيق؛ اختر نسخة فيديو لديك من الصور أو استخدم رابط ملف مباشر يسمح بتنزيله.';
    }
    return null;
  }

  static String extensionOf(String name) {
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot).toLowerCase();
  }

  static bool isVideoResponse(String? mime, String extension) =>
      mime?.startsWith('video/') == true ||
      (mime == 'application/octet-stream' && videoExtensions.contains(extension));

  static String extensionFor(String? mime, String preferred) {
    if (preferred.isNotEmpty) return preferred;
    return _mimeExtensions[mime] ?? '.video';
  }
}
