import 'package:flutter/material.dart';

class FAQPage extends StatefulWidget {
  const FAQPage({super.key});

  @override
  State<FAQPage> createState() => _FAQPageState();
}

class _FAQPageState extends State<FAQPage> {
  final List<FAQItem> _faqItems = [
    FAQItem(
      question: 'Как сделать заказ?',
      answer: 'Выберите товары в каталоге, добавьте их в корзину, укажите дату получения и способ оплаты, затем подтвердите заказ.',
    ),
    FAQItem(
      question: 'Какие способы оплаты доступны?',
      answer: 'Доступны оплата картой онлайн, СБП и наличными при получении заказа.',
    ),
    FAQItem(
      question: 'Как связаться с продавцом?',
      answer: 'Вы можете написать сообщение продавцу через встроенный чат или позвонить, нажав кнопку "Позвонить" в карточке товара.',
    ),
    FAQItem(
      question: 'Могу ли я отменить заказ?',
      answer: 'Заказ можно отменить до момента его подтверждения продавцом. После подтверждения отмена возможна по согласованию с продавцом.',
    ),
    FAQItem(
      question: 'Как оставить отзыв?',
      answer: 'После получения заказа вы можете оставить отзыв и оценку в истории заказов.',
    ),
    FAQItem(
      question: 'Как стать продавцом?',
      answer: 'При регистрации выберите роль "Продавец". Заполните информацию о своем хозяйстве и начните добавлять товары.',
    ),
    FAQItem(
      question: 'Как обновить информацию о товаре?',
      answer: 'В личном кабинете продавца есть раздел "Мои товары", где можно редактировать информацию о товарах.',
    ),
    FAQItem(
      question: 'Что делать, если товар не соответствует описанию?',
      answer: 'Свяжитесь с продавцом через чат. Если вопрос не решается, обратитесь в службу поддержки приложения.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDF6E3),
      appBar: AppBar(
        title: const Text('Частые вопросы'),
        backgroundColor: const Color(0xFF27AE60),
        foregroundColor: Colors.white,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _faqItems.length,
        itemBuilder: (context, index) {
          final faq = _faqItems[index];
          return Card(
            elevation: 2,
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ExpansionTile(
              title: Text(
                faq.question,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF8B4513),
                ),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    faq.answer,
                    style: const TextStyle(
                      color: Color(0xFF8B4513),
                    ),
                  ),
                ),
              ],
              iconColor: const Color(0xFF27AE60),
              collapsedIconColor: const Color(0xFF27AE60),
            ),
          );
        },
      ),
    );
  }
}

class FAQItem {
  final String question;
  final String answer;

  FAQItem({
    required this.question,
    required this.answer,
  });
}