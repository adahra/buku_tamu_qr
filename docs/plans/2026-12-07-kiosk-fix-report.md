# Kiosk Fix Report — Task 1 (KioskFix)

Status: DONE
Commit: 06e5901 fix(kiosk): pop back to scanner after save and surface empty QR feedback

## Files changed
- lib/presentation/screens/form_screen.dart
- lib/presentation/screens/kiosk_screen.dart

## Fix 1 — form_screen.dart post-save navigation
Before: `context.go(widget.kioskMode ? '/kiosk' : '/');`
After:
```dart
if (widget.kioskMode) {
  context.pop();
} else {
  context.go('/');
}
```
Kiosk mode now pops the pushed `/form` route, returning to the still-mounted
kiosk screen with its back stack and snackbar host intact. Non-kiosk keeps
`context.go('/')`.

## Fix 2 — kiosk_screen.dart empty/null rawValue
Before: `if (rawValue == null || rawValue.isEmpty) return;` (silent)
After:
```dart
if (rawValue == null || rawValue.isEmpty) {
  HapticFeedback.lightImpact();
  SystemSound.play(SystemSoundType.click);
  _showError('QR tidak valid');
  return;
}
```
Feedback fires before any JSON parse; `_isProcessing` is never set, so the
scanner keeps delivering frames.

## Checks
- `flutter analyze --fatal-infos` → No issues found! (5.0s)
- `flutter test` → 80/80 passed

## Concerns
- Reviewer's Minor note (AppBar present in kiosk vs. spec's no-app-bar) left
  untouched — functional, out of scope.
- Pre-existing uncommitted changes in lib/core/router/app_router.dart and
  lib/presentation/screens/home_screen.dart belong to other tasks; not staged.