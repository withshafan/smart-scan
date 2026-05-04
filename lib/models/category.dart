class Category {
  final String id;
  final String name;
  final String icon;
  final String color;
  int documentCount;
  final bool isDefault;

  Category({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.documentCount = 0,
    this.isDefault = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'icon': icon,
      'color': color,
      'documentCount': documentCount,
      'isDefault': isDefault ? 1 : 0,
    };
  }

  factory Category.fromMap(Map<String, dynamic> map) {
    return Category(
      id: map['id'],
      name: map['name'],
      icon: map['icon'],
      color: map['color'],
      documentCount: map['documentCount'] ?? 0,
      isDefault: (map['isDefault'] == 1 || map['isDefault'] == true),
    );
  }
}
