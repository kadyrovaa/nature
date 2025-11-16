import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final _supabase = Supabase.instance.client;
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'Все';
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _filteredProducts = [];
  List<String> _categories = ['Все'];
  bool _isLoading = true;
  Map<int, String> _categoryNames = {};

  @override
  void initState() {
    super.initState();
    _loadProducts();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    try {
      print('=== LOADING PRODUCTS FROM DATABASE ===');
      
      final productsResponse = await _supabase
          .from('products')
          .select()
          .order('created_at', ascending: false);

      print('Products loaded: ${productsResponse.length} items');

      final categoriesResponse = await _supabase
          .from('categories')
          .select();

      for (final category in categoriesResponse) {
        _categoryNames[category['id'] as int] = category['name'] as String;
      }

      final categorySet = <String>{'Все'};
      for (final product in productsResponse) {
        final categoryId = product['category_id'] as int?;
        if (categoryId != null && _categoryNames.containsKey(categoryId)) {
          categorySet.add(_categoryNames[categoryId]!);
        }
      }

      print('Categories found: $categorySet');

      setState(() {
        _products = List<Map<String, dynamic>>.from(productsResponse);
        _filteredProducts = List<Map<String, dynamic>>.from(productsResponse);
        _categories = categorySet.toList();
        _isLoading = false;
      });

    } catch (error) {
      print('ERROR loading products: $error');
      setState(() {
        _isLoading = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка загрузки товаров: $error'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.toLowerCase();
      _applyFilters();
    });
  }

  void _applyFilters() {
    List<Map<String, dynamic>> filtered = _products;

    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((product) {
        final name = product['name']?.toString().toLowerCase() ?? '';
        return name.contains(_searchQuery);
      }).toList();
    }

    if (_selectedCategory != 'Все') {
      filtered = filtered.where((product) {
        final categoryId = product['category_id'] as int?;
        if (categoryId != null && _categoryNames.containsKey(categoryId)) {
          return _categoryNames[categoryId] == _selectedCategory;
        }
        return false;
      }).toList();
    }

    setState(() {
      _filteredProducts = filtered;
    });
  }

  void _onCategorySelected(String category) {
    setState(() {
      _selectedCategory = category;
      _applyFilters();
    });
  }

  Future<void> _addToCart(Map<String, dynamic> product) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        final price = _getProductPrice(product);
        final count = _getProductCount(product);
        
        if (count <= 0) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Товара нет в наличии'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        // Проверяем, есть ли товар в корзине
        final cartResponse = await _supabase
            .from('cart_items')
            .select()
            .eq('user_id', user.id)
            .eq('product_id', product['id'])
            .maybeSingle();

        if (cartResponse != null) {
          final currentQuantity = cartResponse['quantity'] as int;
          // Проверяем, не превышает ли новое количество доступное
          if (currentQuantity + 1 > count) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Нельзя добавить больше товара. Доступно: $count'),
                  backgroundColor: Colors.red,
                ),
              );
            }
            return;
          }

          // Увеличиваем количество
          await _supabase
              .from('cart_items')
              .update({
                'quantity': currentQuantity + 1,
                'updated_at': DateTime.now().toUtc().toIso8601String(),
              })
              .eq('id', cartResponse['id']);
        } else {
          // Добавляем новый товар в корзину
          await _supabase
              .from('cart_items')
              .insert({
                'user_id': user.id,
                'product_id': product['id'],
                'quantity': 1,
                'price': price,
                'created_at': DateTime.now().toUtc().toIso8601String(),
              });
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${product['name']} добавлен в корзину'),
              backgroundColor: const Color(0xFF27AE60),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (error) {
      print('ERROR adding to cart: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка добавления в корзину: $error'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  double _getProductPrice(Map<String, dynamic> product) {
    final price = product['price'];
    if (price is int) {
      return price.toDouble();
    } else if (price is double) {
      return price;
    } else {
      return 0.0;
    }
  }

  int _getProductCount(Map<String, dynamic> product) {
    final count = product['count'];
    
    if (count == null) {
      return 0;
    }
    
    if (count is int) {
      return count;
    } else if (count is String) {
      try {
        return int.parse(count);
      } catch (e) {
        return 0;
      }
    } else if (count is double) {
      return count.toInt();
    } else {
      return 0;
    }
  }

  String _getCategoryName(int? categoryId) {
    if (categoryId == null) return 'Без категории';
    return _categoryNames[categoryId] ?? 'Без категории';
  }

  void _navigateToProductDetail(Map<String, dynamic> product) {
    showDialog(
      context: context,
      builder: (context) => ProductDetailDialog(product: product, onAddToCart: _addToCart),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDF6E3),
      appBar: AppBar(
        title: const Text('Каталог товаров'),
        backgroundColor: const Color(0xFF27AE60),
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? _buildLoadingState()
          : Column(
              children: [
                _buildSearchBar(),
                if (_categories.length > 1) _buildCategoryFilter(),
                Expanded(
                  child: _buildProductsGrid(),
                ),
              ],
            ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Color(0xFF27AE60)),
          const SizedBox(height: 16),
          Text(
            'Загрузка товаров...',
            style: TextStyle(
              color: const Color(0xFF8B4513),
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Поиск товаров...',
          prefixIcon: const Icon(Icons.search, color: Color(0xFF8B4513)),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
    );
  }

  Widget _buildCategoryFilter() {
    return SizedBox(
      height: 60,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];
          final isSelected = category == _selectedCategory;
          
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(
                category,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              selected: isSelected,
              onSelected: (selected) => _onCategorySelected(category),
              backgroundColor: Colors.white,
              selectedColor: const Color(0xFF27AE60),
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : const Color(0xFF8B4513),
              ),
              checkmarkColor: Colors.white,
              side: BorderSide(
                color: isSelected ? const Color(0xFF27AE60) : Colors.grey.shade300,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildProductsGrid() {
    if (_filteredProducts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: const Color(0xFF8B4513).withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            Text(
              _searchQuery.isEmpty && _selectedCategory == 'Все'
                  ? 'Товары не найдены'
                  : 'По вашему запросу ничего не найдено',
              style: TextStyle(
                color: const Color(0xFF8B4513),
                fontSize: 16,
              ),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.72,
      ),
      itemCount: _filteredProducts.length,
      itemBuilder: (context, index) {
        final product = _filteredProducts[index];
        return _buildProductCard(product);
      },
    );
  }

  Widget _buildProductCard(Map<String, dynamic> product) {
    final imageUrl = product['image'] as String?;
    final name = product['name'] as String? ?? 'Без названия';
    final price = _getProductPrice(product);
    final count = _getProductCount(product);
    final categoryId = product['category_id'] as int?;
    final categoryName = _getCategoryName(categoryId);

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: InkWell(
                onTap: () => _navigateToProductDetail(product),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        topRight: Radius.circular(16),
                      ),
                      child: Container(
                        height: 110,
                        width: double.infinity,
                        color: const Color(0xFF27AE60).withOpacity(0.1),
                        child: imageUrl != null && imageUrl.isNotEmpty
                            ? Image.network(
                                imageUrl,
                                height: 110,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return _buildPlaceholderImage();
                                },
                              )
                            : _buildPlaceholderImage(),
                      ),
                    ),
                    
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (categoryName != 'Без категории')
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF27AE60).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  categoryName,
                                  style: const TextStyle(
                                    color: Color(0xFF27AE60),
                                    fontSize: 8,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              )
                            else
                              const SizedBox(height: 2),
                            
                            const SizedBox(height: 4),
                            
                            Expanded(
                              child: Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF8B4513),
                                  fontSize: 12,
                                  height: 1.2,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            
                            const SizedBox(height: 4),
                            
                            Text(
                              '${price.toStringAsFixed(0)} ₽',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF27AE60),
                                fontSize: 13,
                              ),
                            ),
                            
                            const SizedBox(height: 2),
                            
                            Text(
                              count > 0 ? 'В наличии: $count шт' : 'Нет в наличии',
                              style: TextStyle(
                                color: count > 0 ? Colors.green : Colors.red,
                                fontSize: 9,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            Container(
              width: double.infinity,
              height: 32,
              padding: const EdgeInsets.all(4),
              child: ElevatedButton(
                onPressed: count > 0 ? () => _addToCart(product) : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: count > 0 ? const Color(0xFF27AE60) : Colors.grey,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 2,
                ),
                child: Text(
                  count > 0 ? 'В корзину' : 'Нет в наличии',
                  style: TextStyle(
                    fontSize: count > 0 ? 12 : 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholderImage() {
    return Container(
      height: 110,
      color: const Color(0xFF27AE60).withOpacity(0.1),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shopping_bag,
            color: Color(0xFF27AE60),
            size: 28,
          ),
          SizedBox(height: 2),
          Text(
            'Нет фото',
            style: TextStyle(
              color: Color(0xFF27AE60),
              fontSize: 8,
            ),
          ),
        ],
      ),
    );
  }
}

class ProductDetailDialog extends StatelessWidget {
  final Map<String, dynamic> product;
  final Function(Map<String, dynamic>) onAddToCart;

  const ProductDetailDialog({
    super.key,
    required this.product,
    required this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    final imageUrl = product['image'] as String?;
    final name = product['name'] as String? ?? 'Без названия';
    final price = _getProductPrice(product);
    final count = _getProductCount(product);
    final date = product['date'] as String?;
    final exdate = product['exdate'] as String?;

    return Dialog(
      backgroundColor: const Color(0xFFFDF6E3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  height: 200,
                  width: double.infinity,
                  color: const Color(0xFF27AE60).withOpacity(0.1),
                  child: imageUrl != null && imageUrl.isNotEmpty
                      ? Image.network(
                          imageUrl,
                          height: 200,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return _buildDetailPlaceholderImage();
                          },
                        )
                      : _buildDetailPlaceholderImage(),
                ),
              ),
              
              const SizedBox(height: 16),
              
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF8B4513),
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    '${price.toStringAsFixed(0)} ₽',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF27AE60),
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 12),
              
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: count > 0 ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: count > 0 ? Colors.green : Colors.red),
                ),
                child: Text(
                  count > 0 ? 'В наличии: $count шт' : 'Нет в наличии',
                  style: TextStyle(
                    color: count > 0 ? Colors.green : Colors.red,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              
              const SizedBox(height: 12),
              
              if (date != null || exdate != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF8B4513).withOpacity(0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (date != null)
                        Text(
                          'Дата: $date',
                          style: TextStyle(
                            color: const Color(0xFF8B4513),
                            fontSize: 13,
                          ),
                        ),
                      if (exdate != null) ...[
                        if (date != null) const SizedBox(height: 6),
                        Text(
                          'Срок годности: $exdate',
                          style: TextStyle(
                            color: const Color(0xFF8B4513),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              
              const SizedBox(height: 20),
              
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF8B4513),
                        side: const BorderSide(color: Color(0xFF8B4513)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Назад',
                        style: TextStyle(fontSize: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: count > 0 ? () {
                        onAddToCart(product);
                        Navigator.pop(context);
                      } : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: count > 0 ? const Color(0xFF27AE60) : Colors.grey,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        count > 0 ? 'В корзину' : 'Нет в наличии',
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailPlaceholderImage() {
    return Container(
      height: 200,
      color: const Color(0xFF27AE60).withOpacity(0.1),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shopping_bag,
            color: Color(0xFF27AE60),
            size: 50,
          ),
          SizedBox(height: 6),
          Text(
            'Нет фото',
            style: TextStyle(
              color: Color(0xFF27AE60),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  static double _getProductPrice(Map<String, dynamic> product) {
    final price = product['price'];
    if (price is int) {
      return price.toDouble();
    } else if (price is double) {
      return price;
    } else {
      return 0.0;
    }
  }

  static int _getProductCount(Map<String, dynamic> product) {
    final count = product['count'];
    
    if (count == null) {
      return 0;
    }
    
    if (count is int) {
      return count;
    } else if (count is String) {
      try {
        return int.parse(count);
      } catch (e) {
        return 0;
      }
    } else if (count is double) {
      return count.toInt();
    } else {
      return 0;
    }
  }
}