import 'package:eism/core/liquid_glass_config.dart';
import 'package:eism/core/theme/aurora_theme.dart';
import 'package:eism/core/theme/liquid_glass_theme.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  static const String visualThemeKey = 'aurora_visual_theme';
  static const String _themeKey = 'theme_mode';
  static const String _frostKey = 'ethereal_frost';
  static const String _blurKey = 'ethereal_blur';
  static const String _enabledKey = 'ethereal_enabled';
  static const String _fidelityKey = 'ethereal_fidelity';
  static const String _animationSpeedKey = 'ethereal_animation_speed';
  static const String _breathingScaleKey = 'ethereal_breathing_scale';

  AuroraVisualTheme _visualTheme = AuroraVisualTheme.signature;
  AuroraVisualTheme get visualTheme => _visualTheme;
  late final Future<void> initialized;
  Future<void> _writes = Future.value();
  bool _disposed = false;
  int _modeRevision = 0, _visualRevision = 0, _glassRevision = 0;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Serialize preference writes so rapid switching persists the last choice.
  Future<void> _persist(Future<void> Function(SharedPreferences) write) {
    final next = _writes.then((_) async {
      await initialized;
      await write(await SharedPreferences.getInstance());
    });
    _writes = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  Future<void> setVisualTheme(AuroraVisualTheme value) {
    ++_visualRevision;
    _visualTheme = value;
    _notify();
    return _persist((prefs) async {
      if (!await prefs.setString(visualThemeKey, value.name)) {
        throw StateError('Unable to persist visual theme');
      }
    });
  }

  /// Reset the two Aurora axes only; legacy optical preferences are retained.
  Future<void> restoreDefaultAppearance() async {
    final visual = setVisualTheme(AuroraVisualTheme.signature);
    final mode = setThemeMode(ThemeMode.system);
    await Future.wait([visual, mode]);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  ThemeMode _themeMode = ThemeMode.system;
  LiquidGlassConfig _glassConfig = const LiquidGlassConfig();

  ThemeMode get themeMode => _themeMode;
  LiquidGlassConfig get glassConfig => _glassConfig;

  LiquidGlassTheme get glassTheme {
    return LiquidGlassTheme(
      isEnabled: _glassConfig.isEnabled,
      blurIntensity: _glassConfig.blurIntensity,
      frostAmount: _glassConfig.frostAmount,
      transparency: _glassConfig.transparency,
      borderOpacity: _glassConfig.borderOpacity,
      highlightIntensity: _glassConfig.highlightIntensity,
      cornerRadius: _glassConfig.cornerRadius,
      noiseOpacity: _glassConfig.noiseOpacity,
      rimIntensity: _glassConfig.rimIntensity,
      specularComplexity: _glassConfig.specularComplexity,
      refractionDistortion: _glassConfig.refractionDistortion,
      chromaticIntensity: _glassConfig.chromaticIntensity,
      interactiveSensitivity: _glassConfig.interactiveSensitivity,
      breathingScale: _glassConfig.breathingScale,
      breathingSpeed: _glassConfig.breathingSpeed,
      animationSpeed: _glassConfig.animationSpeed,
      fidelity: _glassConfig.fidelity,
    );
  }

  ThemeProvider() {
    initialized = _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();

    final themeIndex = prefs.get(_themeKey);
    if (_modeRevision == 0 &&
        themeIndex is int &&
        themeIndex >= 0 &&
        themeIndex < ThemeMode.values.length) {
      _themeMode = ThemeMode.values[themeIndex];
    }
    if (_visualRevision == 0) {
      _visualTheme = AuroraVisualTheme.parse(prefs.get(visualThemeKey));
    }

    double? number(String key) {
      final value = prefs.get(key);
      return value is num && value.isFinite ? value.toDouble() : null;
    }

    final frost = number(_frostKey);
    final blur = number(_blurKey);
    final enabled = prefs.get(_enabledKey);
    final fidelityIndex = prefs.get(_fidelityKey);
    final animationSpeed = number(_animationSpeedKey);
    final breathingScale = number(_breathingScaleKey);

    if (_glassRevision == 0) {
      _glassConfig = _glassConfig.copyWith(
        frostAmount: frost,
        blurIntensity: blur,
        isEnabled: enabled is bool ? enabled : null,
        fidelity:
            fidelityIndex is int &&
                fidelityIndex >= 0 &&
                fidelityIndex < LiquidFidelity.values.length
            ? LiquidFidelity.values[fidelityIndex]
            : null,
        animationSpeed: animationSpeed,
        breathingScale: breathingScale,
      );
    }

    _notify();
  }

  Future<void> setThemeMode(ThemeMode mode) {
    ++_modeRevision;
    _themeMode = mode;
    _notify();
    return _persist((prefs) async {
      if (!await prefs.setInt(_themeKey, mode.index)) {
        throw StateError('Unable to persist appearance');
      }
    });
  }

  Future<void> updateGlassConfig(LiquidGlassConfig config) {
    ++_glassRevision;
    _glassConfig = config;
    _notify();
    return _persist((prefs) async {
      await prefs.setDouble(_frostKey, config.frostAmount);
      await prefs.setDouble(_blurKey, config.blurIntensity);
      await prefs.setBool(_enabledKey, config.isEnabled);
      await prefs.setInt(_fidelityKey, config.fidelity.index);
      await prefs.setDouble(_animationSpeedKey, config.animationSpeed);
      await prefs.setDouble(_breathingScaleKey, config.breathingScale);
    });
  }

  bool get isDarkMode {
    if (_themeMode == ThemeMode.system) {
      return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;
    }
    return _themeMode == ThemeMode.dark;
  }
}
