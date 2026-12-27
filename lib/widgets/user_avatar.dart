import 'package:flutter/material.dart';

/// Tên gọi trong họ tên Việt là từ cuối: "Nguyễn Văn an" thành "An".
String givenNameOf(String fullName) {
  final name = fullName.trim().split(RegExp(r'\s+')).last;
  if (name.isEmpty) return '';
  return name.characters.first.toUpperCase() +
      name.characters.skip(1).toString();
}

/// Đĩa màu với chữ cái đầu của tên gọi.
class UserAvatar extends StatelessWidget {
  const UserAvatar({required this.name, this.radius = 24, super.key});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final givenName = givenNameOf(name);
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFF5B4BFF),
      foregroundColor: Colors.white,
      child: givenName.isEmpty
          ? const Icon(Icons.person_outline_rounded)
          : ExcludeSemantics(
              child: Text(
                givenName.characters.first,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: Colors.white),
              ),
            ),
    );
  }
}
