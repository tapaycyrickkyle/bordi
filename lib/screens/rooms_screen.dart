import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../database/database_helper.dart';
import '../main.dart';
import '../services/refresh_service.dart';
import '../widgets/classic_ui.dart';
import '../widgets/app_feedback.dart';
import '../widgets/shimmer_loading.dart';
import 'room_detail_screen.dart';

class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  List<Map<String, dynamic>> _rooms = [];
  Map<int, int> _boarderCounts = {};
  Map<int, int> _dueOrLateCounts = {};
  final _nameController = TextEditingController();
  final _capacityController = TextEditingController();
  int? _editingId;
  bool _usesSubmeter = false;
  String _filter = 'All';
  bool _loading = true;
  bool _isLoadingRooms = false;

  @override
  void initState() {
    super.initState();
    _loadRooms();
    tabChangeNotifier.addListener(_handleTabChange);
  }

  @override
  void dispose() {
    tabChangeNotifier.removeListener(_handleTabChange);
    super.dispose();
  }

  void _handleTabChange() {
    if (RefreshService.activeTabNotifier.value != 1) return;
    if (RefreshService.consume(RefreshTarget.rooms)) {
      _loadRooms();
    }
  }

  Future<void> _loadRooms() async {
    if (_isLoadingRooms) return;
    _isLoadingRooms = true;
    final db = DatabaseHelper.instance;
    try {
      final rooms = await db.getRooms();
      final counts = <int, int>{};
      final dueOrLateCounts = await db.getDueOrLateCountsByRoom();
      for (final room in rooms) {
        final boarders = await db.getBoardersByRoom(room['id']);
        counts[room['id']] = boarders.length;
      }
      if (mounted) {
        setState(() {
          _rooms = rooms;
          _boarderCounts = counts;
          _dueOrLateCounts = dueOrLateCounts;
          _loading = false;
        });
      }
      RefreshService.consume(RefreshTarget.rooms);
    } finally {
      _isLoadingRooms = false;
    }
  }

  List<Map<String, dynamic>> get _filtered {
    if (_filter == 'All') return _rooms;
    if (_filter == 'Occupied') {
      return _rooms.where((r) => (_boarderCounts[r['id']] ?? 0) > 0).toList();
    }
    if (_filter == 'Vacant') {
      return _rooms.where((r) => (_boarderCounts[r['id']] ?? 0) == 0).toList();
    }
    return _rooms;
  }

  void _showForm({Map<String, dynamic>? room}) {
    _editingId = room?['id'];
    _nameController.text = room?['name'] ?? '';
    _capacityController.text = room != null
        ? (room['capacity'] ?? 4).toString()
        : '4';
    _usesSubmeter = ((room?['uses_submeter'] ?? 0) as num).toInt() == 1;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          actionsOverflowDirection: VerticalDirection.down,
          actionsOverflowButtonSpacing: 8,
          title: Text(
            _editingId == null ? 'Add Room' : 'Edit Room',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1C1C1C),
            ),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameController,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [_AllCapsFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Room name',
                    prefixIcon: Icon(Icons.meeting_room_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _capacityController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Maximum boarders',
                    prefixIcon: Icon(Icons.group_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                SwitchListTile.adaptive(
                  value: _usesSubmeter,
                  contentPadding: EdgeInsets.zero,
                  activeColor: const Color(0xFF007DFF),
                  activeTrackColor: const Color(0xFF007DFF),
                  inactiveThumbColor: const Color(0xFFF5F8FC),
                  inactiveTrackColor: const Color(0xFFD7E6F7),
                  title: const Text(
                    'Uses submeter',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Split the room electricity total across active boarders.',
                    style: TextStyle(fontSize: 14, color: Color(0xFF607080)),
                  ),
                  onChanged: (value) {
                    setDialogState(() => _usesSubmeter = value);
                  },
                ),
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(fontSize: 16)),
            ),
            FilledButton(
              onPressed: () async {
                if (_nameController.text.isNotEmpty) {
                  final db = DatabaseHelper.instance;
                  final cap = int.tryParse(_capacityController.text) ?? 4;
                  final name = _nameController.text.toUpperCase();
                  if (_editingId == null) {
                    await db.insertRoom(
                      name,
                      capacity: cap,
                      usesSubmeter: _usesSubmeter,
                    );
                  } else {
                    await db.updateRoom(
                      _editingId!,
                      name,
                      capacity: cap,
                      usesSubmeter: _usesSubmeter,
                    );
                  }
                  RefreshService.markStale(RefreshTarget.rooms);
                  if (ctx.mounted) Navigator.pop(ctx);
                  _loadRooms();
                }
              },
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Save', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteRoom(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        actionsOverflowDirection: VerticalDirection.down,
        actionsOverflowButtonSpacing: 8,
        title: const Text(
          'Delete Room',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1C1C1C),
          ),
        ),
        content: const Text(
          'This will also delete all boarders and payments in this room. Continue?',
          style: TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(fontSize: 16)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFBA1A1A),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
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
      await DatabaseHelper.instance.deleteRoom(id);
      RefreshService.markStale(RefreshTarget.rooms);
      _loadRooms();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        statusBarColor: Color(0xFFF5F8FC),
      ),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: _loading
              ? _buildShimmer()
              : RefreshIndicator(
                  onRefresh: () async {
                    HapticFeedback.lightImpact();
                    await _loadRooms();
                  },
                  child: CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          child: _buildTopSection(cs),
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
                            delegate: SliverChildBuilderDelegate((ctx, i) {
                              final room = _filtered[i];
                              final count = _boarderCounts[room['id']] ?? 0;
                              return _roomCard(room, count);
                            }, childCount: _filtered.length),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            HapticFeedback.lightImpact();
            _showForm();
          },
          backgroundColor: cs.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          icon: const Icon(Icons.add),
          label: const Text(
            'Add Room',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
        ),
      ),
    );
  }

  Widget _buildTopSection(ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ClassicPageTitle(
          title: 'Rooms',
          subtitle: 'View room occupancy, manage space, and open room details.',
        ),
        const SizedBox(height: 18),
        const ClassicSectionTitle(
          title: 'Filter',
          subtitle: 'Show all rooms or narrow the list by occupancy.',
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ['All', 'Occupied', 'Vacant'].map((label) {
            final active = _filter == label;
            return ChoiceChip(
              label: Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  color: active ? Colors.white : const Color(0xFF444444),
                ),
              ),
              selected: active,
              selectedColor: const Color(0xFF007DFF),
              backgroundColor: Colors.white,
              side: BorderSide(
                color: active
                    ? const Color(0xFF007DFF)
                    : const Color(0x00000000),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              onSelected: (_) {
                HapticFeedback.selectionClick();
                setState(() => _filter = label);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        Text(
          'Showing ${_filtered.length} room${_filtered.length == 1 ? '' : 's'}',
          style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildShimmer() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        shimmerCard(height: 110),
        const SizedBox(height: 18),
        ...List.generate(
          5,
          (_) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: shimmerCard(height: 112),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return AppEmptyState(
      icon: Icons.meeting_room_outlined,
      iconColor: const Color(0xFF007DFF),
      iconBackgroundColor: const Color(0xFFE5F1FF),
      title: 'No rooms found',
      message: _filter != 'All'
          ? 'No rooms match the filter you selected.'
          : 'Tap Add Room to start tracking occupancy and payments.',
    );
  }

  Widget _roomCard(Map<String, dynamic> room, int count) {
    final heroTag = 'room_${room['id']}';
    final capacity = (room['capacity'] ?? 4) as int;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.of(context, rootNavigator: true)
                .push(
                  MaterialPageRoute(
                    builder: (_) => RoomDetailScreen(
                      roomId: room['id'],
                      roomName: room['name'],
                      heroTag: heroTag,
                    ),
                  ),
                )
                .then((_) => _loadRooms());
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final occupancyLabel =
                  '$count of $capacity boarder${capacity == 1 ? '' : 's'}';
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      room['name'] as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF12304A),
                                      ),
                                    ),
                                  ),
                                  if ((_dueOrLateCounts[room['id']] ?? 0) > 0)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: Container(
                                        width: 22,
                                        height: 22,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFBA1A1A),
                                          shape: BoxShape.circle,
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          '${_dueOrLateCounts[room['id']]}',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                occupancyLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF5C7087),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _roomMenu(room),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _roomMenu(Map<String, dynamic> room) {
    return PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 112),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.white,
      icon: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F7FB),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE0EAF4)),
        ),
        child: const Icon(
          Icons.more_horiz_rounded,
          size: 18,
          color: Color(0xFF607080),
        ),
      ),
      onSelected: (action) {
        if (action == 'edit') _showForm(room: room);
        if (action == 'delete') _deleteRoom(room['id']);
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'edit',
          height: 40,
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'Edit',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF12304A),
            ),
          ),
        ),
        const PopupMenuItem(
          value: 'delete',
          height: 40,
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'Delete',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFFBA1A1A),
            ),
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
