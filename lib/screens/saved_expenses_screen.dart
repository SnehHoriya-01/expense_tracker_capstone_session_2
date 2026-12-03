import 'package:flutter/material.dart';
import '../db/database_helper.dart';
import '../models/expense.dart';
import '../models/favorite_item.dart';
import '../widgets/empty_state.dart';

class SavedExpensesScreen extends StatefulWidget {
  const SavedExpensesScreen({super.key});

  @override
  State<SavedExpensesScreen> createState() => _SavedExpensesScreenState();
}

class _SavedExpensesScreenState extends State<SavedExpensesScreen> {
  List<FavoriteItem> _favorites = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    setState(() => _isLoading = true);
    final favorites = await DatabaseHelper.instance.getFavorites();
    if (mounted) {
      setState(() {
        _favorites = favorites;
        _isLoading = false;
      });
    }
  }

  Future<void> _removeFavorite(int expenseId) async {
    await DatabaseHelper.instance.removeFavorite(expenseId);
    await _loadFavorites();
  }

  Future<void> _addAgain(FavoriteItem item) async {
    final today = DateTime.now().toIso8601String().split('T')[0];
    final newExpense = Expense(
      title: item.title,
      amount: item.amount,
      category: item.category,
      date: today,
    );
    await DatabaseHelper.instance.insertExpense(newExpense);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Added to today')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved Expenses'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _favorites.isEmpty
              ? EmptyState(
                  icon: Icons.star_border,
                  message: 'Nothing saved yet',
                  buttonLabel: 'Browse expenses',
                  onPressed: () => Navigator.pop(context),
                )
              : ListView.builder(
                  itemCount: _favorites.length,
                  itemBuilder: (context, index) {
                    final item = _favorites[index];
                    final amountStr = item.amount % 1 == 0
                        ? item.amount.toInt().toString()
                        : item.amount.toString();
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: ListTile(
                        title: Text(
                          item.title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('Category: ${item.category}\nSaved on: ${item.savedOn}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '₹$amountStr',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () => _addAgain(item),
                              child: const Text('Add again'),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _removeFavorite(item.expenseId),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
