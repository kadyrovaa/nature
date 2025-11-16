// orders_page.dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> with SingleTickerProviderStateMixin {
  final SupabaseClient _supabase = Supabase.instance.client;
  late TabController _tabController;
  List<Map<String, dynamic>> _orders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadOrders();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      final response = await _supabase
          .from('orders')
          .select('''
            *,
            order_items (
              id,
              product_name,
              product_price,
              quantity
            )
          ''')
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      setState(() {
        _orders = List<Map<String, dynamic>>.from(response);
        _isLoading = false;
      });
    } catch (e) {
      print('❌ Ошибка загрузки заказов: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _currentOrders {
    return _orders.where((order) => order['status'] != 'completed' && order['status'] != 'cancelled').toList();
  }

  List<Map<String, dynamic>> get _orderHistory {
    return _orders.where((order) => order['status'] == 'completed' || order['status'] == 'cancelled').toList();
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'pending': return 'В обработке';
      case 'confirmed': return 'Подтвержден';
      case 'completed': return 'Завершен';
      case 'cancelled': return 'Отменен';
      default: return status;
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending': return Colors.orange;
      case 'confirmed': return Colors.blue;
      case 'completed': return Colors.green;
      case 'cancelled': return Colors.red;
      default: return Colors.grey;
    }
  }

  Widget _buildOrderItem(Map<String, dynamic> order) {
    final orderItems = List<Map<String, dynamic>>.from(order['order_items'] ?? []);
    final deliveryDate = DateTime.parse(order['delivery_date']);
    final createdDate = DateTime.parse(order['created_at']);

    return Card(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Заказ #${order['id'].toString().substring(0, 8)}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF8B4513),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getStatusColor(order['status']).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _getStatusColor(order['status'])),
                  ),
                  child: Text(
                    _getStatusText(order['status']),
                    style: TextStyle(
                      color: _getStatusColor(order['status']),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8),
            Text('Создан: ${createdDate.day}.${createdDate.month}.${createdDate.year}'),
            Text('Доставка: ${deliveryDate.day}.${deliveryDate.month}.${deliveryDate.year}'),
            Text('Способ оплаты: ${_getPaymentMethodText(order['payment_method'])}'),
            SizedBox(height: 8),
            Text(
              'Товары:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            ...orderItems.map((item) => Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                '• ${item['product_name']} - ${item['quantity']} × ${(item['product_price'] as num).toDouble().toStringAsFixed(2)} ₽',
                style: TextStyle(fontSize: 14),
              ),
            )).toList(),
            SizedBox(height: 8),
            Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Итого:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  '${(order['total_amount'] as num).toDouble().toStringAsFixed(2)} ₽',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF27AE60),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _getPaymentMethodText(String method) {
    switch (method) {
      case 'card': return 'Банковская карта';
      case 'cash': return 'Наличные';
      case 'online': return 'Онлайн оплата';
      default: return method;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFDF6E3),
      appBar: AppBar(
        title: Text('Мои заказы'),
        backgroundColor: Color(0xFF27AE60),
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'Текущие (${_currentOrders.length})'),
            Tab(text: 'История (${_orderHistory.length})'),
          ],
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                // Текущие заказы
                _currentOrders.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.shopping_bag_outlined, size: 80, color: Colors.grey),
                            SizedBox(height: 16),
                            Text(
                              'Нет текущих заказов',
                              style: TextStyle(fontSize: 18, color: Color(0xFF8B4513)),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadOrders,
                        child: ListView.builder(
                          itemCount: _currentOrders.length,
                          itemBuilder: (context, index) => _buildOrderItem(_currentOrders[index]),
                        ),
                      ),

                // История заказов
                _orderHistory.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.history, size: 80, color: Colors.grey),
                            SizedBox(height: 16),
                            Text(
                              'Нет завершенных заказов',
                              style: TextStyle(fontSize: 18, color: Color(0xFF8B4513)),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadOrders,
                        child: ListView.builder(
                          itemCount: _orderHistory.length,
                          itemBuilder: (context, index) => _buildOrderItem(_orderHistory[index]),
                        ),
                      ),
              ],
            ),
    );
  }
}