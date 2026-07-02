import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../database/database_helper.dart';
import '../utils/format.dart';
import 'monthly_report_screen.dart';

class ProfitHistoryScreen extends StatefulWidget {
  const ProfitHistoryScreen({super.key});

  @override
  State<ProfitHistoryScreen> createState() => _ProfitHistoryScreenState();
}

class _ProfitHistoryScreenState extends State<ProfitHistoryScreen> {
  List<Map<String, dynamic>> _history = [];
  bool _loading = true;

  double get _overallProfit => _history.fold<double>(
    0,
    (sum, item) => sum + ((item['net_profit'] as num?)?.toDouble() ?? 0),
  );

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final history = await DatabaseHelper.instance.getProfitHistory();
    if (!mounted) return;
    setState(() {
      _history = history;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFF5F8FC),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        appBar: AppBar(
          systemOverlayStyle: const SystemUiOverlayStyle(
            statusBarColor: Color(0xFFF5F8FC),
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            'Profit History',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _loadHistory,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      _buildOverallCard(),
                      const SizedBox(height: 18),
                      const Text(
                        'Monthly Profit',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF12304A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _history.isEmpty
                            ? 'No monthly profit records yet.'
                            : '${_history.length} month${_history.length == 1 ? '' : 's'} available. Tap a month to open its full report.',
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: Color(0xFF6A7E92),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (_history.isEmpty)
                        _buildEmptyState()
                      else
                        ..._history.map(_buildMonthCard),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildOverallCard() {
    final positive = _overallProfit >= 0;
    final accent = positive ? const Color(0xFF166534) : const Color(0xFFBA1A1A);
    final background = positive
        ? const Color(0xFFEFF9F1)
        : const Color(0xFFFFEFEC);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A001D3D),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Overall Profit',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: accent,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            formatCurrency(_overallProfit),
            style: TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w900,
              height: 1,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE6EEF8)),
      ),
      child: const Text(
        'Monthly profit history will appear here once payments or expenses are recorded.',
        style: TextStyle(fontSize: 15, height: 1.45, color: Color(0xFF5C7087)),
      ),
    );
  }

  Widget _buildMonthCard(Map<String, dynamic> item) {
    final month = DateTime.parse(item['month'] as String);
    final netProfit = (item['net_profit'] as num).toDouble();
    final totalExpenses = (item['total_expenses'] as num).toDouble();
    final collectedRent = (item['collected_rent'] as num).toDouble();
    final accent = netProfit >= 0
        ? const Color(0xFF166534)
        : const Color(0xFFBA1A1A);
    final badgeBg = netProfit >= 0
        ? const Color(0xFFEFF9F1)
        : const Color(0xFFFFEFEC);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MonthlyReportScreen(initialMonth: month),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFDDE8F4)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x08001D3D),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('MMMM yyyy').format(month),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF12304A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Collected ${formatCurrency(collectedRent)} • Expenses ${formatCurrency(totalExpenses)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6A7E92),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        netProfit >= 0 ? 'Profit' : 'Loss',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      formatCurrency(netProfit),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
