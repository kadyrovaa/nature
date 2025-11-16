// ignore_for_file: must_be_immutable

import 'package:flutter/material.dart';
import 'package:flutter_nature_product/pages/employee/home_em.dart';
import 'package:flutter_nature_product/pages/user/home.dart';
import 'package:flutter_nature_product/pages/user/catalog_page.dart';
import 'package:flutter_nature_product/pages/user/cart_page.dart';
import 'package:flutter_nature_product/pages/user/profile_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NavlandingPage extends StatefulWidget {
  const NavlandingPage({super.key});

  @override
  State<NavlandingPage> createState() => _NavlandingPageState();
}

class _NavlandingPageState extends State<NavlandingPage> {
  final _supabase = Supabase.instance.client;
  int _currentIndex = 0;
  String? _userRole;
  bool _isLoading = true;

  // Страницы для навигации
  final List<Widget> _pages = [
    HomePage(),
    CatalogPage(),
    CartPage(),
    ProfilePage(),
  ];

  @override
  void initState() {
    super.initState();
    _getUserRole();
  }

  Future<void> _getUserRole() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        final response = await _supabase
            .from('profiles')
            .select('role')
            .eq('id', user.id)
            .single();

        setState(() {
          _userRole = response['role'];
          _isLoading = false;
        });
      }
    } catch (error) {
      print('Error getting user role: $error');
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
          child: CircularProgressIndicator(color: Color(0xFF27AE60)),
        ),
      );
    }

    // Если пользователь сотрудник - показываем страницу сотрудника
    if (_userRole == 'employee' || _userRole == 'seller') {
      return HomeEmPage();
    }

    // Для покупателей - показываем навигацию
    return Scaffold(
      body: _pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: Color(0xFF27AE60),
        unselectedItemColor: Color(0xFF8B4513),
        selectedLabelStyle: TextStyle(fontSize: 12),
        unselectedLabelStyle: TextStyle(fontSize: 12),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Главная',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.shopping_basket),
            label: 'Каталог',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.shopping_cart),
            label: 'Корзина',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Профиль',
          ),
        ],
      ),
    );
  }
}