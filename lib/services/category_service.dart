import '../db/database_helper.dart';
import '../models/budget.dart';
import '../models/transaction.dart';
import '../parsers/merchant_normalizer.dart';

/// Resolves spending categories for merchants and transactions.
class CategoryService {
  CategoryService({DatabaseHelper? db}) : _db = db ?? DatabaseHelper.instance;

  final DatabaseHelper _db;
  Map<String, String>? _userMerchantCategories;

  void invalidateCache() => _userMerchantCategories = null;

  Future<void> _ensureUserCategoriesLoaded() async {
    _userMerchantCategories ??= await _db.getAllUserMerchantCategories();
  }

  String getCategory(String? merchantName, {TransactionType? type}) {
    return spendingCategory(merchantName, type ?? TransactionType.debit);
  }

  String? _userCategoryFor(String? merchantOrCounterparty) {
    final key = merchantCategoryKey(merchantOrCounterparty);
    if (key == null || _userMerchantCategories == null) return null;
    return _userMerchantCategories![key];
  }

  String getCategoryForTransaction(BankTransaction tx) {
    if (tx.category != null && tx.category!.isNotEmpty) {
      return tx.category!;
    }
    final learned = _userCategoryFor(tx.merchant ?? tx.counterparty);
    if (learned != null) return learned;
    return getCategory(
      tx.merchant ?? tx.counterparty,
      type: tx.type,
    );
  }

  Future<String> resolveCategoryForTransaction(BankTransaction tx) async {
    if (tx.category != null && tx.category!.isNotEmpty) {
      return tx.category!;
    }
    await _ensureUserCategoriesLoaded();
    final learned = _userCategoryFor(tx.merchant ?? tx.counterparty);
    if (learned != null) return learned;
    return getCategory(
      tx.merchant ?? tx.counterparty,
      type: tx.type,
    );
  }

  Future<String?> userCategoryForMerchant(String? merchantOrCounterparty) async {
    await _ensureUserCategoriesLoaded();
    return _userCategoryFor(merchantOrCounterparty);
  }

  List<String> get selectableCategories => BudgetCategories.all;
}
