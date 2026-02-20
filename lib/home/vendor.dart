import 'package:flutter/material.dart';

class Vendor extends StatefulWidget {
  Vendor({super.key});

  @override
  State<Vendor> createState() => _VendorState();
}

class _VendorState extends State<Vendor> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vendor Dashboard'), centerTitle: true),
      body: const Center(
        child: Text(
          'Welcome to the Vendor Dashboard!',
          style: TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}
