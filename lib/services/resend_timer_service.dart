import 'dart:async';
import 'package:flutter/foundation.dart';

class ResendTimerService {
  ResendTimerService._();
  static final instance = ResendTimerService._();

  static const _duration = 60;

  int _secondsLeft = 0;
  Timer? _timer;

  final ValueNotifier<int> secondsLeft = ValueNotifier<int>(0);

  bool get canResend => secondsLeft.value <= 0;

  void start() {
    _timer?.cancel();
    _secondsLeft = _duration;
    secondsLeft.value = _secondsLeft;

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _secondsLeft--;
      secondsLeft.value = _secondsLeft;
      if (_secondsLeft <= 0) {
        timer.cancel();
      }
    });
  }
}
