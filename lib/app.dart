import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

class ArabicDubApp extends StatelessWidget {
  const ArabicDubApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Arabic Dub AI', debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xffb48cff), brightness: Brightness.dark), scaffoldBackgroundColor: const Color(0xff101014), useMaterial3: true, inputDecorationTheme: const InputDecorationTheme(filled: true, fillColor: Color(0xff1c1b23), border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide.none))),
    builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
    home: const HomeScreen(),
  );
}
