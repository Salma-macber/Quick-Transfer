import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const QuickTransferApp());

class QuickTransferApp extends StatelessWidget {
  const QuickTransferApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Quick Transfer',
        theme: ThemeData(
          colorSchemeSeed: Colors.teal,
          useMaterial3: true,
        ),
        home: const AccountScreen(),
      );
}

/// Base URL of your transfer landing page / deep link handler. Change this.
const String kLinkBase = 'https://pay.example.com/t';

class BankAccount {
  BankAccount({
    required this.holder,
    required this.bank,
    required this.accountNumber,
    this.swift = '',
  });

  final String holder;
  final String bank;
  final String accountNumber;
  final String swift;

  Map<String, String> toJson() => {
        'h': holder,
        'b': bank,
        'a': accountNumber,
        if (swift.isNotEmpty) 's': swift,
      };

  factory BankAccount.fromJson(Map<String, dynamic> j) => BankAccount(
        holder: j['h'] ?? '',
        bank: j['b'] ?? '',
        accountNumber: j['a'] ?? '',
        swift: j['s'] ?? '',
      );

  /// Quick link carrying the account details as a URL-safe payload.
  String quickLink({double? amount}) {
    final payload = base64Url.encode(utf8.encode(jsonEncode(toJson())));
    final q = {'d': payload, if (amount != null) 'amt': amount.toString()};
    return Uri.parse(kLinkBase).replace(queryParameters: q).toString();
  }
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _form = GlobalKey<FormState>();
  final _holder = TextEditingController();
  final _bank = TextEditingController();
  final _number = TextEditingController();
  final _swift = TextEditingController();
  final _amount = TextEditingController();
  String? _link;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString('account');
    if (raw == null) return;
    final a = BankAccount.fromJson(jsonDecode(raw));
    setState(() {
      _holder.text = a.holder;
      _bank.text = a.bank;
      _number.text = a.accountNumber;
      _swift.text = a.swift;
      _link = a.quickLink();
    });
  }

  Future<void> _generate() async {
    if (!_form.currentState!.validate()) return;
    final account = BankAccount(
      holder: _holder.text.trim(),
      bank: _bank.text.trim(),
      accountNumber: _number.text.replaceAll(RegExp(r'\s'), ''),
      swift: _swift.text.trim().toUpperCase(),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('account', jsonEncode(account.toJson()));
    setState(() => _link = account.quickLink(
        amount: double.tryParse(_amount.text.trim())));
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quick Transfer Link')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _holder,
                decoration: const InputDecoration(
                    labelText: 'Account holder name',
                    border: OutlineInputBorder()),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _bank,
                decoration: const InputDecoration(
                    labelText: 'Bank name', border: OutlineInputBorder()),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _number,
                decoration: const InputDecoration(
                    labelText: 'Account number / IBAN',
                    border: OutlineInputBorder()),
                validator: (v) {
                  final s = (v ?? '').replaceAll(RegExp(r'\s'), '');
                  if (s.isEmpty) return 'Required';
                  if (!RegExp(r'^[A-Za-z0-9]{8,34}$').hasMatch(s)) {
                    return '8-34 letters/digits';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _swift,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                    labelText: 'SWIFT / BIC (optional)',
                    border: OutlineInputBorder()),
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) return null;
                  return RegExp(r'^[A-Za-z]{6}[A-Za-z0-9]{2}([A-Za-z0-9]{3})?$')
                          .hasMatch(s)
                      ? null
                      : 'Invalid SWIFT/BIC';
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Requested amount (optional)',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _generate,
                icon: const Icon(Icons.link),
                label: const Text('Save account & generate quick link'),
              ),
              if (_link != null) ...[
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Your quick link',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        SelectableText(_link!),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                  ClipboardData(text: _link!));
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text('Link copied')));
                            },
                            icon: const Icon(Icons.copy),
                            label: const Text('Copy'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
