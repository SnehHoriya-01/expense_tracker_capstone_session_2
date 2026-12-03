import 'package:flutter/material.dart';
import '../db/database_helper.dart';

class SchemaScreen extends StatefulWidget {
  const SchemaScreen({super.key});

  @override
  State<SchemaScreen> createState() => _SchemaScreenState();
}

class _SchemaScreenState extends State<SchemaScreen> {
  List<String> _tables = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTables();
  }

  Future<void> _loadTables() async {
    setState(() => _isLoading = true);
    final tables = await DatabaseHelper.instance.getTables();
    if (mounted) {
      setState(() {
        _tables = tables;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Schema'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _tables.length,
              itemBuilder: (context, index) {
                return ListTile(
                  leading: const Icon(Icons.table_chart),
                  title: Text(_tables[index]),
                );
              },
            ),
    );
  }
}
