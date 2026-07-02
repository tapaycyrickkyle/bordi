import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../database/database_helper.dart';
import '../services/refresh_service.dart';
import '../utils/format.dart';
import '../widgets/app_feedback.dart';
import '../widgets/shimmer_loading.dart';
import 'payment_history_screen.dart';
import 'receipt_screen.dart';

class RoomDetailScreen extends StatefulWidget {
  final int roomId;
  final String roomName;
  final String heroTag;
  const RoomDetailScreen({
    super.key,
    required this.roomId,
    required this.roomName,
    required this.heroTag,
  });

  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends State<RoomDetailScreen> {
  List<Map<String, dynamic>> _boarders = [];
  List<Map<String, dynamic>> _filtered = [];
  final Map<int, Map<String, dynamic>?> _nextPayments = {};
  final Map<int, List<Map<String, dynamic>>> _deposits = {};
  Map<String, dynamic>? _roomData;
  DateTime? _selectedMonth;
  List<DateTime> _monthList = [];
  Map<String, Map<String, dynamic>> _monthSummaries = {};
  Map<int, Map<String, dynamic>> _boarderMonthPayments = {};
  final _searchController = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _rentCtrl = TextEditingController();
  final _depositCtrl = TextEditingController();
  final _advanceCtrl = TextEditingController();
  final _previousReadingCtrl = TextEditingController();
  final _currentReadingCtrl = TextEditingController();
  final _rateCtrl = TextEditingController();
  final Map<int, TextEditingController> _submeterAllocationCtrls = {};
  DateTime? _moveInDate;
  int? _editingId;
  bool _loading = true;
  bool _isLoadingBoarders = false;
  String _submeterSplitMode = 'equal_selected';
  Set<int> _selectedSubmeterBoarderIds = <int>{};
  List<DateTime> _submeterSetupMonths = [];
  bool _hasSavedSubmeterForMonth = false;

  DateTime get _submeterBillingMonth {
    final source = _selectedMonth ?? DateTime.now();
    return DateTime(source.year, source.month, 1);
  }

  String get _submeterBillingMonthLabel =>
      DateFormat('MMMM yyyy').format(_submeterBillingMonth);

  @override
  void initState() {
    super.initState();
    _loadBoarders();
    _searchController.addListener(_filterBoarders);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _nameCtrl.dispose();
    _rentCtrl.dispose();
    _depositCtrl.dispose();
    _advanceCtrl.dispose();
    _previousReadingCtrl.dispose();
    _currentReadingCtrl.dispose();
    _rateCtrl.dispose();
    for (final controller in _submeterAllocationCtrls.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadBoarders() async {
    if (_isLoadingBoarders) return;
    _isLoadingBoarders = true;
    final db = DatabaseHelper.instance;
    try {
      final room = await db.getRoom(widget.roomId);
      final boarders = await db.getBoardersByRoom(widget.roomId);
      _nextPayments.clear();
      _deposits.clear();
      for (final boarder in boarders) {
        final boarderId = boarder['id'] as int;
        await db.ensureMonthlyPayments(await db.database, boarderId);
        final payment = await db.getNextUnpaidPaymentForBoarder(boarderId);
        _nextPayments[boarderId] = payment;
        _deposits[boarderId] = await db.getDepositsForBoarder(boarderId);
      }
      final distinctMonths = await db.getDistinctPaymentMonthsForRoom(widget.roomId);
      final monthList = distinctMonths.isNotEmpty ? distinctMonths : [DateTime(DateTime.now().year, DateTime.now().month, 1)];
      final monthSummaries = <String, Map<String, dynamic>>{};
      for (final month in monthList) {
        final key = DateFormat('yyyy-MM').format(month);
        monthSummaries[key] = await db.getRoomMonthSummary(
          widget.roomId,
          month,
        );
      }
      Map<int, Map<String, dynamic>>? boarderMonthPayments;
      if (_selectedMonth != null) {
        boarderMonthPayments =
            await db.getBoarderPaymentDetailsForMonth(
              widget.roomId,
              _selectedMonth!,
            );
      }
      final setupMonths = await db.getRoomSubmeterSetupMonths(widget.roomId);
      final previousSubmeterCharge = await db.getRoomSubmeterChargeDetails(
        widget.roomId,
        DateTime(
          _submeterBillingMonth.year,
          _submeterBillingMonth.month - 1,
          1,
        ),
      );
      final submeterCharge = await db.getRoomSubmeterChargeDetails(
        widget.roomId,
        _submeterBillingMonth,
      );
      if (mounted) {
        _syncSubmeterControllers(boarders);
        _applySubmeterChargeState(
          submeterCharge,
          previousSubmeterCharge,
          boarders,
        );
        setState(() {
          _roomData = room;
          _boarders = boarders;
          _filtered = _selectedMonth != null && _boarderMonthPayments.isNotEmpty
              ? boarders.where((b) => _boarderMonthPayments.containsKey(b['id'] as int)).toList()
              : boarders;
          _monthList = monthList;
          _monthSummaries = monthSummaries;
          if (boarderMonthPayments != null) {
            _boarderMonthPayments = boarderMonthPayments;
          }
          _submeterSetupMonths = setupMonths;
          _hasSavedSubmeterForMonth = submeterCharge != null;
          _loading = false;
        });
      }
    } finally {
      _isLoadingBoarders = false;
    }
  }

  bool get _usesSubmeter =>
      ((_roomData?['uses_submeter'] ?? 0) as num).toInt() == 1;

  int get _selectedSubmeterCount => _submeterSplitMode == 'equal_selected'
      ? _boarders.length
      : _selectedSubmeterBoarderIds.length;

  double _parseMeterReading(String raw) {
    final digitsOnly = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return 0;
    return int.parse(digitsOnly) / 10;
  }

  String _formatMeterReadingInput(double value) {
    final scaled = (value * 10).round();
    return scaled.toString().padLeft(6, '0');
  }

  double get _previousReadingInput =>
      _parseMeterReading(_previousReadingCtrl.text);

  double get _currentReadingInput =>
      _parseMeterReading(_currentReadingCtrl.text);

  double get _rateInput => double.tryParse(_rateCtrl.text.trim()) ?? 0;

  double get _computedConsumption {
    final consumption = _currentReadingInput - _previousReadingInput;
    return consumption > 0 ? consumption : 0;
  }

  double get _computedSubmeterTotal => _computedConsumption * _rateInput;

  double get _currentSubmeterShare {
    if (!_usesSubmeter || _selectedSubmeterCount == 0) return 0;
    if (_submeterSplitMode != 'equal_selected') return 0;
    final total = _computedSubmeterTotal;
    if (total <= 0) return 0;
    return total / _selectedSubmeterCount;
  }

  Future<DateTime?> _firstMissingSubmeterMonth(
    List<Map<String, dynamic>> payments,
  ) async {
    if (!_usesSubmeter) return null;
    final db = DatabaseHelper.instance;
    final checkedMonths = <String>{};

    for (final payment in payments) {
      final dueDate = DateTime.parse(
        (payment['due_date'] as String).split('T')[0],
      );
      final month = DateTime(dueDate.year, dueDate.month, 1);
      final monthKey = DateFormat('yyyy-MM').format(month);
      if (!checkedMonths.add(monthKey)) continue;

      final charge = await db.getRoomSubmeterCharge(widget.roomId, month);
      final totalAmount = charge == null
          ? 0.0
          : ((charge['total_amount'] ?? 0) as num).toDouble();
      if (totalAmount <= 0) return month;
    }

    return null;
  }

  Future<List<Map<String, dynamic>>> _getSelectablePaymentsForSubmeter(
    List<Map<String, dynamic>> payments,
  ) async {
    if (!_usesSubmeter || payments.isEmpty) return payments;
    final db = DatabaseHelper.instance;
    final selectable = <Map<String, dynamic>>[];
    final checkedMonths = <String>{};

    for (final payment in payments) {
      final dueDate = DateTime.parse(
        (payment['due_date'] as String).split('T')[0],
      );
      final month = DateTime(dueDate.year, dueDate.month, 1);
      final monthKey = DateFormat('yyyy-MM').format(month);

      if (checkedMonths.add(monthKey)) {
        final charge = await db.getRoomSubmeterCharge(widget.roomId, month);
        final totalAmount = charge == null
            ? 0.0
            : ((charge['total_amount'] ?? 0) as num).toDouble();
        if (totalAmount <= 0) break;
      }

      selectable.add(payment);
    }

    return selectable;
  }

  void _showMissingSubmeterMessage(DateTime month) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Set the submeter total for ${DateFormat('MMMM yyyy').format(month)} before recording payment.',
          style: const TextStyle(color: Colors.white, fontSize: 15),
        ),
        backgroundColor: const Color(0xFF424754),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  void _syncSubmeterControllers(List<Map<String, dynamic>> boarders) {
    final validIds = boarders.map((b) => b['id'] as int).toSet();
    final staleIds = _submeterAllocationCtrls.keys
        .where((id) => !validIds.contains(id))
        .toList();
    for (final id in staleIds) {
      _submeterAllocationCtrls.remove(id)?.dispose();
    }
    for (final boarder in boarders) {
      final id = boarder['id'] as int;
      _submeterAllocationCtrls.putIfAbsent(id, () => TextEditingController());
    }
  }

  void _applySubmeterChargeState(
    Map<String, dynamic>? charge,
    Map<String, dynamic>? previousCharge,
    List<Map<String, dynamic>> boarders,
  ) {
    if (charge == null) {
      _submeterSplitMode =
          previousCharge?['split_mode'] as String? ?? 'equal_selected';
      _selectedSubmeterBoarderIds = boarders.map((b) => b['id'] as int).toSet();
      _previousReadingCtrl.text = previousCharge?['current_reading'] != null
          ? _formatMeterReadingInput(
              (previousCharge!['current_reading'] as num).toDouble(),
            )
          : '';
      _currentReadingCtrl.text = '';
      _rateCtrl.text = previousCharge?['rate_per_kwh'] != null
          ? _formatEditableAmount(
              (previousCharge!['rate_per_kwh'] as num).toDouble(),
            )
          : '';
      for (final boarder in boarders) {
        _submeterAllocationCtrls[boarder['id'] as int]?.text = '';
      }
      return;
    }

    _submeterSplitMode = charge['split_mode'] as String? ?? 'equal_selected';
    final hasReadingData =
        charge['current_reading'] != null ||
        charge['previous_reading'] != null ||
        charge['rate_per_kwh'] != null;
    _previousReadingCtrl.text = charge['previous_reading'] != null
        ? _formatMeterReadingInput(
            (charge['previous_reading'] as num).toDouble(),
          )
        : previousCharge?['current_reading'] != null
        ? _formatMeterReadingInput(
            (previousCharge!['current_reading'] as num).toDouble(),
          )
        : '';
    _currentReadingCtrl.text = charge['current_reading'] != null
        ? _formatMeterReadingInput(
            (charge['current_reading'] as num).toDouble(),
          )
        : '';
    _rateCtrl.text = charge['rate_per_kwh'] != null
        ? _formatEditableAmount((charge['rate_per_kwh'] as num).toDouble())
        : previousCharge?['rate_per_kwh'] != null
        ? _formatEditableAmount(
            (previousCharge!['rate_per_kwh'] as num).toDouble(),
          )
        : '';
    final allocations = (charge['allocations'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    _selectedSubmeterBoarderIds = allocations
        .map((row) => row['boarder_id'] as int)
        .toSet();
    for (final boarder in boarders) {
      final id = boarder['id'] as int;
      Map<String, dynamic>? row;
      for (final item in allocations) {
        if (item['boarder_id'] == id) {
          row = item;
          break;
        }
      }
      _submeterAllocationCtrls[id]?.text = row == null
          ? ''
          : _formatEditableAmount((row['assigned_amount'] as num).toDouble());
    }
  }

  void _markDataChanged() {
    RefreshService.markMany([RefreshTarget.rooms]);
  }

  String _formatEditableAmount(double value) {
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }

  Future<void> _saveCurrentMonthSubmeter() async {
    final wasUpdate = _hasSavedSubmeterForMonth;
    final previousReading = _previousReadingInput;
    final currentReading = _currentReadingInput;
    final ratePerKwh = _rateInput;
    final consumptionKwh = _computedConsumption;
    final totalAmount = _computedSubmeterTotal;
    final allocations = <int, double>{};
    final equalShareBoarderIds = _boarders
        .map((boarder) => boarder['id'] as int)
        .toSet();

    if (currentReading > 0 && currentReading < previousReading) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Current reading must be greater than or equal to previous reading.',
            style: TextStyle(color: Colors.white, fontSize: 15),
          ),
        ),
      );
      return;
    }

    if (totalAmount > 0) {
      final selectedBoarderIds = _submeterSplitMode == 'equal_selected'
          ? equalShareBoarderIds
          : _selectedSubmeterBoarderIds;
      if (selectedBoarderIds.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Select at least one boarder for the submeter split.',
              style: TextStyle(color: Colors.white, fontSize: 15),
            ),
          ),
        );
        return;
      }

      if (_submeterSplitMode == 'equal_selected') {
        final share = totalAmount / selectedBoarderIds.length;
        for (final boarderId in selectedBoarderIds) {
          allocations[boarderId] = share;
        }
      } else {
        var assignedTotal = 0.0;
        for (final boarderId in selectedBoarderIds) {
          final amount =
              double.tryParse(
                _submeterAllocationCtrls[boarderId]?.text.trim() ?? '',
              ) ??
              0;
          allocations[boarderId] = amount;
          assignedTotal += amount;
        }
        if ((assignedTotal - totalAmount).abs() > 0.01) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Assigned total ${formatCurrency(assignedTotal)} must match ${formatCurrency(totalAmount)}.',
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
            ),
          );
          return;
        }
      }
    }

    await DatabaseHelper.instance.saveRoomSubmeterCharge(
      widget.roomId,
      _submeterBillingMonth,
      previousReading,
      currentReading,
      ratePerKwh,
      0,
      consumptionKwh,
      totalAmount,
      _submeterSplitMode,
      allocations,
    );
    _markDataChanged();
    await _loadBoarders();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Submeter calculation ${wasUpdate ? 'updated' : 'saved'} for $_submeterBillingMonthLabel.',
          style: const TextStyle(color: Colors.white, fontSize: 15),
        ),
      ),
    );
  }

  Future<void> _openSubmeterModal() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          actionsOverflowDirection: VerticalDirection.down,
          actionsOverflowButtonSpacing: 8,
          title: const Text(
            'Submeter',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1C1C1C),
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: _buildSubmeterSection(
                onStateChanged: () {
                  setDialogState(() {});
                  setState(() {});
                },
              
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close', style: TextStyle(fontSize: 16)),
            ),
            FilledButton(
              onPressed: () async {
                await _saveCurrentMonthSubmeter();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
              ),
              child: Text(
                _hasSavedSubmeterForMonth ? 'Update Submeter' : 'Save Submeter',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _getPreviewCustomAssignedTotal() {
    var total = 0.0;
    for (final boarderId in _selectedSubmeterBoarderIds) {
      total +=
          double.tryParse(
            _submeterAllocationCtrls[boarderId]?.text.trim() ?? '',
          ) ??
          0;
    }
    return total;
  }

  void _filterBoarders() {
    final q = _searchController.text.toLowerCase();
    setState(
      () => _filtered = q.isEmpty
          ? _boarders
          : _boarders
                .where((b) => (b['name'] as String).toLowerCase().contains(q))
                .toList(),
    );
  }

  double _currentHeldAmount(int? boarderId, String type, String status) {
    if (boarderId == null) return 0;
    final deposits = _deposits[boarderId] ?? const <Map<String, dynamic>>[];
    return deposits
        .where((row) => row['type'] == type && row['status'] == status)
        .fold<double>(0, (sum, row) => sum + (row['amount'] as num).toDouble());
  }

  void _showForm({Map<String, dynamic>? boarder}) {
    _editingId = boarder?['id'];
    _nameCtrl.text = boarder?['name'] ?? '';
    _rentCtrl.text = boarder != null
        ? (boarder['monthly_rent'] as num).toInt().toString()
        : '';
    _advanceCtrl.text = _currentHeldAmount(
      _editingId,
      'advance',
      'available',
    ).toStringAsFixed(0);
    _depositCtrl.text = _currentHeldAmount(
      _editingId,
      'deposit',
      'held',
    ).toStringAsFixed(0);
    _moveInDate = boarder != null
        ? DateTime.parse(boarder['move_in_date'])
        : null;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          actionsOverflowDirection: VerticalDirection.down,
          actionsOverflowButtonSpacing: 8,
          title: Text(
            _editingId == null ? 'Add Boarder' : 'Edit Boarder',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1C1C1C),
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _field(
                    _nameCtrl,
                    'Name',
                    Icons.person_outline,
                    true,
                    inputFormatters: [_AllCapsFormatter()],
                  ),
                  const SizedBox(height: 16),
                  _field(
                    _rentCtrl,
                    'Monthly Rent',
                    Icons.monetization_on_outlined,
                    false,
                    type: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    prefixIcon: const SizedBox(
                      width: 20,
                      height: 20,
                      child: Center(
                        child: Text(
                          '\u20B1',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF424754),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _moveInDate ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                        builder: (context, child) {
                          final screenSize = MediaQuery.of(context).size;
                          final dialogWidth = screenSize.width > 444
                              ? 420.0
                              : screenSize.width - 24;
                          final dialogHeight = screenSize.height > 624
                              ? 560.0
                              : screenSize.height - 64;
                          return Theme(
                            data: Theme.of(context).copyWith(
                              datePickerTheme: DatePickerThemeData(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                            child: Center(
                              child: SizedBox(
                                width: dialogWidth,
                                height: dialogHeight,
                                child: child!,
                              ),
                            ),
                          );
                        },
                      );
                      if (picked != null) {
                        setDialogState(() => _moveInDate = picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Move-in Date',
                        prefixIcon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 20,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                      child: Text(
                        _moveInDate == null
                            ? 'Select date'
                            : DateFormat('MMMM d, yyyy').format(_moveInDate!),
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _field(
                    _advanceCtrl,
                    _editingId == null
                        ? 'Advance (optional)'
                        : 'Advance available',
                    Icons.credit_card_outlined,
                    false,
                    type: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    prefixIcon: const SizedBox(
                      width: 20,
                      height: 20,
                      child: Center(
                        child: Text(
                          '\u20B1',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF424754),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _field(
                    _depositCtrl,
                    _editingId == null ? 'Deposit (optional)' : 'Deposit held',
                    Icons.savings_outlined,
                    false,
                    type: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    prefixIcon: const SizedBox(
                      width: 20,
                      height: 20,
                      child: Center(
                        child: Text(
                          '\u20B1',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF424754),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(fontSize: 16)),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
              ),
              onPressed: () async {
                if (_nameCtrl.text.isNotEmpty &&
                    _rentCtrl.text.isNotEmpty &&
                    _moveInDate != null) {
                  final db = DatabaseHelper.instance;
                  final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
                  final boarderName = _nameCtrl.text.toUpperCase();
                  List<Map<String, dynamic>>? receiptPayments;
                  final Map<String, dynamic> data = {
                    'name': boarderName,
                    'room_id': widget.roomId,
                    'monthly_rent': double.parse(_rentCtrl.text),
                    'move_in_date': _moveInDate!.toIso8601String().split(
                      'T',
                    )[0],
                    'is_active': 1,
                  };
                  final advanceAmount = double.tryParse(_advanceCtrl.text) ?? 0;
                  final depositAmount = double.tryParse(_depositCtrl.text) ?? 0;
                  if (_editingId == null) {
                    final boarderId = await db.insertBoarder(data);
                    final moveInDate = data['move_in_date'] as String;
                    if (advanceAmount > 0) {
                      await db.addDeposit(
                        boarderId,
                        'advance',
                        advanceAmount,
                        today,
                      );
                    }
                    if (depositAmount > 0) {
                      await db.addDeposit(
                        boarderId,
                        'deposit',
                        depositAmount,
                        today,
                      );
                    }
                    final payments = await db.getPaymentsForBoarder(boarderId);
                    receiptPayments = payments
                        .where(
                          (payment) =>
                              payment['due_date'] == moveInDate &&
                              payment['paid_date'] != null,
                        )
                        .map((payment) => Map<String, dynamic>.from(payment))
                        .toList();
                  } else {
                    data['id'] = _editingId;
                    await db.updateBoarder(data);
                    await db.setBoarderHeldFundAmount(
                      _editingId!,
                      'advance',
                      advanceAmount,
                      today,
                    );
                    await db.setBoarderHeldFundAmount(
                      _editingId!,
                      'deposit',
                      depositAmount,
                      today,
                    );
                  }
                  _markDataChanged();
                  Navigator.pop(ctx);
                  await _loadBoarders();
                  if (_editingId == null &&
                      receiptPayments != null &&
                      receiptPayments!.isNotEmpty &&
                      mounted) {
                    Navigator.of(context, rootNavigator: true)
                        .push(
                          MaterialPageRoute(
                            builder: (_) => ReceiptScreen(
                              payments: receiptPayments!,
                              boarderName: boarderName,
                              roomName: widget.roomName,
                            ),
                          ),
                        )
                        .then((_) => _loadBoarders());
                  }
                }
              },
              child: const Text('Save', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String label,
    IconData icon,
    bool autofocus, {
    TextInputType type = TextInputType.text,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    Widget? prefixIcon,
  }) {
    return TextFormField(
      controller: ctrl,
      autofocus: autofocus,
      keyboardType: type,
      textCapitalization: capitalization,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: prefixIcon ?? Icon(icon, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
    );
  }

  Future<void> _deleteBoarder(int id, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        actionsOverflowDirection: VerticalDirection.down,
        actionsOverflowButtonSpacing: 8,
        title: const Text(
          'Delete Boarder',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1C1C1C),
          ),
        ),
        content: Text(
          'Remove $name and all their payment records?',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(fontSize: 16)),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFBA1A1A),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(fontSize: 16, color: Colors.white),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await DatabaseHelper.instance.deleteBoarder(id);
      _markDataChanged();
      _loadBoarders();
    }
  }

  Future<void> _recordPaymentForBoarder(
    int boarderId,
    String boarderName,
  ) async {
    HapticFeedback.mediumImpact();
    final db = DatabaseHelper.instance;
    final month = _selectedMonth;
    if (month == null) return;
    final firstDay = DateTime(month.year, month.month, 1);
    final lastDay = DateTime(month.year, month.month + 1, 0);
    final fmt = DateFormat('yyyy-MM-dd');
    final rawDb = await db.database;
    final payments = await rawDb.query(
      'payments',
      where: 'boarder_id = ? AND due_date >= ? AND due_date <= ? AND paid_date IS NULL',
      whereArgs: [boarderId, fmt.format(firstDay), fmt.format(lastDay)],
    );
    if (payments.isEmpty) return;
    final paymentIds = payments.map((p) => p['id'] as int).toList();
    final totalAmount = payments.fold<double>(
      0, (sum, p) => sum + (p['amount'] as num).toDouble(),
    );
    final monthLabel = DateFormat('MMMM d, yyyy').format(month);

    final amountGivenController = TextEditingController();
    double? amountGiven;
    double? change;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        double localAmountGiven = 0;
        double localChange = 0;

        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 24,
            ),
            titlePadding: EdgeInsets.zero,
            contentPadding: const EdgeInsets.fromLTRB(28, 28, 28, 20),
            actionsPadding: const EdgeInsets.fromLTRB(28, 8, 28, 16),
            title: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF007DFF), Color(0xFF0B5FE8)],
                ),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    boarderName.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB8D4FF),
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    formatCurrency(totalAmount),
                    style: const TextStyle(
                      fontSize: 44,
                      fontWeight: FontWeight.w800,
                      height: 1,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      monthLabel,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _profileRow('Boarder', boarderName),
                const SizedBox(height: 18),
                const Divider(height: 1, color: Color(0xFFE3EBF3)),
                const SizedBox(height: 18),
                _profileRow('Billing month', monthLabel),
                const SizedBox(height: 18),
                const Divider(height: 1, color: Color(0xFFE3EBF3)),
                const SizedBox(height: 18),
                _profileRow(
                  'Amount due',
                  formatCurrency(totalAmount),
                  valueColor: const Color(0xFF12304A),
                ),
                const SizedBox(height: 24),
                const Divider(height: 1, color: Color(0xFFE3EBF3)),
                const SizedBox(height: 20),
                TextField(
                  controller: amountGivenController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Amount Given',
                    hintText: '0.00',
                    prefixText: 'P ',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: Color(0xFF007DFF),
                        width: 2,
                      ),
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF5F8FC),
                  ),
                  onChanged: (value) {
                    setDialogState(() {
                      localAmountGiven = double.tryParse(value) ?? 0;
                      localChange = localAmountGiven - totalAmount;
                    });
                  },
                ),
                if (amountGivenController.text.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: localChange >= 0
                          ? const Color(0xFFE8F8EF)
                          : const Color(0xFFFFEBEE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          localChange >= 0
                              ? Icons.check_circle_rounded
                              : Icons.error_rounded,
                          size: 20,
                          color: localChange >= 0
                              ? const Color(0xFF2E7D32)
                              : const Color(0xFFC62828),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          localChange >= 0
                              ? 'Change: ${formatCurrency(localChange)}'
                              : 'Short by ${formatCurrency(localChange.abs())}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: localChange >= 0
                                ? const Color(0xFF2E7D32)
                                : const Color(0xFFC62828),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF6A7E92),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: localAmountGiven >= totalAmount
                      ? const Color(0xFF007DFF)
                      : const Color(0xFFB0BEC5),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 16,
                  ),
                  elevation: 0,
                ),
                onPressed: localAmountGiven >= totalAmount
                    ? () {
                        amountGiven = localAmountGiven;
                        change = localChange;
                        Navigator.pop(ctx, true);
                      }
                    : null,
                child: const Text(
                  'Confirm Payment',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed != true) return;
    final paidDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final paid = await db.recordBulkPayments(
      paymentIds,
      boarderId,
      paidDate,
      true,
      'Confirmed via checkboxes',
      amountGiven: amountGiven,
      change: change,
    );
    _markDataChanged();
    _loadBoarders();
    if (mounted) {
      Navigator.of(context, rootNavigator: true)
          .push(
            MaterialPageRoute(
              builder: (_) => ReceiptScreen(
                payments: paid,
                boarderName: boarderName,
                roomName: widget.roomName,
                amountGiven: amountGiven,
                change: change,
              ),
            ),
          )
          .then((_) => _loadBoarders());
    }
  }

  Future<void> _applyHeldFundForBoarder(
    int boarderId,
    String boarderName,
    String fundType,
  ) async {
    HapticFeedback.mediumImpact();
    final db = DatabaseHelper.instance;
    final month = _selectedMonth;
    if (month == null) return;
    final firstDay = DateTime(month.year, month.month, 1);
    final lastDay = DateTime(month.year, month.month + 1, 0);
    final fmt = DateFormat('yyyy-MM-dd');
    final rawDb = await db.database;
    final payments = await rawDb.query(
      'payments',
      where: 'boarder_id = ? AND due_date >= ? AND due_date <= ? AND paid_date IS NULL',
      whereArgs: [boarderId, fmt.format(firstDay), fmt.format(lastDay)],
    );
    if (payments.isEmpty) return;
    final paymentIds = payments.map((p) => p['id'] as int).toList();
    final totalAmount = payments.fold<double>(
      0, (sum, p) => sum + (p['amount'] as num).toDouble(),
    );
    final available = fundType == 'advance'
        ? await db.getAvailableAdvanceBalance(boarderId)
        : await db.getAvailableDepositBalance(boarderId);
    if (available <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              fundType == 'advance'
                  ? 'No advance balance available.'
                  : 'No deposit balance available.',
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
            backgroundColor: const Color(0xFF424754),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        );
      }
      return;
    }
    final fundUsed = totalAmount > available ? available : totalAmount;
    final remainingToCollect = totalAmount > available ? totalAmount - available : 0.0;
    final isAdvance = fundType == 'advance';
    final actionLabel = isAdvance ? 'Apply Advance' : 'Apply Deposit';
    final monthLabel = DateFormat('MMMM d, yyyy').format(month);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 24,
        ),
        titlePadding: EdgeInsets.zero,
        contentPadding: const EdgeInsets.fromLTRB(28, 28, 28, 20),
        actionsPadding: const EdgeInsets.fromLTRB(28, 8, 28, 16),
        title: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
          decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: const [Color(0xFF007DFF), Color(0xFF0B5FE8)],
              ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                boarderName.toUpperCase(),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFB8D4FF),
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                formatCurrency(totalAmount),
                style: const TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  height: 1,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  monthLabel,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _profileRow('Boarder', boarderName),
            const SizedBox(height: 18),
            const Divider(height: 1, color: Color(0xFFE3EBF3)),
            const SizedBox(height: 18),
            _profileRow('Billing month', monthLabel),
            const SizedBox(height: 18),
            const Divider(height: 1, color: Color(0xFFE3EBF3)),
            const SizedBox(height: 18),
            _profileRow('Amount due', formatCurrency(totalAmount)),
            const SizedBox(height: 18),
            const Divider(height: 1, color: Color(0xFFE3EBF3)),
            const SizedBox(height: 18),
            _profileRow(
              isAdvance ? 'Advance available' : 'Deposit available',
              formatCurrency(available),
            ),
            const SizedBox(height: 18),
            const Divider(height: 1, color: Color(0xFFE3EBF3)),
            const SizedBox(height: 18),
            _profileRow(
              isAdvance ? 'Advance used' : 'Deposit used',
              formatCurrency(fundUsed),
            ),
            if (remainingToCollect > 0) ...[
              const SizedBox(height: 18),
              const Divider(height: 1, color: Color(0xFFE3EBF3)),
              const SizedBox(height: 18),
              _profileRow(
                'Remaining to collect',
                formatCurrency(remainingToCollect),
                valueColor: const Color(0xFFBA1A1A),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF6A7E92),
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 14,
              ),
            ),
            child: const Text(
              'Cancel',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF007DFF),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 28,
                vertical: 16,
              ),
              elevation: 0,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              actionLabel,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final paidDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final paid = await db.applyHeldFundToPayments(
      paymentIds,
      fundType,
      paidDate,
      notes: fundType == 'advance'
          ? 'Advance applied; remaining balance may be collected in person'
          : 'Deposit applied; remaining balance may be collected in person',
    );
    if (paid.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'No selected month could be recorded.',
              style: TextStyle(color: Colors.white, fontSize: 15),
            ),
            backgroundColor: const Color(0xFFBA1A1A),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        );
      }
      return;
    }

    _markDataChanged();
    await _loadBoarders();
    if (mounted) {
      Navigator.of(context, rootNavigator: true)
          .push(
            MaterialPageRoute(
              builder: (_) => ReceiptScreen(
                payments: paid,
                boarderName: boarderName,
                roomName: widget.roomName,
              ),
            ),
          )
          .then((_) => _loadBoarders());
    }
  }

  Future<void> _handleBoarderMenuSelection(
    String value,
    Map<String, dynamic> boarder,
  ) async {
    switch (value) {
      case 'history':
        await Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute(
            builder: (_) => PaymentHistoryScreen(
              boarderId: boarder['id'] as int,
              boarderName: boarder['name'] as String,
            ),
          ),
        );
        if (mounted) {
          _loadBoarders();
        }
        break;
      case 'advance':
        await _applyHeldFundForBoarder(
          boarder['id'] as int,
          boarder['name'] as String,
          'advance',
        );
        break;
      case 'deposit':
        await _applyHeldFundForBoarder(
          boarder['id'] as int,
          boarder['name'] as String,
          'deposit',
        );
        break;
      case 'edit':
        _showForm(boarder: boarder);
        break;
      case 'move_out':
        await _deactivateBoarder(
          boarder['id'] as int,
          boarder['name'] as String,
        );
        break;
      case 'delete':
        await _deleteBoarder(boarder['id'] as int, boarder['name'] as String);
        break;
    }
  }

  Widget _boarderActionsMenu(ColorScheme cs, Map<String, dynamic> boarder) {
    return PopupMenuButton<String>(
      tooltip: 'More actions',
      color: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      offset: const Offset(0, 8),
      icon: Container(
        height: 36,
        width: 36,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F7FB),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.more_horiz, size: 20, color: Color(0xFF5F6877)),
      ),
      onSelected: (value) => _handleBoarderMenuSelection(value, boarder),
      itemBuilder: (context) => [
        const PopupMenuItem<String>(
          value: 'history',
          child: _BoarderMenuItem(
            icon: Icons.history,
            label: 'History',
            color: Color(0xFF44556A),
          ),
        ),
        PopupMenuItem<String>(
          value: 'advance',
          enabled: _boarderMonthPayments[boarder['id']]?['is_paid'] != true &&
              _currentHeldAmount(boarder['id'], 'advance', 'available') > 0,
          child: _BoarderMenuItem(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Use Advance',
            color: _boarderMonthPayments[boarder['id']]?['is_paid'] != true &&
                    _currentHeldAmount(boarder['id'], 'advance', 'available') > 0
                ? const Color(0xFF0057B8)
                : const Color(0xFFB0BEC5),
          ),
        ),
        PopupMenuItem<String>(
          value: 'deposit',
          enabled: _boarderMonthPayments[boarder['id']]?['is_paid'] != true &&
              _currentHeldAmount(boarder['id'], 'deposit', 'held') > 0,
          child: _BoarderMenuItem(
            icon: Icons.shield_outlined,
            label: 'Use Deposit',
            color: _boarderMonthPayments[boarder['id']]?['is_paid'] != true &&
                    _currentHeldAmount(boarder['id'], 'deposit', 'held') > 0
                ? const Color(0xFF166534)
                : const Color(0xFFB0BEC5),
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'edit',
          child: _BoarderMenuItem(
            icon: Icons.edit_outlined,
            label: 'Edit',
            color: Color(0xFF44556A),
          ),
        ),
        const PopupMenuItem<String>(
          value: 'move_out',
          child: _BoarderMenuItem(
            icon: Icons.logout,
            label: 'Move Out',
            color: Color(0xFF924700),
          ),
        ),
        PopupMenuItem<String>(
          value: 'delete',
          child: _BoarderMenuItem(
            icon: Icons.delete_outline,
            label: 'Delete',
            color: cs.error,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFF5F8FC),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: PopScope(
        canPop: _selectedMonth == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _selectedMonth != null) {
            setState(() {
              _selectedMonth = null;
              _boarderMonthPayments = {};
              _filtered = List.from(_boarders);
            });
          }
        },
        child: Scaffold(
        appBar: AppBar(
          systemOverlayStyle: const SystemUiOverlayStyle(
            statusBarColor: Color(0xFFF5F8FC),
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _selectedMonth != null
                ? () {
                    setState(() {
                      _selectedMonth = null;
                      _boarderMonthPayments = {};
                      _filtered = List.from(_boarders);
                    });
                  }
                : () => Navigator.pop(context),
          ),
          title: Text(
            _selectedMonth != null
                ? DateFormat('MMMM yyyy').format(_selectedMonth!)
                : widget.roomName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Colors.white,
              fontSize: 23,
            ),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: _loading
              ? _buildShimmer()
              : _selectedMonth != null
                  ? _buildBoarderView(cs)
                  : _buildMonthView(cs),
        ),
        floatingActionButton: _selectedMonth == null
            ? FloatingActionButton.extended(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  _showForm();
                },
                backgroundColor: cs.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text(
                  'Add Boarder',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              )
            : null,
        ),
        ),
      );
  }

  Widget _buildMonthView(ColorScheme cs) {
    return RefreshIndicator(
      onRefresh: () async {
        HapticFeedback.lightImpact();
        await _loadBoarders();
      },
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Select a billing month to view boarders and payment status.',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...(_monthList.map(
                    (month) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildMonthCard(cs, month),
                    ),
                  )),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(height: 92),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthCard(ColorScheme cs, DateTime month) {
    final key = DateFormat('yyyy-MM').format(month);
    final summary = _monthSummaries[key];
    final paidCount = (summary?['paid_count'] as num?)?.toInt() ?? 0;
    final unpaidCount =
        (summary?['unpaid_count'] as num?)?.toInt() ?? 0;
    final totalExpected =
        (summary?['total_expected'] as num?)?.toDouble() ?? 0;
    final totalCollected =
        (summary?['total_collected'] as num?)?.toDouble() ?? 0;
    final allPaid = unpaidCount == 0 && totalExpected > 0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _selectMonth(month),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          DateFormat('MMMM yyyy').format(month),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF12304A),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: allPaid
                                ? const Color(0xFFDDF7E8)
                                : unpaidCount > 0
                                    ? const Color(0xFFFFECE8)
                                    : const Color(0xFFE5F1FF),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            allPaid
                                ? 'All paid'
                                : unpaidCount > 0
                                    ? '$unpaidCount unpaid'
                                    : 'No boarders',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: allPaid
                                  ? const Color(0xFF0A6A34)
                                  : unpaidCount > 0
                                      ? const Color(0xFF93000A)
                                      : const Color(0xFF004B99),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          '$paidCount paid',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0A6A34),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Text(
                          formatCurrency(totalCollected),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF12304A),
                          ),
                        ),
                        Text(
                          ' / ${formatCurrency(totalExpected)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF6A7E92),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF607080),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBoarderView(ColorScheme cs) {
    return RefreshIndicator(
      onRefresh: () async {
        HapticFeedback.lightImpact();
        await _loadBoarders();
      },
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                children: [
                  _buildSearchField(),
                  if (_usesSubmeter) ...[
                    const SizedBox(height: 14),
                    _buildSubmeterButton(),
                  ],
                ],
              ),
            ),
          ),
          if (_filtered.isEmpty)
            SliverFillRemaining(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 96),
                child: _buildEmptyState(),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 92),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) => _buildMonthBoarderCard(cs, _filtered[i]),
                  childCount: _filtered.length,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _selectMonth(DateTime month) async {
    final db = DatabaseHelper.instance;
    final boarderPayments =
        await db.getBoarderPaymentDetailsForMonth(
          widget.roomId,
          month,
        );
    if (!mounted) return;
    setState(() {
      _selectedMonth = month;
      _boarderMonthPayments = boarderPayments;
      _filtered = _boarders
          .where((b) => boarderPayments.containsKey(b['id'] as int))
          .toList();
      _searchController.clear();
    });
  }

  Widget _buildMonthBoarderCard(ColorScheme cs, Map<String, dynamic> b) {
    final boarderId = b['id'] as int;
    final monthPayment = _boarderMonthPayments[boarderId];
    final isPaid = monthPayment?['is_paid'] == true;
    final amount = (monthPayment?['amount'] as num?)?.toDouble() ?? 0;
    final baseRent = (b['monthly_rent'] as num).toDouble();
    final submeterShare =
        (monthPayment?['submeter_share_amount'] as num?)?.toDouble() ?? 0;
    final dueDateStr = monthPayment?['due_date'] as String?;
    final dueDateLabel = dueDateStr != null
        ? DateFormat('MMM d, yyyy').format(DateTime.parse(dueDateStr))
        : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDDE8F4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08001D3D),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _showProfile(b),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  b['name'] as String,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF12304A),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isPaid
                                      ? const Color(0xFFDDF7E8)
                                      : const Color(0xFFFFECE8),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  isPaid ? 'Paid' : 'Unpaid',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isPaid
                                        ? const Color(0xFF0A6A34)
                                        : const Color(0xFF93000A),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text(
                                submeterShare > 0
                                    ? 'Base rent ${formatCurrency(baseRent)}'
                                    : 'Amount due ${formatCurrency(amount)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF2D4055),
                                ),
                              ),
                              if (dueDateLabel.isNotEmpty) ...[
                                const SizedBox(width: 10),
                                Text(
                                  '|',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w300,
                                    color: Color(0xFFB0BEC5),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Due $dueDateLabel',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF5C7087),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _boarderActionsMenu(cs, b),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: isPaid
                    ? null
                    : () => _recordPaymentForBoarder(
                      boarderId,
                      b['name'] as String,
                    ),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0A6A34),
                  disabledBackgroundColor: const Color(0xFFB0BEC5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  minimumSize: const Size.fromHeight(44),
                ),
                child: Text(
                  isPaid ? 'Paid' : 'Record Payment',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDDE8F4)),
      ),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Search boarders',
          prefixIcon: const Icon(
            Icons.search,
            size: 20,
            color: Color(0xFF607080),
          ),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    _searchController.clear();
                    _filterBoarders();
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Color(0xFF607080),
                  ),
                ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0x00000000)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0x00000000)),
          ),
        ),
      ),
    );
  }

  Widget _buildSubmeterSection({
    required VoidCallback onStateChanged,
  }) {
    final share = _currentSubmeterShare;
    final customAssignedTotal = _getPreviewCustomAssignedTotal();
    final computedTotal = _computedSubmeterTotal;
    final consumptionKwh = _computedConsumption;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF7FAFD),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Consumption',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF5C7087),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${_formatEditableAmount(consumptionKwh)} kWh',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF12304A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Divider(height: 1, color: Color(0xFFE3EBF3)),
              const SizedBox(height: 6),
              Text(
                formatCurrency(computedTotal),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1,
                  color: Color(0xFF166534),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF7FAFD),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Submeter calculator for $_submeterBillingMonthLabel',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF12304A),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Enter readings and the app will compute the monthly electric charge automatically.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6E8195),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _previousReadingCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Previous reading',
                  hintText: 'Example: 037470',
                  prefixIcon: Icon(Icons.history_rounded),
                ),
                onChanged: (_) => onStateChanged(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _currentReadingCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Current reading',
                  hintText: 'Example: 038266',
                  prefixIcon: Icon(Icons.speed_rounded),
                ),
                onChanged: (_) => onStateChanged(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _rateCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Rate per kWh',
                  prefixIcon: Icon(Icons.bolt_outlined),
                ),
                onChanged: (_) => onStateChanged(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Equal share by default',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6A7E92),
                ),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  final selected = _submeterSplitMode != 'custom';
                  _submeterSplitMode = selected ? 'custom' : 'equal_selected';
                  if (!selected) {
                    _selectedSubmeterBoarderIds = _boarders
                        .map((boarder) => boarder['id'] as int)
                        .toSet();
                  }
                  onStateChanged();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: _submeterSplitMode == 'custom'
                        ? const Color(0xFFE5F1FF)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _submeterSplitMode == 'custom'
                          ? const Color(0xFF007DFF)
                          : const Color(0xFFD7E3EF),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _submeterSplitMode == 'custom'
                            ? Icons.toggle_on_rounded
                            : Icons.toggle_off_outlined,
                        size: 18,
                        color: _submeterSplitMode == 'custom'
                            ? const Color(0xFF007DFF)
                            : const Color(0xFF607080),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Custom split',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _submeterSplitMode == 'custom'
                              ? const Color(0xFF007DFF)
                              : const Color(0xFF44556A),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF7FAFD),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _submeterSplitMode == 'equal_selected'
                          ? 'Equal share preview'
                          : 'Assigned total preview',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF5C7087),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _submeterSplitMode == 'equal_selected'
                          ? '$_selectedSubmeterCount selected boarder${_selectedSubmeterCount == 1 ? '' : 's'}'
                          : 'Selected boarders: $_selectedSubmeterCount',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF7A8EA5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _submeterSplitMode == 'equal_selected'
                    ? formatCurrency(share)
                    : '${formatCurrency(customAssignedTotal)} / ${formatCurrency(computedTotal)}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF12304A),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_submeterSplitMode == 'custom')
          ..._boarders.map((boarder) {
            final boarderId = boarder['id'] as int;
            final selected = _selectedSubmeterBoarderIds.contains(boarderId);
            final monthlyRent = (boarder['monthly_rent'] as num).toDouble();
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                decoration: BoxDecoration(
                  color: selected ? const Color(0xFFEFF6FF) : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: selected
                      ? const [
                          BoxShadow(
                            color: Color(0x12007DFF),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ]
                      : null,
                  border: Border.all(
                    color: selected
                        ? const Color(0xFF007DFF)
                        : const Color(0xFFE6EEF8),
                  ),
                ),
                child: Column(
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          if (selected) {
                            _selectedSubmeterBoarderIds.remove(boarderId);
                          } else {
                            _selectedSubmeterBoarderIds.add(boarderId);
                          }
                          onStateChanged();
                        },
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 64),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Checkbox(
                                value: selected,
                                onChanged: (value) {
                                  if (value == true) {
                                    _selectedSubmeterBoarderIds.add(boarderId);
                                  } else {
                                    _selectedSubmeterBoarderIds.remove(
                                      boarderId,
                                    );
                                  }
                                  onStateChanged();
                                },
                                activeColor: const Color(0xFF007DFF),
                                visualDensity: const VisualDensity(
                                  horizontal: -4,
                                  vertical: -4,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      boarder['name'] as String,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF12304A),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Base rent ${formatCurrency(monthlyRent)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF555555),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (_submeterSplitMode == 'equal_selected') ...[
                                const SizedBox(width: 10),
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      selected
                                          ? formatCurrency(share)
                                          : formatCurrency(0),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF007DFF),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_submeterSplitMode == 'custom' && selected) ...[
                    const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: TextFormField(
                          controller: _submeterAllocationCtrls[boarderId],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d{0,2}'),
                            ),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Assigned submeter share',
                            prefixIcon: Icon(Icons.calculate_outlined),
                          ),
                          onChanged: (_) => onStateChanged(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          })
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF7FAFD),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Submeter total will be divided equally among $_selectedSubmeterCount boarder${_selectedSubmeterCount == 1 ? '' : 's'} in this room.',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6A7E92),
              ),
            ),
          ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _buildSubmeterButton() {
    final share = _currentSubmeterShare;
    final totalAmount = _computedSubmeterTotal;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _openSubmeterModal,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFD7E6F7)),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.bolt_outlined,
                  color: Color(0xFF007DFF),
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  totalAmount > 0
                      ? 'Submeter: ${formatCurrency(totalAmount)} total'
                      : 'Manage Submeter',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF12304A),
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: Color(0xFF607080),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return AppEmptyState(
      icon: Icons.person_outline,
      iconColor: const Color(0xFF007DFF),
      iconBackgroundColor: const Color(0xFFE5F1FF),
      title: _searchController.text.isEmpty
          ? 'No boarders yet'
          : 'No matches found',
      message: _searchController.text.isEmpty
          ? 'Add the first boarder to start tracking rent in this room.'
          : 'Try a different name or clear the search field.',
      action: _searchController.text.isEmpty
          ? FilledButton.icon(
              onPressed: () {
                HapticFeedback.lightImpact();
                _showForm();
              },
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Add Boarder'),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildShimmer() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        shimmerCard(height: 180),
        const SizedBox(height: 18),
        shimmerCard(height: 56),
        const SizedBox(height: 18),
        ...List.generate(
          4,
          (_) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: shimmerCard(height: 180),
          ),
        ),
      ],
    );
  }

  void _showProfile(Map<String, dynamic> b) {
    final deposits = _deposits[b['id']] ?? [];
    final adv = deposits
        .where((d) => d['type'] == 'advance' && d['status'] == 'available')
        .toList();
    final dep = deposits
        .where((d) => d['type'] == 'deposit' && d['status'] == 'held')
        .toList();
    final returnedAdvance = deposits
        .where((d) => d['type'] == 'advance' && d['status'] == 'returned')
        .toList();
    final ref = deposits
        .where((d) => d['type'] == 'deposit' && d['status'] == 'refunded')
        .toList();
    final advanceAvailable = adv.fold<double>(
      0,
      (sum, row) => sum + (row['amount'] as num).toDouble(),
    );
    final depositHeld = dep.fold<double>(
      0,
      (sum, row) => sum + (row['amount'] as num).toDouble(),
    );
    final returnedAdvanceTotal = returnedAdvance.fold<double>(
      0,
      (sum, row) => sum + ((row['refund_amount'] as num?)?.toDouble() ?? 0),
    );
    final refundedDepositTotal = ref.fold<double>(
      0,
      (sum, row) => sum + ((row['refund_amount'] as num?)?.toDouble() ?? 0),
    );
    final nextPayment = _nextPayments[b['id']];
    final baseRent = (b['monthly_rent'] as num).toDouble();
    final nextSubmeterShare =
        ((nextPayment?['submeter_share_amount'] ?? 0) as num).toDouble();
    final nextTotalDue = nextPayment != null
        ? (nextPayment['amount'] as num).toDouble()
        : baseRent;
    final moveIn = DateFormat(
      'MMMM d, yyyy',
    ).format(DateTime.parse(b['move_in_date'] as String));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        actionsOverflowDirection: VerticalDirection.down,
        actionsOverflowButtonSpacing: 8,
        title: Text(
          b['name'] as String,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1C1C1C),
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7FAFD),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    _profileRow('Room', widget.roomName),
                    const SizedBox(height: 10),
                    _profileRow('Base rent', formatCurrency(baseRent)),
                    if (_usesSubmeter) ...[
                      const SizedBox(height: 10),
                      _profileRow(
                        'Next submeter share',
                        formatCurrency(nextSubmeterShare),
                      ),
                      const SizedBox(height: 10),
                      _profileRow(
                        'Next total rent due',
                        formatCurrency(nextTotalDue),
                      ),
                    ],
                    const SizedBox(height: 10),
                    _profileRow('Move-in Date', moveIn),
                  ],
                ),
              ),
              if (adv.isNotEmpty ||
                  dep.isNotEmpty ||
                  ref.isNotEmpty ||
                  returnedAdvance.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text(
                  'Financial Details',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF6A7E92),
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (adv.isNotEmpty) ...[
                _moneyInfoBox(
                  'Advance available',
                  formatCurrency(advanceAvailable),
                  const Color(0xFFEAF3FF),
                  const Color(0xFF004395),
                ),
                const SizedBox(height: 10),
              ],
              if (dep.isNotEmpty) ...[
                _moneyInfoBox(
                  'Deposit held',
                  formatCurrency(depositHeld),
                  const Color(0xFFEEF9F0),
                  const Color(0xFF166534),
                ),
                const SizedBox(height: 10),
              ],
              if (returnedAdvance.isNotEmpty) ...[
                _moneyInfoBox(
                  'Advance returned',
                  formatCurrency(returnedAdvanceTotal),
                  const Color(0xFFF2F4F7),
                  const Color(0xFF5F6877),
                ),
                const SizedBox(height: 10),
              ],
              if (ref.isNotEmpty) ...[
                _moneyInfoBox(
                  'Deposit refunded',
                  formatCurrency(refundedDepositTotal),
                  const Color(0xFFF2F4F7),
                  const Color(0xFF5F6877),
                  note:
                      'Refunded on ${ref.first['refund_date'] != null ? DateFormat('MMMM d, yyyy').format(DateTime.parse(ref.first['refund_date'] as String)) : 'N/A'}',
                ),
              ],
              if (adv.isEmpty &&
                  dep.isEmpty &&
                  ref.isEmpty &&
                  returnedAdvance.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'No advance or deposit recorded',
                    style: TextStyle(
                      fontSize: 15,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close', style: TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );
  }

  Widget _moneyInfoBox(
    String label,
    String value,
    Color bg,
    Color valueColor, {
    String? note,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF5F6877),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: valueColor,
                  ),
                ),
              ),
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 6),
            Text(
              note,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6A7E92),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _profileRow(
    String label,
    String value, {
    Color valueColor = const Color(0xFF12304A),
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF5F6877),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _deactivateBoarder(int id, String name) async {
    final db = DatabaseHelper.instance;
    final advanceAvailable = await db.getAvailableAdvanceBalance(id);
    final depositHeld = await db.getAvailableDepositBalance(id);
    final unpaidRent = await db.getTotalUnpaidRent(id);
    final remainingHeldFunds = (advanceAvailable + depositHeld) - unpaidRent;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        actionsOverflowDirection: VerticalDirection.down,
        actionsOverflowButtonSpacing: 8,
        title: const Text(
          'Move Out Boarder',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1C1C1C),
          ),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF6F8FB),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    _depLine(
                      'Advance available',
                      formatCurrency(advanceAvailable),
                      const Color(0xFF004395),
                    ),
                    const SizedBox(height: 10),
                    _depLine(
                      'Deposit held',
                      formatCurrency(depositHeld),
                      const Color(0xFF166534),
                    ),
                    const SizedBox(height: 10),
                    _depLine(
                      'Unpaid rent',
                      '-${formatCurrency(unpaidRent)}',
                      const Color(0xFFBA1A1A),
                    ),
                    const SizedBox(height: 6),
                    const Divider(),
                    const SizedBox(height: 8),
                    Text(
                      remainingHeldFunds >= 0
                          ? 'Remaining held funds: ${formatCurrency(remainingHeldFunds)}'
                          : 'Outstanding balance: ${formatCurrency(-remainingHeldFunds)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: remainingHeldFunds >= 0
                            ? const Color(0xFF166534)
                            : const Color(0xFFBA1A1A),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(fontSize: 16)),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF924700),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Confirm Move Out',
              style: TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      await db.settleBoarderUnpaidPaymentsWithHeldFunds(id, today);
      await db.releaseAvailableAdvanceForBoarder(id, today);
      await db.refundHeldDepositsForBoarder(id, today);
      await db.deactivateBoarder(id);
      _markDataChanged();
      _loadBoarders();
    }
  }

  Widget _depLine(String label, String value, Color color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 15, color: Color(0xFF5F6877)),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }

}

class _BoarderMenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _BoarderMenuItem({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _AllCapsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}


