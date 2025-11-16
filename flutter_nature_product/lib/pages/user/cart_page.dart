import 'package:flutter/material.dart';
import 'package:flutter_nature_product/pages/user/checkout_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _cartItems = [];
  bool _isLoading = true;
  double _totalPrice = 0.0;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _loadCartItems();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _safeSetState(VoidCallback fn) {
    if (!_isDisposed && mounted) {
      setState(fn);
    }
  }

  Future<void> _loadCartItems() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) {
        print('❌ Пользователь не авторизован');
        _safeSetState(() {
          _isLoading = false;
        });
        return;
      }

      print('🔄 Загрузка корзины для пользователя: ${user.id}');

      final response = await _supabase
          .from('cart_items')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      print('📦 Получены базовые данные корзины: ${response.length} товаров');

      if (response.isNotEmpty) {
        final cartItemsWithProducts = await _loadProductsForCart(response);
        _safeSetState(() {
          _cartItems = cartItemsWithProducts;
          _calculateTotalPrice();
          _isLoading = false;
        });
      } else {
        _safeSetState(() {
          _cartItems = [];
          _totalPrice = 0.0;
          _isLoading = false;
        });
      }

      print('✅ Корзина загружена успешно');

    } catch (e) {
      print('❌ Ошибка загрузки корзины: $e');
      _safeSetState(() {
        _isLoading = false;
      });
      
      if (!_isDisposed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка загрузки корзины: ${e.toString()}'),
            duration: Duration(seconds: 5),
          ),
        );
      }
    }
  }

  Future<List<Map<String, dynamic>>> _loadProductsForCart(List<dynamic> cartItems) async {
    List<Map<String, dynamic>> result = [];
    
    for (var item in cartItems) {
      try {
        // Приводим product_id к строке для безопасности
        final productId = item['product_id'].toString();
        
        final productResponse = await _supabase
            .from('products')
            .select()
            .eq('id', productId)
            .single();
        
        result.add({
          ...item,
          'product': productResponse,
        });
      } catch (e) {
        print('❌ Ошибка загрузки продукта ${item['product_id']}: $e');
        result.add({
          ...item,
          'product': {
            'name': 'Неизвестный товар',
            'price': 0.0,
            'image_url': null,
          },
        });
      }
    }
    
    return result;
  }

  void _calculateTotalPrice() {
    double total = 0.0;
    for (var item in _cartItems) {
      final product = item['product'] as Map<String, dynamic>;
      final price = (product['price'] as num?)?.toDouble() ?? 0.0;
      final quantity = (item['quantity'] as num?)?.toInt() ?? 1;
      total += price * quantity;
    }
    _safeSetState(() {
      _totalPrice = total;
    });
  }

  Future<void> _updateQuantity(String itemId, int newQuantity) async {
    if (newQuantity < 1) {
      await _removeFromCart(itemId);
      return;
    }

    try {
      await _supabase
          .from('cart_items')
          .update({'quantity': newQuantity})
          .eq('id', itemId);

      // Обновляем локально
      _safeSetState(() {
        final index = _cartItems.indexWhere((item) => item['id'] == itemId);
        if (index != -1) {
          _cartItems[index]['quantity'] = newQuantity;
          _calculateTotalPrice();
        }
      });
    } catch (e) {
      print('❌ Ошибка обновления количества: $e');
      if (!_isDisposed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка обновления количества')),
        );
      }
    }
  }

  Future<void> _removeFromCart(String itemId) async {
    try {
      await _supabase
          .from('cart_items')
          .delete()
          .eq('id', itemId);

      _safeSetState(() {
        _cartItems.removeWhere((item) => item['id'] == itemId);
        _calculateTotalPrice();
      });
      
      if (!_isDisposed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Товар удален из корзины')),
        );
      }
    } catch (e) {
      print('❌ Ошибка удаления из корзины: $e');
      if (!_isDisposed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка удаления товара')),
        );
      }
    }
  }

  Widget _buildCartItem(Map<String, dynamic> item) {
    final product = item['product'] as Map<String, dynamic>;
    final productName = product['name'] as String? ?? 'Неизвестный товар';
    final productImage = product['image_url'] as String?;
    final productPrice = (product['price'] as num?)?.toDouble() ?? 0.0;
    final quantity = (item['quantity'] as num?)?.toInt() ?? 1;
    final itemTotal = productPrice * quantity;

    // Безопасно получаем ID товара
    final itemId = item['id'].toString();

    return Card(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListTile(
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: Colors.grey[200],
            image: productImage != null 
              ? DecorationImage(
                  image: NetworkImage(productImage),
                  fit: BoxFit.cover,
                )
              : null,
          ),
          child: productImage == null 
            ? Icon(Icons.shopping_bag, color: Colors.grey[600])
            : null,
        ),
        title: Text(
          productName,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF8B4513),
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${productPrice.toStringAsFixed(2)} ₽ × $quantity = ${itemTotal.toStringAsFixed(2)} ₽'),
            SizedBox(height: 4),
            Row(
              children: [
                IconButton(
                  icon: Icon(Icons.remove, size: 16),
                  onPressed: () => _updateQuantity(itemId, quantity - 1),
                  padding: EdgeInsets.zero,
                  constraints: BoxConstraints(),
                ),
                Text(' $quantity '),
                IconButton(
                  icon: Icon(Icons.add, size: 16),
                  onPressed: () => _updateQuantity(itemId, quantity + 1),
                  padding: EdgeInsets.zero,
                  constraints: BoxConstraints(),
                ),
              ],
            ),
          ],
        ),
        trailing: IconButton(
          icon: Icon(Icons.delete, color: Colors.red),
          onPressed: () => _removeFromCart(itemId),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Color(0xFFFDF6E3),
        appBar: AppBar(
          title: Text('Корзина'),
          backgroundColor: Color(0xFF27AE60),
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Загрузка корзины...'),
            ],
          ),
        ),
      );
    }

    final user = _supabase.auth.currentUser;
    if (user == null) {
      return Scaffold(
        backgroundColor: Color(0xFFFDF6E3),
        appBar: AppBar(
          title: Text('Корзина'),
          backgroundColor: Color(0xFF27AE60),
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.person_off, size: 80, color: Colors.grey),
              SizedBox(height: 16),
              Text(
                'Необходимо авторизоваться',
                style: TextStyle(fontSize: 18, color: Color(0xFF8B4513)),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Color(0xFFFDF6E3),
      appBar: AppBar(
        title: Text('Корзина (${_cartItems.length})'),
        backgroundColor: Color(0xFF27AE60),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh),
            onPressed: _loadCartItems,
          ),
        ],
      ),
      body: _cartItems.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shopping_cart_outlined, size: 80, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'Корзина пуста',
                    style: TextStyle(fontSize: 18, color: Color(0xFF8B4513)),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Добавьте товары из каталога',
                    style: TextStyle(color: Color(0xFF8B4513)),
                  ),
                  SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _loadCartItems,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFF27AE60),
                      foregroundColor: Colors.white,
                    ),
                    child: Text('Обновить'),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadCartItems,
                    child: ListView.builder(
                      itemCount: _cartItems.length,
                      itemBuilder: (context, index) {
                        return _buildCartItem(_cartItems[index]);
                      },
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                    boxShadow: [
                      BoxShadow(color: Colors.black12, blurRadius: 8),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Итого:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          Text('${_totalPrice.toStringAsFixed(2)} ₽', 
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF27AE60))),
                        ],
                      ),
                      SizedBox(height: 16),
                      // В CartPage в разделе кнопки оформления заказа:
SizedBox(
  width: double.infinity,
  child: ElevatedButton(
    onPressed: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CheckoutPage(
            totalAmount: _totalPrice,
            cartItems: _cartItems,
          ),
        ),
      );
    },
    style: ElevatedButton.styleFrom(
      backgroundColor: Color(0xFF27AE60),
      foregroundColor: Colors.white,
      padding: EdgeInsets.symmetric(vertical: 16),
    ),
    child: Text('Оформить заказ'),
  ),
),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}