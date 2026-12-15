import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.currentVersion,
    required this.currentBuild,
    required this.latestVersion,
    required this.latestBuild,
    required this.tagName,
    required this.downloadUrl,
    required this.notes,
    required this.isUpdateAvailable,
    this.publishedAt,
  });

  final String currentVersion;
  final int currentBuild;
  final String latestVersion;
  final int latestBuild;
  final String tagName;
  final String downloadUrl;
  final String notes;
  final bool isUpdateAvailable;
  final DateTime? publishedAt;
}

class AppUpdateService {
  static const String currentVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '0.3.0',
  );
  static const int currentBuild = int.fromEnvironment(
    'APP_BUILD',
    defaultValue: 3,
  );
  static const String githubRepo = 'notkoushik/still';
  static const String releasesPageUrl =
      'https://github.com/notkoushik/still/releases';

  static Future<AppUpdateInfo> checkForUpdate({
    http.Client? client,
    String currentVersion = currentVersion,
    int currentBuild = currentBuild,
  }) async {
    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final res = await httpClient
          .get(
            Uri.parse(
              'https://api.github.com/repos/$githubRepo/releases/latest',
            ),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'Still-Android-App',
            },
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode == 404) {
        return AppUpdateInfo(
          currentVersion: currentVersion,
          currentBuild: currentBuild,
          latestVersion: currentVersion,
          latestBuild: currentBuild,
          tagName: 'v$currentVersion',
          downloadUrl: releasesPageUrl,
          notes: 'No published GitHub release yet.',
          isUpdateAvailable: false,
        );
      }

      if (res.statusCode != 200) {
        throw StateError('GitHub returned HTTP ${res.statusCode}.');
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final rawTag = (data['tag_name'] as String?) ?? 'v$currentVersion';
      final bodyNotes = ((data['body'] as String?) ?? '').trim();
      final htmlUrl = (data['html_url'] as String?) ?? releasesPageUrl;
      final publishedAt = DateTime.tryParse(
        (data['published_at'] as String?) ?? '',
      );
      final assets = (data['assets'] as List?) ?? const [];

      String? apkUrl;
      String? versionJsonUrl;
      for (final a in assets) {
        if (a is! Map) continue;
        final name = ((a['name'] as String?) ?? '').toLowerCase();
        final url = a['browser_download_url'] as String?;
        if (url == null) continue;
        if (name == 'version.json') versionJsonUrl = url;
        if (name.endsWith('.apk') && apkUrl == null) apkUrl = url;
      }

      var latestVersion = normalizeVersionTag(rawTag);
      var latestBuild = currentBuild;

      if (versionJsonUrl != null) {
        try {
          final metaRes = await httpClient
              .get(Uri.parse(versionJsonUrl))
              .timeout(const Duration(seconds: 8));
          if (metaRes.statusCode == 200) {
            final meta = jsonDecode(metaRes.body) as Map<String, dynamic>;
            final v = meta['versionName'] as String?;
            if (v != null && v.trim().isNotEmpty) {
              latestVersion = normalizeVersionTag(v);
            }
            latestBuild = (meta['buildNumber'] as num?)?.toInt() ?? latestBuild;
            final metaApk = meta['apkUrl'] as String?;
            if (metaApk != null && metaApk.isNotEmpty) {
              apkUrl = metaApk;
            }
          }
        } catch (_) {}
      }

      final newer = isVersionNewer(
        latestVersion: latestVersion,
        latestBuild: latestBuild,
        currentVersion: currentVersion,
        currentBuild: currentBuild,
      );

      return AppUpdateInfo(
        currentVersion: currentVersion,
        currentBuild: currentBuild,
        latestVersion: latestVersion,
        latestBuild: latestBuild,
        tagName: rawTag,
        downloadUrl: apkUrl ?? htmlUrl,
        notes: bodyNotes.isNotEmpty
            ? bodyNotes
            : 'Built automatically from Still GitHub Actions CI/CD.',
        isUpdateAvailable: newer,
        publishedAt: publishedAt,
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }

  static Future<bool> openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static String normalizeVersionTag(String raw) {
    var v = raw.trim();
    if (v.startsWith('v') || v.startsWith('V')) v = v.substring(1);
    final plus = v.indexOf('+');
    if (plus > 0) v = v.substring(0, plus);
    final dash = v.indexOf('-');
    if (dash > 0) v = v.substring(0, dash);
    return v.trim();
  }

  static bool isVersionNewer({
    required String latestVersion,
    required int latestBuild,
    required String currentVersion,
    required int currentBuild,
  }) {
    final a = latestVersion
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final b = currentVersion
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final len = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < len; i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      if (av != bv) return av > bv;
    }
    return latestBuild > currentBuild;
  }
}
