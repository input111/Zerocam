import 'package:flutter/material.dart';

final GlobalKey<ScaffoldMessengerState> appMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void showAppToast(String message) {
  final messenger = appMessengerKey.currentState;
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
      ),
      backgroundColor: const Color(0xF018181B),
      behavior: SnackBarBehavior.floating,
      shape: const StadiumBorder(),
      elevation: 0,
      duration: const Duration(milliseconds: 2200),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      margin: const EdgeInsets.fromLTRB(40, 0, 40, 96),
    ),
  );
}
