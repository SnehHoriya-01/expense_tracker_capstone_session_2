import 'package:flutter/material.dart';
import 'db/database_helper.dart';
import 'models/expense.dart';
import 'models/favorite_item.dart';
import 'screens/saved_expenses_screen.dart';
import 'screens/schema_screen.dart';
import 'widgets/empty_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ExpenseTrackerApp());
}

class ExpenseTrackerApp extends StatelessWidget {
  const ExpenseTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Expense Tracker',
      theme: ThemeData(
        primarySwatch: Colors.indigo,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Expense> _expenses = [];
  Set<int> _savedExpenseIds = {};
  double _totalAmount = 0.0;
  int _pendingSyncCount = 0;

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final expenses = await DatabaseHelper.instance.getExpenses();
      final favorites = await DatabaseHelper.instance.getFavorites();
      final pendingCount = await DatabaseHelper.instance.getPendingSyncCount();

      final savedIds = favorites.map((f) => f.expenseId).toSet();
      double total = 0.0;
      for (var e in expenses) {
        total += e.amount;
      }

      if (mounted) {
        setState(() {
          _expenses = expenses;
          _savedExpenseIds = savedIds;
          _pendingSyncCount = pendingCount;
          _totalAmount = total;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _toggleFavorite(Expense expense) async {
    if (expense.id == null) return;
    final expenseId = expense.id!;

    if (_savedExpenseIds.contains(expenseId)) {
      await DatabaseHelper.instance.removeFavorite(expenseId);
    } else {
      final favorite = FavoriteItem(
        expenseId: expenseId,
        title: expense.title,
        amount: expense.amount,
        category: expense.category,
        savedOn: DateTime.now().toIso8601String().split('T')[0],
      );
      await DatabaseHelper.instance.addFavorite(favorite);
    }
    await _refresh();
  }

  Future<void> _deleteExpense(Expense item) async {
    if (item.id == null) return;
    await DatabaseHelper.instance.deleteExpense(item.id!);
    await _refresh();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Deleted ${item.title}'),
          action: SnackBarAction(
            label: 'UNDO',
            onPressed: () async {
              await DatabaseHelper.instance.insertExpense(item);
              await _refresh();
            },
          ),
        ),
      );
    }
  }

  Future<void> _simulateSync() async {
    await DatabaseHelper.instance.simulateSync();
    await _refresh();
  }

  void _showAddExpenseDialog() {
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    final categoryController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add Expense'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount'),
                ),
                TextField(
                  controller: categoryController,
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final title = titleController.text.trim();
                final amount = double.tryParse(amountController.text.trim()) ?? 0.0;
                final category = categoryController.text.trim();
                if (title.isNotEmpty && amount > 0) {
                  final newExpense = Expense(
                    title: title,
                    amount: amount,
                    category: category.isEmpty ? 'General' : category,
                    date: DateTime.now().toIso8601String().split('T')[0],
                  );
                  await DatabaseHelper.instance.insertExpense(newExpense);
                  if (context.mounted) Navigator.pop(context);
                  await _refresh();
                }
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalStr = _totalAmount % 1 == 0
        ? _totalAmount.toInt().toString()
        : _totalAmount.toStringAsFixed(2);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expense Tracker'),
        actions: [
          IconButton(
            icon: const Icon(Icons.star),
            tooltip: 'Saved Expenses',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SavedExpensesScreen()),
              );
              _refresh();
            },
          ),
          IconButton(
            icon: const Icon(Icons.schema),
            tooltip: 'Schema',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SchemaScreen()),
              );
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Error: $_error',
                        style: const TextStyle(color: Colors.red),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _refresh,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Card(
                      margin: const EdgeInsets.all(12),
                      color: Theme.of(context).colorScheme.primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Total Expenses',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  '₹$totalStr',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Pending sync: $_pendingSyncCount',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                ElevatedButton.icon(
                                  onPressed: _simulateSync,
                                  icon: const Icon(Icons.sync, size: 18),
                                  label: const Text('Simulate sync'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: _expenses.isEmpty
                          ? EmptyState(
                              icon: Icons.receipt_long,
                              message: 'No expenses yet.',
                              buttonLabel: 'Add expense',
                              onPressed: _showAddExpenseDialog,
                            )
                          : ListView.builder(
                              itemCount: _expenses.length,
                              itemBuilder: (context, index) {
                                final expense = _expenses[index];
                                final isSaved = expense.id != null &&
                                    _savedExpenseIds.contains(expense.id!);
                                final amountStr = expense.amount % 1 == 0
                                    ? expense.amount.toInt().toString()
                                    : expense.amount.toString();

                                return Card(
                                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  child: ListTile(
                                    leading: IconButton(
                                      icon: Icon(
                                        isSaved ? Icons.star : Icons.star_border,
                                        color: isSaved ? Colors.amber : null,
                                      ),
                                      onPressed: () => _toggleFavorite(expense),
                                    ),
                                    title: Text(
                                      expense.title,
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                    subtitle: Text(
                                      '${expense.category} • ${expense.date}\nSynced: ${expense.synced == 1 ? "Yes" : "No"}',
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '₹$amountStr',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete, color: Colors.grey),
                                          onPressed: () => _deleteExpense(expense),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddExpenseDialog,
        child: const Icon(Icons.add),
      ),
    );
  }
}
