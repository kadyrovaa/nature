import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _setupRealtimeSubscription();
  }

  Future<void> _loadNotifications() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      final response = await _supabase
          .from('notifications')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      setState(() {
        _notifications = List<Map<String, dynamic>>.from(response);
        _unreadCount = _notifications.where((n) => n['is_read'] == false).length;
        _isLoading = false;
      });
    } catch (e) {
      print('❌ Ошибка загрузки уведомлений: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _setupRealtimeSubscription() {
    _supabase
        .channel('notifications')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          callback: (payload) {
            // Обновляем уведомления если новое уведомление для текущего пользователя
            final newNotification = payload.newRecord;
            if (newNotification['user_id'] == _supabase.auth.currentUser?.id) {
              _loadNotifications();
            }
          },
        )
        .subscribe();
  }

  Future<void> _markAsRead(String notificationId) async {
    try {
      await _supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('id', notificationId);

      setState(() {
        final index = _notifications.indexWhere((n) => n['id'] == notificationId);
        if (index != -1) {
          _notifications[index]['is_read'] = true;
          _unreadCount = _notifications.where((n) => n['is_read'] == false).length;
        }
      });
    } catch (e) {
      print('❌ Ошибка отметки уведомления как прочитанного: $e');
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      await _supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', user.id)
          .eq('is_read', false);

      setState(() {
        for (var notification in _notifications) {
          notification['is_read'] = true;
        }
        _unreadCount = 0;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Все уведомления отмечены как прочитанные')),
      );
    } catch (e) {
      print('❌ Ошибка отметки всех уведомлений: $e');
    }
  }

  void _navigateToOrder(String? orderId) {
    if (orderId != null) {
      // Здесь можно добавить навигацию к деталям заказа
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Переход к заказу #${orderId.substring(0, 8)}')),
      );
    }
  }

  Widget _buildNotificationItem(Map<String, dynamic> notification) {
    final isRead = notification['is_read'] as bool? ?? false;
    final title = notification['title'] as String? ?? 'Уведомление';
    final message = notification['message'] as String? ?? '';
    final createdAt = DateTime.parse(notification['created_at']);
    final orderId = notification['related_order_id'] as String?;

    return Card(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      color: isRead ? Colors.white : Color(0xFFE8F5E8),
      child: ListTile(
        leading: Icon(
          _getNotificationIcon(notification['type']),
          color: isRead ? Colors.grey : Color(0xFF27AE60),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
            color: Color(0xFF8B4513),
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            SizedBox(height: 4),
            Text(
              '${createdAt.day}.${createdAt.month}.${createdAt.year} ${createdAt.hour}:${createdAt.minute.toString().padLeft(2, '0')}',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        trailing: !isRead
            ? IconButton(
                icon: Icon(Icons.mark_email_read, color: Color(0xFF27AE60)),
                onPressed: () => _markAsRead(notification['id']),
                tooltip: 'Отметить как прочитанное',
              )
            : null,
        onTap: () {
          if (!isRead) {
            _markAsRead(notification['id']);
          }
          _navigateToOrder(orderId);
        },
      ),
    );
  }

  IconData _getNotificationIcon(String type) {
    switch (type) {
      case 'order_created':
        return Icons.shopping_cart;
      case 'order_updated':
        return Icons.update;
      case 'order_completed':
        return Icons.check_circle;
      default:
        return Icons.notifications;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFDF6E3),
      appBar: AppBar(
        title: Text('Уведомления ${_unreadCount > 0 ? '($_unreadCount)' : ''}'),
        backgroundColor: Color(0xFF27AE60),
        foregroundColor: Colors.white,
        actions: [
          if (_unreadCount > 0)
            IconButton(
              icon: Icon(Icons.mark_email_read),
              onPressed: _markAllAsRead,
              tooltip: 'Отметить все как прочитанные',
            ),
          IconButton(
            icon: Icon(Icons.refresh),
            onPressed: _loadNotifications,
            tooltip: 'Обновить',
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.notifications_none, size: 80, color: Colors.grey),
                      SizedBox(height: 16),
                      Text(
                        'Уведомлений нет',
                        style: TextStyle(fontSize: 18, color: Color(0xFF8B4513)),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Здесь будут появляться уведомления о новых заказах',
                        style: TextStyle(color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadNotifications,
                  child: ListView.builder(
                    itemCount: _notifications.length,
                    itemBuilder: (context, index) {
                      return _buildNotificationItem(_notifications[index]);
                    },
                  ),
                ),
    );
  }
}