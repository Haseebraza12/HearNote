import 'dart:convert';
import 'package:flutter/services.dart';
import '../domain/speech_engine.dart';

/// TinyASR v10 emits sentence commits and a revisable open sentence.
class TinyTranscript {
  TinyTranscript({this.lines = false});
  final bool lines;
  final _committed = StringBuffer();
  String _partial = '';
  final review = <ReviewWord>[];
  String? detected;
  bool _boundary = false;

  String apply(String json) {
    for (final event in jsonDecode(json) as List) {
      switch (event['type']) {
        case 'boundary':
          _boundary = true;
        case 'language':
          detected = event['code'];
        case 'replace':
        case 'commit':
          if (event['type'] == 'replace') {
            _committed.clear();
            review.clear();
          }
          _partial = '';
          for (final word in event['words'] as List) {
            final text = (word['text'] as String).trim();
            if (text.isEmpty) continue;
            if (_committed.isNotEmpty && word['join'] != true) {
              _committed.write(lines && _boundary ? '\n' : ' ');
            }
            if ((word['score'] as num? ?? 1) < .45) {
              review.add((start: _committed.length, word: text));
            }
            _committed.write(text);
            _boundary = RegExp(r'[.!?۔؟।]$').hasMatch(text);
          }
          if (event['break'] == true) _boundary = true;
        case 'partial':
          final buf = StringBuffer();
          for (final word in [...event['open'], ...event['tail']]) {
            if (word['join'] != true &&
                (buf.isNotEmpty || _committed.isNotEmpty)) {
              buf.write(lines && buf.isEmpty && _boundary ? '\n' : ' ');
            }
            buf.write(word['text']);
          }
          _partial = buf.toString();
      }
    }
    return '$_committed$_partial'.trim();
  }

  SpeechUpdate update(String events, {bool finalResult = false}) =>
      SpeechUpdate(
        apply(events),
        isFinal: finalResult,
        review: review,
        detected: detected,
      );
}

class TinyAsrEngine
    implements
        SpeechEngine,
        SpeechSettings,
        OfflineConfigurable,
        VoiceActivity {
  @override
  void Function(double)? onVoice;
  RecognitionMode _mode = RecognitionMode.tiny;
  SpeechOptions _options = const SpeechOptions();
  @override
  void configure(RecognitionMode mode, SpeechOptions options) {
    _mode = mode;
    _options = options;
  }

  static Future<Map<String, int>> models(String action, [String? name]) async =>
      await _channel.invokeMapMethod<String, int>(action, {'name': name}) ?? {};
  static Future<Map<String, String>> inputs() async =>
      await _channel.invokeMapMethod<String, String>('inputs') ?? {};
  static const _channel = MethodChannel('hearnote/tinyasr');
  int _session = 0;
  void Function(SpeechUpdate)? _result;
  late void Function(String) _error;
  late TinyTranscript _text;

  @override
  Future<bool> initialize({
    required void Function(String) onStatus,
    required void Function(String) onError,
  }) async {
    _error = onError;
    _channel.setMethodCallHandler((call) async {
      if (call.arguments['id'] != _session || _result == null) return;
      if (call.method == 'voice') {
        onVoice?.call((call.arguments['level'] as num).toDouble());
      } else if (call.method == 'events') {
        _result!(_text.update(call.arguments['data'] as String));
      } else if (call.method == 'failed') {
        _result = null;
        _error(call.arguments['code'] ?? 'tiny_audio');
      } else if (call.method == 'done') {
        final finalText = _text.update('[]', finalResult: true);
        final callback = _result!;
        _result = null;
        if (finalText.words.isEmpty) {
          _error('no_match');
        } else {
          callback(finalText);
          onStatus('done');
        }
      }
    });
    return true;
  }

  @override
  Future<List<String>> locales() async =>
      CaptionLanguage.values.map((l) => l.preferredLocale).toList();

  @override
  Future<void> listen({
    required String locale,
    required bool offline,
    required void Function(SpeechUpdate) onResult,
  }) async {
    _text = TinyTranscript(lines: _options.lines);
    _result = onResult;
    final id = ++_session;
    try {
      await _channel.invokeMethod<void>('start', {
        ..._options.values,
        'engine': _mode.name,
        'lang': locale.split(RegExp('[-_]')).first,
        'id': id,
      });
    } catch (_) {
      if (id == _session) _result = null;
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    final events = await _channel.invokeMethod<String>('stop');
    final result = _result;
    _result = null;
    if (events != null && result != null) {
      final update = _text.update(events, finalResult: true);
      if (update.words.isEmpty) throw StateError('no_match');
      result(update);
    }
  }

  @override
  Future<void> cancel() async {
    _session++;
    _result = null;
    await _channel.invokeMethod<void>('cancel');
  }

  @override
  Future<void> openSettings() => _channel.invokeMethod<void>('settings');
}
