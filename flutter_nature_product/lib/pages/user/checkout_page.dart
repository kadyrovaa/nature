import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CheckoutPage extends StatefulWidget {
  final double totalAmount;
  final List<Map<String, dynamic>> cartItems;

  const CheckoutPage({
    super.key,
    required this.totalAmount,
    required this.cartItems,
  });

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final _formKey = GlobalKey<FormState>();
  
  DateTime _selectedDate = DateTime.now().add(Duration(days: 1));
  String _paymentMethod = 'card';
  String _address = '';
  String _notes = '';
  bool _isLoading = false;

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().add(Duration(days: 1)),
      lastDate: DateTime.now().add(Duration(days: 365)),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  // Функция для проверки доступности товаров
  Future<bool> _checkProductAvailability() async {
    try {
      for (var item in widget.cartItems) {
        final productId = item['product_id'];
        final quantity = item['quantity'] as int;

        // Получаем текущее количество товара
        final productResponse = await _supabase
            .from('products')
            .select('count, name')
            .eq('id', productId)
            .single();

        final currentCount = (productResponse['count'] as num?)?.toInt() ?? 0;
        final productName = productResponse['name'] as String? ?? 'Неизвестный товар';

        if (currentCount < quantity) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Товар "$productName" недоступен в нужном количестве. Доступно: $currentCount, требуется: $quantity'),
                backgroundColor: Colors.red,
                duration: Duration(seconds: 5),
              ),
            );
          }
          return false;
        }
      }
      return true;
    } catch (e) {
      print('❌ Ошибка проверки доступности товаров: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка проверки доступности товаров: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return false;
    }
  }

  // Функция для обновления количества товара
  Future<void> _updateProductQuantity(dynamic productId, int orderedQuantity) async {
    try {
      // Получаем текущее количество товара
      final productResponse = await _supabase
          .from('products')
          .select('count, name')
          .eq('id', productId)
          .single();

      final currentCount = (productResponse['count'] as num?)?.toInt() ?? 0;
      final productName = productResponse['name'] as String? ?? 'Неизвестный товар';
      final newCount = currentCount - orderedQuantity;

      // Обновляем количество товара (не меньше 0)
      await _supabase
          .from('products')
          .update({'count': newCount >= 0 ? newCount : 0})
          .eq('id', productId);

      print('✅ Количество товара "$productName" обновлено: $currentCount -> ${newCount >= 0 ? newCount : 0}');

    } catch (e) {
      print('❌ Ошибка обновления количества товара $productId: $e');
      throw Exception('Не удалось обновить количество товара');
    }
  }

  Future<void> _placeOrder() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final user = _supabase.auth.currentUser;
      if (user == null) throw Exception('Пользователь не авторизован');

      // Проверяем доступность всех товаров
      final isAvailable = await _checkProductAvailability();
      if (!isAvailable) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      // Создаем заказ
      final orderResponse = await _supabase
          .from('orders')
          .insert({
            'user_id': user.id,
            'total_amount': widget.totalAmount,
            'status': 'pending',
            'delivery_date': _selectedDate.toIso8601String().split('T')[0],
            'payment_method': _paymentMethod,
            'address': _address,
            'notes': _notes,
          })
          .select();

      if (orderResponse.isNotEmpty) {
        final orderId = orderResponse.first['id'] as String;

        // Добавляем товары в заказ и обновляем количество
        for (var item in widget.cartItems) {
          final product = item['product'] as Map<String, dynamic>;
          final productId = item['product_id'];
          final quantity = item['quantity'] as int;

          // Добавляем товар в заказ
          await _supabase
              .from('order_items')
              .insert({
                'order_id': orderId,
                'product_id': productId,
                'product_name': product['name'] ?? 'Неизвестный товар',
                'product_price': product['price'] ?? 0.0,
                'quantity': quantity,
              });

          // Обновляем количество товара в таблице products
          await _updateProductQuantity(productId, quantity);
        }

        // Очищаем корзину
        await _supabase
            .from('cart_items')
            .delete()
            .eq('user_id', user.id);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Заказ успешно оформлен! Количество товаров обновлено.'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 3),
            ),
          );
          
          // Возвращаемся на главную
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }
    } catch (e) {
      print('❌ Ошибка оформления заказа: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка оформления заказа: $e'),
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
    return Scaffold(
      backgroundColor: Color(0xFFFDF6E3),
      appBar: AppBar(
        title: Text('Оформление заказа'),
        backgroundColor: Color(0xFF27AE60),
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : Padding(
              padding: EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: ListView(
                  children: [
                    // Информация о заказе
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Детали заказа',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF8B4513),
                              ),
                            ),
                            SizedBox(height: 8),
                            Text('Товаров: ${widget.cartItems.length}'),
                            Text('Общая сумма: ${widget.totalAmount.toStringAsFixed(2)} ₽'),
                            SizedBox(height: 8),
                            Text(
                              'Состав заказа:',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            ...widget.cartItems.map((item) {
                              final product = item['product'] as Map<String, dynamic>;
                              final productName = product['name'] ?? 'Неизвестный товар';
                              final quantity = item['quantity'] as int;
                              final price = (product['price'] as num?)?.toDouble() ?? 0.0;
                              return Padding(
                                padding: EdgeInsets.only(top: 4),
                                child: Text('• $productName - $quantity × ${price.toStringAsFixed(2)} ₽'),
                              );
                            }).toList(),
                          ],
                        ),
                      ),
                    ),
                    
                    SizedBox(height: 16),
                    
                    // Дата доставки
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Дата доставки',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF8B4513),
                              ),
                            ),
                            SizedBox(height: 8),
                            ListTile(
                              leading: Icon(Icons.calendar_today, color: Color(0xFF27AE60)),
                              title: Text(
                                '${_selectedDate.day}.${_selectedDate.month}.${_selectedDate.year}',
                                style: TextStyle(fontSize: 16),
                              ),
                              trailing: Icon(Icons.arrow_drop_down),
                              onTap: () => _selectDate(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    SizedBox(height: 16),
                    
                    // Способ оплаты
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Способ оплаты',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF8B4513),
                              ),
                            ),
                            SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              value: _paymentMethod,
                              items: [
                                DropdownMenuItem(
                                  value: 'card',
                                  child: Row(
                                    children: [
                                      Icon(Icons.credit_card, color: Colors.blue),
                                      SizedBox(width: 8),
                                      Text('Банковская карта'),
                                    ],
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'cash',
                                  child: Row(
                                    children: [
                                      Icon(Icons.money, color: Colors.green),
                                      SizedBox(width: 8),
                                      Text('Наличные при получении'),
                                    ],
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'online',
                                  child: Row(
                                    children: [
                                      Icon(Icons.payment, color: Colors.orange),
                                      SizedBox(width: 8),
                                      Text('Онлайн оплата'),
                                    ],
                                  ),
                                ),
                              ],
                              onChanged: (value) {
                                setState(() {
                                  _paymentMethod = value!;
                                });
                              },
                              decoration: InputDecoration(
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(horizontal: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    SizedBox(height: 16),
                    
                    // Адрес доставки
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Адрес доставки',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF8B4513),
                              ),
                            ),
                            SizedBox(height: 8),
                            TextFormField(
                              maxLines: 3,
                              decoration: InputDecoration(
                                hintText: 'Введите адрес доставки...',
                                border: OutlineInputBorder(),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Пожалуйста, введите адрес доставки';
                                }
                                return null;
                              },
                              onChanged: (value) => _address = value,
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    SizedBox(height: 16),
                    
                    // Примечания
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Примечания к заказу',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF8B4513),
                              ),
                            ),
                            SizedBox(height: 8),
                            TextFormField(
                              maxLines: 3,
                              decoration: InputDecoration(
                                hintText: 'Дополнительные пожелания...',
                                border: OutlineInputBorder(),
                              ),
                              onChanged: (value) => _notes = value,
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    SizedBox(height: 24),
                    
                    // Кнопка оформления
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _placeOrder,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Color(0xFF27AE60),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'Подтвердить заказ',
                          style: TextStyle(fontSize: 16),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}