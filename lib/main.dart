import 'package:client/screens/password.dart';
import 'package:client/screens/home.dart';
import 'package:client/screens/setting.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(Main());
}

class Main extends StatelessWidget {
  const Main({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      initialRoute: '/password',
      routes: {
        '/password': (context) => PasswordPage(),
        '/home': (context) => MainPage(),
        '/setting': (context) => Setting(),
      },
    );
  }
}
