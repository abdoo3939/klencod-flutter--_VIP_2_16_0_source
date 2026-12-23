import 'package:app/core/models.dart';
import 'package:app/features/sales/sales_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('بيع بالسعر: 200 ريال من حاشي 50/كجم = 4 كجم', () {
    expect(quantityForAmount(200, 50), 4);
    expect(amountForQuantity(4, 50), 200);
    // ينعكس في بند الفاتورة كمية × سعر.
    final SaleItem item = SaleItem(
      name: 'لحم حاشي',
      quantity: quantityForAmount(200, 50),
      price: 50,
      unit: 'كجم',
    );
    expect(item.quantity, 4);
    expect(item.lineTotal, 200);
  });

  test('مبلغ غير قابل للقسمة يقرب الكمية لثلاث خانات', () {
    // 100 ÷ 70 = 1.428571... ← 1.429 كجم، والمجموع الفعلي 100.03
    expect(quantityForAmount(100, 70), 1.429);
    expect(amountForQuantity(1.429, 70), 100.03);
    expect(quantityForAmount(50, 70), 0.714);
    expect(amountForQuantity(0.714, 70), 49.98);
  });

  test('قيم صفرية أو سعر صفر لا تحسب كمية', () {
    expect(quantityForAmount(0, 50), 0);
    expect(quantityForAmount(200, 0), 0);
    expect(amountForQuantity(0, 50), 0);
  });
}
