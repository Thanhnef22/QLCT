import '../data/database.dart';

class FinanceCategory {
  const FinanceCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.type,
  });

  FinanceCategory.fromRow(CategoryRow row)
    : this(
        id: row.id,
        name: row.name,
        icon: row.icon,
        color: row.color,
        type: row.type,
      );

  final String id;
  final String name;
  final String icon;
  final String color;
  final String type;
}

class FinanceTransaction {
  const FinanceTransaction({
    required this.id,
    required this.amount,
    required this.categoryId,
    required this.categoryName,
    required this.categoryIcon,
    required this.categoryColor,
    required this.type,
    required this.note,
    required this.date,
  });

  /// Tên, biểu tượng và loại lấy từ danh mục hiện tại, không lưu lặp.
  FinanceTransaction.fromRows(TransactionRow row, CategoryRow category)
    : this(
        id: row.id,
        amount: row.amount,
        categoryId: row.categoryId,
        categoryName: category.name,
        categoryIcon: category.icon,
        categoryColor: category.color,
        type: category.type,
        note: row.note,
        date: DateTime.parse(row.occurredOn),
      );

  final String id;
  final int amount;
  final String categoryId;
  final String categoryName;
  final String categoryIcon;
  final String categoryColor;
  final String type;
  final String note;
  final DateTime date;
}

class FinanceBudget {
  const FinanceBudget({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.limitAmount,
    required this.month,
  });

  FinanceBudget.fromRows(BudgetRow row, CategoryRow category)
    : this(
        id: row.id,
        categoryId: row.categoryId,
        categoryName: category.name,
        limitAmount: row.limitAmount,
        month: row.month,
      );

  final String id;
  final String categoryId;
  final String categoryName;
  final int limitAmount;
  final String month;
}
