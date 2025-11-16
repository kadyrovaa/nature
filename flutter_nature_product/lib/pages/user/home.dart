import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _supabase = Supabase.instance.client;
  Map<String, dynamic>? _userProfile;
  List<Map<String, dynamic>> _currentOrders = [];
  List<Map<String, dynamic>> _farmGallery = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        final profileResponse = await _supabase
            .from('profiles')
            .select()
            .eq('id', user.id)
            .single();
        
        final ordersResponse = await _supabase
            .from('orders')
            .select('''
              *,
              order_items(
                *,
                products(*)
              )
            ''')
            .eq('buyer_id', user.id)
            .eq('status', 'new')
            .order('created_at', ascending: false);

        final farmResponse = await _supabase
            .from('farm_gallery')
            .select()
            .limit(6)
            .order('sort_order');

        setState(() {
          _userProfile = profileResponse;
          _currentOrders = List<Map<String, dynamic>>.from(ordersResponse);
          _farmGallery = List<Map<String, dynamic>>.from(farmResponse);
          _isLoading = false;
        });
      }
    } catch (error) {
      print('Error loading data: $error');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Color(0xFFFDF6E3),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Color(0xFF27AE60)),
              SizedBox(height: 16),
              Text(
                'Загрузка...',
                style: TextStyle(
                  color: Color(0xFF8B4513),
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Color(0xFFFDF6E3),
      appBar: AppBar(
        title: Text(
          'НатурПродукт',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Color(0xFF27AE60),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildWelcomeSection(),
            SizedBox(height: 24),
            if (_currentOrders.isNotEmpty) ...[
              _buildCurrentOrderSection(),
              SizedBox(height: 24),
            ],
            _buildFarmSection(),
          ],
        ),
      ),
    );
  }

  // Остальные методы без изменений
  Widget _buildWelcomeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Добро пожаловать!',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Color(0xFF8B4513),
          ),
        ),
        SizedBox(height: 8),
        Text(
          _userProfile?['full_name'] ?? 'Пользователь',
          style: TextStyle(
            fontSize: 18,
            color: Color(0xFF8B4513),
          ),
        ),
      ],
    );
  }

  Widget _buildCurrentOrderSection() {
    final order = _currentOrders.first;
    final items = List<Map<String, dynamic>>.from(order['order_items'] ?? []);
    final totalAmount = order['total_amount'] ?? 0;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Текущий заказ',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF8B4513),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue),
                  ),
                  child: Text(
                    'Новый',
                    style: TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 12),
            ...items.map((item) {
              final product = item['products'] ?? {};
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.shopping_basket, color: Colors.grey[600]!),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product['name'] ?? 'Товар',
                            style: TextStyle(fontWeight: FontWeight.w500),
                          ),
                          Text(
                            '${item['quantity']} × ${item['unit_price']} ₽',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
            SizedBox(height: 12),
            Divider(),
            SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Итого: $totalAmount ₽',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF8B4513),
                  ),
                ),
                Text(
                  'Наличные при получении',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFarmSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Наше хозяйство',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF8B4513),
              ),
            ),
            SizedBox(height: 12),
            if (_farmGallery.isNotEmpty) ...[
              SizedBox(
                height: 120,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _farmGallery.length,
                  itemBuilder: (context, index) {
                    final image = _farmGallery[index];
                    return Container(
                      width: 120,
                      height: 120,
                      margin: EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.grey[200],
                        image: image['image_url'] != null ? DecorationImage(
                          image: NetworkImage(image['image_url']!),
                          fit: BoxFit.cover,
                        ) : null,
                      ),
                      child: image['image_url'] == null 
                          ? Icon(Icons.photo, color: Colors.grey[400])
                          : null,
                    );
                  },
                ),
              ),
              SizedBox(height: 12),
            ],
            Text(
              'Мы - небольшое фермерское хозяйство, которое с любовью выращивает натуральные продукты. Наши животные содержатся в естественных условиях, а овощи выращиваются без химических удобрений.',
              style: TextStyle(
                color: Color(0xFF8B4513),
                height: 1.4,
              ),
            ),
            SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.location_on, color: Color(0xFF27AE60), size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'с. Подворье, ул. Центральная, 15',
                    style: TextStyle(
                      color: Color(0xFF8B4513),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8),
            Container(
              height: 120,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: Colors.grey[200],
                border: Border.all(color: Colors.grey),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.map, color: Colors.grey[500], size: 40),
                    SizedBox(height: 8),
                    Text(
                      'Схема проезда',
                      style: TextStyle(
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}