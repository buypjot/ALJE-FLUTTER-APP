import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum NotificationType {
  success,
  warning,
  error,
  info,
}

class HapticManager {
  static Future<void> vibrateForType(NotificationType type) async {
    try {
      switch (type) {
        case NotificationType.success:
          await HapticFeedback.selectionClick();
          break;
        case NotificationType.warning:
          await HapticFeedback.lightImpact();
          break;
        case NotificationType.error:
          await HapticFeedback.mediumImpact();
          break;
        case NotificationType.info:
          await HapticFeedback.lightImpact();
          break;
      }
    } catch (e) {
      print('Haptic feedback error: $e');
    }
  }
}

class CompactTopRightNotifications {
  static OverlayEntry? _overlayEntry;
  static bool _isShowing = false;
  static List<Map<String, dynamic>> _notificationQueue = [];

  static void showNotification({
    required BuildContext context,
    required String message,
    required NotificationType type,
    String? title,
    int duration = 4000,
    bool vibrate = true,
    VoidCallback? onDismiss,
  }) {
    final notificationData = {
      'message': message,
      'type': type,
      'title': title,
      'duration': duration,
      'vibrate': vibrate,
      'onDismiss': onDismiss,
    };

    _notificationQueue.add(notificationData);

    if (!_isShowing) {
      _showNextNotification(context);
    }
  }

  static void _showNextNotification(BuildContext context) {
    if (_notificationQueue.isEmpty) {
      _isShowing = false;
      return;
    }

    _isShowing = true;
    final notification = _notificationQueue.removeAt(0);

    if (notification['vibrate']) {
      HapticManager.vibrateForType(notification['type']);
    }

    _overlayEntry = OverlayEntry(
      builder: (context) => _SimpleNotificationWidget(
        message: notification['message'],
        type: notification['type'],
        title: notification['title'],
        duration: notification['duration'],
        onDismiss: () {
          _overlayEntry?.remove();
          _isShowing = false;

          if (notification['onDismiss'] != null) {
            notification['onDismiss']!();
          }

          Future.delayed(const Duration(milliseconds: 200), () {
            _showNextNotification(context);
          });
        },
      ),
    );

    final overlay = Overlay.of(context, rootOverlay: true);
    if (overlay != null) {
      overlay.insert(_overlayEntry!);
    }
  }

  // Helper methods
  static void showSuccess({
    required BuildContext context,
    required String message,
    String? title,
    int duration = 4000,
    bool vibrate = true,
    VoidCallback? onDismiss,
  }) {
    showNotification(
      context: context,
      message: message,
      type: NotificationType.success,
      title: title ?? 'Success',
      duration: duration,
      vibrate: vibrate,
      onDismiss: onDismiss,
    );
  }

  static void showWarning({
    required BuildContext context,
    required String message,
    String? title,
    int duration = 4000,
    bool vibrate = true,
    VoidCallback? onDismiss,
  }) {
    showNotification(
      context: context,
      message: message,
      type: NotificationType.warning,
      title: title ?? 'Warning',
      duration: duration,
      vibrate: vibrate,
      onDismiss: onDismiss,
    );
  }

  static void showError({
    required BuildContext context,
    required String message,
    String? title,
    int duration = 5000,
    bool vibrate = true,
    VoidCallback? onDismiss,
  }) {
    showNotification(
      context: context,
      message: message,
      type: NotificationType.error,
      title: title ?? 'Error',
      duration: duration,
      vibrate: vibrate,
      onDismiss: onDismiss,
    );
  }

  static void showInfo({
    required BuildContext context,
    required String message,
    String? title,
    int duration = 3000,
    bool vibrate = false,
    VoidCallback? onDismiss,
  }) {
    showNotification(
      context: context,
      message: message,
      type: NotificationType.info,
      title: title ?? 'Info',
      duration: duration,
      vibrate: vibrate,
      onDismiss: onDismiss,
    );
  }

  // Quick helper methods without title
  static void showQuickSuccess({
    required BuildContext context,
    required String message,
    bool vibrate = true,
  }) {
    showSuccess(
      context: context,
      message: message,
      title: null,
      vibrate: vibrate,
    );
  }

  static void showQuickWarning({
    required BuildContext context,
    required String message,
    bool vibrate = true,
  }) {
    showWarning(
      context: context,
      message: message,
      title: null,
      vibrate: vibrate,
    );
  }

  static void showQuickError({
    required BuildContext context,
    required String message,
    bool vibrate = true,
  }) {
    showError(
      context: context,
      message: message,
      title: null,
      vibrate: vibrate,
    );
  }
}

