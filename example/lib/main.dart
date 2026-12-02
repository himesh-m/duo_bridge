// Runnable demo: see README.md in this folder.
import 'package:duo_bridge/duo_bridge.dart';
import 'package:flutter/material.dart';

void main() => runApp(
      // 1. One DuoScope at the top.
      const DuoScope(child: MyApp()),
    );

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // 2. Overlay while auditing; turn off for release.
      builder: (BuildContext context, Widget? child) => DuoDebugOverlay(
        enabled: const bool.fromEnvironment('DUO_DEBUG'),
        child: child!,
      ),
      home: const OrdersScreen(),
    );
  }
}

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final DuoState duo = DuoScope.of(context);
    final bool wide = MediaQuery.sizeOf(context).width >= 600;

    return Scaffold(
      appBar: AppBar(title: Text('Orders ${duo.isHalfOpen ? '(folded)' : ''}')),
      // 3. Width breakpoints handle open vs closed.
      //    FoldSplit handles the half-open pose.
      body: FoldSplit(
        first: const OrderList(),
        second: const OrderDetail(),
        child: wide
            ? const Row(children: <Widget>[
                Expanded(child: OrderList()),
                Expanded(child: OrderDetail()),
              ])
            : const OrderList(),
      ),
    );
  }
}

class OrderList extends StatelessWidget {
  const OrderList({super.key});
  @override
  Widget build(BuildContext context) => ListView.builder(
        itemCount: 30,
        itemBuilder: (_, int i) => ListTile(title: Text('Order #$i')),
      );
}

class OrderDetail extends StatelessWidget {
  const OrderDetail({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: Text('Select an order'));
}
