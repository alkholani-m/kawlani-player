import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'core/app_theme.dart';
import 'providers/media_library_provider.dart';
import 'providers/player_provider.dart';
import 'screens/home_screen.dart';
import 'services/audio_handler_service.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  final storageService = StorageService();
  await storageService.init();

  final playerProvider = PlayerProvider(storageService: storageService);
  await initAudioService(playerProvider.player);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => MediaLibraryProvider(storageService: storageService),
        ),
        ChangeNotifierProvider.value(value: playerProvider),
      ],
      child: const KawlaniPlayerApp(),
    ),
  );
}

class KawlaniPlayerApp extends StatelessWidget {
  const KawlaniPlayerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kawlani Player',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const HomeScreen(),
    );
  }
}
