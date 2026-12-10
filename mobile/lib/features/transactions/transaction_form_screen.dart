import 'package:flutter/material.dart';

class TransactionFormScreen extends StatelessWidget {
  const TransactionFormScreen({super.key, this.transactionId});
  final String? transactionId;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Transaction')),
        body: const Center(child: Text('Transaction — coming soon')),
      );
}
