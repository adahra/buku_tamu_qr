// Breakpoints for adaptive layouts
// Based on Material Design breakpoints: https://m3.material.io/foundations/layout/applying-layout/window-size-classes

/// Minimum width for compact (phone) window size class
const double compactBreakpoint = 600.0;

/// Minimum width for medium (tablet) window size class
const double mediumBreakpoint = 840.0;

const double breakpointMaxContentWidth = 800.0;
const double expandedBreakpoint = 1200.0;

/// Maximum content width for readability on large screens
const double maxContentWidth = 800.0;

/// Maximum form width for readability
const double maxFormWidth = 560.0;

/// Maximum badge preview width
const double maxBadgePreviewWidth = 400.0;

/// Window size class enum for semantic layout decisions
enum WindowSizeClass {
  compact,   // < 600dp - phones
  medium,    // 600-839dp - tablets, foldables
  expanded;  // >= 840dp - desktop, large tablets

  static WindowSizeClass fromWidth(double width) {
    if (width >= expandedBreakpoint) return WindowSizeClass.expanded;
    if (width >= compactBreakpoint) return WindowSizeClass.medium;
    return WindowSizeClass.compact;
  }
}

/// Extension for convenient layout decisions
extension WindowSizeClassLayout on WindowSizeClass {
  bool get isCompact => this == WindowSizeClass.compact;
  bool get isMediumOrLarger => this != WindowSizeClass.compact;
  bool get isExpanded => this == WindowSizeClass.expanded;

  /// Returns true if layout should use two-pane (sidebar + content) pattern
  bool get shouldUseTwoPane => isMediumOrLarger;

  /// Returns max content width for this size class
  double get maxContentWidth {
    switch (this) {
      case WindowSizeClass.compact:
        return double.infinity;
      case WindowSizeClass.medium:
      case WindowSizeClass.expanded:
        return breakpointMaxContentWidth;
    }
  }
}