import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class Storage {
  static const String _entriesKey = 'account_entries';
  static const String _teaRateKey = 'tea_rate';
  static const String _coffeeRateKey = 'coffee_rate';

  // ---------------- ACCOUNT ENTRIES ----------------
  static Future<Map<String, List<Map<String, dynamic>>>> getEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_entriesKey);
    if (raw == null) return {};

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map(
          (key, value) =>
          MapEntry(key, List<Map<String, dynamic>>.from(value)),
    );
  }

  static Future<void> saveEntries(
      Map<String, List<Map<String, dynamic>>> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_entriesKey, jsonEncode(data));
  }

  static Future<void> deleteAccount(String account) async {
    final data = await getEntries();
    data.remove(account);
    await saveEntries(data);
  }

  // ---------------- RATES ----------------
  static Future<void> saveRates(double teaRate, double coffeeRate) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_teaRateKey, teaRate);
    await prefs.setDouble(_coffeeRateKey, coffeeRate);
  }

  static Future<Map<String, double>> getRates() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'tea': prefs.getDouble(_teaRateKey) ?? 0,
      'coffee': prefs.getDouble(_coffeeRateKey) ?? 0,
    };
  }
}
