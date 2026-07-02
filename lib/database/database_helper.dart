import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:intl/intl.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('boarding_house.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(
      path,
      version: 10,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        'ALTER TABLE rooms ADD COLUMN capacity INTEGER DEFAULT 4',
      );
    }
    if (oldVersion < 3) {
      await db.execute(
        'ALTER TABLE payments ADD COLUMN receipt_generated INTEGER DEFAULT 0',
      );
    }
    if (oldVersion < 4) {
      await db.execute('''
        CREATE TABLE deposits(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          boarder_id INTEGER NOT NULL,
          type TEXT NOT NULL,
          amount REAL NOT NULL,
          date TEXT NOT NULL,
          status TEXT NOT NULL DEFAULT 'held',
          refund_amount REAL,
          refund_date TEXT,
          notes TEXT,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP,
          FOREIGN KEY(boarder_id) REFERENCES boarders(id) ON DELETE CASCADE
        )
      ''');
      await db.execute(
        'CREATE INDEX idx_deposits_boarder ON deposits(boarder_id)',
      );
    }
    if (oldVersion < 5) {
      await db.execute('''
        CREATE TABLE expenses(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          amount REAL NOT NULL,
          date TEXT NOT NULL,
          category TEXT NOT NULL,
          note TEXT,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP
        )
      ''');
      await db.execute('CREATE INDEX idx_expenses_date ON expenses(date)');
    }
    if (oldVersion < 6) {
      await db.execute(
        'ALTER TABLE rooms ADD COLUMN uses_submeter INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute('''
        CREATE TABLE room_submeter_charges(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          room_id INTEGER NOT NULL,
          charge_month TEXT NOT NULL,
          total_amount REAL NOT NULL,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP,
          UNIQUE(room_id, charge_month),
          FOREIGN KEY(room_id) REFERENCES rooms(id) ON DELETE CASCADE
        )
      ''');
      await db.execute(
        'CREATE INDEX idx_room_submeter_room_month ON room_submeter_charges(room_id, charge_month)',
      );
    }
    if (oldVersion < 7) {
      await db.execute(
        'ALTER TABLE payments ADD COLUMN base_rent_amount REAL NOT NULL DEFAULT 0',
      );
      await db.execute(
        'ALTER TABLE payments ADD COLUMN submeter_share_amount REAL NOT NULL DEFAULT 0',
      );
      await db.execute('''
        UPDATE payments
        SET base_rent_amount = amount
        WHERE base_rent_amount IS NULL OR base_rent_amount = 0
      ''');
      await db.execute('''
        UPDATE payments
        SET submeter_share_amount = 0
        WHERE submeter_share_amount IS NULL
      ''');
    }
    if (oldVersion < 8) {
      await db.execute(
        "ALTER TABLE room_submeter_charges ADD COLUMN split_mode TEXT NOT NULL DEFAULT 'equal_selected'",
      );
      await db.execute('''
        CREATE TABLE room_submeter_allocations(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          charge_id INTEGER NOT NULL,
          boarder_id INTEGER NOT NULL,
          assigned_amount REAL NOT NULL,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP,
          UNIQUE(charge_id, boarder_id),
          FOREIGN KEY(charge_id) REFERENCES room_submeter_charges(id) ON DELETE CASCADE,
          FOREIGN KEY(boarder_id) REFERENCES boarders(id) ON DELETE CASCADE
        )
      ''');
      await db.execute(
        'CREATE INDEX idx_room_submeter_allocations_charge ON room_submeter_allocations(charge_id)',
      );
      await db.execute(
        'CREATE INDEX idx_room_submeter_allocations_boarder ON room_submeter_allocations(boarder_id)',
      );
    }
    if (oldVersion < 9) {
      await db.execute(
        'ALTER TABLE room_submeter_charges ADD COLUMN previous_reading REAL',
      );
      await db.execute(
        'ALTER TABLE room_submeter_charges ADD COLUMN current_reading REAL',
      );
      await db.execute(
        'ALTER TABLE room_submeter_charges ADD COLUMN rate_per_kwh REAL',
      );
      await db.execute(
        'ALTER TABLE room_submeter_charges ADD COLUMN fixed_charge REAL NOT NULL DEFAULT 0',
      );
      await db.execute(
        'ALTER TABLE room_submeter_charges ADD COLUMN consumption_kwh REAL NOT NULL DEFAULT 0',
      );
    }
    if (oldVersion < 10) {
      await db.execute(
        'ALTER TABLE payments ADD COLUMN amount_given REAL',
      );
      await db.execute(
        'ALTER TABLE payments ADD COLUMN change REAL',
      );
    }
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE rooms(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        capacity INTEGER DEFAULT 4,
        uses_submeter INTEGER NOT NULL DEFAULT 0,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    await db.execute('''
      CREATE TABLE boarders(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        room_id INTEGER NOT NULL,
        monthly_rent REAL NOT NULL,
        move_in_date TEXT NOT NULL,
        is_active INTEGER DEFAULT 1,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY(room_id) REFERENCES rooms(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE payments(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        boarder_id INTEGER NOT NULL,
        due_date TEXT NOT NULL,
        amount REAL NOT NULL,
        paid_date TEXT,
        boarder_confirmed INTEGER DEFAULT 0,
        confirmation_timestamp TEXT,
        receipt_generated INTEGER DEFAULT 0,
        base_rent_amount REAL NOT NULL DEFAULT 0,
        submeter_share_amount REAL NOT NULL DEFAULT 0,
        landlady_notes TEXT,
        amount_given REAL,
        change REAL,
        recorded_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY(boarder_id) REFERENCES boarders(id) ON DELETE CASCADE
      )
    ''');
  await db.execute(
    'CREATE INDEX idx_payments_boarder ON payments(boarder_id)',
    );
    await db.execute(
      'CREATE INDEX idx_payments_due_date ON payments(due_date)',
    );
    await db.execute('CREATE INDEX idx_boarders_active ON boarders(is_active)');

    await db.execute('''
      CREATE TABLE deposits(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        boarder_id INTEGER NOT NULL,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'held',
        refund_amount REAL,
        refund_date TEXT,
        notes TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY(boarder_id) REFERENCES boarders(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_deposits_boarder ON deposits(boarder_id)',
    );

    await db.execute('''
      CREATE TABLE expenses(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        category TEXT NOT NULL,
        note TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');
    await db.execute('CREATE INDEX idx_expenses_date ON expenses(date)');

    await db.execute('''
      CREATE TABLE room_submeter_charges(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        room_id INTEGER NOT NULL,
        charge_month TEXT NOT NULL,
        total_amount REAL NOT NULL,
        split_mode TEXT NOT NULL DEFAULT 'equal_selected',
        previous_reading REAL,
        current_reading REAL,
        rate_per_kwh REAL,
        fixed_charge REAL NOT NULL DEFAULT 0,
        consumption_kwh REAL NOT NULL DEFAULT 0,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        UNIQUE(room_id, charge_month),
        FOREIGN KEY(room_id) REFERENCES rooms(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_room_submeter_room_month ON room_submeter_charges(room_id, charge_month)',
    );
    await db.execute('''
      CREATE TABLE room_submeter_allocations(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        charge_id INTEGER NOT NULL,
        boarder_id INTEGER NOT NULL,
        assigned_amount REAL NOT NULL,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        UNIQUE(charge_id, boarder_id),
        FOREIGN KEY(charge_id) REFERENCES room_submeter_charges(id) ON DELETE CASCADE,
        FOREIGN KEY(boarder_id) REFERENCES boarders(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_room_submeter_allocations_charge ON room_submeter_allocations(charge_id)',
    );
    await db.execute(
      'CREATE INDEX idx_room_submeter_allocations_boarder ON room_submeter_allocations(boarder_id)',
    );
  }

  String _monthKey(DateTime month) {
    return DateFormat(
      'yyyy-MM-dd',
    ).format(DateTime(month.year, month.month, 1));
  }

  DateTime _addBillingMonth(DateTime sourceDate, [int monthsToAdd = 1]) {
    final targetMonthStart = DateTime(
      sourceDate.year,
      sourceDate.month + monthsToAdd,
      1,
    );
    final lastDayOfTargetMonth = DateTime(
      targetMonthStart.year,
      targetMonthStart.month + 1,
      0,
    ).day;
    final clampedDay = sourceDate.day > lastDayOfTargetMonth
        ? lastDayOfTargetMonth
        : sourceDate.day;
    return DateTime(targetMonthStart.year, targetMonthStart.month, clampedDay);
  }

  double _roundCurrency(double value) {
    return double.parse(value.toStringAsFixed(2));
  }

  Future<int> insertRoom(
    String name, {
    int capacity = 4,
    bool usesSubmeter = false,
  }) async {
    final db = await database;
    return await db.insert('rooms', {
      'name': name,
      'capacity': capacity,
      'uses_submeter': usesSubmeter ? 1 : 0,
    });
  }

  Future<List<Map<String, dynamic>>> getRooms() async {
    final db = await database;
    return await db.query('rooms', orderBy: 'name ASC');
  }

  Future<Map<String, dynamic>?> getRoom(int id) async {
    final db = await database;
    final result = await db.query('rooms', where: 'id = ?', whereArgs: [id]);
    if (result.isNotEmpty) return result.first;
    return null;
  }

  Future<int> updateRoom(
    int id,
    String name, {
    int? capacity,
    bool? usesSubmeter,
  }) async {
    final db = await database;
    final values = <String, dynamic>{'name': name};
    if (capacity != null) values['capacity'] = capacity;
    if (usesSubmeter != null) values['uses_submeter'] = usesSubmeter ? 1 : 0;
    final updated = await db.update(
      'rooms',
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
    await _syncAllUnpaidPaymentsForRoom(db, id);
    return updated;
  }

  Future<int> deleteRoom(int id) async {
    final db = await database;
    return await db.delete('rooms', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> insertBoarder(Map<String, dynamic> boarder) async {
    final db = await database;
    final id = await db.insert('boarders', boarder);
    final moveInDate = DateTime.parse(boarder['move_in_date']);
    final moveInPaymentValues = await _buildPaymentValues(db, {
      ...boarder,
      'id': id,
    }, moveInDate);
    await db.insert('payments', {
      'boarder_id': id,
      'due_date': moveInDate.toIso8601String().split('T')[0],
      ...moveInPaymentValues,
      'paid_date': moveInDate.toIso8601String().split('T')[0],
      'boarder_confirmed': 1,
      'confirmation_timestamp': null,
      'receipt_generated': 1,
      'landlady_notes': 'Recorded during boarder move-in',
    });

    final firstDue = _addBillingMonth(moveInDate);
    final paymentValues = await _buildPaymentValues(db, {
      ...boarder,
      'id': id,
    }, firstDue);
    await db.insert('payments', {
      'boarder_id': id,
      'due_date': firstDue.toIso8601String().split('T')[0],
      ...paymentValues,
      'paid_date': null,
      'boarder_confirmed': 0,
      'confirmation_timestamp': null,
      'receipt_generated': 0,
      'landlady_notes': null,
    });
    await _syncAllUnpaidPaymentsForRoom(db, boarder['room_id'] as int);
    return id;
  }

  Future<List<Map<String, dynamic>>> getBoarders({
    bool onlyActive = true,
  }) async {
    final db = await database;
    final where = onlyActive ? 'is_active = 1' : null;
    return await db.query('boarders', where: where, orderBy: 'name ASC');
  }

  Future<List<Map<String, dynamic>>> getBoardersByRoom(int roomId) async {
    final db = await database;
    return await db.query(
      'boarders',
      where: 'room_id = ? AND is_active = 1',
      whereArgs: [roomId],
    );
  }

  Future<Map<String, dynamic>?> getBoarder(int id) async {
    final db = await database;
    final result = await db.query('boarders', where: 'id = ?', whereArgs: [id]);
    if (result.isNotEmpty) return result.first;
    return null;
  }

  Future<int> updateBoarder(Map<String, dynamic> boarder) async {
    final db = await database;
    int? previousRoomId;
    if (boarder.containsKey('move_in_date')) {
      final current = await db.query(
        'boarders',
        columns: ['move_in_date', 'room_id'],
        where: 'id = ?',
        whereArgs: [boarder['id']],
      );
      if (current.isNotEmpty) {
        previousRoomId = current.first['room_id'] as int;
        final oldDate = DateTime.parse(current.first['move_in_date'] as String);
        final newDate = DateTime.parse(boarder['move_in_date'] as String);
        if (oldDate != newDate) {
          final unpaidPayments = await db.query(
            'payments',
            columns: ['id', 'due_date'],
            where: 'boarder_id = ? AND paid_date IS NULL',
            whereArgs: [boarder['id']],
            orderBy: 'due_date ASC',
          );
          for (var i = 0; i < unpaidPayments.length; i++) {
            final newDueDate = _addBillingMonth(newDate, i + 1);
            await db.update(
              'payments',
              {'due_date': DateFormat('yyyy-MM-dd').format(newDueDate)},
              where: 'id = ?',
              whereArgs: [unpaidPayments[i]['id']],
            );
          }
        }
      }
    }
    final updated = await db.update(
      'boarders',
      boarder,
      where: 'id = ?',
      whereArgs: [boarder['id']],
    );
    await _syncUnpaidPaymentsForBoarder(db, boarder['id'] as int);
    final roomId = boarder['room_id'] as int?;
    if (previousRoomId != null) {
      await _syncAllUnpaidPaymentsForRoom(db, previousRoomId);
    }
    if (roomId != null) {
      await _syncAllUnpaidPaymentsForRoom(db, roomId);
    }
    return updated;
  }

  Future<int> deleteBoarder(int id) async {
    final db = await database;
    final existing = await db.query(
      'boarders',
      columns: ['room_id'],
      where: 'id = ?',
      whereArgs: [id],
    );
    final deleted = await db.delete(
      'boarders',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (existing.isNotEmpty) {
      await _syncAllUnpaidPaymentsForRoom(db, existing.first['room_id'] as int);
    }
    return deleted;
  }

  Future<List<Map<String, dynamic>>> getPaymentsForBoarder(
    int boarderId,
  ) async {
    final db = await database;
    return await db.query(
      'payments',
      where: 'boarder_id = ?',
      whereArgs: [boarderId],
      orderBy: 'due_date DESC',
    );
  }

  Future<int> addExpense(Map<String, dynamic> expense) async {
    final db = await database;
    return await db.insert('expenses', expense);
  }

  Future<int> updateExpense(Map<String, dynamic> expense) async {
    final db = await database;
    return await db.update(
      'expenses',
      expense,
      where: 'id = ?',
      whereArgs: [expense['id']],
    );
  }

  Future<int> deleteExpense(int id) async {
    final db = await database;
    return await db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, dynamic>>> getMonthlyExpenses(DateTime month) async {
    final db = await database;
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 1);
    final startStr = DateFormat('yyyy-MM-dd').format(start);
    final endStr = DateFormat('yyyy-MM-dd').format(end);

    return await db.query(
      'expenses',
      where: 'date >= ? AND date < ?',
      whereArgs: [startStr, endStr],
      orderBy: 'date DESC, created_at DESC',
    );
  }

  Future<Map<String, dynamic>> getMonthlyReportSummary(DateTime month) async {
    final db = await database;
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 1);
    final startStr = DateFormat('yyyy-MM-dd').format(start);
    final endStr = DateFormat('yyyy-MM-dd').format(end);

    final paymentSummary = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(CASE
          WHEN due_date >= ? AND due_date < ? THEN amount
          ELSE 0
        END), 0) AS expected_rent,
        COALESCE(SUM(CASE
          WHEN due_date >= ? AND due_date < ? AND paid_date IS NOT NULL THEN amount
          ELSE 0
        END), 0) AS collected_rent,
        COALESCE(SUM(CASE
          WHEN due_date >= ? AND due_date < ? AND paid_date IS NULL THEN amount
          ELSE 0
        END), 0) AS unpaid_rent,
        COALESCE(SUM(CASE
          WHEN due_date >= ? AND due_date < ? AND paid_date IS NULL THEN 1
          ELSE 0
        END), 0) AS unpaid_count,
        COALESCE(SUM(CASE
          WHEN due_date >= ? AND due_date < ? AND paid_date IS NOT NULL THEN 1
          ELSE 0
        END), 0) AS collected_count
      FROM payments
    ''',
      [
        startStr,
        endStr,
        startStr,
        endStr,
        startStr,
        endStr,
        startStr,
        endStr,
        startStr,
        endStr,
      ],
    );

    final occupancySummary = await db.rawQuery('''
      SELECT
        (SELECT COUNT(*) FROM rooms) AS total_rooms,
        (SELECT COUNT(*) FROM boarders WHERE is_active = 1) AS active_boarders,
        (SELECT COUNT(DISTINCT room_id) FROM boarders WHERE is_active = 1) AS occupied_rooms
    ''');

    final expenseSummary = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(amount), 0) AS total_expenses,
        COUNT(*) AS expense_count
      FROM expenses
      WHERE date >= ? AND date < ?
    ''',
      [startStr, endStr],
    );

    final paymentRow = paymentSummary.first;
    final occupancyRow = occupancySummary.first;
    final expenseRow = expenseSummary.first;
    final expectedRent = (paymentRow['expected_rent'] as num).toDouble();
    final collectedRent = (paymentRow['collected_rent'] as num).toDouble();
    final unpaidRent = (paymentRow['unpaid_rent'] as num).toDouble();
    final totalExpenses = (expenseRow['total_expenses'] as num).toDouble();
    final totalRooms = (occupancyRow['total_rooms'] as num).toInt();
    final occupiedRooms = (occupancyRow['occupied_rooms'] as num).toInt();

    return {
      'expected_rent': expectedRent,
      'collected_rent': collectedRent,
      'unpaid_rent': unpaidRent,
      'total_expenses': totalExpenses,
      'net_profit': collectedRent - totalExpenses,
      'projected_profit': expectedRent - totalExpenses,
      'expense_count': (expenseRow['expense_count'] as num).toInt(),
      'unpaid_count': (paymentRow['unpaid_count'] as num).toInt(),
      'collected_count': (paymentRow['collected_count'] as num).toInt(),
      'collection_rate': expectedRent <= 0 ? 0.0 : collectedRent / expectedRent,
      'total_rooms': totalRooms,
      'occupied_rooms': occupiedRooms,
      'vacant_rooms': totalRooms - occupiedRooms,
      'active_boarders': (occupancyRow['active_boarders'] as num).toInt(),
    };
  }

  Future<List<Map<String, dynamic>>> getProfitHistory() async {
    final db = await database;
    final monthRows = await db.rawQuery('''
      SELECT DISTINCT substr(due_date, 1, 7) AS month_key
      FROM payments
      WHERE due_date IS NOT NULL
      UNION
      SELECT DISTINCT substr(date, 1, 7) AS month_key
      FROM expenses
      WHERE date IS NOT NULL
      ORDER BY month_key DESC
    ''');

    final history = <Map<String, dynamic>>[];
    for (final row in monthRows) {
      final monthKey = row['month_key'] as String?;
      if (monthKey == null || monthKey.isEmpty) continue;
      final parts = monthKey.split('-');
      if (parts.length != 2) continue;
      final year = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      if (year == null || month == null) continue;
      final monthDate = DateTime(year, month, 1);
      final summary = await getMonthlyReportSummary(monthDate);
      final collectedCount = (summary['collected_count'] as num?)?.toInt() ?? 0;
      if (collectedCount <= 0) continue;
      history.add({
        'month': monthDate.toIso8601String(),
        'expected_rent': summary['expected_rent'],
        'collected_rent': summary['collected_rent'],
        'total_expenses': summary['total_expenses'],
        'net_profit': summary['net_profit'],
        'projected_profit': summary['projected_profit'],
      });
    }
    return history;
  }

  Future<List<Map<String, dynamic>>> getMonthlyCollectedPayments(
    DateTime month,
  ) async {
    final db = await database;
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 1);
    final startStr = DateFormat('yyyy-MM-dd').format(start);
    final endStr = DateFormat('yyyy-MM-dd').format(end);

    return await db.rawQuery(
      '''
      SELECT
        p.id,
        p.amount,
        p.due_date,
        p.paid_date,
        p.landlady_notes,
        b.name AS boarder_name,
        r.name AS room_name
      FROM payments p
      JOIN boarders b ON p.boarder_id = b.id
      JOIN rooms r ON b.room_id = r.id
      WHERE p.due_date >= ? AND p.due_date < ? AND p.paid_date IS NOT NULL
      ORDER BY p.due_date ASC, b.name ASC
    ''',
      [startStr, endStr],
    );
  }

  Future<List<Map<String, dynamic>>> getMonthlyUnpaidPayments(
    DateTime month,
  ) async {
    final db = await database;
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 1);
    final startStr = DateFormat('yyyy-MM-dd').format(start);
    final endStr = DateFormat('yyyy-MM-dd').format(end);

    return await db.rawQuery(
      '''
      SELECT
        p.id,
        p.amount,
        p.due_date,
        b.name AS boarder_name,
        r.name AS room_name
      FROM payments p
      JOIN boarders b ON p.boarder_id = b.id
      JOIN rooms r ON b.room_id = r.id
      WHERE p.due_date >= ? AND p.due_date < ? AND p.paid_date IS NULL
      ORDER BY p.due_date ASC, b.name ASC
    ''',
      [startStr, endStr],
    );
  }

  Future<List<Map<String, dynamic>>> getOverduePayments() async {
    final db = await database;
    final today = DateTime.now().toIso8601String().split('T')[0];
    return await db.rawQuery(
      '''
      SELECT
             b.id as boarder_id,
             b.name as boarder_name,
             b.monthly_rent,
             r.name as room_name,
             MIN(p.due_date) as due_date,
             COUNT(*) as unpaid_months,
             COALESCE(SUM(p.amount), 0) as total_amount_due
      FROM payments p
      JOIN boarders b ON p.boarder_id = b.id
      JOIN rooms r ON b.room_id = r.id
      WHERE b.is_active = 1 AND p.paid_date IS NULL AND p.due_date < ?
      GROUP BY b.id, b.name, b.monthly_rent, r.name
      ORDER BY MIN(p.due_date) ASC
    ''',
      [today],
    );
  }

  Future<Map<int, int>> getDueOrLateCountsByRoom() async {
    final db = await database;
    final today = DateTime.now().toIso8601String().split('T')[0];
    final rows = await db.rawQuery(
      '''
      SELECT b.room_id AS room_id, COUNT(DISTINCT b.id) AS due_count
      FROM payments p
      JOIN boarders b ON p.boarder_id = b.id
      WHERE b.is_active = 1 AND p.paid_date IS NULL AND p.due_date <= ?
      GROUP BY b.room_id
    ''',
      [today],
    );

    final counts = <int, int>{};
    for (final row in rows) {
      counts[(row['room_id'] as num).toInt()] = (row['due_count'] as num)
          .toInt();
    }
    return counts;
  }

  Future<Map<String, dynamic>?> getUnpaidPaymentForBoarder(
    int boarderId,
    String dueDate,
  ) async {
    final db = await database;
    final result = await db.query(
      'payments',
      where: 'boarder_id = ? AND due_date = ? AND paid_date IS NULL',
      whereArgs: [boarderId, dueDate],
    );
    if (result.isNotEmpty) return result.first;
    return null;
  }

  Future<Map<String, dynamic>?> getNextUnpaidPaymentForBoarder(
    int boarderId,
  ) async {
    final db = await database;
    final result = await db.query(
      'payments',
      where: 'boarder_id = ? AND paid_date IS NULL',
      whereArgs: [boarderId],
      orderBy: 'due_date ASC',
      limit: 1,
    );
    if (result.isNotEmpty) return result.first;
    return null;
  }

  Future<bool> hasBoarderPaidForMonth(int boarderId, DateTime month) async {
    final db = await database;
    final firstDay = DateTime(month.year, month.month, 1);
    final lastDay = DateTime(month.year, month.month + 1, 0);
    final fmt = DateFormat('yyyy-MM-dd');
    final result = await db.query(
      'payments',
      where:
          'boarder_id = ? AND due_date >= ? AND due_date <= ? AND paid_date IS NOT NULL',
      whereArgs: [boarderId, fmt.format(firstDay), fmt.format(lastDay)],
    );
    return result.isNotEmpty;
  }

  Future<List<Map<String, dynamic>>> getAllUnpaidPaymentsForBoarder(
    int boarderId,
  ) async {
    final db = await database;
    await ensureMonthlyPayments(db, boarderId);
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    return await db.query(
      'payments',
      where: 'boarder_id = ? AND paid_date IS NULL AND due_date <= ?',
      whereArgs: [boarderId, today],
      orderBy: 'due_date ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getPayablePaymentsForBoarder(
    int boarderId, {
    int monthsAhead = 12,
  }) async {
    final db = await database;
    await ensureMonthlyPayments(db, boarderId);
    await _syncUnpaidPaymentsForBoarder(db, boarderId);
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final duePayments = await db.query(
      'payments',
      where: 'boarder_id = ? AND paid_date IS NULL AND due_date <= ?',
      whereArgs: [boarderId, today],
      orderBy: 'due_date ASC',
    );
    if (duePayments.isNotEmpty) return duePayments;

    return await db.query(
      'payments',
      where: 'boarder_id = ? AND paid_date IS NULL',
      whereArgs: [boarderId],
      orderBy: 'due_date ASC',
      limit: 1,
    );
  }

  Future<List<DateTime>> getRoomSubmeterSetupMonths(int roomId) async {
    final db = await database;
    final boarders = await db.query(
      'boarders',
      columns: ['id'],
      where: 'room_id = ? AND is_active = 1',
      whereArgs: [roomId],
    );
    for (final boarder in boarders) {
      await ensureMonthlyPayments(db, boarder['id'] as int);
    }

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final dueRows = await db.rawQuery(
      '''
      SELECT DISTINCT substr(p.due_date, 1, 7) AS due_month
      FROM payments p
      JOIN boarders b ON p.boarder_id = b.id
      WHERE b.room_id = ? AND b.is_active = 1
        AND p.paid_date IS NULL
        AND p.due_date <= ?
      ORDER BY due_month ASC
    ''',
      [roomId, today],
    );
    if (dueRows.isNotEmpty) {
      return dueRows
          .map((row) => DateTime.parse('${row['due_month'] as String}-01'))
          .toList();
    }

    final nextRows = await db.rawQuery(
      '''
      SELECT DISTINCT substr(p.due_date, 1, 7) AS due_month
      FROM payments p
      JOIN boarders b ON p.boarder_id = b.id
      WHERE b.room_id = ? AND b.is_active = 1
        AND p.paid_date IS NULL
      ORDER BY due_month ASC
      LIMIT 1
    ''',
      [roomId],
    );
    return nextRows
        .map((row) => DateTime.parse('${row['due_month'] as String}-01'))
        .toList();
  }

  Future<Map<String, dynamic>?> getRoomSubmeterCharge(
    int roomId,
    DateTime month,
  ) async {
    final db = await database;
    final result = await db.query(
      'room_submeter_charges',
      where: 'room_id = ? AND charge_month = ?',
      whereArgs: [roomId, _monthKey(month)],
      limit: 1,
    );
    if (result.isNotEmpty) return result.first;
    return null;
  }

  Future<Map<String, dynamic>?> getRoomSubmeterChargeDetails(
    int roomId,
    DateTime month,
  ) async {
    final db = await database;
    final charge = await getRoomSubmeterCharge(roomId, month);
    if (charge == null) return null;
    final allocations = await db.rawQuery(
      '''
      SELECT
        a.id,
        a.boarder_id,
        a.assigned_amount,
        b.name AS boarder_name
      FROM room_submeter_allocations a
      JOIN boarders b ON a.boarder_id = b.id
      WHERE a.charge_id = ?
      ORDER BY b.name ASC
    ''',
      [charge['id']],
    );
    return {...charge, 'allocations': allocations};
  }

  Future<double> getRoomSubmeterTotal(int roomId, DateTime month) async {
    final charge = await getRoomSubmeterCharge(roomId, month);
    if (charge == null) return 0;
    return (charge['total_amount'] as num).toDouble();
  }

  Future<void> saveRoomSubmeterCharge(
    int roomId,
    DateTime month,
    double previousReading,
    double currentReading,
    double ratePerKwh,
    double fixedCharge,
    double consumptionKwh,
    double totalAmount,
    String splitMode,
    Map<int, double> allocations,
  ) async {
    final db = await database;
    final chargeMonth = _monthKey(month);
    await db.transaction((txn) async {
      final existing = await txn.query(
        'room_submeter_charges',
        where: 'room_id = ? AND charge_month = ?',
        whereArgs: [roomId, chargeMonth],
        limit: 1,
      );

      if (totalAmount <= 0 || allocations.isEmpty) {
        if (existing.isNotEmpty) {
          await txn.delete(
            'room_submeter_charges',
            where: 'id = ?',
            whereArgs: [existing.first['id']],
          );
        }
        return;
      }

      int chargeId;
      if (existing.isEmpty) {
        chargeId = await txn.insert('room_submeter_charges', {
          'room_id': roomId,
          'charge_month': chargeMonth,
          'previous_reading': previousReading,
          'current_reading': currentReading,
          'rate_per_kwh': ratePerKwh,
          'fixed_charge': _roundCurrency(fixedCharge),
          'consumption_kwh': _roundCurrency(consumptionKwh),
          'total_amount': _roundCurrency(totalAmount),
          'split_mode': splitMode,
        });
      } else {
        chargeId = existing.first['id'] as int;
        await txn.update(
          'room_submeter_charges',
          {
            'previous_reading': previousReading,
            'current_reading': currentReading,
            'rate_per_kwh': ratePerKwh,
            'fixed_charge': _roundCurrency(fixedCharge),
            'consumption_kwh': _roundCurrency(consumptionKwh),
            'total_amount': _roundCurrency(totalAmount),
            'split_mode': splitMode,
          },
          where: 'id = ?',
          whereArgs: [chargeId],
        );
        await txn.delete(
          'room_submeter_allocations',
          where: 'charge_id = ?',
          whereArgs: [chargeId],
        );
      }

      for (final entry in allocations.entries) {
        await txn.insert('room_submeter_allocations', {
          'charge_id': chargeId,
          'boarder_id': entry.key,
          'assigned_amount': _roundCurrency(entry.value),
        });
      }
    });
    await _syncPaymentsForRoomMonth(db, roomId, month, includePaid: true);
  }

  Future<double> getAvailableAdvanceBalance(int boarderId) async {
    final db = await database;
    final result = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) as total
      FROM deposits
      WHERE boarder_id = ? AND type = 'advance' AND status = 'available'
    ''',
      [boarderId],
    );
    return (result.first['total'] as num).toDouble();
  }

  Future<double> getAvailableDepositBalance(int boarderId) async {
    final db = await database;
    final result = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) as total
      FROM deposits
      WHERE boarder_id = ? AND type = 'deposit' AND status = 'held'
    ''',
      [boarderId],
    );
    return (result.first['total'] as num).toDouble();
  }

  Future<List<Map<String, dynamic>>> getEligibleUnpaidPaymentsForHeldFund(
    int boarderId,
    String fundType,
  ) async {
    return await getPayablePaymentsForBoarder(boarderId);
  }

  Future<void> ensureMonthlyPayments(Database db, int boarderId) async {
    await ensurePaymentsThrough(db, boarderId, DateTime.now());
  }

  Future<void> ensurePaymentsThrough(
    Database db,
    int boarderId,
    DateTime throughDate,
  ) async {
    final boarders = await db.query(
      'boarders',
      where: 'id = ?',
      whereArgs: [boarderId],
    );
    if (boarders.isEmpty) return;
    final boarder = boarders.first;

    final payments = await db.query(
      'payments',
      where: 'boarder_id = ?',
      whereArgs: [boarderId],
      orderBy: 'due_date ASC',
    );

    if (payments.isEmpty) return;

    final lastPayment = payments.last;
    DateTime latestDue = DateTime.parse(lastPayment['due_date'] as String);
    final targetDate = DateTime(
      throughDate.year,
      throughDate.month,
      throughDate.day,
    );

    while (true) {
      final nextDue = _addBillingMonth(latestDue);
      if (nextDue.isAfter(targetDate)) break;
      final nextDueStr = DateFormat('yyyy-MM-dd').format(nextDue);

      final exists = await db.query(
        'payments',
        where: 'boarder_id = ? AND due_date = ?',
        whereArgs: [boarderId, nextDueStr],
      );
      if (exists.isEmpty) {
        final paymentValues = await _buildPaymentValues(db, boarder, nextDue);
        await db.insert('payments', {
          'boarder_id': boarderId,
          'due_date': nextDueStr,
          ...paymentValues,
          'paid_date': null,
          'boarder_confirmed': 0,
          'confirmation_timestamp': null,
          'receipt_generated': 0,
          'landlady_notes': null,
        });
      }
      latestDue = nextDue;
    }
  }

  Future<void> recordPayment(
    int paymentId,
    String paidDate,
    bool boarderConfirmed,
    String? notes, {
    double? amountGiven,
    double? change,
  }) async {
    final db = await database;
    final payment = await db.query(
      'payments',
      where: 'id = ?',
      whereArgs: [paymentId],
    );
    if (payment.isEmpty) return;

    final boarderId = payment.first['boarder_id'] as int;
    final oldDueDate = DateTime.parse(payment.first['due_date'] as String);

    await db.update(
      'payments',
      {
        'paid_date': paidDate,
        'boarder_confirmed': boarderConfirmed ? 1 : 0,
        'confirmation_timestamp': boarderConfirmed
            ? DateTime.now().toIso8601String()
            : null,
        'receipt_generated': 1,
        'landlady_notes': notes,
        if (amountGiven != null) 'amount_given': amountGiven,
        if (change != null) 'change': change,
      },
      where: 'id = ?',
      whereArgs: [paymentId],
    );

    final nextDue = _addBillingMonth(oldDueDate);
    await _insertPaymentIfMissing(db, boarderId, nextDue);
  }

  Future<List<Map<String, dynamic>>> recordBulkPayments(
    List<int> paymentIds,
    int boarderId,
    String paidDate,
    bool boarderConfirmed,
    String? notes, {
    double? amountGiven,
    double? change,
  }) async {
    final db = await database;
    final paid = <Map<String, dynamic>>[];
    final confirmationTs = boarderConfirmed
        ? DateTime.now().toIso8601String()
        : null;

    for (final pid in paymentIds) {
      final result = await db.query(
        'payments',
        where: 'id = ?',
        whereArgs: [pid],
      );
      if (result.isEmpty) continue;
      final p = result.first;
      await db.update(
        'payments',
        {
          'paid_date': paidDate,
          'boarder_confirmed': boarderConfirmed ? 1 : 0,
          'confirmation_timestamp': confirmationTs,
          'receipt_generated': 1,
          'landlady_notes': notes,
          if (amountGiven != null) 'amount_given': amountGiven,
          if (change != null) 'change': change,
        },
        where: 'id = ?',
        whereArgs: [pid],
      );
      paid.add(Map<String, dynamic>.from({...p, 'paid_date': paidDate}));
    }

    final allPayments = await db.query(
      'payments',
      where: 'boarder_id = ?',
      whereArgs: [boarderId],
      orderBy: 'due_date DESC',
      limit: 1,
    );

    if (allPayments.isNotEmpty) {
      final latestDue = DateTime.parse(allPayments.first['due_date'] as String);
      final nextDue = _addBillingMonth(latestDue);
      await _insertPaymentIfMissing(db, boarderId, nextDue);
    }

    return paid;
  }

  Future<int> addDeposit(
    int boarderId,
    String type,
    double amount,
    String date,
  ) async {
    final db = await database;
    return await db.insert('deposits', {
      'boarder_id': boarderId,
      'type': type,
      'amount': amount,
      'date': date,
      'status': type == 'advance' ? 'available' : 'held',
    });
  }

  Future<void> setBoarderHeldFundAmount(
    int boarderId,
    String type,
    double targetAmount,
    String date,
  ) async {
    final db = await database;
    final normalizedTarget = targetAmount < 0 ? 0.0 : targetAmount;
    final status = type == 'advance' ? 'available' : 'held';
    await db.transaction((txn) async {
      final rows = await txn.query(
        'deposits',
        where: 'boarder_id = ? AND type = ? AND status = ?',
        whereArgs: [boarderId, type, status],
        orderBy: 'date DESC, id DESC',
      );
      final currentAmount = rows.fold<double>(
        0,
        (sum, row) => sum + (row['amount'] as num).toDouble(),
      );

      if ((currentAmount - normalizedTarget).abs() < 0.001) {
        return;
      }

      if (normalizedTarget > currentAmount) {
        await txn.insert('deposits', {
          'boarder_id': boarderId,
          'type': type,
          'amount': normalizedTarget - currentAmount,
          'date': date,
          'status': status,
          'notes': 'Adjusted from edit boarder',
        });
        return;
      }

      var remainingReduction = currentAmount - normalizedTarget;
      for (final row in rows) {
        if (remainingReduction <= 0) break;
        final rowAmount = (row['amount'] as num).toDouble();
        if (rowAmount <= remainingReduction + 0.001) {
          await txn.delete('deposits', where: 'id = ?', whereArgs: [row['id']]);
          remainingReduction -= rowAmount;
        } else {
          await txn.update(
            'deposits',
            {
              'amount': rowAmount - remainingReduction,
              'notes': 'Adjusted from edit boarder',
            },
            where: 'id = ?',
            whereArgs: [row['id']],
          );
          remainingReduction = 0;
        }
      }
    });
  }

  Future<List<Map<String, dynamic>>> applyHeldFundToPayments(
    List<int> paymentIds,
    String fundType,
    String paidDate, {
    String? notes,
  }) async {
    if (paymentIds.isEmpty) return [];
    final db = await database;
    return await db.transaction((txn) async {
      final paid = <Map<String, dynamic>>[];
      final normalizedIds = paymentIds.toSet().toList();
      final paymentRows = <Map<String, dynamic>>[];
      for (final paymentId in normalizedIds) {
        final paymentResult = await txn.query(
          'payments',
          where: 'id = ?',
          whereArgs: [paymentId],
        );
        if (paymentResult.isEmpty) continue;
        final payment = paymentResult.first;
        if (payment['paid_date'] != null) continue;
        paymentRows.add(Map<String, dynamic>.from(payment));
      }
      if (paymentRows.isEmpty) return paid;

      final boarderId = paymentRows.first['boarder_id'] as int;
      final selectedTotal = paymentRows.fold<double>(
        0,
        (sum, payment) => sum + (payment['amount'] as num).toDouble(),
      );
      final availableRows = await txn.query(
        'deposits',
        where: 'boarder_id = ? AND type = ? AND status = ?',
        whereArgs: [
          boarderId,
          fundType,
          fundType == 'advance' ? 'available' : 'held',
        ],
        orderBy: 'date ASC, id ASC',
      );

      final availableTotal = availableRows.fold<double>(
        0,
        (sum, row) => sum + (row['amount'] as num).toDouble(),
      );
      var remainingToConsume = availableTotal < selectedTotal
          ? availableTotal
          : selectedTotal;
      for (final row in availableRows) {
        if (remainingToConsume <= 0) break;
        final rowAmount = (row['amount'] as num).toDouble();
        final consumed = remainingToConsume <= rowAmount
            ? remainingToConsume
            : rowAmount;
        final newAmount = rowAmount - consumed;
        await txn.update(
          'deposits',
          {
            'amount': newAmount,
            'status': newAmount <= 0 ? 'used' : row['status'],
            'notes': fundType == 'advance'
                ? 'Advance applied to selected payments'
                : 'Deposit applied to selected payments',
          },
          where: 'id = ?',
          whereArgs: [row['id']],
        );
        remainingToConsume -= consumed;
      }

      final paymentNote =
          notes ??
          (selectedTotal > availableTotal
              ? (fundType == 'advance'
                    ? 'Advance partially applied; remaining balance to collect in person'
                    : 'Deposit partially applied; remaining balance to collect in person')
              : (fundType == 'advance'
                    ? 'Advance applied'
                    : 'Deposit applied'));

      for (final payment in paymentRows) {
        await txn.update(
          'payments',
          {
            'paid_date': paidDate,
            'boarder_confirmed': 0,
            'confirmation_timestamp': null,
            'receipt_generated': 1,
            'landlady_notes': paymentNote,
          },
          where: 'id = ?',
          whereArgs: [payment['id']],
        );
        paid.add(
          Map<String, dynamic>.from({...payment, 'paid_date': paidDate}),
        );
      }

      final allPayments = await txn.query(
        'payments',
        where: 'boarder_id = ?',
        whereArgs: [boarderId],
        orderBy: 'due_date DESC',
        limit: 1,
      );
      if (allPayments.isNotEmpty) {
        final latestDue = DateTime.parse(
          allPayments.first['due_date'] as String,
        );
        final nextDue = _addBillingMonth(latestDue);
        await _insertPaymentIfMissing(txn, boarderId, nextDue);
      }

      return paid;
    });
  }

  Future<Map<String, dynamic>?> applyHeldFundToPayment(
    int paymentId,
    String fundType,
    String paidDate, {
    String? notes,
  }) async {
    final paid = await applyHeldFundToPayments(
      [paymentId],
      fundType,
      paidDate,
      notes: notes,
    );
    return paid.isEmpty ? null : paid.first;
  }

  Future<List<Map<String, dynamic>>> getDepositsForBoarder(
    int boarderId,
  ) async {
    final db = await database;
    return await db.query(
      'deposits',
      where: 'boarder_id = ?',
      whereArgs: [boarderId],
      orderBy: 'created_at ASC',
    );
  }

  Future<void> releaseAvailableAdvanceForBoarder(
    int boarderId,
    String date,
  ) async {
    final db = await database;
    final rows = await db.query(
      'deposits',
      where: 'boarder_id = ? AND type = ? AND status = ?',
      whereArgs: [boarderId, 'advance', 'available'],
    );
    for (final row in rows) {
      final amount = (row['amount'] as num).toDouble();
      await db.update(
        'deposits',
        {
          'status': 'returned',
          'refund_amount': amount,
          'refund_date': date,
          'notes': 'Advance returned on move-out',
        },
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
  }

  Future<void> refundHeldDepositsForBoarder(int boarderId, String date) async {
    final db = await database;
    final rows = await db.query(
      'deposits',
      where: 'boarder_id = ? AND type = ? AND status = ?',
      whereArgs: [boarderId, 'deposit', 'held'],
    );
    for (final row in rows) {
      final amount = (row['amount'] as num).toDouble();
      await db.update(
        'deposits',
        {
          'status': 'refunded',
          'refund_amount': amount,
          'refund_date': date,
          'notes': 'Deposit refunded on move-out',
        },
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
  }

  Future<void> settleBoarderUnpaidPaymentsWithHeldFunds(
    int boarderId,
    String paidDate,
  ) async {
    final unpaid = await getAllUnpaidPaymentsForBoarder(boarderId);
    for (final payment in unpaid) {
      final paymentId = payment['id'] as int;
      final amount = (payment['amount'] as num).toDouble();
      final availableAdvance = await getAvailableAdvanceBalance(boarderId);
      if (availableAdvance >= amount) {
        await applyHeldFundToPayment(
          paymentId,
          'advance',
          paidDate,
          notes: 'Advance applied on move-out',
        );
        continue;
      }

      final availableDeposit = await getAvailableDepositBalance(boarderId);
      if (availableDeposit >= amount) {
        await applyHeldFundToPayment(
          paymentId,
          'deposit',
          paidDate,
          notes: 'Deposit applied on move-out',
        );
      }
    }
  }

  Future<void> refundDeposit(int depositId, double amount, String date) async {
    final db = await database;
    await db.update(
      'deposits',
      {'status': 'refunded', 'refund_amount': amount, 'refund_date': date},
      where: 'id = ?',
      whereArgs: [depositId],
    );
  }

  Future<void> forfeitDeposit(int depositId) async {
    final db = await database;
    await db.update(
      'deposits',
      {
        'status': 'forfeited',
        'refund_amount': 0,
        'refund_date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      },
      where: 'id = ?',
      whereArgs: [depositId],
    );
  }

  Future<double> getTotalUnpaidRent(int boarderId) async {
    final db = await database;
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final result = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) as total
      FROM payments
      WHERE boarder_id = ? AND paid_date IS NULL AND due_date < ?
    ''',
      [boarderId, today],
    );
    return (result.first['total'] as num).toDouble();
  }

  Future<double> getTotalDepositsHeld() async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) as total
      FROM deposits
      WHERE status = 'held'
    ''');
    return (result.first['total'] as num).toDouble();
  }

  Future<int> deactivateBoarder(int boarderId) async {
    final db = await database;
    final current = await db.query(
      'boarders',
      columns: ['room_id'],
      where: 'id = ?',
      whereArgs: [boarderId],
    );
    final updated = await db.update(
      'boarders',
      {'is_active': 0},
      where: 'id = ?',
      whereArgs: [boarderId],
    );
    if (current.isNotEmpty) {
      await _syncAllUnpaidPaymentsForRoom(db, current.first['room_id'] as int);
    }
    return updated;
  }

  Future<Map<String, dynamic>> _buildPaymentValues(
    DatabaseExecutor db,
    Map<String, dynamic> boarder,
    DateTime dueDate,
  ) async {
    final baseRent = (boarder['monthly_rent'] as num).toDouble();
    final boarderId = boarder['id'] as int;
    final roomId = boarder['room_id'] as int;
    final submeterShare = await _getBoarderSubmeterShareForMonth(
      db,
      boarderId,
      roomId,
      dueDate,
    );
    return {
      'amount': _roundCurrency(baseRent + submeterShare),
      'base_rent_amount': _roundCurrency(baseRent),
      'submeter_share_amount': submeterShare,
    };
  }

  Future<double> _getBoarderSubmeterShareForMonth(
    DatabaseExecutor db,
    int boarderId,
    int roomId,
    DateTime month,
  ) async {
    final roomRows = await db.query(
      'rooms',
      columns: ['uses_submeter'],
      where: 'id = ?',
      whereArgs: [roomId],
      limit: 1,
    );
    if (roomRows.isEmpty ||
        (roomRows.first['uses_submeter'] as num).toInt() != 1) {
      return 0;
    }

    final chargeRows = await db.query(
      'room_submeter_charges',
      columns: ['id', 'total_amount'],
      where: 'room_id = ? AND charge_month = ?',
      whereArgs: [roomId, _monthKey(month)],
      limit: 1,
    );
    if (chargeRows.isEmpty) return 0;

    final chargeId = chargeRows.first['id'] as int;
    final allocationRows = await db.query(
      'room_submeter_allocations',
      columns: ['assigned_amount'],
      where: 'charge_id = ? AND boarder_id = ?',
      whereArgs: [chargeId, boarderId],
      limit: 1,
    );
    if (allocationRows.isNotEmpty) {
      return _roundCurrency(
        (allocationRows.first['assigned_amount'] as num).toDouble(),
      );
    }

    final totalAmount = (chargeRows.first['total_amount'] as num).toDouble();
    if (totalAmount <= 0) return 0;

    final occupantRows = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM boarders WHERE room_id = ? AND is_active = 1',
      [roomId],
    );
    final occupantCount = (occupantRows.first['count'] as num).toInt();
    if (occupantCount <= 0) return 0;

    return _roundCurrency(totalAmount / occupantCount);
  }

  Future<void> _insertPaymentIfMissing(
    DatabaseExecutor db,
    int boarderId,
    DateTime dueDate,
  ) async {
    final dueDateStr = DateFormat('yyyy-MM-dd').format(dueDate);
    final exists = await db.query(
      'payments',
      where: 'boarder_id = ? AND due_date = ?',
      whereArgs: [boarderId, dueDateStr],
      limit: 1,
    );
    if (exists.isNotEmpty) return;

    final boarders = await db.query(
      'boarders',
      where: 'id = ?',
      whereArgs: [boarderId],
      limit: 1,
    );
    if (boarders.isEmpty) return;

    final paymentValues = await _buildPaymentValues(
      db,
      boarders.first,
      dueDate,
    );
    await db.insert('payments', {
      'boarder_id': boarderId,
      'due_date': dueDateStr,
      ...paymentValues,
      'paid_date': null,
      'boarder_confirmed': 0,
      'confirmation_timestamp': null,
      'receipt_generated': 0,
      'landlady_notes': null,
    });
  }

  Future<void> _syncUnpaidPaymentsForBoarder(
    DatabaseExecutor db,
    int boarderId,
  ) async {
    final boarders = await db.query(
      'boarders',
      where: 'id = ?',
      whereArgs: [boarderId],
      limit: 1,
    );
    if (boarders.isEmpty) return;
    final boarder = boarders.first;

    final payments = await db.query(
      'payments',
      where: 'boarder_id = ? AND paid_date IS NULL',
      whereArgs: [boarderId],
    );
    for (final payment in payments) {
      final dueDate = DateTime.parse(payment['due_date'] as String);
      final values = await _buildPaymentValues(db, boarder, dueDate);
      await db.update(
        'payments',
        values,
        where: 'id = ?',
        whereArgs: [payment['id']],
      );
    }
  }

  Future<void> _syncUnpaidPaymentsForRoomMonth(
    DatabaseExecutor db,
    int roomId,
    DateTime month,
  ) async {
    await _syncPaymentsForRoomMonth(db, roomId, month, includePaid: false);
  }

  Future<void> _syncPaymentsForRoomMonth(
    DatabaseExecutor db,
    int roomId,
    DateTime month, {
    required bool includePaid,
  }) async {
    final startStr = _monthKey(month);
    final endStr = _monthKey(DateTime(month.year, month.month + 1, 1));
    final boarders = await db.query(
      'boarders',
      where: 'room_id = ? AND is_active = 1',
      whereArgs: [roomId],
    );
    for (final boarder in boarders) {
      final values = await _buildPaymentValues(db, boarder, month);
      await db.update(
        'payments',
        values,
        where: includePaid
            ? 'boarder_id = ? AND due_date >= ? AND due_date < ?'
            : 'boarder_id = ? AND paid_date IS NULL AND due_date >= ? AND due_date < ?',
        whereArgs: [boarder['id'], startStr, endStr],
      );
    }
  }

  Future<void> _syncAllUnpaidPaymentsForRoom(
    DatabaseExecutor db,
    int roomId,
  ) async {
    final months = await db.rawQuery(
      '''
      SELECT DISTINCT substr(p.due_date, 1, 7) AS due_month
      FROM payments p
      JOIN boarders b ON p.boarder_id = b.id
      WHERE b.room_id = ? AND p.paid_date IS NULL
    ''',
      [roomId],
    );
    for (final row in months) {
      final dueMonth = row['due_month'] as String?;
      if (dueMonth == null) continue;
      final month = DateTime.parse('$dueMonth-01');
      await _syncUnpaidPaymentsForRoomMonth(db, roomId, month);
    }
  }

  Future<Map<String, dynamic>> getRoomMonthSummary(
    int roomId,
    DateTime month,
  ) async {
    final db = await database;
    final firstDay = DateTime(month.year, month.month, 1);
    final lastDay = DateTime(month.year, month.month + 1, 0);
    final fmt = DateFormat('yyyy-MM-dd');
    await _ensureRoomPaymentsForMonth(db, roomId, month);
    final result = await db.rawQuery('''
      SELECT
        COUNT(*) as total_boarders,
        COALESCE(SUM(CASE WHEN paid_date IS NOT NULL THEN 1 ELSE 0 END), 0) as paid_count,
        COALESCE(SUM(CASE WHEN paid_date IS NULL THEN 1 ELSE 0 END), 0) as unpaid_count,
        COALESCE(SUM(amount), 0) as total_expected,
        COALESCE(SUM(CASE WHEN paid_date IS NOT NULL THEN amount ELSE 0 END), 0) as total_collected
      FROM payments p
      JOIN boarders b ON p.boarder_id = b.id
      WHERE b.room_id = ? AND b.is_active = 1
        AND p.due_date >= ? AND p.due_date <= ?
    ''', [roomId, fmt.format(firstDay), fmt.format(lastDay)]);
    return result.first;
  }

  Future<Map<int, Map<String, dynamic>>> getBoarderPaymentDetailsForMonth(
    int roomId,
    DateTime month,
  ) async {
    final db = await database;
    final firstDay = DateTime(month.year, month.month, 1);
    final lastDay = DateTime(month.year, month.month + 1, 0);
    final fmt = DateFormat('yyyy-MM-dd');

    final boarders = await db.query(
      'boarders',
      where: 'room_id = ? AND is_active = 1',
      whereArgs: [roomId],
    );

    final result = <int, Map<String, dynamic>>{};
    for (final boarder in boarders) {
      final boarderId = boarder['id'] as int;
      await ensureMonthlyPayments(db, boarderId);
      final payments = await db.query(
        'payments',
        where: 'boarder_id = ? AND due_date >= ? AND due_date <= ?',
        whereArgs: [boarderId, fmt.format(firstDay), fmt.format(lastDay)],
      );

      var isPaid = false;
      var amount = 0.0;
      int? paymentId;
      String? paidDate;
      var baseRent = 0.0;
      var submeterShare = 0.0;

      if (payments.isEmpty) continue;

      for (final payment in payments) {
        amount += (payment['amount'] as num).toDouble();
        baseRent = (payment['base_rent_amount'] as num?)?.toDouble() ?? 0;
        submeterShare =
            (payment['submeter_share_amount'] as num?)?.toDouble() ?? 0;
        if (payment['paid_date'] != null) {
          isPaid = true;
          paidDate = payment['paid_date'] as String?;
          paymentId = payment['id'] as int?;
        }
      }

      result[boarderId] = {
        'is_paid': isPaid,
        'amount': amount,
        'payment_id': paymentId,
        'paid_date': paidDate,
        'due_date': payments.first['due_date'],
        'name': boarder['name'],
        'monthly_rent': boarder['monthly_rent'],
        'base_rent_amount': baseRent,
        'submeter_share_amount': submeterShare,
      };
    }
    return result;
  }

  Future<void> _ensureRoomPaymentsForMonth(
    Database db,
    int roomId,
    DateTime month,
  ) async {
    final boarders = await db.query(
      'boarders',
      where: 'room_id = ? AND is_active = 1',
      whereArgs: [roomId],
    );
    for (final boarder in boarders) {
      await ensurePaymentsThrough(db, boarder['id'] as int, month);
    }
  }

  Future<List<DateTime>> getDistinctPaymentMonthsForRoom(int roomId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT DISTINCT strftime('%Y-%m', due_date) as ym
      FROM payments p
      JOIN boarders b ON p.boarder_id = b.id
      WHERE b.room_id = ? AND b.is_active = 1
      ORDER BY ym ASC
    ''', [roomId]);
    return rows.map((r) {
      final parts = (r['ym'] as String).split('-');
      return DateTime(int.parse(parts[0]), int.parse(parts[1]), 1);
    }).toList();
  }
}
