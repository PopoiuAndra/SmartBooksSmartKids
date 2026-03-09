import 'package:hive/hive.dart';
import 'dart:typed_data';

part 'book.g.dart';

@HiveType(typeId: 0)
class Book extends HiveObject {
  @HiveField(0)
  final String id;
  @HiveField(1)
  String title;
  @HiveField(2)
  final String author;
  @HiveField(3)
  Uint8List? picture;
  @HiveField(4)
  String description;
  @HiveField(5)
  List<String> filters;
  @HiveField(6)
  List<Uint8List>? pages; 

  Book({
    required this.id,
    required this.title,
    required this.author,
    required this.picture,
    required this.description,
    required this.filters,
    this.pages,
  });

  factory Book.fromJson(Map<String, dynamic> json) {
    return Book(
      id: json['id'],
      title: json['title'],
      author: json['author'],
      picture: null,
      description: json['description'],
      filters: List<String>.from(json['filters']),
      pages: null,
    );
  }
}