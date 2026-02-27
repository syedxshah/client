import 'package:client/home/cloth.dart';
import 'package:client/home/customer.dart';
import 'package:client/home/khata.dart';
import 'package:client/home/purchasing.dart';
import 'package:client/home/selling.dart';
import 'package:client/home/vendor.dart';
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
      initialRoute: '/',
      routes: {
        '/': (context) => PasswordPage(),
        '/home': (context) => HomePage(),
        '/setting': (context) => Setting(),
        '/vendor': (context) => Vendor(),
        '/customer': (context) => Customer(),
        '/purchasing': (context) => Purchasing(),
        '/selling': (context) => Selling(),
        '/khata': (context) => Khata(),
        '/cloth': (context) => Cloth(),
      },
    );
  }
}
