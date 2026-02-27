import 'package:flutter/material.dart';

class Khata extends StatefulWidget {
  Khata({super.key});

  @override
  State<Khata> createState() => _KhataState();
}

class _KhataState extends State<Khata> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Khata Dashboard')),
      body: const Center(
        child: Text(
          'Welcome to the Khata Dashboard!',
          style: TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}
