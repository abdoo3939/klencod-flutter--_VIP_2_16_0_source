import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../clients/client_details_screen.dart';
import '../common/formatters.dart';
import '../common/premium_widgets.dart';
import '../pre_orders/pre_orders_screen.dart';
import '../products/products_screen.dart';
import '../sales/sales_screen.dart';

/// بحث سريع واحد (v2.9.0): عميل ومنتج وفاتورة وطلب مسبق من مكان واحد.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final String q = _query.trim();
    final bool empty = q.isEmpty;

    final List<Client> clients = empty
        ? const <Client>[]
        : store.clients
              .where((Client c) => c.name.contains(q) || c.phone.contains(q))
              .take(8)
              .toList();
    final List<Product> products = empty
        ? const <Product>[]
        : store.products
              .where(
                (Product p) =>
                    p.name.contains(q) ||
                    p.barcode.contains(q) ||
                    p.category.contains(q),
              )
              .take(8)
              .toList();
    final List<SaleInvoice> invoices = empty
        ? const <SaleInvoice>[]
        : store.sales
              .where(
                (SaleInvoice s) =>
                    '${s.number}'.contains(q) ||
                    'INV-${s.number}'.contains(q.toUpperCase()) ||
                    s.clientName.contains(q),
              )
              .take(8)
              .toList();
    final List<PreOrder> orders = empty
        ? const <PreOrder>[]
        : store.preOrders
              .where(
                (PreOrder o) =>
                    o.clientName.contains(q) ||
                    o.clientPhone.contains(q) ||
                    '${o.number}'.contains(q) ||
                    o.itemsSummary.contains(q),
              )
              .take(8)
              .toList();

    final bool noResults =
        !empty &&
        clients.isEmpty &&
        products.isEmpty &&
        invoices.isEmpty &&
        orders.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'بحث سريع',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: <Widget>[
          TextField(
            autofocus: true,
            onChanged: (String v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'ابحث عن عميل أو منتج أو فاتورة أو طلب مسبق...',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (empty)
            const LuxeCard(
              glass: true,
              padding: EdgeInsets.all(24),
              child: Column(
                children: <Widget>[
                  Icon(Icons.search_rounded, size: 44, color: AppTheme.gold),
                  SizedBox(height: 10),
                  Text(
                    'اكتب للبحث في كل التطبيق',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'عملاء، منتجات، فواتير، وطلبات مسبقة',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ],
              ),
            ),
          if (noResults)
            const LuxeCard(
              padding: EdgeInsets.all(24),
              child: Text(
                'لا توجد نتائج مطابقة',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
            ),
          if (clients.isNotEmpty) ...<Widget>[
            _sectionTitle(Icons.people_alt_rounded, 'العملاء'),
            for (int i = 0; i < clients.length; i++)
              FadeSlideIn(
                index: i,
                child: _resultTile(
                  icon: Icons.person_rounded,
                  color: const Color(0xFF0F766E),
                  title: clients[i].name,
                  subtitle:
                      '${clients[i].phone} • المتبقي ${formatCurrency(clients[i].outstandingDebt)}',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ClientDetailsScreen(clientId: clients[i].id),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 10),
          ],
          if (products.isNotEmpty) ...<Widget>[
            _sectionTitle(Icons.inventory_2_rounded, 'المنتجات'),
            for (int i = 0; i < products.length; i++)
              FadeSlideIn(
                index: i,
                child: _resultTile(
                  icon: Icons.inventory_2_rounded,
                  color: const Color(0xFF0B7656),
                  title: products[i].name,
                  subtitle:
                      '${formatCurrency(products[i].price)} / ${products[i].unit}'
                      ' • المخزون ${products[i].stock}',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const ProductsScreen(),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 10),
          ],
          if (invoices.isNotEmpty) ...<Widget>[
            _sectionTitle(Icons.receipt_long_rounded, 'الفواتير'),
            for (int i = 0; i < invoices.length; i++)
              FadeSlideIn(
                index: i,
                child: _resultTile(
                  icon: Icons.receipt_long_rounded,
                  color: AppTheme.goldDeep,
                  title:
                      'INV-${invoices[i].number} — ${invoices[i].clientName}',
                  subtitle:
                      '${formatCurrency(invoices[i].total)} • ${invoices[i].paymentMethod.labelAr}',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => SaleDetailsScreen(saleId: invoices[i].id),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 10),
          ],
          if (orders.isNotEmpty) ...<Widget>[
            _sectionTitle(Icons.event_note_rounded, 'الطلبات المسبقة'),
            for (int i = 0; i < orders.length; i++)
              FadeSlideIn(
                index: i,
                child: _resultTile(
                  icon: Icons.event_note_rounded,
                  color: AppTheme.emeraldRich,
                  title: '#${orders[i].number} — ${orders[i].clientName}',
                  subtitle:
                      '${orders[i].status.label} • الاستلام ${pickupLabel(orders[i].pickupAt)}'
                      ' • المتبقي ${formatCurrency(orders[i].remaining)}',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const PreOrdersScreen(),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _sectionTitle(IconData icon, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 19, color: AppTheme.emeraldRich),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  Widget _resultTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LuxeCard(
        glass: true,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: onTap,
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: color.withValues(alpha: 0.45)),
              ),
              child: PressBounce(child: Icon(icon, color: color, size: 20)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left_rounded, size: 20),
          ],
        ),
      ),
    );
  }
}
