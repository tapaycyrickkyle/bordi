class Boarder {
  int? id;
  String name;
  String? phone;
  int roomId;
  double monthlyRent;
  String moveInDate;
  int isActive;
  String createdAt;

  Boarder({
    this.id,
    required this.name,
    this.phone,
    required this.roomId,
    required this.monthlyRent,
    required this.moveInDate,
    this.isActive = 1,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'name': name,
    'phone': phone,
    'room_id': roomId,
    'monthly_rent': monthlyRent,
    'move_in_date': moveInDate,
    'is_active': isActive,
  };

  factory Boarder.fromMap(Map<String, dynamic> map) => Boarder(
    id: map['id'],
    name: map['name'],
    phone: map['phone'],
    roomId: map['room_id'],
    monthlyRent: map['monthly_rent'],
    moveInDate: map['move_in_date'],
    isActive: map['is_active'],
    createdAt: map['created_at'],
  );
}
