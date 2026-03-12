import 'package:client/home/cloth.dart';
import 'package:client/home/customer.dart';
import 'package:client/home/damage.dart';
import 'package:client/home/khata.dart';
import 'package:client/home/purchasing.dart';
import 'package:client/home/pvendergrey.dart';
import 'package:client/home/pvendor.dart';
import 'package:client/home/selling.dart';
import 'package:client/home/transaction.dart';
import 'package:client/home/vendor.dart';
import 'package:client/screens/password.dart';
import 'package:client/screens/home.dart';
import 'package:client/screens/setting.dart';
import 'package:flutter/material.dart';

// Global RouteObserver to track navigation
final RouteObserver<ModalRoute<void>> routeObserver =
    RouteObserver<ModalRoute<void>>();

void main() {
  runApp(Main());
}

class Main extends StatelessWidget {
  const Main({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // debugShowCheckedModeBanner: false,
      initialRoute: '/',
      navigatorObservers: [routeObserver],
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
        '/damage': (context) => const Damage(),
        '/transaction': (context) => const Transaction(),
        '/pvendor': (context) => Pvendor(
          uid: ModalRoute.of(context)!.settings.arguments as String,
          name: ModalRoute.of(context)!.settings.arguments as String,
        ),
        '/pvendorgrey': (context) => VenderGrey(
          uid: ModalRoute.of(context)!.settings.arguments as String,
          name: ModalRoute.of(context)!.settings.arguments as String,
          maxMeter: ModalRoute.of(context)!.settings.arguments as double,
          greyTotalPrice: ModalRoute.of(context)!.settings.arguments as double,
          suid: '',
          vendorUid: '',
        ),
      },
    );
  }
}
