import 'package:flutter/material.dart';
import 'app.dart';
import 'core/data/cloud_sync.dart';

export 'app.dart' show StillApp;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await CloudSyncService.tryInitCompiled();
  runApp(const StillApp(autoCheckUpdates: true));
}
