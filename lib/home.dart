import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:open_file/open_file.dart';
import 'colors.dart';
import 'account_detail.dart';
import 'storage.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<String> _accounts = [];

  double teaRate = 0.0;
  double coffeeRate = 0.0;

  final TextEditingController _accountController = TextEditingController();
  final TextEditingController _rateController = TextEditingController();

  bool isTeaSelected = true;

  @override
  void initState() {
    super.initState();
    _loadRates();
    _loadAccounts();
  }

  // ---------------- LOAD DATA ----------------
  Future<void> _loadAccounts() async {
    final data = await Storage.getEntries();
    setState(() {
      _accounts = data.keys.toList();
    });
  }

  Future<void> _loadRates() async {
    final rates = await Storage.getRates();
    setState(() {
      teaRate = rates['tea'] ?? 0.0;
      coffeeRate = rates['coffee'] ?? 0.0;
    });
  }

  @override
  void dispose() {
    _accountController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  // ---------------- PDF GENERATION LOGIC ----------------

  Future<void> _showDownloadDialog() async {
    DateTime startDate = DateTime.now().subtract(const Duration(days: 30));
    DateTime endDate = DateTime.now();
    String? selectedAccount = _accounts.isNotEmpty ? _accounts.first : null;

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Generate Report'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- Start Date ---
                    const Text('Start Date',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: startDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setDialogState(() => startDate = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 10, horizontal: 12),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(DateFormat('dd MMM yyyy').format(startDate)),
                            const Icon(Icons.calendar_today, size: 18),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),

                    // --- End Date ---
                    const Text('End Date',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: endDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setDialogState(() => endDate = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 10, horizontal: 12),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(DateFormat('dd MMM yyyy').format(endDate)),
                            const Icon(Icons.calendar_today, size: 18),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),

                    // --- Account Selector ---
                    const Text('Account Holder Name',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedAccount,
                          isExpanded: true,
                          hint: const Text("Select Account"),
                          items: _accounts.map((String value) {
                            return DropdownMenuItem<String>(
                              value: value,
                              child: Text(value),
                            );
                          }).toList(),
                          onChanged: (newValue) {
                            setDialogState(() {
                              selectedAccount = newValue;
                            });
                          },
                        ),
                      ),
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
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Coloru.blu,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    if (selectedAccount == null) return;
                    Navigator.pop(context); // Close dialog
                    await _generateAndOpenPDF(
                        selectedAccount!, startDate, endDate);
                  },
                  child: const Text('Download'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _generateAndOpenPDF(
      String accountName, DateTime start, DateTime end) async {
    final pdf = pw.Document();

    // 1. Fetch Local Data
    final allEntries = await Storage.getEntries();
    final accountEntries = allEntries[accountName] ?? [];

    // 2. Filter Data by Date Range
    final filteredEntries = accountEntries.where((entry) {
      final entryDate = DateTime.parse(entry['date']);
      return entryDate.isAfter(start.subtract(const Duration(days: 1))) &&
          entryDate.isBefore(end.add(const Duration(days: 1)));
    }).toList();

    // 3. Calculate Total
    double periodTotal = 0;
    for (var e in filteredEntries) {
      periodTotal += (e['amount'] as num).toDouble();
    }

    // 4. Create PDF Page
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Header
              pw.Header(
                level: 0,
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text("Service Report",
                        style: pw.TextStyle(
                            fontSize: 24, fontWeight: pw.FontWeight.bold)),
                    pw.Text(DateFormat('dd MMM yyyy').format(DateTime.now()),
                        style: const pw.TextStyle(color: PdfColors.grey)),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),

              // Account Details Box
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text("Name: $accountName",
                        style: pw.TextStyle(
                            fontSize: 16, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 5),
                    pw.Text(
                        "Date Range: ${DateFormat('dd MMM yyyy').format(start)} - ${DateFormat('dd MMM yyyy').format(end)}"),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),

              // --- DATA TABLE WITH NAME COLUMN ---
              pw.TableHelper.fromTextArray(
                // ADD 'Name' to headers
                headers: ['Date', 'Name', 'Item', 'Qty', 'Amount'],
                data: filteredEntries.map((e) {
                  final date = DateFormat('dd MMM yyyy')
                      .format(DateTime.parse(e['date']));
                  // Retrieve Name safely
                  final name = e['name'] ?? '-';

                  return [
                    date,
                    name, // Add name to row data
                    e['item'],
                    e['qty'].toString(),
                    e['amount'].toStringAsFixed(2),
                  ];
                }).toList(),
                border: null,
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
                rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300))),
                cellAlignments: {
                  0: pw.Alignment.centerLeft,  // Date
                  1: pw.Alignment.centerLeft,  // Name
                  2: pw.Alignment.centerLeft,  // Item
                  3: pw.Alignment.centerRight, // Qty
                  4: pw.Alignment.centerRight, // Amount
                },
                cellPadding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              ),

              pw.SizedBox(height: 20),
              pw.Divider(),

              // Footer Total
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Text("Grand Total: ",
                      style: pw.TextStyle(
                          fontSize: 18, fontWeight: pw.FontWeight.bold)),
                  pw.Text(periodTotal.toStringAsFixed(2),
                      style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.green900)),
                ],
              ),
            ],
          );
        },
      ),
    );

    // 5. Save and Open File
    try {
      final dir = await getTemporaryDirectory();
      final fileName = "${accountName}_Report_${DateTime.now().millisecondsSinceEpoch}.pdf";
      final file = File("${dir.path}/$fileName");

      await file.writeAsBytes(await pdf.save());

      await OpenFile.open(file.path);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error generating PDF: $e")),
      );
    }
  }

  // ---------------- UI & BOTTOM SHEETS ----------------

  void _showAddAccountSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Add Account',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _accountController,
              decoration: const InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Coloru.blu,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 48),
              ),
              onPressed: () async {
                final name = _accountController.text.trim();
                if (name.isEmpty) return;

                final all = await Storage.getEntries();
                all.putIfAbsent(name, () => <Map<String, dynamic>>[]);

                await Storage.saveEntries(all);
                await _loadAccounts();

                _accountController.clear();
                Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showRateSheet() {
    _rateController.text =
    isTeaSelected ? teaRate.toString() : coffeeRate.toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Set Rate',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 15),

              Row(
                children: [
                  _toggle('Tea', isTeaSelected, () {
                    setModalState(() {
                      isTeaSelected = true;
                      _rateController.text = teaRate.toString();
                    });
                  }),
                  _toggle('Coffee', !isTeaSelected, () {
                    setModalState(() {
                      isTeaSelected = false;
                      _rateController.text = coffeeRate.toString();
                    });
                  }),
                ],
              ),

              const SizedBox(height: 20),

              TextField(
                controller: _rateController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: const InputDecoration(
                  labelText: 'Rate',
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 20),

              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Coloru.blu,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                ),
                onPressed: () async {
                  final rate = double.tryParse(_rateController.text);
                  if (rate == null) return;

                  setState(() {
                    if (isTeaSelected) {
                      teaRate = rate;
                    } else {
                      coffeeRate = rate;
                    }
                  });

                  await Storage.saveRates(teaRate, coffeeRate);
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

  Widget _toggle(String text, bool selected, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? Coloru.yel : Colors.grey.shade200,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Center(
            child: Text(
              text,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: selected ? Colors.black : Colors.grey,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: Coloru.yel,
        title: const Text('Chai Wallah'),
        actions: [
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: _showDownloadDialog,
            tooltip: 'Download Report',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Accounts',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _accounts.isEmpty
                  ? const Center(child: Text('No accounts added'))
                  : ListView.builder(
                itemCount: _accounts.length,
                itemBuilder: (context, index) {
                  return Card(
                    child: ListTile(
                      title: Text(_accounts[index]),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () async {
                          await Storage.deleteAccount(_accounts[index]);
                          await _loadAccounts();
                        },
                      ),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AccountDetail(
                              accountName: _accounts[index],
                            ),
                          ),
                        );
                        _loadAccounts(); // refresh on back
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: 'add',
            backgroundColor: Coloru.yel,
            onPressed: _showAddAccountSheet,
            child: const Icon(Icons.person_add),
          ),
          const SizedBox(height: 12),
          FloatingActionButton(
            heroTag: 'rate',
            backgroundColor: Coloru.tea,
            onPressed: _showRateSheet,
            child: const Icon(Icons.coffee),
          ),
        ],
      ),
    );
  }
}