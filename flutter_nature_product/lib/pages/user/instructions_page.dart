import 'package:flutter/material.dart';

class InstructionsPage extends StatefulWidget {
  const InstructionsPage({super.key});

  @override
  State<InstructionsPage> createState() => _InstructionsPageState();
}

class _InstructionsPageState extends State<InstructionsPage> {
  final List<InstructionStep> _buyerInstructions = [
    InstructionStep(
      title: 'Регистрация и вход',
      description: 'Зарегистрируйтесь в приложении, выбрав роль "Покупатель". Войдите в свой аккаунт.',
      icon: Icons.person_add,
    ),
    InstructionStep(
      title: 'Просмотр каталога',
      description: 'Изучите каталог товаров. Используйте фильтры для поиска нужных продуктов.',
      icon: Icons.store,
    ),
    InstructionStep(
      title: 'Добавление в корзину',
      description: 'Выбирайте товары и добавляйте их в корзину, указывая необходимое количество.',
      icon: Icons.shopping_cart,
    ),
    InstructionStep(
      title: 'Оформление заказа',
      description: 'Перейдите в корзину, выберите дату получения и способ оплаты, затем подтвердите заказ.',
      icon: Icons.assignment_turned_in,
    ),
    InstructionStep(
      title: 'Отслеживание заказа',
      description: 'Следите за статусом заказа в разделе "Мои заказы".',
      icon: Icons.track_changes,
    ),
    InstructionStep(
      title: 'Получение и отзыв',
      description: 'Получите заказ в указанное время. Оставьте отзыв о товарах и продавце.',
      icon: Icons.star_rate,
    ),
  ];

  final List<InstructionStep> _sellerInstructions = [
    InstructionStep(
      title: 'Регистрация как продавец',
      description: 'При регистрации выберите роль "Продавец". Заполните информацию о своем хозяйстве.',
      icon: Icons.business_center,
    ),
    InstructionStep(
      title: 'Добавление товаров',
      description: 'Размещайте товары в каталоге: укажите название, описание, цену и загрузите фотографии.',
      icon: Icons.add_box,
    ),
    InstructionStep(
      title: 'Управление заказами',
      description: 'Отслеживайте новые заказы и меняйте их статусы по мере готовности.',
      icon: Icons.list_alt,
    ),
    InstructionStep(
      title: 'Общение с покупателями',
      description: 'Отвечайте на вопросы покупателей через встроенный чат.',
      icon: Icons.chat,
    ),
    InstructionStep(
      title: 'Обновление ассортимента',
      description: 'Регулярно обновляйте информацию о наличии товаров и добавляйте новые продукты.',
      icon: Icons.update,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDF6E3),
      appBar: AppBar(
        title: const Text('Инструкция'),
        backgroundColor: const Color(0xFF27AE60),
        foregroundColor: Colors.white,
      ),
      body: DefaultTabController(
        length: 2,
        child: Column(
          children: [
            Container(
              color: const Color(0xFF27AE60),
              child: const TabBar(
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                indicatorColor: Colors.white,
                tabs: [
                  Tab(text: 'Для покупателей'),
                  Tab(text: 'Для продавцов'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildInstructionsList(_buyerInstructions),
                  _buildInstructionsList(_sellerInstructions),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInstructionsList(List<InstructionStep> instructions) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: instructions.length,
      itemBuilder: (context, index) {
        final step = instructions[index];
        return Card(
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF27AE60).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(step.icon, color: const Color(0xFF27AE60)),
            ),
            title: Text(
              '${index + 1}. ${step.title}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF8B4513),
              ),
            ),
            subtitle: Text(
              step.description,
              style: const TextStyle(
                color: Color(0xFF8B4513),
              ),
            ),
            contentPadding: const EdgeInsets.all(16),
          ),
        );
      },
    );
  }
}

class InstructionStep {
  final String title;
  final String description;
  final IconData icon;

  InstructionStep({
    required this.title,
    required this.description,
    required this.icon,
  });
}