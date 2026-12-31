import 'package:flutter/material.dart';

abstract final class Palette {
  static const canvas = Colors.white;
  static const ink = Color(0xFF16213A);
  static const muted = Color(0xFF43516B);
  static const action = Color(0xFF124FC8);
  static const live = Color(0xFF0284C7);
  static const composer = Color(0xFFEEF3FF);
  static const line = Color(0xFFDAE2F8);
  static const gradient = LinearGradient(
    colors: [Color(0xff0959d8), Color(0xff4f45cc)],
  );
}
