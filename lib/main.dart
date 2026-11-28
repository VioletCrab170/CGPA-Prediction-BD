import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ads/ad_service.dart';
import 'app/app.dart';
import 'data/models.dart';
import 'data/storage.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final storage = await HiveStorage.open();
  final catalog = Catalog.parse(
    await rootBundle.loadString('assets/grading.json'),
  );

  runApp(
    ProviderScope(
      overrides: [
        storageProvider.overrideWithValue(storage),
        catalogProvider.overrideWithValue(catalog),
      ],
      child: const CgpaApp(),
    ),
  );

  // Consent form + SDK start happen after the first frame so the UI isn't blocked.
  WidgetsBinding.instance.addPostFrameCallback((_) => AdService.init());
}
