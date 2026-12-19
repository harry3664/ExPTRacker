import 'package:flutter/material.dart';
import 'data/app_db.dart';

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
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
      home: const HomeDashboard(),
    );
  }
}

class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  Map<String, double> totals = {'income': 0, 'expense': 0, 'balance': 0};
  List> accounts = [];
  List> transactions = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => loading = true);
    final t = await AppDatabase.instance.getDashboardTotals();
    final acc = await AppDatabase.instance.getAccounts();
    final tx = await AppDatabase.instance.getRecentTransactions();
    if (!mounted) return;
    setState(() {
      totals = t;
      accounts = acc;
      transactions = tx;
      loading = false;
    });
  }

  Future<void> _openAddDialog(String defaultType) async {
    if (accounts.isEmpty) return;
    String type = defaultType;
    int selectedAccountId = accounts.first['id'] as int;
    final amountCtrl = TextEditingController();
    final categoryCtrl = TextEditingController(
      text: type == 'expense' ? 'Food' : 'Salary',
    );
    final noteCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'expense', label: Text('Expense')),
                  ButtonSegment(value: 'income', label: Text('Income')),
                ],
                selected: {type},
                onSelectionChanged: (val) {
                  setModalState(() {
                    type = val.first;
                    categoryCtrl.text = type == 'expense' ? 'Food' : 'Salary';
                  });
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Amount',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: categoryCtrl,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                value: selectedAccountId,
                decoration: const InputDecoration(
                  labelText: 'Account',
                  border: OutlineInputBorder(),
                ),
                items: accounts
                    .map(
                      (a) => DropdownMenuItem<int>(
                        value: a['id'] as int,
                        child: Text(a['name'].toString()),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => selectedAccountId = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () async {
                  final amt = double.tryParse(amountCtrl.text.trim());
                  if (amt == null || amt <= 0) return;
                  await AppDatabase.instance.addTransaction(
                    type: type,
                    amount: amt,
                    category: categoryCtrl.text.trim().isEmpty
                        ? 'General'
                        : categoryCtrl.text.trim(),
                    accountId: selectedAccountId,
                    note: noteCtrl.text.trim(),
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _refresh();
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );

    amountCtrl.dispose();
    categoryCtrl.dispose();
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final balance = totals['balance'] ?? 0;
    final income = totals['income'] ?? 0;
    final expense = totals['expense'] ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expense Tracker'),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.extended(
            heroTag: 'inc',
            onPressed: () => _openAddDialog('income'),
            icon: const Icon(Icons.add),
            label: const Text('Income'),
          ),
          const SizedBox(width: 10),
          FloatingActionButton.extended(
            heroTag: 'exp',
            onPressed: () => _openAddDialog('expense'),
            icon: const Icon(Icons.remove),
            label: const Text('Expense'),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Total Balance'),
                        Text(
                          balance.toStringAsFixed(2),
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Income: ${income.toStringAsFixed(2)}'),
                            Text('Expense: ${expense.toStringAsFixed(2)}'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Accounts',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: accounts
                      .map(
                        (a) => Chip(
                          label: Text(
                            '${a['name']}: ${(a['balance'] as num).toStringAsFixed(2)}',
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Recent Transactions',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 6),
                if (transactions.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text('No transactions yet. Tap Income or Expense.'),
                    ),
                  )
                else
                  ...transactions.map((tx) {
                    final isIncome = tx['type'] == 'income';
                    return ListTile(
                      leading: Icon(
                        isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                        color: isIncome ? Colors.green : Colors.red,
                      ),
                      title: Text('${tx['category']} • ${tx['account_name'] ?? ''}'),
                      subtitle: Text(
                        (tx['note'] ?? '').toString().isEmpty
                            ? tx['occurred_at'].toString().substring(0, 10)
                            : tx['note'].toString(),
                      ),
                      trailing: Text(
                        '${isIncome ? '+' : '-'}${(tx['amount'] as num).toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isIncome ? Colors.green : Colors.red,
                        ),
                      ),
                      onLongPress: () async {
                        await AppDatabase.instance.deleteTransaction(tx['id'] as int);
                        await _refresh();
                      },
                    );
                  }),
              ],
            ),
    );
  }
}
