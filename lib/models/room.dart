class Room {
  int? id;
  String name;
  String createdAt;

  Room({this.id, required this.name, required this.createdAt});

  Map<String, dynamic> toMap() => {'name': name};
  factory Room.fromMap(Map<String, dynamic> map) => Room(
    id: map['id'],
    name: map['name'],
    createdAt: map['created_at'],
  );
}
