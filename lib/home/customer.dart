import 'package:flutter/material.dart';

class Customer extends StatefulWidget {
  Customer({super.key});

  @override
  State<Customer> createState() => _CustomerState();
}

class _CustomerState extends State<Customer> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Customer Dashboard')),
      body: const Center(
        child: Text(
          'Welcome to the Customer Dashboard!',
          style: TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}
