import 'package:flutter/material.dart';

class Purchasing extends StatefulWidget {
  Purchasing({super.key});

  @override
  State<Purchasing> createState() => _PurchasingState();
}

class _PurchasingState extends State<Purchasing> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Purchasing Dashboard')),
      body: const Center(
        child: Text(
          'Welcome to the Purchasing Dashboard!',
          style: TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}
