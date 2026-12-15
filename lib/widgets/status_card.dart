import 'package:flutter/material.dart';

class StatusCard extends StatelessWidget {
  const StatusCard(
      {super.key,
      required this.title,
      required this.value,
      required this.icon,
      this.description});
  final String title;
  final String value;
  final IconData icon;
  final String? description;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            CircleAvatar(
                backgroundColor: const Color(0xFFEAF1FF),
                child: Icon(icon, color: const Color(0xFF2563EB))),
            const SizedBox(width: 14),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title, style: const TextStyle(color: Colors.black54)),
                  const SizedBox(height: 5),
                  Text(value,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  if (description != null)
                    Text(description!,
                        style: const TextStyle(
                            fontSize: 11, color: Colors.black54)),
                ])),
          ]),
        ),
      );
}
