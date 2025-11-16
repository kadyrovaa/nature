import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'notifications_page.dart';

class HomeEmPage extends StatefulWidget {
  const HomeEmPage({super.key});

  @override
  State<HomeEmPage> createState() => _HomeEmPageState();
}

class _HomeEmPageState extends State<HomeEmPage> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _myProducts = [];
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _categories = [];
  bool _isLoading = true;
  int _currentIndex = 0;
  int _totalSales = 0;
  int _availableProducts = 0;
  int _outOfStockProducts = 0;
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    _loadSellerData();
    _loadUnreadNotifications();
    _setupNotificationsSubscription();
  }

  // Загрузка количества непрочитанных уведомлений
  Future<void> _loadUnreadNotifications() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      final response = await _supabase
          .from('notifications')
          .select('id')
          .eq('user_id', user.id)
          .eq('is_read', false);

      setState(() {
        _unreadNotifications = response.length;
      });
    } catch (e) {
      print('❌ Ошибка загрузки уведомлений: $e');
    }
  }

  // Подписка на новые уведомления в реальном времени
  void _setupNotificationsSubscription() {
    _supabase
        .channel('notifications')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          callback: (payload) {
            final newNotification = payload.newRecord;
            if (newNotification['user_id'] == _supabase.auth.currentUser?.id) {
              _loadUnreadNotifications();
            }
          },
        )
        .subscribe();
  }

  Future<void> _loadSellerData() async {
    try {
      // Загружаем категории из базы данных
      final categoriesResponse = await _supabase
          .from('categories')
          .select()
          .order('name');

      print('Categories loaded: ${categoriesResponse.length}');

      // Загружаем все товары
      final productsResponse = await _supabase
          .from('products')
          .select()
          .order('created_at', ascending: false);

      print('Products loaded: ${productsResponse.length}');

      // Загружаем все заказы с информацией о товарах
      final ordersResponse = await _supabase
          .from('orders')
          .select('''
            *,
            order_items (
              product_name,
              product_price,
              quantity
            )
          ''')
          .order('created_at', ascending: false);

      print('Orders loaded: ${ordersResponse.length}');

      // Рассчитываем статистику
      int totalSales = 0;
      int available = 0;
      int outOfStock = 0;

      for (final product in productsResponse) {
        final count = product['count'] as int? ?? 0;
        if (count > 0) {
          available++;
        } else {
          outOfStock++;
        }
      }

      // Считаем общую сумму всех заказов
      for (final order in ordersResponse) {
        final totalAmount = order['total_amount'] as num? ?? 0;
        totalSales += totalAmount.toInt();
      }

      setState(() {
        _myProducts = List<Map<String, dynamic>>.from(productsResponse);
        _orders = List<Map<String, dynamic>>.from(ordersResponse);
        _categories = List<Map<String, dynamic>>.from(categoriesResponse);
        _totalSales = totalSales;
        _availableProducts = available;
        _outOfStockProducts = outOfStock;
        _isLoading = false;
      });

      // Загружаем уведомления после основной загрузки
      await _loadUnreadNotifications();

    } catch (error) {
      print('ERROR loading seller data: $error');
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Функция для выхода
  Future<void> _signOut() async {
    try {
      await _supabase.auth.signOut();

      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/auth', (route) => false);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка выхода: $error'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Диалог подтверждения выхода
  Future<void> _showLogoutDialog() async {
    return showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Выход'),
          content: const Text('Вы уверены, что хотите выйти?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Отмена'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _signOut();
              },
              child: const Text('Выйти', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  // Функция для получения названия категории по ID
  String _getCategoryName(int? categoryId) {
    if (categoryId == null) return 'Без категории';

    final category = _categories.firstWhere(
      (c) => c['id'] == categoryId,
      orElse: () => {},
    );

    return category['name'] as String? ?? 'Без категории';
  }

  Future<void> _addNewProduct() async {
    final result = await showDialog(
      context: context,
      builder: (context) => AddProductDialog(categories: _categories),
    );

    if (result == true) {
      _loadSellerData();
    }
  }

  Future<void> _editProduct(Map<String, dynamic> product) async {
    final result = await showDialog(
      context: context,
      builder: (context) =>
          EditProductDialog(product: product, categories: _categories),
    );

    if (result == true) {
      _loadSellerData();
    }
  }

  Future<void> _updateCount(int productId, int newCount) async {
    try {
      await _supabase
          .from('products')
          .update({'count': newCount})
          .eq('id', productId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Количество обновлено: $newCount'),
            backgroundColor: Colors.green,
          ),
        );
      }
      _loadSellerData();
    } catch (error) {
      print('ERROR updating count: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка обновления количества: $error'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteProduct(int productId) async {
    final confirmed = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить товар'),
        content: const Text('Вы уверены, что хотите удалить этот товар?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _supabase.from('products').delete().eq('id', productId);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Товар удален'),
              backgroundColor: Colors.green,
            ),
          );
        }
        _loadSellerData();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Ошибка удаления: $error'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  // Загрузка информации о клиенте
  Future<Map<String, dynamic>?> _loadCustomerInfo(String? userId) async {
    if (userId == null) return null;
    
    try {
      final response = await _supabase
          .from('profiles')
          .select('full_name, phone, email')
          .eq('id', userId)
          .single();
      
      return response;
    } catch (e) {
      print('❌ Ошибка загрузки информации о клиенте: $e');
      return null;
    }
  }

  // Обновление статуса заказа
  Future<void> _updateOrderStatus(String orderId, String newStatus) async {
    try {
      await _supabase
          .from('orders')
          .update({'status': newStatus})
          .eq('id', orderId);

      // Уведомления создаются автоматически через триггер в базе данных
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Статус заказа обновлен на: ${_getStatusText(newStatus)}'),
            backgroundColor: Colors.green,
          ),
        );
      }
      
      // Обновляем список заказов
      _loadSellerData();
    } catch (e) {
      print('❌ Ошибка обновления статуса заказа: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка обновления статуса: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Вспомогательный метод для получения текста статуса
  String _getStatusText(String status) {
    switch (status) {
      case 'pending': return 'В обработке';
      case 'confirmed': return 'Подтвержден';
      case 'completed': return 'Завершен';
      case 'cancelled': return 'Отменен';
      default: return status;
    }
  }

  Widget _buildDashboardTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Статистика',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF8B4513),
                ),
              ),
              IconButton(
                onPressed: _showLogoutDialog,
                icon: const Icon(Icons.logout),
                tooltip: 'Выйти',
                color: const Color(0xFF8B4513),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            children: [
              _buildStatCard('Общие продажи', '$_totalSales ₽', Icons.attach_money),
              _buildStatCard('Доступно товаров', '$_availableProducts', Icons.inventory),
              _buildStatCard('Нет в наличии', '$_outOfStockProducts', Icons.warning),
              _buildStatCard('Всего товаров', '${_myProducts.length}', Icons.shopping_bag),
            ],
          ),
          const SizedBox(height: 24),

          const Text(
            'Последние заказы',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF8B4513),
            ),
          ),
          const SizedBox(height: 16),
          _buildRecentOrders(),

          const SizedBox(height: 24),
          const Text(
            'Быстрые действия',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF8B4513),
            ),
          ),
          const SizedBox(height: 16),
          _buildQuickActions(),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon) {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 40, color: const Color(0xFF27AE60)),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF8B4513),
              ),
            ),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentOrders() {
    if (_orders.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Заказов пока нет'),
        ),
      );
    }

    final recentOrders = _orders.take(5).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: recentOrders.map((order) {
            final address = order['address'] as String? ?? 'Адрес не указан';
            final totalAmount = (order['total_amount'] as num?)?.toDouble() ?? 0;
            final status = order['status'] as String? ?? 'pending';
            final orderId = order['id'] as String? ?? '';

            return ListTile(
              leading: const Icon(Icons.shopping_cart, color: Color(0xFF27AE60)),
              title: Text('Заказ #${orderId.substring(0, 8)}'),
              subtitle: Text('$address • ${totalAmount.toStringAsFixed(2)} ₽'),
              trailing: _buildStatusBadge(status),
              onTap: () {
                setState(() {
                  _currentIndex = 2;
                });
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    String text;
    IconData icon;

    switch (status) {
      case 'pending':
        color = Colors.orange;
        text = 'В обработке';
        icon = Icons.access_time;
        break;
      case 'confirmed':
        color = Colors.blue;
        text = 'Подтвержден';
        icon = Icons.check_circle;
        break;
      case 'completed':
        color = Colors.green;
        text = 'Завершен';
        icon = Icons.done_all;
        break;
      case 'cancelled':
        color = Colors.red;
        text = 'Отменен';
        icon = Icons.cancel;
        break;
      default:
        color = Colors.grey;
        text = status;
        icon = Icons.help;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      children: [
        _buildActionCard('Добавить товар', Icons.add, Colors.green, _addNewProduct),
        _buildActionCard('Управление товарами', Icons.inventory, Colors.blue, () {
          setState(() {
            _currentIndex = 1;
          });
        }),
        _buildActionCard('Просмотреть заказы', Icons.list_alt, Colors.orange, () {
          setState(() {
            _currentIndex = 2;
          });
        }),
        _buildActionCard(
          'Уведомления ${_unreadNotifications > 0 ? '($_unreadNotifications)' : ''}',
          Icons.notifications,
          _unreadNotifications > 0 ? Colors.red : Colors.purple,
          () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => NotificationsPage()),
            ).then((_) => _loadUnreadNotifications());
          },
        ),
      ],
    );
  }

  Widget _buildActionCard(String title, IconData icon, Color color, VoidCallback onTap) {
    return Card(
      elevation: 4,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 40, color: color),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF8B4513),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProductsTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Все товары',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF8B4513),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _myProducts.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inventory, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text(
                        'Товаров пока нет',
                        style: TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Добавьте свой первый товар',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _myProducts.length,
                  itemBuilder: (context, index) {
                    final product = _myProducts[index];
                    return _buildProductItem(product);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildProductItem(Map<String, dynamic> product) {
    final imageUrl = product['image'] as String?;
    final name = product['name'] as String? ?? 'Без названия';
    final price = product['price'] ?? 0;
    final count = product['count'] as int? ?? 0;
    final categoryId = product['category_id'] as int?;
    final categoryName = _getCategoryName(categoryId);
    final date = product['date'] as String?;
    final exdate = product['exdate'] as String?;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: const Color(0xFF27AE60).withOpacity(0.1),
              ),
              child: imageUrl != null && imageUrl.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        imageUrl,
                        width: 70,
                        height: 70,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(Icons.shopping_bag, color: Color(0xFF27AE60), size: 24);
                        },
                      ),
                    )
                  : const Icon(Icons.shopping_bag, color: Color(0xFF27AE60), size: 24),
            ),
            const SizedBox(width: 12),
            
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Color(0xFF8B4513),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Категория: $categoryName',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '$price ₽',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF27AE60),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  
                  Row(
                    children: [
                      Text(
                        'Количество: ',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                      GestureDetector(
                        onTap: () => _showCountDialog(product),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: count > 0 ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: count > 0 ? Colors.green : Colors.red,
                            ),
                          ),
                          child: Text(
                            count > 0 ? '$count шт' : 'Нет в наличии',
                            style: TextStyle(
                              color: count > 0 ? Colors.green : Colors.red,
                              fontWeight: FontWeight.w500,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  
                  if (date != null || exdate != null) ...[
                    const SizedBox(height: 4),
                    if (date != null)
                      Text(
                        'Дата: $date',
                        style: TextStyle(color: Colors.grey[600], fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (exdate != null)
                      Text(
                        'Срок: $exdate',
                        style: TextStyle(color: Colors.grey[600], fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ],
              ),
            ),
            
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: () => _editProduct(product),
                  icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                  tooltip: 'Редактировать',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                ),
                IconButton(
                  onPressed: () => _showCountDialog(product),
                  icon: const Icon(Icons.inventory, color: Colors.orange, size: 20),
                  tooltip: 'Изменить количество',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                ),
                IconButton(
                  onPressed: () => _deleteProduct(product['id']),
                  icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                  tooltip: 'Удалить',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCountDialog(Map<String, dynamic> product) async {
    final countController = TextEditingController(text: (product['count'] ?? 0).toString());
    
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Изменить количество: ${product['name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: countController,
              decoration: const InputDecoration(
                labelText: 'Количество товара',
                hintText: 'Введите количество',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton(
                  onPressed: () {
                    final currentCount = int.tryParse(countController.text) ?? 0;
                    countController.text = (currentCount + 1).toString();
                  },
                  child: const Text('+1'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final currentCount = int.tryParse(countController.text) ?? 0;
                    if (currentCount > 0) {
                      countController.text = (currentCount - 1).toString();
                    }
                  },
                  child: const Text('-1'),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () {
              final newCount = int.tryParse(countController.text) ?? 0;
              _updateCount(product['id'], newCount);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF27AE60),
              foregroundColor: Colors.white,
            ),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Фильтрация заказов по статусу
    final pendingOrders = _orders.where((order) => order['status'] == 'pending').toList();
    final confirmedOrders = _orders.where((order) => order['status'] == 'confirmed').toList();
    final completedOrders = _orders.where((order) => order['status'] == 'completed').toList();
    final cancelledOrders = _orders.where((order) => order['status'] == 'cancelled').toList();

    return DefaultTabController(
      length: 5,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Заказы',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF8B4513),
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      onPressed: _loadSellerData,
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Обновить',
                    ),
                    IconButton(
                      onPressed: _showLogoutDialog,
                      icon: const Icon(Icons.logout),
                      tooltip: 'Выйти',
                      color: const Color(0xFF8B4513),
                    ),
                  ],
                ),
              ],
            ),
          ),
          TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Все (${_orders.length})'),
              Tab(text: 'В обработке (${pendingOrders.length})'),
              Tab(text: 'Подтвержденные (${confirmedOrders.length})'),
              Tab(text: 'Завершенные (${completedOrders.length})'),
              Tab(text: 'Отмененные (${cancelledOrders.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildOrdersList(_orders),
                _buildOrdersList(pendingOrders),
                _buildOrdersList(confirmedOrders),
                _buildOrdersList(completedOrders),
                _buildOrdersList(cancelledOrders),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Вспомогательный метод для отображения списка заказов
  Widget _buildOrdersList(List<Map<String, dynamic>> orders) {
    if (orders.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shopping_cart, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'Заказов нет',
              style: TextStyle(fontSize: 18, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      itemBuilder: (context, index) {
        final order = orders[index];
        return _buildOrderItem(order);
      },
    );
  }

  Widget _buildOrderItem(Map<String, dynamic> order) {
    final orderItems = List<Map<String, dynamic>>.from(order['order_items'] ?? []);
    final totalAmount = (order['total_amount'] as num?)?.toDouble() ?? 0;
    final address = order['address'] as String? ?? 'Адрес не указан';
    final status = order['status'] as String? ?? 'pending';
    final orderId = order['id'] as String? ?? '';
    final deliveryDate = order['delivery_date'] as String?;
    final paymentMethod = order['payment_method'] as String? ?? '';
    final createdAt = order['created_at'] as String?;
    final notes = order['notes'] as String?;
    final userId = order['user_id'] as String?;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Заказ #${orderId.substring(0, 8)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xFF8B4513),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (newStatus) => _updateOrderStatus(orderId, newStatus),
                  itemBuilder: (BuildContext context) => [
                    PopupMenuItem(
                      value: 'pending',
                      child: Row(
                        children: [
                          Icon(Icons.access_time, color: Colors.orange),
                          SizedBox(width: 8),
                          Text('В обработке'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'confirmed',
                      child: Row(
                        children: [
                          Icon(Icons.check_circle, color: Colors.blue),
                          SizedBox(width: 8),
                          Text('Подтвержден'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'completed',
                      child: Row(
                        children: [
                          Icon(Icons.done_all, color: Colors.green),
                          SizedBox(width: 8),
                          Text('Завершен'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'cancelled',
                      child: Row(
                        children: [
                          Icon(Icons.cancel, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Отменен'),
                        ],
                      ),
                    ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _getStatusColor(status).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _getStatusColor(status)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_getStatusIcon(status), size: 16, color: _getStatusColor(status)),
                        SizedBox(width: 4),
                        Text(
                          _getStatusText(status),
                          style: TextStyle(
                            color: _getStatusColor(status),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(Icons.arrow_drop_down, size: 16, color: _getStatusColor(status)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            
            // Информация о клиенте
            FutureBuilder<Map<String, dynamic>?>(
              future: _loadCustomerInfo(userId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('Загрузка информации о клиенте...', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  );
                }
                
                if (snapshot.hasError || snapshot.data == null) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('Информация о клиенте не найдена', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  );
                }
                
                final customer = snapshot.data!;
                final fullName = customer['full_name'] as String? ?? 'Не указано';
                final phone = customer['phone'] as String? ?? 'Не указан';
                final email = customer['email'] as String?;
                
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Клиент: $fullName', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                    Text('Телефон: $phone', style: TextStyle(fontSize: 12)),
                    if (email != null && email.isNotEmpty)
                      Text('Email: $email', style: TextStyle(fontSize: 12)),
                    SizedBox(height: 8),
                  ],
                );
              },
            ),
            
            Text('Адрес: $address'),
            if (deliveryDate != null) Text('Доставка: $deliveryDate'),
            Text('Оплата: ${_getPaymentMethodText(paymentMethod)}'),
            
            if (notes != null && notes.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Примечания: $notes', style: TextStyle(fontStyle: FontStyle.italic, fontSize: 12)),
            ],
            
            const SizedBox(height: 8),
            Text(
              'Товары:',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700]),
            ),
            ...orderItems.map((item) => Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '• ${item['product_name']} - ${item['quantity']} × ${(item['product_price'] as num).toDouble().toStringAsFixed(2)} ₽',
                style: const TextStyle(fontSize: 14),
              ),
            )).toList(),
            const SizedBox(height: 8),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Итого:',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  '${totalAmount.toStringAsFixed(2)} ₽',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF27AE60),
                  ),
                ),
              ],
            ),
            if (createdAt != null) ...[
              const SizedBox(height: 4),
              Text(
                'Дата заказа: ${_formatDate(createdAt)}',
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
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

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'pending': return Icons.access_time;
      case 'confirmed': return Icons.check_circle;
      case 'completed': return Icons.done_all;
      case 'cancelled': return Icons.cancel;
      default: return Icons.help;
    }
  }

  String _getPaymentMethodText(String method) {
    switch (method) {
      case 'card':
        return 'Банковская карта';
      case 'cash':
        return 'Наличные';
      case 'online':
        return 'Онлайн оплата';
      default:
        return method;
    }
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}.${date.month}.${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateString;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Панель продавца'),
        backgroundColor: const Color(0xFF27AE60),
        foregroundColor: Colors.white,
        actions: [
          // Иконка уведомлений с бейджем
          Stack(
            children: [
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => NotificationsPage()),
                  ).then((_) => _loadUnreadNotifications());
                },
                icon: const Icon(Icons.notifications),
                tooltip: 'Уведомления',
              ),
              if (_unreadNotifications > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      _unreadNotifications > 9 ? '9+' : _unreadNotifications.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            onPressed: _loadSellerData,
            icon: const Icon(Icons.refresh),
            tooltip: 'Обновить',
          ),
          IconButton(
            onPressed: _showLogoutDialog,
            icon: const Icon(Icons.logout),
            tooltip: 'Выйти',
          ),
        ],
      ),
      body: _isLoading && _currentIndex == 0
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _currentIndex,
              children: [
                _buildDashboardTab(),
                _buildProductsTab(),
                _buildOrdersTab(),
              ],
            ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        selectedItemColor: const Color(0xFF27AE60),
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Дашборд'),
          BottomNavigationBarItem(icon: Icon(Icons.inventory), label: 'Товары'),
          BottomNavigationBarItem(icon: Icon(Icons.shopping_cart), label: 'Заказы'),
        ],
      ),
      floatingActionButton: _currentIndex == 1
          ? FloatingActionButton(
              onPressed: _addNewProduct,
              backgroundColor: const Color(0xFF27AE60),
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
    );
  }
}

// Диалог добавления товара
class AddProductDialog extends StatefulWidget {
  final List<Map<String, dynamic>> categories;

  const AddProductDialog({super.key, required this.categories});

  @override
  State<AddProductDialog> createState() => _AddProductDialogState();
}

class _AddProductDialogState extends State<AddProductDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _countController = TextEditingController(text: '0');
  final _dateController = TextEditingController();
  final _exdateController = TextEditingController();
  final _imageController = TextEditingController();
  final _supabase = Supabase.instance.client;
  bool _isLoading = false;
  int? _selectedCategoryId;

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _countController.dispose();
    _dateController.dispose();
    _exdateController.dispose();
    _imageController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Выберите категорию')));
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      await _supabase.from('products').insert({
        'name': _nameController.text,
        'category_id': _selectedCategoryId,
        'price': int.parse(_priceController.text),
        'count': int.parse(_countController.text),
        'date': _dateController.text.isEmpty ? null : _dateController.text,
        'exdate': _exdateController.text.isEmpty ? null : _exdateController.text,
        'image': _imageController.text.isEmpty ? null : _imageController.text,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Товар успешно добавлен'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (error) {
      print('ERROR adding product: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка добавления товара: $error'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Добавить товар'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Название товара*'),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Введите название товара';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              
              DropdownButtonFormField<int>(
                value: _selectedCategoryId,
                decoration: const InputDecoration(
                  labelText: 'Категория*',
                  border: OutlineInputBorder(),
                ),
                isExpanded: true,
                hint: const Text('Выберите категорию'),
                items: [
                  const DropdownMenuItem<int>(
                    value: null,
                    child: Text('Выберите категорию', style: TextStyle(color: Colors.grey)),
                  ),
                  ...widget.categories.map((category) {
                    return DropdownMenuItem<int>(
                      value: category['id'] as int,
                      child: Text(category['name'] as String? ?? 'Без названия'),
                    );
                  }).toList(),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedCategoryId = value;
                  });
                },
                validator: (value) {
                  if (value == null) {
                    return 'Выберите категорию';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _priceController,
                decoration: const InputDecoration(
                  labelText: 'Цена*',
                  hintText: 'Например: 1000',
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Введите цену';
                  }
                  if (int.tryParse(value) == null) {
                    return 'Введите корректную цену';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _countController,
                decoration: const InputDecoration(
                  labelText: 'Количество*',
                  hintText: 'Например: 10',
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Введите количество';
                  }
                  if (int.tryParse(value) == null) {
                    return 'Введите корректное количество';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _dateController,
                decoration: const InputDecoration(
                  labelText: 'Дата производства',
                  hintText: 'ГГГГ-ММ-ДД',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _exdateController,
                decoration: const InputDecoration(
                  labelText: 'Срок годности',
                  hintText: '12 месяцев, до 2024-12-31',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _imageController,
                decoration: const InputDecoration(
                  labelText: 'URL изображения',
                  hintText: 'https://example.com/image.jpg',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _submitForm,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF27AE60),
            foregroundColor: Colors.white,
          ),
          child: _isLoading
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Добавить'),
        ),
      ],
    );
  }
}

// Диалог редактирования товара
class EditProductDialog extends StatefulWidget {
  final Map<String, dynamic> product;
  final List<Map<String, dynamic>> categories;

  const EditProductDialog({
    super.key,
    required this.product,
    required this.categories,
  });

  @override
  State<EditProductDialog> createState() => _EditProductDialogState();
}

class _EditProductDialogState extends State<EditProductDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _countController = TextEditingController();
  final _dateController = TextEditingController();
  final _exdateController = TextEditingController();
  final _imageController = TextEditingController();
  final _supabase = Supabase.instance.client;
  bool _isLoading = false;
  int? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    // Заполняем поля данными товара
    _nameController.text = widget.product['name'] ?? '';
    _priceController.text = (widget.product['price'] ?? 0).toString();
    _countController.text = (widget.product['count'] ?? 0).toString();
    _dateController.text = widget.product['date'] ?? '';
    _exdateController.text = widget.product['exdate'] ?? '';
    _imageController.text = widget.product['image'] ?? '';
    _selectedCategoryId = widget.product['category_id'] as int?;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _countController.dispose();
    _dateController.dispose();
    _exdateController.dispose();
    _imageController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Выберите категорию')));
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      await _supabase
          .from('products')
          .update({
            'name': _nameController.text,
            'category_id': _selectedCategoryId,
            'price': int.parse(_priceController.text),
            'count': int.parse(_countController.text),
            'date': _dateController.text.isEmpty ? null : _dateController.text,
            'exdate': _exdateController.text.isEmpty ? null : _exdateController.text,
            'image': _imageController.text.isEmpty ? null : _imageController.text,
          })
          .eq('id', widget.product['id']);

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Товар успешно обновлен'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (error) {
      print('ERROR updating product: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка обновления товара: $error'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Редактировать товар'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Название товара*'),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Введите название товара';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              
              DropdownButtonFormField<int>(
                value: _selectedCategoryId,
                decoration: const InputDecoration(
                  labelText: 'Категория*',
                  border: OutlineInputBorder(),
                ),
                isExpanded: true,
                hint: const Text('Выберите категорию'),
                items: [
                  const DropdownMenuItem<int>(
                    value: null,
                    child: Text('Выберите категорию', style: TextStyle(color: Colors.grey)),
                  ),
                  ...widget.categories.map((category) {
                    return DropdownMenuItem<int>(
                      value: category['id'] as int,
                      child: Text(category['name'] as String? ?? 'Без названия'),
                    );
                  }).toList(),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedCategoryId = value;
                  });
                },
                validator: (value) {
                  if (value == null) {
                    return 'Выберите категорию';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _priceController,
                decoration: const InputDecoration(
                  labelText: 'Цена*',
                  hintText: 'Например: 1000',
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Введите цену';
                  }
                  if (int.tryParse(value) == null) {
                    return 'Введите корректную цену';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _countController,
                decoration: const InputDecoration(
                  labelText: 'Количество*',
                  hintText: 'Например: 10',
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Введите количество';
                  }
                  if (int.tryParse(value) == null) {
                    return 'Введите корректное количество';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _dateController,
                decoration: const InputDecoration(
                  labelText: 'Дата производства',
                  hintText: 'ГГГГ-ММ-ДД',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _exdateController,
                decoration: const InputDecoration(
                  labelText: 'Срок годности',
                  hintText: '12 месяцев, до 2024-12-31',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _imageController,
                decoration: const InputDecoration(
                  labelText: 'URL изображения',
                  hintText: 'https://example.com/image.jpg',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _submitForm,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF27AE60),
            foregroundColor: Colors.white,
          ),
          child: _isLoading
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Сохранить'),
        ),
      ],
    );
  }
}