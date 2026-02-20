import 'package:flutter/material.dart';

class Selling extends StatefulWidget {
  Selling({super.key});

  @override
  State<Selling> createState() => _SellingState();
}

class _SellingState extends State<Selling> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Selling Dashboard')),
      body: const Center(
        child: Text(
          'Welcome to the Selling Dashboard!',
          style: TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}
