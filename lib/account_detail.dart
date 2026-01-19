import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'colors.dart';
import 'storage.dart';

class AccountDetail extends StatefulWidget {
  final String accountName;

  const AccountDetail({
    super.key,
    required this.accountName,
  });

  @override
  State<AccountDetail> createState() => _AccountDetailState();
}

class _AccountDetailState extends State<AccountDetail> {
  double totalAmount = 0.0;
  List<Map<String, dynamic>> entries = [];

  double teaRate = 0.0;
  double coffeeRate = 0.0;

  @override
  void initState() {
    super.initState();
    _loadRates();
    _loadEntries();
  }

  Future<void> _loadRates() async {
    final rates = await Storage.getRates();
    setState(() {
      teaRate = rates['tea'] ?? 0.0;
      coffeeRate = rates['coffee'] ?? 0.0;
    });
  }

  Future<void> _loadEntries() async {
    final all = await Storage.getEntries();
    final list = all[widget.accountName] ?? [];

    double sum = 0;
    for (var e in list) {
      sum += (e['amount'] as num).toDouble();
    }

    setState(() {
      // Show newest entries at the top
      entries = List<Map<String, dynamic>>.from(list.reversed);
      totalAmount = sum;
    });
  }

  // ---------------- ADD ENTRY ----------------
  Future<void> _addEntry() async {
    final qtyController = TextEditingController();
    final nameController = TextEditingController(); // 1. Controller for Name

    String item = 'Tea';
    DateTime date = DateTime.now();
    double amount = 0.0;

    void calculate(StateSetter setModal) {
      final qty = int.tryParse(qtyController.text) ?? 0;
      final rate = item == 'Tea' ? teaRate : coffeeRate;
      setModal(() => amount = qty * rate);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (context, setModal) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Add Entry',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 14),

              // --- QUANTITY FIELD ---
              TextField(
                controller: qtyController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: const InputDecoration(
                  labelText: 'Quantity',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => calculate(setModal),
              ),

              const SizedBox(height: 14),

              // --- 2. NEW NAME FIELD ---
              TextField(
                controller: nameController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Person Name (Optional)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),

              const SizedBox(height: 14),

              // --- ITEM DROPDOWN ---
              DropdownButtonFormField<String>(
                value: item,
                decoration: const InputDecoration(
                  labelText: 'Item',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'Tea', child: Text('Tea')),
                  DropdownMenuItem(value: 'Coffee', child: Text('Coffee')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setModal(() => item = v);
                  calculate(setModal);
                },
              ),

              const SizedBox(height: 14),

              // --- DATE PICKER ---
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(DateFormat('dd MMM yyyy').format(date)),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    setModal(() => date = picked);
                  }
                },
              ),

              const SizedBox(height: 10),

              Text(
                'Amount: ₹ ${amount.toStringAsFixed(2)}',
                style:
                const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 18),

              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Coloru.blu,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                ),
                onPressed: () async {
                  final qty = int.tryParse(qtyController.text);
                  if (qty == null || qty <= 0) return;

                  final rate = item == 'Tea' ? teaRate : coffeeRate;
                  if (rate <= 0) return;

                  final all = await Storage.getEntries();
                  all.putIfAbsent(widget.accountName, () => <Map<String, dynamic>>[]);

                  // 3. SAVE THE NAME
                  all[widget.accountName]!.add({
                    'item': item,
                    'qty': qty,
                    'amount': qty * rate,
                    'date': date.toIso8601String(),
                    'name': nameController.text.trim(), // Save name here
                  });

                  await Storage.saveEntries(all);
                  await _loadEntries();

                  if (!mounted) return;
                  Navigator.pop(context);
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Coloru.yel,
        title: Text(widget.accountName),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            color: Coloru.tea,
            child: Column(
              children: [
                const Text('Total Amount',
                    style: TextStyle(color: Colors.white)),
                const SizedBox(height: 6),
                Text(
                  '₹ ${totalAmount.toStringAsFixed(2)}',
                  style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                ),
              ],
            ),
          ),

          Expanded(
            child: entries.isEmpty
                ? const Center(child: Text('No entries'))
                : ListView.builder(
              itemCount: entries.length,
              itemBuilder: (_, i) {
                final e = entries[i];
                // Retrieve name, handle if it doesn't exist (old entries)
                final String personName = e['name'] ?? '';

                return Card(
                  child: ListTile(
                    // Main Title: Tea x 5
                    title: Text(
                      '${e['item']} × ${e['qty']}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),

                    // 4. DISPLAY NAME IN SUBTITLE
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (personName.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4.0, bottom: 2.0),
                            child: Text(
                              personName,
                              style: const TextStyle(
                                  color: Colors.black87,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500
                              ),
                            ),
                          ),
                        Text(
                          DateFormat('dd MMM yyyy')
                              .format(DateTime.parse(e['date'])),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),

                    isThreeLine: true, // Gives more space for the subtitle
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '₹ ${e['amount'].toStringAsFixed(2)}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete,
                              color: Colors.red),
                          onPressed: () async {
                            final all = await Storage.getEntries();
                            final list = all[widget.accountName]!;

                            int actualIndex = list.length - 1 - i;

                            list.removeAt(actualIndex);
                            await Storage.saveEntries(all);
                            await _loadEntries();
                          },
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
        backgroundColor: Coloru.yel,
        onPressed: _addEntry,
        child: const Icon(Icons.add),
      ),
    );
  }
}