import 'package:flutter/material.dart';

class Cloth extends StatefulWidget {
  Cloth({super.key});

  @override
  State<Cloth> createState() => _ClothState();
}

class _ClothState extends State<Cloth> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cloth Dashboard')),
      body: const Center(
        child: Text(
          'Welcome to the Cloth Dashboard!',
          style: TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}