class _SimpleNotificationWidget extends StatefulWidget {
  final String message;
  final NotificationType type;
  final String? title;
  final int duration;
  final VoidCallback onDismiss;

  const _SimpleNotificationWidget({
    required this.message,
    required this.type,
    this.title,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_SimpleNotificationWidget> createState() =>
      _SimpleNotificationWidgetState();
}

class _SimpleNotificationWidgetState extends State<_SimpleNotificationWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ),
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
      ),
    );

    _controller.forward();

    Future.delayed(Duration(milliseconds: widget.duration), () {
      if (mounted) _dismiss();
    });
  }

  void _dismiss() {
    _controller.reverse().then((_) {
      if (mounted) {
        widget.onDismiss();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _getColor() {
    switch (widget.type) {
      case NotificationType.success:
        return const Color(0xFF00C853); // Green
      case NotificationType.warning:
        return const Color(0xFFFF9800); // Orange
      case NotificationType.error:
        return const Color(0xFFD32F2F); // Red
      case NotificationType.info:
        return const Color(0xFF1976D2); // Blue
    }
  }

  IconData _getIcon() {
    switch (widget.type) {
      case NotificationType.success:
        return Icons.check_circle;
      case NotificationType.warning:
        return Icons.warning;
      case NotificationType.error:
        return Icons.error;
      case NotificationType.info:
        return Icons.info;
    }
  }

  String _getDefaultTitle() {
    switch (widget.type) {
      case NotificationType.success:
        return 'Success';
      case NotificationType.warning:
        return 'Warning';
      case NotificationType.error:
        return 'Error';
      case NotificationType.info:
        return 'Info';
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title ?? _getDefaultTitle();
    final color = _getColor();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Align(
          alignment: Alignment.topRight,
          child: SlideTransition(
            position: _slideAnimation,
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(0),
                child: Container(
                  width: 320,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header with colored bar
                      Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(12),
                            topRight: Radius.circular(12),
                          ),
                        ),
                      ),
                      // Content
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Icon
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _getIcon(),
                                color: color,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Text content
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.message,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.black54,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Close button
                            GestureDetector(
                              onTap: _dismiss,
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: Colors.grey[100],
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.close,
                                  size: 16,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Example usage
class SimpleNotificationExample extends StatelessWidget {
  const SimpleNotificationExample({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Simple Notifications'),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: Colors.blue[800],
        elevation: 0,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Success
            _buildButton(
              context,
              'Success',
              Colors.green,
              Icons.check_circle,
              () {
                CompactTopRightNotifications.showQuickSuccess(
                  context: context,
                  message: 'Your operation was completed successfully.',
                );
              },
            ),
            const SizedBox(height: 16),

            // Warning
            _buildButton(
              context,
              'Warning',
              Colors.orange,
              Icons.warning,
              () {
                CompactTopRightNotifications.showQuickWarning(
                  context: context,
                  message: 'Please fill all required fields.',
                );
              },
            ),
            const SizedBox(height: 16),

            // Error
            _buildButton(
              context,
              'Error',
              Colors.red,
              Icons.error,
              () {
                CompactTopRightNotifications.showQuickError(
                  context: context,
                  message: 'Something went wrong. Please try again.',
                );
              },
            ),
            const SizedBox(height: 16),

            // Info
            _buildButton(
              context,
              'Info',
              Colors.blue,
              Icons.info,
              () {
                CompactTopRightNotifications.showInfo(
                  context: context,
                  message: 'New features are available in version 2.0',
                  title: 'Update Available',
                );
              },
            ),
            const SizedBox(height: 32),

            // Multiple notifications test
            ElevatedButton(
              onPressed: () {
                CompactTopRightNotifications.showQuickSuccess(
                  context: context,
                  message: 'First notification',
                );

                Future.delayed(const Duration(milliseconds: 500), () {
                  CompactTopRightNotifications.showQuickWarning(
                    context: context,
                    message: 'Second notification',
                  );
                });

                Future.delayed(const Duration(milliseconds: 1000), () {
                  CompactTopRightNotifications.showQuickError(
                    context: context,
                    message: 'Third notification',
                  );
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purple,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: const Text('Show Multiple Notifications'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildButton(
    BuildContext context,
    String text,
    Color color,
    IconData icon,
    VoidCallback onPressed,
  ) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, color: Colors.white),
      label: Text(
        text,
        style: const TextStyle(color: Colors.white),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }
}

void main() {
  runApp(
    MaterialApp(
      title: 'Simple Notifications',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const SimpleNotificationExample(),
      debugShowCheckedModeBanner: false,
    ),
  );
}
