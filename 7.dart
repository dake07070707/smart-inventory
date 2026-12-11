// ignore_for_file: file_names
// =====================================================================
//  SMART INVENTORY 2.0
//  Шағын кәсіпкерге арналған тауар қорын басқару мобильді жүйесі.
//
//  • Тауарлар мен санаттар (түсі, белгішесі, коды, жарамдылық мерзімі)
//  • Кіріс / шығыс (сатып алу, сату, есептен шығару, қайтару)
//  • Қалдық саны, төмен қор туралы ескерту, таусылу болжамы
//  • Іздеу, сүзгі, сұрыптау
//  • Операциялар тарихы (күн бойынша, болдырмау, жою)
//  • Касса: бірнеше тауарды бір чекпен сату
//  • Есептер: түсім, пайда, маржа, ABC талдау, тапсырыс тізімі
//  • Түгендеу, ақылды кеңестер, хабарламалар
//  • Резервтік көшірме, CSV экспорт, қараңғы режим
//  • ЖИ көмекші (интернет болмаса да өз талдауымен жауап береді)
// =====================================================================
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:animations/animations.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as fs;
import 'package:firebase_auth/firebase_auth.dart' as fa;
import 'package:firebase_core/firebase_core.dart';
import 'package:fl_chart/fl_chart.dart' as fl;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase (12, 13-сабақтар). Бапталмаған платформада қосымша офлайн режимде ашылады.
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    CloudSync.instance = CloudSync(
        fs.FirebaseFirestore.instanceFor(app: Firebase.app(), databaseId: kFirestoreDb));
    firebaseReady = true;
  } catch (e) {
    debugPrint('Smart Inventory: Firebase іске қосылмады: $e');
  }
  final store = InventoryStore();
  await store.load();
  runApp(SmartInventoryApp(store: store));
}

// =====================================================================
// ТҮСТЕР МЕН КӨМЕКШІ ФУНКЦИЯЛАР
// =====================================================================
class AppColors {
  static const primary = Color(0xFF00A37A);
  static const primaryDark = Color(0xFF04473A);
  static const mint = Color(0xFF2EE6A8);
  static const cyan = Color(0xFF06B6D4);
  static const indigo = Color(0xFF5B5BF6);
  static const danger = Color(0xFFE11D48);
  static const info = Color(0xFF2F6BFF);
  static const warn = Color(0xFFE07B00);
  static const violet = Color(0xFF7C4DFF);
  static const pink = Color(0xFFEC4899);
  static const star = Color(0xFFF5A524);
}

/// Қаріптер: Inter — мәтін, Inter Display — үлкен тақырыптар мен сандар (assets/fonts)
const String kFont = 'Inter';
const String kDisplay = 'InterDisplay';

/// 2026 «аврора» градиенттері
const List<Color> kBrandGradient = [Color(0xFF00C48C), Color(0xFF00A37A), Color(0xFF0E7490)];
const List<Color> kAuroraBase = [Color(0xFF00916C), Color(0xFF0B6E79), Color(0xFF3B3FC9)];
const List<Color> kAuroraGlows = [Color(0xFF2EE6A8), Color(0xFF22D3EE), Color(0xFFA78BFA)];
const List<Color> kAiGradient = [Color(0xFF8B5CF6), Color(0xFF6366F1), Color(0xFF2F6BFF)];
const List<Color> kAiGlows = [Color(0xFFE879F9), Color(0xFF22D3EE), Color(0xFF818CF8)];

const List<Color> kCatColors = [
  Color(0xFF00A37A),
  Color(0xFF2F6BFF),
  Color(0xFFE07B00),
  Color(0xFFEC4899),
  Color(0xFF7C4DFF),
  Color(0xFF0891B2),
  Color(0xFFE11D48),
  Color(0xFF65A30D),
  Color(0xFF475569),
  Color(0xFFF97316),
];

const List<IconData> kCatIcons = [
  Icons.category_rounded,
  Icons.local_drink_rounded,
  Icons.bakery_dining_rounded,
  Icons.egg_alt_rounded,
  Icons.icecream_rounded,
  Icons.cleaning_services_rounded,
  Icons.checkroom_rounded,
  Icons.devices_rounded,
  Icons.build_rounded,
  Icons.medication_rounded,
  Icons.pets_rounded,
  Icons.toys_rounded,
  Icons.local_cafe_rounded,
  Icons.spa_rounded,
  Icons.menu_book_rounded,
  Icons.shopping_basket_rounded,
];

const List<String> kUnits = ['дана', 'кг', 'л', 'м', 'қорап', 'пачка', 'жәшік'];

const List<String> kMonths = [
  'қаңтар', 'ақпан', 'наурыз', 'сәуір', 'мамыр', 'маусым',
  'шілде', 'тамыз', 'қыркүйек', 'қазан', 'қараша', 'желтоқсан',
];
const List<String> kMonthsShort = [
  'қаң', 'ақп', 'нау', 'сәу', 'мам', 'мау',
  'шіл', 'там', 'қыр', 'қаз', 'қар', 'жел',
];
const List<String> kWeekdays = ['Дс', 'Сс', 'Ср', 'Бс', 'Жм', 'Сб', 'Жс'];

/// Жарық / қараңғы режимге байланысты түстер
class Pal {
  final bool dark;
  const Pal(this.dark);
  // iOS жүйелік түстері (systemGroupedBackground, label, separator, fill)
  Color get bg => dark ? const Color(0xFF000000) : const Color(0xFFF2F2F7);
  Color get card => dark ? const Color(0xFF1C1C1E) : Colors.white;
  Color get ink => dark ? Colors.white : const Color(0xFF000000);
  Color get muted => dark ? const Color(0xFF8D8D93) : const Color(0xFF8A8A8E);
  Color get border => dark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA);
  Color get subtle => dark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7);
  Color get field => dark ? const Color(0x3D767680) : const Color(0x1F767680);
  Color get glass => dark ? const Color(0xE6141926) : const Color(0xF2FFFFFF);
  Color get hairline => dark ? alpha(Colors.white, 0.07) : alpha(const Color(0xFF0B1020), 0.06);
}

extension PalX on BuildContext {
  Pal get pal => Pal(Theme.of(this).brightness == Brightness.dark);
}

Color alpha(Color c, double o) => c.withAlpha((o * 255).round());
Color tint(BuildContext context, Color c) => alpha(c, context.pal.dark ? 0.22 : 0.12);

double toD(dynamic v, [double def = 0]) =>
    v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? def);

/// 3 таңбаға дейін дөңгелектеу (кг, литр үшін)
double r3(double v) => (v * 1000).round() / 1000;

String money(num v) {
  final neg = v < 0;
  final s = v
      .abs()
      .round()
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ' ');
  return neg ? '−$s' : s;
}

String tg(num v) => '${money(v)} ₸';

String fmtQty(num v) {
  final d = r3(v.toDouble());
  if (d == d.roundToDouble()) return d.round().toString();
  var s = d.toStringAsFixed(3).replaceAll(RegExp(r'0+$'), '');
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  return s.replaceAll('.', ',');
}

double? parseNum(String s) {
  final t = s.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (t.isEmpty) return null;
  return double.tryParse(t);
}

String two(int n) => n.toString().padLeft(2, '0');
String fmtTime(DateTime d) => '${two(d.hour)}:${two(d.minute)}';
String fmtDay(DateTime d) => '${two(d.day)}.${two(d.month)}.${d.year}';
String fmtDate(DateTime d) => '${fmtDay(d)}  ${fmtTime(d)}';
DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// n күн бұрынғы күннің басы (0 = бүгін)
DateTime daysAgo(int n) {
  final t = DateTime.now();
  return DateTime(t.year, t.month, t.day - n);
}

int daysBetween(DateTime a, DateTime b) =>
    (dayOf(b).difference(dayOf(a)).inHours / 24).round();

String dayLabel(DateTime d) {
  final diff = daysBetween(d, DateTime.now());
  if (diff == 0) return 'Бүгін';
  if (diff == 1) return 'Кеше';
  final y = d.year != DateTime.now().year ? ' ${d.year}' : '';
  return '${d.day} ${kMonths[d.month - 1]}$y, ${kWeekdays[d.weekday - 1]}';
}

String greeting() {
  final h = DateTime.now().hour;
  if (h >= 5 && h < 12) return 'Қайырлы таң ☀️';
  if (h >= 12 && h < 18) return 'Қайырлы күн 👋';
  if (h >= 18 && h < 23) return 'Қайырлы кеш 🌆';
  return 'Қайырлы түн 🌙';
}

int _idSeq = 0;
String newId() =>
    '${DateTime.now().microsecondsSinceEpoch}${(_idSeq++ % 1000).toString().padLeft(3, '0')}';

String genSku() {
  final r = math.Random();
  return '2${List.generate(12, (_) => r.nextInt(10)).join()}';
}

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

void toast(BuildContext context, String text,
    {bool error = false, String? actionLabel, VoidCallback? onAction}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? AppColors.danger : const Color(0xFF0E1322),
      elevation: 10,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: alpha(Colors.white, 0.08)),
      ),
      duration: Duration(seconds: actionLabel != null ? 5 : 3),
      content: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: alpha(error ? Colors.white : AppColors.mint, 0.16),
            ),
            child: Icon(error ? Icons.error_rounded : Icons.check_rounded,
                color: error ? Colors.white : AppColors.mint, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: () {
                m.hideCurrentSnackBar();
                onAction?.call();
              },
              child: Text(actionLabel,
                  style: const TextStyle(
                      color: AppColors.mint, fontWeight: FontWeight.w600)),
            ),
        ],
      ),
    ),
  );
}

Future<bool> confirm(BuildContext context,
    {required String title,
    required String message,
    String ok = 'Иә',
    bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message, style: const TextStyle(height: 1.4)),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false), child: const Text('Болдырмау')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.danger) : null,
          child: Text(ok),
        ),
      ],
    ),
  );
  return r == true;
}

Future<String?> askText(BuildContext context,
    {required String title,
    String initial = '',
    String label = '',
    String hint = '',
    bool number = false,
    String okText = 'Сақтау'}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _AskTextDialog(
        title: title,
        initial: initial,
        label: label,
        hint: hint,
        number: number,
        okText: okText),
  );
}

class _AskTextDialog extends StatefulWidget {
  final String title, initial, label, hint, okText;
  final bool number;
  const _AskTextDialog(
      {required this.title,
      required this.initial,
      required this.label,
      required this.hint,
      required this.number,
      required this.okText});

  @override
  State<_AskTextDialog> createState() => _AskTextDialogState();
}

class _AskTextDialogState extends State<_AskTextDialog> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _c,
        autofocus: true,
        keyboardType: widget.number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        textCapitalization:
            widget.number ? TextCapitalization.none : TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: widget.label.isEmpty ? null : widget.label,
          hintText: widget.hint.isEmpty ? null : widget.hint,
        ),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('Болдырмау')),
        FilledButton(
            onPressed: () => Navigator.pop(context, _c.text), child: Text(widget.okText)),
      ],
    );
  }
}

// =====================================================================
// МОДЕЛЬДЕР
// =====================================================================
class Category {
  String id;
  String name;
  int color;
  int icon;
  Category({required this.id, required this.name, this.color = 0, this.icon = 0});

  Color get col => kCatColors[color.abs() % kCatColors.length];
  IconData get ico => kCatIcons[icon.abs() % kCatIcons.length];

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'color': color, 'icon': icon};

  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        color: (j['color'] as num?)?.toInt() ?? -1,
        icon: (j['icon'] as num?)?.toInt() ?? 0,
      );
}

class Product {
  String id;
  String name;
  String categoryId;
  String unit;
  double price; // сату бағасы
  double cost; // өзіндік құны (сатып алу бағасы)
  double quantity;
  double minStock;
  String description;
  String sku;
  String note;
  DateTime? expiry;
  DateTime createdAt;
  bool favorite;

  Product({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.unit,
    required this.price,
    this.cost = 0,
    required this.quantity,
    required this.minStock,
    this.description = '',
    this.sku = '',
    this.note = '',
    this.expiry,
    DateTime? createdAt,
    this.favorite = false,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get isOut => quantity <= 0;
  bool get isLow => quantity <= minStock;
  double get value => price * quantity;
  double get costValue => cost * quantity;
  double get margin => price <= 0 || cost <= 0 ? 0 : (price - cost) / price * 100;
  int? get expiryDays => expiry == null ? null : daysBetween(DateTime.now(), expiry!);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'categoryId': categoryId,
        'unit': unit,
        'price': price,
        'cost': cost,
        'quantity': quantity,
        'minStock': minStock,
        'description': description,
        'sku': sku,
        'note': note,
        'expiry': expiry?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'favorite': favorite,
      };

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        categoryId: '${j['categoryId'] ?? ''}',
        unit: '${j['unit'] ?? 'дана'}',
        price: toD(j['price']),
        cost: toD(j['cost']),
        quantity: toD(j['quantity']),
        minStock: toD(j['minStock']),
        description: '${j['description'] ?? ''}',
        sku: '${j['sku'] ?? j['serial'] ?? ''}',
        note: '${j['note'] ?? ''}',
        expiry: j['expiry'] == null ? null : DateTime.tryParse('${j['expiry']}'),
        createdAt: DateTime.tryParse('${j['createdAt'] ?? ''}') ?? DateTime(2000),
        favorite: j['favorite'] == true,
      );
}

enum OpType {
  purchase('Сатып алу', true, Icons.local_shipping_rounded),
  returnIn('Клиент қайтарды', true, Icons.assignment_return_rounded),
  initial('Бастапқы қалдық', true, Icons.flag_rounded),
  adjustPlus('Түгендеу (+)', true, Icons.fact_check_rounded),
  sale('Сату', false, Icons.point_of_sale_rounded),
  writeOff('Есептен шығару', false, Icons.delete_sweep_rounded),
  returnOut('Жеткізушіге қайтару', false, Icons.undo_rounded),
  adjustMinus('Түгендеу (−)', false, Icons.fact_check_rounded);

  const OpType(this.label, this.isIncome, this.icon);
  final String label;
  final bool isIncome;
  final IconData icon;

  Color get color => isIncome ? AppColors.primary : AppColors.danger;

  static OpType parse(dynamic v, dynamic legacyIncome, String note) {
    final t = OpType.values.asNameMap()['$v'];
    if (t != null) return t;
    if (note == 'Бастапқы қалдық') return OpType.initial;
    return legacyIncome == false ? OpType.sale : OpType.purchase;
  }
}

class Operation {
  String id;
  String productId;
  String productName;
  OpType type;
  double quantity;
  double unitPrice; // операция кезіндегі бір бірлік бағасы
  double unitCost; // операция кезіндегі өзіндік құны
  String note;
  DateTime date;
  String batch; // бір чектегі операциялар

  Operation({
    required this.id,
    required this.productId,
    required this.productName,
    required this.type,
    required this.quantity,
    required this.unitPrice,
    required this.unitCost,
    required this.note,
    required this.date,
    this.batch = '',
  });

  bool get isIncome => type.isIncome;
  double get amount => quantity * unitPrice;
  double get profit => type == OpType.sale ? quantity * (unitPrice - unitCost) : 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'productId': productId,
        'productName': productName,
        'type': type.name,
        'isIncome': isIncome,
        'quantity': quantity,
        'unitPrice': unitPrice,
        'unitCost': unitCost,
        'note': note,
        'date': date.toIso8601String(),
        'batch': batch,
      };

  factory Operation.fromJson(Map<String, dynamic> j, {Product? fallback}) {
    final note = '${j['note'] ?? ''}';
    final type = OpType.parse(j['type'], j['isIncome'], note);
    final fbPrice = type == OpType.sale ? fallback?.price : fallback?.cost;
    return Operation(
      id: '${j['id']}',
      productId: '${j['productId']}',
      productName: '${j['productName'] ?? ''}',
      type: type,
      quantity: toD(j['quantity']),
      unitPrice: j['unitPrice'] == null ? (fbPrice ?? 0) : toD(j['unitPrice']),
      unitCost: j['unitCost'] == null ? (fallback?.cost ?? 0) : toD(j['unitCost']),
      note: note,
      date: DateTime.tryParse('${j['date']}') ?? DateTime.now(),
      batch: '${j['batch'] ?? ''}',
    );
  }
}

typedef OpResult = ({Operation? op, String? error});

({String text, Color color, IconData icon}) stockStatus(Product p) {
  if (p.isOut) {
    return (text: 'Таусылды', color: AppColors.danger, icon: Icons.block_rounded);
  }
  if (p.isLow) {
    return (text: 'Аз қалды', color: AppColors.warn, icon: Icons.warning_amber_rounded);
  }
  return (text: 'Жеткілікті', color: AppColors.primary, icon: Icons.check_circle_rounded);
}

String expiryText(int d) {
  if (d < 0) return 'Мерзімі ${-d} күн бұрын өтті';
  if (d == 0) return 'Мерзімі бүгін бітеді';
  return 'Мерзімі бітуге $d күн қалды';
}

// =====================================================================
// ТАЛДАУ ҮШІН ҚОСЫМША КЛАСТАР
// =====================================================================
class PeriodStats {
  double revenue = 0, cogs = 0, purchases = 0, writeOff = 0, soldQty = 0;
  int sales = 0, incomes = 0, outcomes = 0;
  double get profit => revenue - cogs;
  double get margin => revenue <= 0 ? 0 : profit / revenue * 100;
}

enum AlertKind { out, expired, low, expiring, stale }

class AppAlert {
  final Product product;
  final AlertKind kind;
  final String title;
  final String subtitle;
  const AppAlert(this.product, this.kind, this.title, this.subtitle);

  Color get color => switch (kind) {
        AlertKind.out || AlertKind.expired => AppColors.danger,
        AlertKind.low => AppColors.warn,
        AlertKind.expiring => AppColors.pink,
        AlertKind.stale => AppColors.info,
      };

  IconData get icon => switch (kind) {
        AlertKind.out => Icons.block_rounded,
        AlertKind.expired => Icons.event_busy_rounded,
        AlertKind.low => Icons.warning_amber_rounded,
        AlertKind.expiring => Icons.hourglass_bottom_rounded,
        AlertKind.stale => Icons.ac_unit_rounded,
      };
}

class Tip {
  final IconData icon;
  final Color color;
  final String text;
  final Product? product;
  const Tip(this.icon, this.color, this.text, [this.product]);
}

class SeriesPoint {
  final String label;
  final double a; // сатылым
  final double b; // сатып алу
  const SeriesPoint(this.label, this.a, this.b);
}

// =====================================================================
// ДЕРЕКТЕР ҚОЙМАСЫ (store)
// =====================================================================
class InventoryStore extends ChangeNotifier {
  static const _key = 'smart_inventory_v3';
  static const _legacyKey = 'smart_inventory_clean_v2';

  List<Category> categories = [];
  List<Product> products = [];
  List<Operation> operations = [];

  String shopName = 'Менің дүкенім';
  double defaultMinStock = 5;
  bool welcomed = false;
  final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.system);

  // ---------------- Жасанды интеллект ----------------
  // ЖИ деректері бөлек сақталады — резервтік көшірмеге (кілтпен бірге) кірмейді.
  static const _aiPrefsKey = 'smart_inventory_ai_v1';
  final List<AiMsg> aiChat = [];
  String aiKey = ''; // бос болса — кірістірілген кілт
  bool aiSmart = false; // false — жылдам модель, true — ақылдырақ модель
  String aiBrief = '';
  String aiBriefDay = '';
  bool aiBriefOffline = false;

  /// Кез келген беттен төменгі мәзірдің басқа бөліміне өту сұранысы
  final ValueNotifier<int?> tabRequest = ValueNotifier(null);

  /// ЖИ бетіне жіберілетін сұрақ
  final ValueNotifier<String?> aiRequest = ValueNotifier(null);

  SharedPreferences? _prefs;
  final Map<String, double> _avgCache = {};

  // ---------------- Бұлтпен синхрондау (13-сабақ) ----------------
  /// Өзгерген тауарлар жиналып, CloudSync арқылы Firestore-ға жіберіледі
  VoidCallback? onSync;
  final Set<String> _dirty = {};
  final Set<String> _removed = {};

  void _touch(String id) {
    _dirty.add(id);
    _removed.remove(id);
  }

  void _forget(String id) {
    _removed.add(id);
    _dirty.remove(id);
  }

  void markAllDirty() {
    for (final p in products) {
      _touch(p.id);
    }
  }

  Set<String> takeDirty() {
    final d = {..._dirty};
    _dirty.clear();
    return d;
  }

  Set<String> takeRemoved() {
    final r = {..._removed};
    _removed.clear();
    return r;
  }

  void requeue(Set<String> dirty, Set<String> removed) {
    _dirty.addAll(dirty);
    _removed.addAll(removed);
  }

  /// Бұлттағы тауарларды құрылғыға қосу. onlyMissing болса, тек құрылғыда жоқтары қосылады.
  /// Құрылғыда жоқ санаттар categoryNames бойынша құрылады.
  int mergeFromCloud(List<Product> cloud,
      {Map<String, String> categoryNames = const {}, bool onlyMissing = false}) {
    var n = 0;
    for (final c in cloud) {
      if (c.categoryId.isNotEmpty && categoryById(c.categoryId) == null) {
        final name = categoryNames[c.categoryId] ?? '';
        categories.add(Category(
            id: c.categoryId,
            name: name.isEmpty ? 'Бұлттан' : name,
            color: categories.length % kCatColors.length));
      }
      final i = products.indexWhere((p) => p.id == c.id);
      if (i < 0) {
        products.add(c);
        n++;
      } else if (!onlyMissing) {
        products[i] = c;
        n++;
      }
    }
    if (n > 0) _changed();
    return n;
  }

  // ---------------- Сақтау / жүктеу ----------------
  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final raw = _prefs!.getString(_key) ?? _prefs!.getString(_legacyKey);
      if (raw != null) {
        _fromMap(Map<String, dynamic>.from(jsonDecode(raw) as Map));
      }
    } catch (e) {
      debugPrint('Smart Inventory: жүктеу қатесі: $e');
    }
    try {
      final ai = _prefs?.getString(_aiPrefsKey);
      if (ai != null) {
        final m = Map<String, dynamic>.from(jsonDecode(ai) as Map);
        aiKey = '${m['key'] ?? ''}';
        aiSmart = m['smart'] == true;
        aiBrief = '${m['brief'] ?? ''}';
        aiBriefDay = '${m['briefDay'] ?? ''}';
        aiBriefOffline = m['briefOffline'] == true;
        aiChat
          ..clear()
          ..addAll([
            for (final e in (m['chat'] as List? ?? const []))
              if (e is Map) AiMsg.fromJson(Map<String, dynamic>.from(e)),
          ]);
      }
    } catch (e) {
      debugPrint('Smart Inventory: ЖИ деректерін жүктеу қатесі: $e');
    }
  }

  Future<void> saveAi() async {
    try {
      final p = _prefs ??= await SharedPreferences.getInstance();
      final chat = aiChat.length > 60 ? aiChat.sublist(aiChat.length - 60) : aiChat;
      await p.setString(
        _aiPrefsKey,
        jsonEncode({
          'key': aiKey,
          'smart': aiSmart,
          'brief': aiBrief,
          'briefDay': aiBriefDay,
          'briefOffline': aiBriefOffline,
          'chat': chat.map((m) => m.toJson()).toList(),
        }),
      );
    } catch (e) {
      debugPrint('Smart Inventory: ЖИ сақтау қатесі: $e');
    }
  }

  void setAiKey(String v) {
    aiKey = v.trim();
    notifyListeners();
    saveAi();
  }

  void setAiSmart(bool v) {
    aiSmart = v;
    notifyListeners();
    saveAi();
  }

  void setBrief(String text, {required bool offline}) {
    aiBrief = text;
    aiBriefOffline = offline;
    aiBriefDay = fmtDay(DateTime.now());
    notifyListeners();
    saveAi();
  }

  bool get hasTodayBrief => aiBrief.isNotEmpty && aiBriefDay == fmtDay(DateTime.now());

  void _resetAi() {
    aiChat.clear();
    aiBrief = '';
    aiBriefDay = '';
    saveAi();
  }

  void _fromMap(Map<String, dynamic> data) {
    final cats = (data['categories'] as List? ?? [])
        .map((e) => Category.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    for (var i = 0; i < cats.length; i++) {
      if (cats[i].color < 0) cats[i].color = i % kCatColors.length;
    }
    final prods = (data['products'] as List? ?? [])
        .map((e) => Product.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final byId = {for (final p in prods) p.id: p};
    final ops = (data['operations'] as List? ?? []).map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return Operation.fromJson(m, fallback: byId['${m['productId']}']);
    }).toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    for (final p in prods) {
      if (p.createdAt.year <= 2000) {
        DateTime? first;
        for (final o in ops) {
          if (o.productId == p.id) {
            first = o.date;
            break;
          }
        }
        p.createdAt = first ?? DateTime.now();
      }
    }

    final s = data['settings'];
    if (s is Map) {
      shopName = '${s['shopName'] ?? shopName}';
      defaultMinStock = toD(s['defaultMinStock'], 5);
      welcomed = s['welcomed'] == true;
      final ti = (s['theme'] as num?)?.toInt() ?? 0;
      themeMode.value = ThemeMode.values[ti.clamp(0, 2)];
      glassLevel.value = toD(s['glass'], 0.5).clamp(0.0, 1.0);
    } else {
      welcomed = prods.isNotEmpty || cats.isNotEmpty;
    }
    categories = cats;
    products = prods;
    operations = ops;
    _avgCache.clear();
  }

  Map<String, dynamic> toMap() => {
        'version': 3,
        'categories': categories.map((e) => e.toJson()).toList(),
        'products': products.map((e) => e.toJson()).toList(),
        'operations': operations.map((e) => e.toJson()).toList(),
        'settings': {
          'shopName': shopName,
          'defaultMinStock': defaultMinStock,
          'welcomed': welcomed,
          'theme': themeMode.value.index,
          'glass': glassLevel.value,
        },
      };

  Future<void> _save() async {
    try {
      final p = _prefs ??= await SharedPreferences.getInstance();
      await p.setString(_key, jsonEncode(toMap()));
    } catch (e) {
      debugPrint('Smart Inventory: сақтау қатесі: $e');
    }
  }

  void _changed() {
    _avgCache.clear();
    notifyListeners();
    _save();
    onSync?.call();
  }

  // ---------------- Баптаулар ----------------
  void setShopName(String v) {
    shopName = v;
    _changed();
  }

  void setDefaultMin(double v) {
    defaultMinStock = v;
    _changed();
  }

  void setTheme(ThemeMode m) {
    themeMode.value = m;
    _save();
  }

  /// iOS 27 стиліндегі шыны қарқындылығы (0 — мөлдір, 1 — күңгірт)
  void setGlass(double v, {bool save = true}) {
    glassLevel.value = v.clamp(0.0, 1.0);
    if (save) _save();
  }

  void finishWelcome() {
    welcomed = true;
    _changed();
  }

  // ---------------- Экспорт / импорт ----------------
  String exportJson() => const JsonEncoder.withIndent(' ').convert(toMap());

  String? importJson(String raw) {
    try {
      final d = jsonDecode(raw.trim());
      if (d is! Map || d['products'] is! List) {
        return 'Мәтін Smart Inventory көшірмесіне ұқсамайды';
      }
      final theme = themeMode.value;
      for (final p in products) {
        _forget(p.id);
      }
      _fromMap(Map<String, dynamic>.from(d));
      markAllDirty();
      themeMode.value = theme;
      welcomed = true;
      _changed();
      return null;
    } catch (e) {
      return 'Көшірмені оқу мүмкін болмады: $e';
    }
  }

  String _csv(List<Object?> cells) => cells.map((c) {
        final s = '${c ?? ''}';
        return s.contains(';') || s.contains('"') || s.contains('\n')
            ? '"${s.replaceAll('"', '""')}"'
            : s;
      }).join(';');

  String productsCsv() {
    final b = StringBuffer()
      ..writeln(_csv([
        'Атауы', 'Санат', 'Коды', 'Қалдық', 'Бірлік', 'Шек', 'Сату бағасы',
        'Өзіндік құны', 'Қор құны', 'Жарамдылық мерзімі'
      ]));
    for (final p in products) {
      b.writeln(_csv([
        p.name, categoryName(p.categoryId), p.sku, fmtQty(p.quantity), p.unit,
        fmtQty(p.minStock), p.price.round(), p.cost.round(), p.value.round(),
        p.expiry == null ? '' : fmtDay(p.expiry!),
      ]));
    }
    return b.toString();
  }

  String operationsCsv([List<Operation>? list]) {
    final b = StringBuffer()
      ..writeln(_csv(
          ['Күні', 'Түрі', 'Тауар', 'Саны', 'Бағасы', 'Сомасы', 'Пайда', 'Ескертпе']));
    for (final o in list ?? operations) {
      b.writeln(_csv([
        fmtDate(o.date), o.type.label, o.productName,
        '${o.isIncome ? '' : '-'}${fmtQty(o.quantity)}', o.unitPrice.round(),
        o.amount.round(), o.profit.round(), o.note,
      ]));
    }
    return b.toString();
  }

  // ---------------- Санаттар ----------------
  Category? categoryById(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  String categoryName(String id) => categoryById(id)?.name ?? 'Санатсыз';
  Color categoryColor(String id) => categoryById(id)?.col ?? const Color(0xFF64748B);
  IconData categoryIcon(String id) => categoryById(id)?.ico ?? Icons.category_rounded;

  bool categoryExists(String name, {String? exceptId}) => categories.any(
      (c) => c.id != exceptId && c.name.toLowerCase() == name.trim().toLowerCase());

  Category addCategory(String name, {int? color, int icon = 0}) {
    final c = Category(
        id: newId(),
        name: name.trim(),
        color: color ?? categories.length % kCatColors.length,
        icon: icon);
    categories.add(c);
    _changed();
    return c;
  }

  void updateCategory(Category c) {
    for (final p in products) {
      if (p.categoryId == c.id) _touch(p.id);
    }
    _changed();
  }

  String? deleteCategory(String id) {
    final n = productCount(id);
    if (n > 0) {
      return 'Бұл санатта $n тауар бар. Алдымен оларды басқа санатқа ауыстырыңыз немесе жойыңыз.';
    }
    categories.removeWhere((c) => c.id == id);
    _changed();
    return null;
  }

  int productCount(String categoryId) =>
      products.where((p) => p.categoryId == categoryId).length;

  double categoryValue(String categoryId) => products
      .where((p) => p.categoryId == categoryId)
      .fold(0.0, (a, p) => a + p.value);

  // ---------------- Тауарлар ----------------
  Product? productById(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  void addProduct(Product p) {
    products.add(p);
    _touch(p.id);
    if (p.quantity > 0) {
      operations.add(Operation(
        id: newId(),
        productId: p.id,
        productName: p.name,
        type: OpType.initial,
        quantity: p.quantity,
        unitPrice: p.cost,
        unitCost: p.cost,
        note: 'Тауар қосылғанда',
        date: DateTime.now(),
      ));
    }
    _changed();
  }

  void updateProduct(Product p) {
    for (final o in operations) {
      if (o.productId == p.id) o.productName = p.name;
    }
    _touch(p.id);
    _changed();
  }

  void deleteProduct(String id) {
    products.removeWhere((p) => p.id == id);
    _forget(id);
    _changed();
  }

  void toggleFavorite(Product p) {
    p.favorite = !p.favorite;
    _touch(p.id);
    _changed();
  }

  Product duplicateProduct(Product p) {
    final c = Product(
      id: newId(),
      name: '${p.name} (көшірме)',
      categoryId: p.categoryId,
      unit: p.unit,
      price: p.price,
      cost: p.cost,
      quantity: 0,
      minStock: p.minStock,
      description: p.description,
    );
    products.add(c);
    _touch(c.id);
    _changed();
    return c;
  }

  // ---------------- Операциялар ----------------
  OpResult addOperation(Product p, OpType type, double qty,
      {double? unitPrice,
      String note = '',
      String batch = '',
      DateTime? date,
      bool save = true}) {
    final q = r3(qty);
    if (q <= 0) return (op: null, error: 'Санын дұрыс енгізіңіз (0-ден үлкен)');
    if (!type.isIncome && q > p.quantity + 1e-9) {
      return (op: null, error: 'Қоймада тек ${fmtQty(p.quantity)} ${p.unit} бар');
    }
    if (type == OpType.purchase && unitPrice != null && unitPrice > 0) {
      p.cost = unitPrice; // соңғы сатып алу бағасы — өзіндік құн
    }
    final price = unitPrice ??
        (type == OpType.sale || type == OpType.returnIn ? p.price : p.cost);
    p.quantity = r3(p.quantity + (type.isIncome ? q : -q));
    _touch(p.id);
    final op = Operation(
      id: newId(),
      productId: p.id,
      productName: p.name,
      type: type,
      quantity: q,
      unitPrice: price,
      unitCost: p.cost,
      note: note,
      date: date ?? DateTime.now(),
      batch: batch,
    );
    operations.add(op);
    if (save) _changed();
    return (op: op, error: null);
  }

  /// Операцияны жою: қалдық кері қайтарылады
  String? deleteOperations(List<Operation> ops) {
    final delta = <String, double>{};
    for (final o in ops) {
      delta[o.productId] = (delta[o.productId] ?? 0.0) + (o.isIncome ? -o.quantity : o.quantity);
    }
    for (final e in delta.entries) {
      final p = productById(e.key);
      if (p != null && p.quantity + e.value < -1e-9) {
        return 'Жою мүмкін емес: «${p.name}» қалдығы теріс болып кетеді (қазір ${fmtQty(p.quantity)} ${p.unit}).';
      }
    }
    for (final e in delta.entries) {
      final p = productById(e.key);
      if (p != null) {
        p.quantity = r3(p.quantity + e.value);
        _touch(p.id);
      }
    }
    final ids = ops.map((o) => o.id).toSet();
    operations.removeWhere((o) => ids.contains(o.id));
    _changed();
    return null;
  }

  String? deleteOperation(Operation op) => deleteOperations([op]);

  /// Түгендеу: нақты санды енгізіп, айырмашылықты түзету
  OpResult adjustTo(Product p, double actual, {String note = '', bool save = true}) {
    final diff = r3(actual - p.quantity);
    if (diff == 0) return (op: null, error: 'Қалдық өзгерген жоқ');
    return addOperation(p, diff > 0 ? OpType.adjustPlus : OpType.adjustMinus, diff.abs(),
        note: note.isEmpty ? 'Түгендеу' : note, save: save);
  }

  int applyStocktake(Map<String, double> actual) {
    var n = 0;
    actual.forEach((id, v) {
      final p = productById(id);
      if (p != null && adjustTo(p, v, save: false).op != null) n++;
    });
    if (n > 0) _changed();
    return n;
  }

  /// Касса: бірнеше тауарды бір чекпен сату
  ({List<Operation> ops, String? error}) checkout(Map<String, double> cart,
      {String note = ''}) {
    for (final e in cart.entries) {
      final p = productById(e.key);
      if (p == null) return (ops: <Operation>[], error: 'Тауар табылмады');
      if (e.value > p.quantity + 1e-9) {
        return (
          ops: <Operation>[],
          error: '«${p.name}» жеткіліксіз: тек ${fmtQty(p.quantity)} ${p.unit} бар'
        );
      }
    }
    final batch = newId();
    final out = <Operation>[];
    for (final e in cart.entries) {
      final r = addOperation(productById(e.key)!, OpType.sale, e.value,
          note: note.isEmpty ? 'Касса' : note, batch: batch, save: false);
      if (r.op != null) out.add(r.op!);
    }
    _changed();
    return (ops: out, error: null);
  }

  /// Тапсырыс келді: бірнеше тауарға бірден кіріс
  int receiveOrder(Map<String, double> order) {
    var n = 0;
    order.forEach((id, q) {
      final p = productById(id);
      if (p != null && q > 0) {
        addOperation(p, OpType.purchase, q, note: 'Тапсырыс бойынша', save: false);
        n++;
      }
    });
    if (n > 0) _changed();
    return n;
  }

  // ---------------- Талдау ----------------
  List<Product> get lowStock => products.where((p) => p.isLow).toList()
    ..sort((a, b) => a.quantity.compareTo(b.quantity));
  List<Product> get outOfStock => products.where((p) => p.isOut).toList();
  double get totalValue => products.fold(0.0, (a, p) => a + p.value);
  double get totalCost => products.fold(0.0, (a, p) => a + p.costValue);

  List<Product> expiring({int days = 7}) => products
      .where((p) => p.quantity > 0 && p.expiryDays != null && p.expiryDays! <= days)
      .toList()
    ..sort((a, b) => a.expiryDays!.compareTo(b.expiryDays!));

  PeriodStats stats({DateTime? from, DateTime? to}) {
    final s = PeriodStats();
    for (final o in operations) {
      if (from != null && o.date.isBefore(from)) continue;
      if (to != null && !o.date.isBefore(to)) continue;
      if (o.isIncome) {
        s.incomes++;
      } else {
        s.outcomes++;
      }
      switch (o.type) {
        case OpType.sale:
          s.revenue += o.amount;
          s.cogs += o.quantity * o.unitCost;
          s.soldQty += o.quantity;
          s.sales++;
        case OpType.purchase:
          s.purchases += o.amount;
        case OpType.writeOff:
          s.writeOff += o.quantity * o.unitCost;
        default:
          break;
      }
    }
    return s;
  }

  double outflowQty(Product p, DateTime from) {
    var sum = 0.0;
    for (final o in operations) {
      if (o.productId == p.id &&
          !o.date.isBefore(from) &&
          (o.type == OpType.sale || o.type == OpType.writeOff)) {
        sum += o.quantity;
      }
    }
    return sum;
  }

  /// Соңғы 30 күндегі орташа күндік шығыс
  double avgDailyOut(Product p) => _avgCache.putIfAbsent(p.id, () {
        final age = daysBetween(p.createdAt, DateTime.now()) + 1;
        final window = math.max(1, math.min(30, age));
        return outflowQty(p, daysAgo(window - 1)) / window;
      });

  /// Қалдық неше күнге жетеді (болжам)
  double? daysLeft(Product p) {
    final a = avgDailyOut(p);
    if (a <= 0) return null;
    return p.quantity / a;
  }

  /// Ұсынылатын тапсырыс саны (~2 аптаға жететіндей)
  double suggestedOrder(Product p) {
    final a = avgDailyOut(p);
    final target = math.max(p.minStock * 2, a * 14);
    final need = (target - p.quantity).ceilToDouble();
    if (p.isLow) return math.max(need, math.max(1, p.minStock - p.quantity + 1).ceilToDouble());
    return need > 0 ? need : 0;
  }

  List<Product> reorderList() {
    final list = products.where((p) {
      if (p.isLow) return true;
      final d = daysLeft(p);
      return d != null && d <= 7 && suggestedOrder(p) > 0;
    }).toList();
    list.sort((a, b) => (daysLeft(a) ?? (a.isOut ? -1 : 0))
        .compareTo(daysLeft(b) ?? (b.isOut ? -1 : 0)));
    return list;
  }

  DateTime? lastOutDate(Product p) {
    for (var i = operations.length - 1; i >= 0; i--) {
      final o = operations[i];
      if (o.productId == p.id && (o.type == OpType.sale || o.type == OpType.writeOff)) {
        return o.date;
      }
    }
    return null;
  }

  /// Ұзақ уақыт сатылмаған тауарлар
  List<Product> staleProducts({int days = 30}) {
    final border = daysAgo(days);
    return products.where((p) {
      if (p.quantity <= 0 || daysBetween(p.createdAt, DateTime.now()) < days) return false;
      final last = lastOutDate(p);
      return last == null || last.isBefore(border);
    }).toList();
  }

  List<MapEntry<Product, double>> topSellers(
      {DateTime? from, int n = 5, bool byRevenue = true}) {
    final m = <String, double>{};
    for (final o in operations) {
      if (o.type != OpType.sale) continue;
      if (from != null && o.date.isBefore(from)) continue;
      m[o.productId] = (m[o.productId] ?? 0.0) + (byRevenue ? o.amount : o.quantity);
    }
    final list = <MapEntry<Product, double>>[];
    m.forEach((id, v) {
      final p = productById(id);
      if (p != null) list.add(MapEntry(p, v));
    });
    list.sort((a, b) => b.value.compareTo(a.value));
    return list.take(n).toList();
  }

  /// Кезең бойынша диаграмма деректері
  List<SeriesPoint> series({required int days}) {
    final bucket = days <= 31 ? 1 : (days <= 120 ? 7 : 30);
    final n = (days / bucket).ceil();
    final start = daysAgo(n * bucket - 1);
    final a = List<double>.filled(n, 0);
    final b = List<double>.filled(n, 0);
    for (final o in operations) {
      if (o.date.isBefore(start)) continue;
      final idx = daysBetween(start, o.date) ~/ bucket;
      if (idx < 0 || idx >= n) continue;
      if (o.type == OpType.sale) {
        a[idx] += o.amount;
      } else if (o.type == OpType.purchase) {
        b[idx] += o.amount;
      }
    }
    return [
      for (var i = 0; i < n; i++)
        SeriesPoint(_bucketLabel(start, i, bucket, n), a[i], b[i]),
    ];
  }

  String _bucketLabel(DateTime start, int i, int bucket, int n) {
    final d = DateTime(start.year, start.month, start.day + i * bucket);
    if (bucket == 1) return n <= 7 ? kWeekdays[d.weekday - 1] : '${d.day}';
    if (bucket == 7) return '${two(d.day)}.${two(d.month)}';
    return kMonthsShort[d.month - 1];
  }

  /// Тауар қалдығының соңғы N күндегі өзгерісі
  List<double> stockHistory(Product p, {int days = 30}) {
    final pts = List<double>.filled(days, 0);
    var q = p.quantity;
    final ops = operations.where((o) => o.productId == p.id).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    var i = 0;
    for (var d = 0; d < days; d++) {
      final dayStart = daysAgo(d);
      pts[days - 1 - d] = math.max(0.0, q);
      while (i < ops.length && !ops[i].date.isBefore(dayStart)) {
        final o = ops[i];
        q += o.isIncome ? -o.quantity : o.quantity;
        i++;
      }
    }
    return pts;
  }

  /// ABC талдау: A ≈ түсімнің 80%-ы, B ≈ 15%, C — қалғаны
  Map<String, List<Product>> abc({DateTime? from}) {
    final rev = <String, double>{};
    for (final o in operations) {
      if (o.type != OpType.sale) continue;
      if (from != null && o.date.isBefore(from)) continue;
      rev[o.productId] = (rev[o.productId] ?? 0.0) + o.amount;
    }
    final total = rev.values.fold(0.0, (a, b) => a + b);
    final sorted = products.toList()
      ..sort((a, b) => (rev[b.id] ?? 0).compareTo(rev[a.id] ?? 0));
    final res = {'A': <Product>[], 'B': <Product>[], 'C': <Product>[]};
    var cum = 0.0;
    for (final p in sorted) {
      final r = rev[p.id] ?? 0;
      if (total <= 0 || r <= 0) {
        res['C']!.add(p);
        continue;
      }
      final before = cum / total;
      cum += r;
      if (before < 0.8) {
        res['A']!.add(p);
      } else if (before < 0.95) {
        res['B']!.add(p);
      } else {
        res['C']!.add(p);
      }
    }
    return res;
  }

  /// Хабарламалар орталығы
  List<AppAlert> get alerts {
    final list = <AppAlert>[];
    for (final p in products) {
      final ed = p.expiryDays;
      if (ed != null && p.quantity > 0) {
        if (ed < 0) {
          list.add(AppAlert(p, AlertKind.expired, expiryText(ed),
              '${fmtQty(p.quantity)} ${p.unit} қалды — есептен шығарыңыз'));
        } else if (ed <= 7) {
          list.add(AppAlert(p, AlertKind.expiring, expiryText(ed),
              '${fmtQty(p.quantity)} ${p.unit} қалды — тезірек сатыңыз'));
        }
      }
      if (p.isOut) {
        list.add(AppAlert(p, AlertKind.out, 'Таусылды', 'Тауарға тапсырыс беріңіз'));
      } else if (p.isLow) {
        final d = daysLeft(p);
        list.add(AppAlert(p, AlertKind.low, 'Аз қалды: ${fmtQty(p.quantity)} ${p.unit}',
            'Шек: ${fmtQty(p.minStock)}${d != null ? ' • ≈${d.floor()} күнге жетеді' : ''}'));
      }
    }
    for (final p in staleProducts()) {
      list.add(AppAlert(p, AlertKind.stale, '30 күннен бері сатылмады',
          '${fmtQty(p.quantity)} ${p.unit} • ${tg(p.value)} қатып тұр'));
    }
    list.sort((a, b) => a.kind.index.compareTo(b.kind.index));
    return list;
  }

  /// Ақылды кеңестер (интернетсіз, деректерге қарап)
  List<Tip> get tips {
    final t = <Tip>[];
    final risky = <MapEntry<Product, double>>[];
    for (final p in products) {
      if (p.quantity <= 0) continue;
      final d = daysLeft(p);
      if (d != null && d <= 7) risky.add(MapEntry(p, d));
    }
    risky.sort((a, b) => a.value.compareTo(b.value));
    for (final e in risky.take(2)) {
      final sug = suggestedOrder(e.key);
      t.add(Tip(
          Icons.hourglass_bottom_rounded,
          AppColors.warn,
          '«${e.key.name}» шамамен ${math.max(1, e.value.floor())} күнге ғана жетеді.'
          '${sug > 0 ? ' ${fmtQty(sug)} ${e.key.unit} тапсырыс беріңіз.' : ''}',
          e.key));
    }
    final out = outOfStock;
    if (out.isNotEmpty) {
      t.add(Tip(
          Icons.block_rounded,
          AppColors.danger,
          '${out.length} тауар таусылды: ${out.take(3).map((p) => p.name).join(', ')}'
          '${out.length > 3 ? '...' : ''}. Сатылымды жоғалтпаңыз!',
          out.length == 1 ? out.first : null));
    }
    final ex = expiring();
    if (ex.isNotEmpty) {
      final p = ex.first;
      t.add(Tip(Icons.event_busy_rounded, AppColors.pink,
          '«${p.name}»: ${expiryText(p.expiryDays!).toLowerCase()}. Жеңілдікпен сатуға болады.', p));
    }
    final cur = stats(from: daysAgo(6)).revenue;
    final prev = stats(from: daysAgo(13), to: daysAgo(6)).revenue;
    if (prev > 0 && cur > 0) {
      final ch = (cur - prev) / prev * 100;
      t.add(Tip(
          ch >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
          ch >= 0 ? AppColors.primary : AppColors.danger,
          'Осы аптадағы сатылым өткен аптамен салыстырғанда '
          '${ch >= 0 ? '+' : ''}${ch.round()}% (${tg(cur)}).'));
    }
    final top = topSellers(from: daysAgo(6), n: 1, byRevenue: false);
    if (top.isNotEmpty) {
      final e = top.first;
      t.add(Tip(Icons.local_fire_department_rounded, AppColors.pink,
          'Аптаның хиті: «${e.key.name}» — ${fmtQty(e.value)} ${e.key.unit} сатылды.', e.key));
    }
    final lowMargin = products.where((p) => p.cost > 0 && p.price > 0 && p.margin < 10).toList()
      ..sort((a, b) => a.margin.compareTo(b.margin));
    if (lowMargin.isNotEmpty) {
      final p = lowMargin.first;
      t.add(Tip(
          Icons.percent_rounded,
          AppColors.violet,
          p.margin < 0
              ? '«${p.name}» өзіндік құнынан арзан сатылып жатыр! Бағасын тексеріңіз.'
              : '«${p.name}» маржасы тек ${p.margin.round()}%. Бағаны қайта қарап шығыңыз.',
          p));
    }
    final st = staleProducts();
    if (st.isNotEmpty) {
      t.add(Tip(Icons.ac_unit_rounded, AppColors.info,
          '«${st.first.name}» 30 күннен бері сатылмады — акция жасап көріңіз.', st.first));
    }
    return t;
  }

  // ---------------- Үлгі деректер ----------------
  void clearAll() {
    for (final p in products) {
      _forget(p.id);
    }
    categories = [];
    products = [];
    operations = [];
    _resetAi();
    _changed();
  }

  void loadDemo() {
    for (final p in products) {
      _forget(p.id);
    }
    final rnd = math.Random(7);
    categories = [];
    products = [];
    operations = [];
    _resetAi();
    Category cat(String n, int c, int i) {
      final x = Category(id: newId(), name: n, color: c, icon: i);
      categories.add(x);
      return x;
    }

    final drinks = cat('Сусындар', 1, 1);
    final bread = cat('Нан өнімдері', 2, 2);
    final dairy = cat('Сүт өнімдері', 5, 3);
    final sweets = cat('Тәттілер мен азық', 3, 4);
    final home = cat('Тұрмыстық химия', 4, 5);

    // атауы, санат, бірлік, баға, өзіндік құн, шек, бастапқы сан, күндік max сату, мерзім
    final specs = <(String, Category, String, double, double, double, double, int, int?)>[
      ('Кока-Кола 0.5 л', drinks, 'дана', 450, 320, 12, 60, 4, null),
      ('Минерал су 1 л', drinks, 'дана', 250, 160, 20, 80, 6, null),
      ('Апельсин шырыны 1 л', drinks, 'дана', 780, 540, 8, 30, 2, null),
      ('Ақ нан', bread, 'дана', 180, 120, 15, 50, 6, 1),
      ('Бородин наны', bread, 'дана', 260, 180, 8, 25, 3, 2),
      ('Сүт 2.5% 1 л', dairy, 'дана', 520, 400, 10, 40, 4, 3),
      ('Айран 0.5 л', dairy, 'дана', 350, 250, 6, 24, 3, 5),
      ('Сүзбе 400 г', dairy, 'дана', 1150, 900, 4, 12, 1, 6),
      ('Шоколад «Қазақстан»', sweets, 'дана', 650, 430, 10, 40, 3, 120),
      ('Печенье', sweets, 'пачка', 690, 470, 6, 30, 2, 60),
      ('Қант', sweets, 'кг', 560, 525, 10, 50, 3, null),
      ('Ыдыс жуғыш құрал', home, 'дана', 1450, 1000, 5, 14, 0, null),
      ('Кір жуғыш ұнтақ 3 кг', home, 'қорап', 3900, 3100, 3, 10, 1, null),
    ];

    final now = DateTime.now();
    final start = daysAgo(34);
    for (final s in specs) {
      final p = Product(
        id: newId(),
        name: s.$1,
        categoryId: s.$2.id,
        unit: s.$3,
        price: s.$4,
        cost: s.$5,
        quantity: 0,
        minStock: s.$6,
        sku: '4870${rnd.nextInt(900000000) + 100000000}',
        createdAt: start,
        expiry: s.$9 == null ? null : daysAgo(-s.$9!),
      );
      products.add(p);
      addOperation(p, OpType.purchase, s.$7,
          unitPrice: s.$5, note: 'Бастапқы тауар', date: start.add(const Duration(hours: 9)), save: false);
      for (var d = 33; d >= 0; d--) {
        final day = daysAgo(d);
        if (s.$8 > 0) {
          final count = rnd.nextInt(3);
          for (var k = 0; k < count; k++) {
            final q = s.$3 == 'кг'
                ? (rnd.nextInt(s.$8 * 2) + 1) / 2
                : (rnd.nextInt(s.$8) + 1).toDouble();
            final dt = day.add(Duration(hours: 10 + rnd.nextInt(10), minutes: rnd.nextInt(60)));
            if (dt.isAfter(now) || q > p.quantity) continue;
            addOperation(p, OpType.sale, q, note: 'Касса', date: dt, save: false);
          }
        }
        if (s.$2 == bread && rnd.nextInt(6) == 0 && p.quantity >= 2) {
          addOperation(p, OpType.writeOff, 2,
              note: 'Ескірген нан', date: day.add(const Duration(hours: 21)), save: false);
        }
        if (p.quantity < p.minStock * 1.5 && d > 3 && d % 3 == 0) {
          addOperation(p, OpType.purchase, (s.$7 * 0.7).roundToDouble(),
              unitPrice: s.$5, note: 'Жеткізушіден', date: day.add(const Duration(hours: 9)), save: false);
        }
      }
    }
    // Бірнеше тауарды әдейі «аз қалған» күйге келтіреміз
    for (final name in ['Кока-Кола 0.5 л', 'Сүт 2.5% 1 л', 'Айран 0.5 л']) {
      final p = products.firstWhere((x) => x.name == name);
      final target = name.startsWith('Айран') ? 0.0 : math.max(0.0, p.minStock - 3);
      final q = r3(p.quantity - target);
      if (q > 0) {
        addOperation(p, OpType.sale, q,
            note: 'Касса', date: now.subtract(const Duration(minutes: 20)), save: false);
      }
    }
    operations.sort((a, b) => a.date.compareTo(b.date));
    shopName = shopName == 'Менің дүкенім' ? '«Береке» дүкені' : shopName;
    welcomed = true;
    _changed();
  }
}

// =====================================================================
// БҰЛТ: FIREBASE AUTHENTICATION ЖӘНЕ CLOUD FIRESTORE
// 12-сабақ: тіркелу, жүйеге кіру, жеке кабинет, жүйеден шығу
// 13-сабақ: «Тауар» объектісі үшін толық CRUD (Create, Read, Update, Delete)
// =====================================================================

/// Firebase іске қосылды ма (firebase_options.dart бойынша, қазір тек Android)
bool firebaseReady = false;

/// Firebase Console-да құрылған Firestore базасының ID-і («(default)» емес, «default»)
const String kFirestoreDb = 'default';

// ---------------- 12-сабақ: енгізілген мәліметтерді тексеру ----------------
String? validateEmail(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'Электрондық поштаны енгізіңіз';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) {
    return 'Пошта мекенжайы қате жазылған';
  }
  return null;
}

String? validatePassword(String? v) {
  final t = v ?? '';
  if (t.isEmpty) return 'Құпиясөзді енгізіңіз';
  if (t.length < 6) return 'Құпиясөз кемінде 6 таңбадан тұруы керек';
  return null;
}

String? validateRepeat(String? v, String password) {
  if ((v ?? '').isEmpty) return 'Құпиясөзді қайталаңыз';
  if (v != password) return 'Құпиясөздер бірдей емес';
  return null;
}

/// FirebaseAuthException кодын пайдаланушыға түсінікті мәтінге айналдыру
String authErrorText(String code) => switch (code) {
      'invalid-email' => 'Электрондық пошта қате жазылған',
      'user-disabled' => 'Бұл аккаунт бұғатталған',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' ||
      'INVALID_LOGIN_CREDENTIALS' =>
        'Пошта немесе құпиясөз қате',
      'email-already-in-use' => 'Бұл поштамен аккаунт бұрын тіркелген',
      'weak-password' => 'Құпиясөз тым әлсіз (кемінде 6 таңба)',
      'operation-not-allowed' =>
        'Firebase Console-да Email/Password кіру әдісі қосылмаған',
      'too-many-requests' => 'Тым көп әрекет жасалды, біраз уақыттан кейін қайталаңыз',
      'network-request-failed' => 'Интернет байланысы жоқ',
      'missing-email' => 'Электрондық поштаны енгізіңіз',
      _ => 'Белгісіз қате ($code)',
    };

// ---------------- 13-сабақ: тауарларды Firestore-мен синхрондау ----------------
/// Құрылым: users/{uid}/products/{productId}. Құжат ID-і тауардың ID-іне тең,
/// сондықтан бір тауарды табу, өзгерту және жою құжат ID-і арқылы жасалады.
/// Құрылғыдағы деректер негізгі болып қалады (интернетсіз де жұмыс істейді),
/// ал өзгерген тауарлар 0,7 секундтан кейін бір batch-пен бұлтқа жіберіледі.
class CloudSync extends ChangeNotifier {
  CloudSync(this.db);

  final fs.FirebaseFirestore db;

  /// Қосымшадағы жалғыз дана (Firebase іске қосылса ғана құрылады)
  static CloudSync? instance;

  InventoryStore? _store;
  String? uid;
  Timer? _timer;
  bool busy = false;
  DateTime? lastSync;
  String? error;

  bool get ready => uid != null;

  fs.CollectionReference<Map<String, dynamic>> products(String uid) =>
      db.collection('users').doc(uid).collection('products');

  Map<String, dynamic> toCloud(Product p) => {
        ...p.toJson(),
        'categoryName': _store?.categoryName(p.categoryId) ?? '',
        'updatedAt': fs.FieldValue.serverTimestamp(),
      };

  static Product fromCloud(fs.DocumentSnapshot<Map<String, dynamic>> d) =>
      Product.fromJson({...?d.data(), 'id': d.id});

  static String categoryOf(fs.DocumentSnapshot<Map<String, dynamic>> d) =>
      '${d.data()?['categoryName'] ?? ''}';

  /// Пайдаланушы кіргенде немесе шыққанда шақырылады
  Future<void> attach(InventoryStore s, String? newUid) async {
    _store = s;
    s.onSync = schedule;
    if (uid == newUid) return;
    uid = newUid;
    error = null;
    lastSync = null;
    notifyListeners();
    if (newUid != null) await mergeOnLogin();
  }

  /// CREATE және UPDATE: құжатты тауар ID-і бойынша жазу
  Future<void> upsert(Product p) => products(uid!).doc(p.id).set(toCloud(p));

  /// READ: коллекцияны нақты уақытта тыңдау (Firestore өзгерсе, тізім өзі жаңарады)
  Stream<List<fs.DocumentSnapshot<Map<String, dynamic>>>> watch() =>
      products(uid!).orderBy('name').snapshots().map((q) => q.docs);

  /// READ: барлық құжатты бір рет оқу
  Future<List<fs.DocumentSnapshot<Map<String, dynamic>>>> fetchAll() async =>
      (await products(uid!).get()).docs;

  /// DELETE: құжатты ID-і бойынша жою
  Future<void> remove(String id) => products(uid!).doc(id).delete();

  void schedule() {
    if (!ready) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 700), flush);
  }

  /// Өзгерген және жойылған тауарларды бір batch-пен жіберу
  Future<void> flush() async {
    final s = _store, u = uid;
    if (s == null || u == null) return;
    final dirty = s.takeDirty(), removed = s.takeRemoved();
    if (dirty.isEmpty && removed.isEmpty) return;
    busy = true;
    notifyListeners();
    try {
      final ops = <void Function(fs.WriteBatch)>[
        for (final id in dirty)
          if (s.productById(id) case final p?) (b) => b.set(products(u).doc(id), toCloud(p)),
        for (final id in removed) (b) => b.delete(products(u).doc(id)),
      ];
      // Бір batch-те 500-ден көп жазба болмауы керек
      for (var i = 0; i < ops.length; i += 450) {
        final b = db.batch();
        for (final op in ops.skip(i).take(450)) {
          op(b);
        }
        await b.commit();
      }
      lastSync = DateTime.now();
      error = null;
    } catch (e) {
      s.requeue(dirty, removed);
      error = '$e';
    }
    busy = false;
    notifyListeners();
  }

  /// Кіргенде: бұлтта бар, құрылғыда жоқ тауарлар алынады, содан кейін
  /// құрылғыдағы барлық тауар бұлтқа жіберіледі
  Future<void> mergeOnLogin() async {
    final s = _store;
    if (s == null || uid == null) return;
    try {
      final docs = await fetchAll().timeout(const Duration(seconds: 12));
      s.mergeFromCloud([for (final d in docs) fromCloud(d)],
          categoryNames: {for (final d in docs) fromCloud(d).categoryId: categoryOf(d)},
          onlyMissing: true);
    } catch (e) {
      error = '$e';
    }
    s.markAllDirty();
    await flush();
  }

  /// Бұлттан алу: бұлттағы нұсқа құрылғыдағыны алмастырады
  Future<int> pull() async {
    final docs = await fetchAll();
    final n = _store!.mergeFromCloud([for (final d in docs) fromCloud(d)],
        categoryNames: {for (final d in docs) fromCloud(d).categoryId: categoryOf(d)});
    lastSync = DateTime.now();
    notifyListeners();
    return n;
  }

  /// Құрылғыдағы барлық тауарды бұлтқа жіберу
  Future<void> pushAll() async {
    _store!.markAllDirty();
    await flush();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

// =====================================================================
// ҚОЛДАНБА ЖӘНЕ ТЕМА
// =====================================================================
ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final pal = Pal(dark);
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.primary, brightness: b).copyWith(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    secondary: AppColors.info,
    tertiary: AppColors.violet,
    error: AppColors.danger,
    surface: pal.card,
    onSurface: pal.ink,
    surfaceContainerHighest: pal.subtle,
    secondaryContainer: alpha(AppColors.primary, dark ? 0.24 : 0.12),
    onSecondaryContainer: dark ? AppColors.mint : AppColors.primary,
    outline: pal.border,
    outlineVariant: pal.border,
  );
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: c == Colors.transparent ? BorderSide.none : BorderSide(color: c, width: w),
      );
  final selected = alpha(AppColors.primary, dark ? 0.24 : 0.12);
  final base = ThemeData(brightness: b, useMaterial3: true, fontFamily: kFont).textTheme;
  final text = base
      .copyWith(
        displaySmall: base.displaySmall?.copyWith(fontFamily: kDisplay, fontWeight: FontWeight.w700, letterSpacing: -1),
        headlineMedium:
            base.headlineMedium?.copyWith(fontFamily: kDisplay, fontWeight: FontWeight.w700, letterSpacing: -0.8),
        headlineSmall:
            base.headlineSmall?.copyWith(fontFamily: kDisplay, fontWeight: FontWeight.w700, letterSpacing: -0.6),
        titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.4),
        titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.2),
        bodyLarge: base.bodyLarge?.copyWith(letterSpacing: -0.2),
        bodyMedium: base.bodyMedium?.copyWith(letterSpacing: -0.1),
      )
      .apply(bodyColor: pal.ink, displayColor: pal.ink);
  RoundedSuperellipseBorder squircle(double r, [BorderSide side = BorderSide.none]) =>
      RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(r), side: side);

  return ThemeData(
    brightness: b,
    useMaterial3: true,
    // iOS мінез-құлқы: оңнан кіретін беттер, шетінен сырғытып артқа қайту, iOS белгішелері
    platform: TargetPlatform.iOS,
    fontFamily: kFont,
    colorScheme: scheme,
    textTheme: text,
    scaffoldBackgroundColor: pal.bg,
    canvasColor: pal.card,
    // iOS-та толқын (ripple) жоқ — басқанда ақырын күңгірттенеді
    splashFactory: NoSplash.splashFactory,
    highlightColor: alpha(dark ? Colors.white : Colors.black, 0.06),
    hoverColor: Colors.transparent,
    visualDensity: VisualDensity.standard,
    cupertinoOverrideTheme: NoDefaultCupertinoThemeData(
      primaryColor: AppColors.primary,
      brightness: b,
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (context) => const Icon(CupertinoIcons.back, size: 28),
      closeButtonIconBuilder: (context) => const Icon(CupertinoIcons.xmark, size: 22),
    ),
    dividerTheme: DividerThemeData(color: pal.border, space: 1, thickness: 0.6),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: pal.bg,
      foregroundColor: pal.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      toolbarHeight: 64,
      titleTextStyle: TextStyle(fontFamily: kDisplay,
          fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.9, color: pal.ink),
      iconTheme: const IconThemeData(color: AppColors.primary),
      actionsIconTheme: const IconThemeData(color: AppColors.primary),
    ),
    cardTheme: CardThemeData(
      color: pal.card,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: squircle(26),
    ),
    listTileTheme: ListTileThemeData(
      shape: squircle(14),
      iconColor: pal.muted,
      titleTextStyle: TextStyle(fontFamily: kFont, fontWeight: FontWeight.w500, fontSize: 16, color: pal.ink),
      subtitleTextStyle: TextStyle(fontFamily: kFont, color: pal.muted, fontSize: 13),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: pal.field,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: border(Colors.transparent),
      enabledBorder: border(Colors.transparent),
      focusedBorder: border(alpha(AppColors.primary, 0.6), 1.4),
      errorBorder: border(AppColors.danger),
      focusedErrorBorder: border(AppColors.danger, 1.4),
      hintStyle: TextStyle(fontFamily: kFont, color: pal.muted, fontWeight: FontWeight.w400),
      labelStyle: TextStyle(fontFamily: kFont, color: pal.muted, fontWeight: FontWeight.w500),
      floatingLabelStyle: const TextStyle(fontFamily: kFont, color: AppColors.primary, fontWeight: FontWeight.w600),
      prefixIconColor: pal.muted,
      suffixIconColor: pal.muted,
    ),
    // iOS 27: батырмалар — капсула пішінді
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        shape: const StadiumBorder(),
        textStyle:
            const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600, fontSize: 16, letterSpacing: -0.2),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        foregroundColor: dark ? AppColors.mint : AppColors.primary,
        backgroundColor: pal.field,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600, fontSize: 15.5),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dark ? AppColors.mint : AppColors.primary,
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(shape: const CircleBorder()),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 8,
      focusElevation: 8,
      hoverElevation: 10,
      highlightElevation: 4,
      extendedTextStyle: const TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600, fontSize: 16),
      shape: const StadiumBorder(),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide.none,
      backgroundColor: pal.field,
      selectedColor: selected,
      showCheckmark: false,
      labelStyle: TextStyle(fontFamily: kFont, color: pal.ink, fontWeight: FontWeight.w500, fontSize: 13.5),
    ),
    // iOS «сегменттелген басқару» тәрізді
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? (dark ? const Color(0xFF636366) : Colors.white) : pal.field),
        foregroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? pal.ink : pal.muted),
        side: const WidgetStatePropertyAll(BorderSide.none),
        shape: WidgetStatePropertyAll(squircle(12)),
        textStyle: const WidgetStatePropertyAll(
            TextStyle(fontFamily: kFont, fontWeight: FontWeight.w600, fontSize: 13.5)),
        elevation: const WidgetStatePropertyAll(0),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? const Color(0xFF34C759) : pal.field),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.primary,
      inactiveTrackColor: pal.field,
      thumbColor: Colors.white,
      overlayColor: Colors.transparent,
      trackHeight: 4,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: const CircleBorder(),
      fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.primary : null),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: AppColors.primary,
      linearTrackColor: pal.field,
      circularTrackColor: Colors.transparent,
    ),
    badgeTheme: const BadgeThemeData(
      backgroundColor: Color(0xFFFF3B30),
      textColor: Colors.white,
      textStyle: TextStyle(fontFamily: kFont, fontSize: 10.5, fontWeight: FontWeight.w600),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: ShapeDecoration(
        color: const Color(0xEB1C1C1E),
        shape: squircle(12),
      ),
      textStyle: const TextStyle(fontFamily: kFont, color: Colors.white, fontWeight: FontWeight.w500, fontSize: 12.5),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      insetPadding: EdgeInsets.fromLTRB(16, 0, 16, 14),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: pal.card,
      surfaceTintColor: Colors.transparent,
      elevation: 16,
      shape: squircle(34),
      titleTextStyle: TextStyle(fontFamily: kDisplay, 
          fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: pal.ink),
      contentTextStyle: TextStyle(fontFamily: kFont, fontSize: 15, color: pal.muted, height: 1.4),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: pal.card,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: alpha(Colors.black, dark ? 0.6 : 0.32),
      dragHandleColor: alpha(pal.muted, 0.5),
      dragHandleSize: const Size(38, 5),
      shape: const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(38)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: dark ? const Color(0xFF2C2C2E) : const Color(0xFFF9F9FB),
      surfaceTintColor: Colors.transparent,
      elevation: 18,
      shape: squircle(20),
      textStyle: TextStyle(fontFamily: kFont, color: pal.ink, fontWeight: FontWeight.w500, fontSize: 15),
    ),
  );
}

/// iOS сияқты серпімді (bounce) айналдыру, Android-тың «созылу» эффектісінсіз
class IosScrollBehavior extends MaterialScrollBehavior {
  const IosScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildOverscrollIndicator(
          BuildContext context, Widget child, ScrollableDetails details) =>
      child;
}

final ThemeData _lightTheme = buildTheme(Brightness.light);
final ThemeData _darkTheme = buildTheme(Brightness.dark);

class SmartInventoryApp extends StatelessWidget {
  final InventoryStore store;
  const SmartInventoryApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: store.themeMode,
      builder: (context, mode, _) => MaterialApp(
        title: 'Smart Inventory',
        debugShowCheckedModeBanner: false,
        themeMode: mode,
        scrollBehavior: const IosScrollBehavior(),
        theme: _lightTheme,
        darkTheme: _darkTheme,
        home: RootGate(store: store),
      ),
    );
  }
}

/// Кіру шлюзі (12-сабақ): қосымша ашылғанда Firebase пайдаланушының күйін тексереді.
/// Жүйеге кірмесе — кіру/тіркелу беті, кірсе — қарсы алу беті немесе негізгі экран.
class RootGate extends StatefulWidget {
  final InventoryStore store;
  const RootGate({super.key, required this.store});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  StreamSubscription<fa.User?>? _sub;
  fa.User? _user;
  bool _known = !firebaseReady;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    if (firebaseReady) {
      // authStateChanges(): кіру, тіркелу, шығу және қосымшаны қайта ашу кезінде хабар береді
      _sub = fa.FirebaseAuth.instance.authStateChanges().listen((u) {
        CloudSync.instance?.attach(widget.store, u?.uid);
        if (mounted) {
          setState(() {
            _user = u;
            _known = true;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    if (!_known) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final allowed = firebaseReady ? _user != null : _offline;
    if (!allowed) {
      return AuthPage(onOffline: firebaseReady ? null : () => setState(() => _offline = true));
    }
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) =>
          store.welcomed ? MainScreen(store: store) : WelcomePage(store: store),
    );
  }
}

// =====================================================================
// 12-САБАҚ: ТІРКЕЛУ ЖӘНЕ ЖҮЙЕГЕ КІРУ БЕТІ
// =====================================================================
class AuthPage extends StatefulWidget {
  /// Firebase бапталмаған құрылғыда ғана беріледі (мысалы, веб-нұсқада)
  final VoidCallback? onOffline;
  const AuthPage({super.key, this.onOffline});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _register = false;
  bool _show = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    if (!firebaseReady) {
      setState(() => _error = 'Firebase бұл құрылғыда бапталмаған, сондықтан тіркелу '
          'мен кіру қолжетімсіз. Қосымшаны Android-та іске қосыңыз.');
      return;
    }
    setState(() => _busy = true);
    final auth = fa.FirebaseAuth.instance;
    final email = _email.text.trim();
    try {
      if (_register) {
        await auth.createUserWithEmailAndPassword(email: email, password: _pass.text);
        if (mounted) toast(context, 'Тіркелу сәтті өтті: $email');
      } else {
        await auth.signInWithEmailAndPassword(email: email, password: _pass.text);
      }
    } on fa.FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = authErrorText(e.code));
    } catch (e) {
      if (mounted) setState(() => _error = 'Қате: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final err = validateEmail(_email.text);
    if (err != null) {
      setState(() => _error = 'Құпиясөзді қалпына келтіру үшін поштаны жазыңыз. $err');
      return;
    }
    if (!firebaseReady) {
      setState(() => _error = 'Firebase бұл құрылғыда бапталмаған.');
      return;
    }
    try {
      await fa.FirebaseAuth.instance.sendPasswordResetEmail(email: _email.text.trim());
      if (mounted) {
        setState(() => _error = null);
        toast(context, 'Қалпына келтіру сілтемесі ${_email.text.trim()} поштасына жіберілді');
      }
    } on fa.FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = authErrorText(e.code));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final eye = IconButton(
      tooltip: _show ? 'Құпиясөзді жасыру' : 'Құпиясөзді көрсету',
      icon: Icon(_show ? CupertinoIcons.eye_slash : CupertinoIcons.eye),
      onPressed: () => setState(() => _show = !_show),
    );
    Widget note(IconData icon, Color c, String text) => Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: ShapeDecoration(
            color: tint(context, c),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: alpha(c, 0.25)),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: c, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(text,
                    style: TextStyle(color: pal.ink, fontSize: 13.5, height: 1.35)),
              ),
            ],
          ),
        );

    return Scaffold(
      body: AuroraBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: AutofillGroup(
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AuroraBox(
                          radius: 30,
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: alpha(Colors.white, 0.18),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: alpha(Colors.white, 0.3)),
                                ),
                                child: const Icon(CupertinoIcons.lock_shield_fill,
                                    color: Colors.white, size: 30),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Smart Inventory',
                                        style: TextStyle(
                                            fontFamily: kDisplay,
                                            color: Colors.white,
                                            fontSize: 24,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -0.6)),
                                    const SizedBox(height: 4),
                                    Text('Дүкен деректері тек тіркелген пайдаланушыға ашылады',
                                        style: TextStyle(
                                            color: alpha(Colors.white, 0.85),
                                            fontSize: 13,
                                            height: 1.3)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 26),
                        Text(_register ? 'Тіркелу' : 'Жүйеге кіру',
                            style: const TextStyle(
                                fontFamily: kDisplay,
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.9)),
                        const SizedBox(height: 6),
                        Text(
                          _register
                              ? 'Жаңа аккаунт ашыңыз. Тауарлар бұлтқа сақталып, басқа телефоннан да ашылады.'
                              : 'Электрондық пошта мен құпиясөзді енгізіңіз.',
                          style: TextStyle(color: pal.muted, fontSize: 14.5, height: 1.4),
                        ),
                        const SizedBox(height: 18),
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: false, label: Text('Кіру')),
                            ButtonSegment(value: true, label: Text('Тіркелу')),
                          ],
                          selected: {_register},
                          onSelectionChanged: _busy
                              ? null
                              : (v) => setState(() {
                                    _register = v.first;
                                    _error = null;
                                  }),
                        ),
                        const SizedBox(height: 16),
                        if (!firebaseReady) ...[
                          note(CupertinoIcons.exclamationmark_triangle_fill, AppColors.warn,
                              'Firebase бұл құрылғыда бапталмаған (firebase_options.dart тек Android үшін жасалған). Тіркелу мен кіру Android телефонында жұмыс істейді.'),
                          const SizedBox(height: 14),
                        ],
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Электрондық пошта',
                            hintText: 'name@mail.kz',
                            prefixIcon: Icon(CupertinoIcons.mail),
                          ),
                          validator: validateEmail,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _pass,
                          obscureText: !_show,
                          autofillHints: [
                            _register ? AutofillHints.newPassword : AutofillHints.password
                          ],
                          textInputAction:
                              _register ? TextInputAction.next : TextInputAction.done,
                          decoration: InputDecoration(
                            labelText: 'Құпиясөз',
                            helperText: _register ? 'Кемінде 6 таңба' : null,
                            prefixIcon: const Icon(CupertinoIcons.lock),
                            suffixIcon: eye,
                          ),
                          validator: validatePassword,
                          onFieldSubmitted: _register ? null : (_) => _submit(),
                        ),
                        if (_register) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _pass2,
                            obscureText: !_show,
                            autofillHints: const [AutofillHints.newPassword],
                            textInputAction: TextInputAction.done,
                            decoration: const InputDecoration(
                              labelText: 'Құпиясөзді қайталаңыз',
                              prefixIcon: Icon(CupertinoIcons.lock_shield),
                            ),
                            validator: (v) => validateRepeat(v, _pass.text),
                            onFieldSubmitted: (_) => _submit(),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          note(CupertinoIcons.xmark_octagon_fill, AppColors.danger, _error!),
                        ],
                        const SizedBox(height: 18),
                        GradientButton(
                          label: _busy
                              ? 'Күте тұрыңыз...'
                              : (_register ? 'Тіркелу' : 'Кіру'),
                          icon: _register
                              ? CupertinoIcons.person_add_solid
                              : CupertinoIcons.arrow_right_circle_fill,
                          onPressed: _busy ? null : _submit,
                        ),
                        if (!_register) ...[
                          const SizedBox(height: 6),
                          TextButton(
                            onPressed: _busy ? null : _resetPassword,
                            child: const Text('Құпиясөзді ұмыттыңыз ба?'),
                          ),
                        ],
                        if (widget.onOffline != null) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: widget.onOffline,
                            icon: const Icon(CupertinoIcons.wifi_slash),
                            label: const Text('Офлайн режимде жалғастыру'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// 12-САБАҚ: ЖЕКЕ КАБИНЕТ (тек жүйеге кірген пайдаланушыға)
// =====================================================================
class ProfilePage extends StatelessWidget {
  final InventoryStore store;
  const ProfilePage({super.key, required this.store});

  Future<void> _logout(BuildContext context) async {
    final ok = await confirm(context,
        title: 'Жүйеден шығу',
        message: 'Аккаунттан шығасыз ба? Құрылғыдағы деректер сақталады, қайта кіргенде бұлтпен синхрондалады.',
        ok: 'Шығу',
        danger: true);
    if (!ok || !context.mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    await fa.FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final user = firebaseReady ? fa.FirebaseAuth.instance.currentUser : null;
    // Жүйеге кірмеген пайдаланушыға кабинеттің мазмұны көрсетілмейді
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Жеке кабинет')),
        body: const EmptyState(
          icon: CupertinoIcons.lock_fill,
          title: 'Жүйеге кірмегенсіз',
          subtitle: 'Жеке кабинет тек тіркелген және жүйеге кірген пайдаланушыға ашылады.',
        ),
      );
    }
    final cloud = CloudSync.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([store, ?cloud]),
      builder: (context, _) {
        final pal = context.pal;
        final today = store.stats(from: daysAgo(0));
        final email = user.email ?? '';
        final letter = email.isEmpty ? '?' : email.substring(0, 1).toUpperCase();
        final created = user.metadata.creationTime;
        final lastIn = user.metadata.lastSignInTime;
        String syncText() {
          if (cloud == null) return 'Firestore қосылмаған';
          if (cloud.busy) return 'Бұлтқа жіберілуде...';
          if (cloud.error != null) return 'Қате: ${cloud.error}';
          final t = cloud.lastSync;
          return t == null ? 'Әлі синхрондалмаған' : 'Соңғы синхрондау: ${fmtTime(t)}';
        }

        return Scaffold(
          appBar: AppBar(title: const Text('Жеке кабинет')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              AuroraBox(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Row(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: alpha(Colors.white, 0.2),
                        border: Border.all(color: alpha(Colors.white, 0.45), width: 2),
                      ),
                      child: Text(letter,
                          style: const TextStyle(
                              fontFamily: kDisplay,
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Smart Inventory клубы',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontFamily: kDisplay,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(store.shopName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: alpha(Colors.white, 0.85), fontSize: 13)),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: alpha(Colors.white, 0.2),
                              borderRadius: BorderRadius.circular(100),
                              border: Border.all(color: alpha(Colors.white, 0.3)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(CupertinoIcons.checkmark_seal_fill,
                                    color: AppColors.mint, size: 15),
                                SizedBox(width: 5),
                                Text('Клуб мүшесі',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SectionTitle('Аккаунт', icon: CupertinoIcons.person_fill, color: AppColors.info),
              AppCard(
                child: Column(
                  children: [
                    infoRow(context, 'Электрондық пошта', email),
                    Row(
                      children: [
                        Text('UID', style: TextStyle(color: pal.muted)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SelectableText(user.uid,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                  fontFamily: 'Consolas', fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 8),
                        SmallIconBtn(
                          icon: CupertinoIcons.doc_on_doc,
                          color: AppColors.info,
                          tooltip: 'UID көшіру',
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: user.uid));
                            toast(context, 'UID көшірілді');
                          },
                        ),
                      ],
                    ),
                    if (created != null) infoRow(context, 'Тіркелген күні', fmtDate(created)),
                    if (lastIn != null) infoRow(context, 'Соңғы кіру', fmtDate(lastIn)),
                  ],
                ),
              ),
              const SectionTitle('Құпия ақпарат', icon: CupertinoIcons.lock_fill, color: AppColors.violet),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    infoRow(context, 'Қордың жалпы құны', tg(store.totalValue), bold: true),
                    infoRow(context, 'Өзіндік құны', tg(store.totalCost)),
                    infoRow(context, 'Күтілетін пайда', tg(store.totalValue - store.totalCost),
                        color: AppColors.primary),
                    infoRow(context, 'Бүгінгі түсім', tg(today.revenue)),
                    infoRow(context, 'Бүгінгі пайда', tg(today.profit), color: AppColors.violet),
                    const SizedBox(height: 6),
                    Text('Бұл бөлім тек жүйеге кірген дүкен иесіне көрінеді.',
                        style: TextStyle(color: pal.muted, fontSize: 12.5)),
                  ],
                ),
              ),
              const SectionTitle('Бұлттағы деректер', icon: CupertinoIcons.cloud_fill, color: AppColors.cyan),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    infoRow(context, 'Firestore жолы', 'users/…/products'),
                    infoRow(context, 'Құрылғыда', '${store.products.length} тауар'),
                    infoRow(context, 'Күйі', syncText(),
                        color: cloud?.error != null ? AppColors.danger : null),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: cloud == null || cloud.busy
                                ? null
                                : () async {
                                    await cloud.pushAll();
                                    if (context.mounted) {
                                      toast(context,
                                          cloud.error == null ? 'Бұлтқа жіберілді' : 'Қате: ${cloud.error}',
                                          error: cloud.error != null);
                                    }
                                  },
                            icon: const Icon(CupertinoIcons.cloud_upload, size: 18),
                            label: const Text('Жіберу'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: cloud == null
                                ? null
                                : () async {
                                    final ok = await confirm(context,
                                        title: 'Бұлттан алу',
                                        message:
                                            'Бұлттағы тауарлар құрылғыдағы нұсқаны алмастырады. Жалғастырасыз ба?',
                                        ok: 'Алу');
                                    if (!ok) return;
                                    try {
                                      final n = await cloud.pull();
                                      if (context.mounted) toast(context, '$n тауар бұлттан алынды');
                                    } catch (e) {
                                      if (context.mounted) toast(context, 'Қате: $e', error: true);
                                    }
                                  },
                            icon: const Icon(CupertinoIcons.cloud_download, size: 18),
                            label: const Text('Алу'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: cloud == null
                            ? null
                            : () => push(context, CloudProductsPage(store: store)),
                        icon: const Icon(CupertinoIcons.list_bullet),
                        label: const Text('Бұлттағы тауарлар (CRUD)'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                onPressed: () => _logout(context),
                icon: const Icon(CupertinoIcons.square_arrow_right),
                label: const Text('Жүйеден шығу'),
              ),
            ],
          ),
        );
      },
    );
  }
}

// =====================================================================
// 13-САБАҚ: БҰЛТТАҒЫ ТАУАРЛАР (Firestore CRUD)
// =====================================================================
class CloudProductsPage extends StatefulWidget {
  final InventoryStore store;
  const CloudProductsPage({super.key, required this.store});

  @override
  State<CloudProductsPage> createState() => _CloudProductsPageState();
}

class _CloudProductsPageState extends State<CloudProductsPage> {
  final CloudSync _cloud = CloudSync.instance!;
  late final Stream<List<fs.DocumentSnapshot<Map<String, dynamic>>>> _stream = _cloud.watch();

  InventoryStore get s => widget.store;

  // CREATE: жаңа тауар формасы. Сақталған тауар бұлтқа өзі жіберіледі.
  Future<void> _add() async {
    final before = s.products.length;
    await openProductForm(context, s, null);
    if (!mounted) return;
    if (s.products.length > before) {
      await _cloud.flush();
      if (mounted) toast(context, 'Тауар қосылды және Firestore-ға жазылды');
    }
  }

  // UPDATE: тауардың өзін өзгерту. Құрылғыда жоқ болса, алдымен бұлттан алынады.
  Future<void> _edit(fs.DocumentSnapshot<Map<String, dynamic>> d) async {
    var p = s.productById(d.id);
    if (p == null) {
      s.mergeFromCloud([CloudSync.fromCloud(d)],
          categoryNames: {CloudSync.fromCloud(d).categoryId: CloudSync.categoryOf(d)});
      p = s.productById(d.id);
    }
    if (p == null) return;
    await openProductForm(context, s, p);
    await _cloud.flush();
    if (mounted) toast(context, 'Өзгерістер Firestore-ға сақталды');
  }

  // DELETE: растау терезесінен кейін құрылғыдан да, бұлттан да жою
  Future<void> _delete(fs.DocumentSnapshot<Map<String, dynamic>> d) async {
    final name = '${d.data()?['name'] ?? ''}';
    final ok = await confirm(context,
        title: 'Тауарды жою',
        message: '«$name» тауары құрылғыдан және Firestore-дан жойылады. Бұл әрекетті қайтару мүмкін емес.',
        ok: 'Жою',
        danger: true);
    if (!ok) return;
    try {
      if (s.productById(d.id) != null) {
        s.deleteProduct(d.id);
        await _cloud.flush();
      } else {
        await _cloud.remove(d.id);
      }
      if (mounted) toast(context, '«$name» жойылды');
    } catch (e) {
      if (mounted) toast(context, 'Жою мүмкін болмады: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Бұлттағы тауарлар'),
        actions: [
          IconButton(
            tooltip: 'Барлығын бұлтқа жіберу',
            icon: const Icon(CupertinoIcons.cloud_upload),
            onPressed: () async {
              await _cloud.pushAll();
              if (context.mounted) toast(context, 'Құрылғыдағы барлық тауар жіберілді');
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-cloud',
        onPressed: _add,
        icon: const Icon(CupertinoIcons.plus),
        label: const Text('Тауар қосу'),
      ),
      body: StreamBuilder<List<fs.DocumentSnapshot<Map<String, dynamic>>>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return EmptyState(
              icon: CupertinoIcons.exclamationmark_triangle_fill,
              title: 'Firestore қатесі',
              subtitle: '${snap.error}',
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snap.data!;
          if (docs.isEmpty) {
            return const EmptyState(
              icon: CupertinoIcons.cloud,
              title: 'Бұлт әзірге бос',
              subtitle: 'Тауар қосыңыз немесе жоғарыдағы батырмамен құрылғыдағы тауарларды жіберіңіз.',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Text(
                  'Firestore: users/${_cloud.uid}/products • ${docs.length} құжат. '
                  'Тізім бұлттағы дерек өзгергенде өзі жаңарады.',
                  style: TextStyle(color: pal.muted, fontSize: 12.5),
                ),
              ),
              for (final d in docs) _tile(d),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(fs.DocumentSnapshot<Map<String, dynamic>> d) {
    final pal = context.pal;
    final p = CloudSync.fromCloud(d);
    final cat = CloudSync.categoryOf(d);
    final local = s.productById(d.id) != null;
    final pending = d.metadata.hasPendingWrites;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ProductAvatar(store: s, product: p, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
                      const SizedBox(height: 2),
                      Text(
                        '${cat.isEmpty ? 'Санатсыз' : cat} • ${tg(p.price)} • ${fmtQty(p.quantity)} ${p.unit}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: pal.muted, fontSize: 12.5),
                      ),
                      const SizedBox(height: 2),
                      Text('ID: ${d.id}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: pal.muted, fontSize: 11, fontFamily: 'Consolas')),
                    ],
                  ),
                ),
                Pill(pending ? 'Жіберілуде' : (local ? 'Синхрон' : 'Тек бұлтта'),
                    pending ? AppColors.warn : (local ? AppColors.primary : AppColors.info)),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _edit(d),
                  icon: const Icon(CupertinoIcons.pencil, size: 18),
                  label: const Text('Өзгерту'),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                  onPressed: () => _delete(d),
                  icon: const Icon(CupertinoIcons.trash, size: 18),
                  label: const Text('Жою'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// ҚАРСЫ АЛУ БЕТІ (onboarding)
// =====================================================================
class WelcomePage extends StatefulWidget {
  final InventoryStore store;
  const WelcomePage({super.key, required this.store});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _applyName() {
    final n = _name.text.trim();
    if (n.isNotEmpty) widget.store.shopName = n;
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    Widget feat(IconData i, Color c, String t, String s) => AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GradientIcon(i, c, size: 20, box: 40),
              const SizedBox(height: 12),
              Text(t,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 14.5, letterSpacing: -0.3)),
              const SizedBox(height: 4),
              Text(s, style: TextStyle(color: pal.muted, fontSize: 12.5, height: 1.35)),
            ],
          ),
        );
    Widget pair(Widget a, Widget b) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)],
          ),
        );

    return Scaffold(
      body: AuroraBackdrop(
        colors: const [AppColors.mint, AppColors.indigo],
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: staggered([
              AuroraBox(
                radius: 34,
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
                child: Column(
                  children: [
                    Float(
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: alpha(Colors.white, 0.18),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(color: alpha(Colors.white, 0.3)),
                        ),
                        child:
                            const Icon(Icons.storefront_rounded, color: Colors.white, size: 46),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Smart Inventory',
                        style: TextStyle(
                            fontFamily: kDisplay,
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: alpha(Colors.white, 0.16),
                        borderRadius: BorderRadius.circular(100),
                        border: Border.all(color: alpha(Colors.white, 0.24)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 14),
                          SizedBox(width: 6),
                          Text('2.0 • ЖИ көмекшісімен',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              const Text('Қош келдіңіз! 👋',
                  style: TextStyle(fontFamily: kDisplay, fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -1)),
              const SizedBox(height: 8),
              Text(
                'Шағын бизнеске арналған ақылды қойма: тауар, қалдық, сатылым және пайда — бәрі бір жерде.',
                style: TextStyle(color: pal.muted, fontSize: 15, height: 1.45),
              ),
              const SizedBox(height: 22),
              pair(
                feat(Icons.inventory_2_rounded, AppColors.primary, 'Тауарлар мен санаттар',
                    'Бағасы, қалдығы, коды, жарамдылық мерзімі — бәрі бір карточкада.'),
                feat(Icons.point_of_sale_rounded, AppColors.info, 'Касса және кіріс / шығыс',
                    'Бірнеше тауарды бір чекпен сатыңыз — қалдық өзі азаяды.'),
              ),
              const SizedBox(height: 12),
              pair(
                feat(Icons.notifications_active_rounded, AppColors.warn, 'Ескерту және болжам',
                    'Тауар аз қалса ескертеді, қанша күнге жететінін есептейді.'),
                feat(Icons.insights_rounded, AppColors.violet, 'Есептер және ЖИ кеңесші',
                    'Түсім, пайда, ABC талдау, тапсырыс тізімі және ақылды кеңестер.'),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Дүкеніңіздің атауы',
                  hintText: 'Мысалы: «Береке» дүкені',
                  prefixIcon: Icon(Icons.storefront_rounded),
                ),
              ),
              const SizedBox(height: 18),
              GradientButton(
                onPressed: () {
                  _applyName();
                  widget.store.finishWelcome();
                },
                icon: Icons.rocket_launch_rounded,
                label: 'Бастау',
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  _applyName();
                  widget.store.loadDemo();
                },
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('Үлгі деректермен танысу'),
              ),
              const SizedBox(height: 12),
              Text(
                'Үлгі деректерді кейін «Баптаулар» бөлімінде өшіріп, өз тауарларыңызды енгізе аласыз.',
                textAlign: TextAlign.center,
                style: TextStyle(color: pal.muted, fontSize: 12),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// ОРТАҚ ВИДЖЕТТЕР
// =====================================================================
Color lighten(Color c, [double t = 0.25]) => Color.lerp(c, Colors.white, t)!;
Color darken(Color c, [double t = 0.15]) => Color.lerp(c, Colors.black, t)!;

/// Жұмсақ көлеңке (жарық режимде), қараңғыда — жіңішке жиек
List<BoxShadow>? softShadow(BuildContext context, {double strength = 1}) {
  final pal = context.pal;
  if (pal.dark) {
    return [
      BoxShadow(
          color: alpha(Colors.black, 0.35 * strength),
          blurRadius: 18,
          offset: const Offset(0, 8)),
    ];
  }
  return [
    BoxShadow(
        color: alpha(Colors.black, 0.045 * strength),
        blurRadius: 24,
        offset: const Offset(0, 8)),
  ];
}

// =====================================================================
// АНИМАЦИЯЛАР (қозғалыс жүйесі)
// =====================================================================

/// Телефонда «анимацияларды азайту» қосулы болса — қозғалыс өшеді
bool reduceMotion(BuildContext context) =>
    !_forceMotion && (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

/// Тек тексеру үшін: --dart-define=FORCE_MOTION=true болса, анимация әрқашан қосулы
const bool _forceMotion = bool.fromEnvironment('FORCE_MOTION');

extension MotionX on Widget {
  /// Анимацияны тек қозғалыс рұқсат етілгенде қосады;
  /// әйтпесе виджет бірден соңғы (қалыпты) күйінде көрсетіледі
  Widget withMotion(BuildContext context, Widget Function(Widget w) fx) =>
      reduceMotion(context) ? this : fx(this);
}

/// Кезекпен пайда болу: төменнен жылжып, ақырын көрінеді
class Reveal extends StatefulWidget {
  final Widget child;
  final int index;
  final double offset;
  final Duration duration;
  const Reveal({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 28,
    this.duration = const Duration(milliseconds: 700),
  });

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    // жасырын бөлімде күтеді — бөлім ашылған сәтте ғана кезекпен шығады
    if (!TickerMode.valuesOf(context).enabled) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
      return;
    }
    final delay = Duration(milliseconds: 75 * widget.index.clamp(0, 12));
    if (delay == Duration.zero) {
      _c.forward();
    } else {
      Future.delayed(delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // бұлдырдан анық болып, төменнен көтеріліп, сәл серпіліп шығады
    return widget.child
        .animate(controller: _c, autoPlay: false)
        .fadeIn(duration: 450.ms, curve: Curves.easeOut)
        .blurXY(begin: 12, end: 0, duration: 600.ms, curve: Curves.easeOutCubic)
        .moveY(begin: widget.offset, end: 0, duration: 700.ms, curve: Curves.easeOutCubic)
        .scaleXY(begin: 0.94, end: 1, duration: 750.ms, curve: Curves.easeOutBack);
  }
}

/// Тізімдегі блоктарды кезекпен шығару (SizedBox аралықтары анимацияланбайды)
List<Widget> staggered(List<Widget> items, {int start = 0}) {
  var i = start;
  return [
    for (final w in items) w is SizedBox ? w : Reveal(index: i++, child: w),
  ];
}

/// Сан 0-ден мәніне дейін «жүгіріп» өседі
class CountUp extends StatelessWidget {
  final num value;
  final String Function(num v) format;
  final TextStyle? style;
  final Duration duration;
  const CountUp(
      {super.key,
      required this.value,
      this.format = tg,
      this.style,
      this.duration = const Duration(milliseconds: 1400)});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: reduceMotion(context) ? Duration.zero : duration,
      curve: Curves.easeOutExpo,
      builder: (context, v, _) => Text(format(v), style: style),
    );
  }
}

/// Үнемі қайталанатын қозғалыс (импульс, қалқу, тербелу) үшін негіз
abstract class _LoopState<T extends StatefulWidget> extends State<T>
    with SingleTickerProviderStateMixin<T> {
  Duration get period;
  bool get reverse => false;
  late final AnimationController loop = AnimationController(vsync: this, duration: period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      loop.stop();
    } else if (!loop.isAnimating) {
      loop.repeat(reverse: reverse);
    }
  }

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }
}

/// Жүрек соғысы сияқты ақырын ұлғайып-кішірею
class Pulse extends StatefulWidget {
  final Widget child;
  final double scale;
  const Pulse({super.key, required this.child, this.scale = 1.1});

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends _LoopState<Pulse> {
  @override
  Duration get period => const Duration(milliseconds: 1300);
  @override
  bool get reverse => true;

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween(begin: 1.0, end: widget.scale)
          .animate(CurvedAnimation(parent: loop, curve: Curves.easeInOut)),
      child: widget.child,
    );
  }
}

/// Ауада қалқып тұрғандай жоғары-төмен жылжу
class Float extends StatefulWidget {
  final Widget child;
  final double distance;
  const Float({super.key, required this.child, this.distance = 7});

  @override
  State<Float> createState() => _FloatState();
}

class _FloatState extends _LoopState<Float> {
  @override
  Duration get period => const Duration(milliseconds: 3200);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: loop,
      child: widget.child,
      builder: (context, child) {
        final a = loop.value * 2 * math.pi;
        return Transform.translate(
          offset: Offset(0, math.sin(a) * widget.distance),
          child: Transform.rotate(angle: math.sin(a + 0.8) * 0.035, child: child),
        );
      },
    );
  }
}

/// Қоңырау сияқты анда-санда шайқалу
class Wiggle extends StatefulWidget {
  final Widget child;
  const Wiggle({super.key, required this.child});

  @override
  State<Wiggle> createState() => _WiggleState();
}

class _WiggleState extends _LoopState<Wiggle> {
  @override
  Duration get period => const Duration(milliseconds: 3000);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: loop,
      child: widget.child,
      builder: (context, child) {
        final t = loop.value;
        // циклдің алғашқы 25%-ында ғана шайқалады, қалғанында тыныш
        final angle = t < 0.25 ? math.sin(t / 0.25 * math.pi * 6) * 0.32 * (1 - t / 0.25) : 0.0;
        return Transform.rotate(
            angle: angle, alignment: const Alignment(0, -0.8), child: child);
      },
    );
  }
}

/// Диагональ бойымен өтетін жарқыл сызығы
void paintSheen(Canvas canvas, Size size, double phase, {double strength = 0.22}) {
  if (phase <= 0 || phase >= 1) return;
  final rect = Offset.zero & size;
  final x = -0.6 + 2.2 * Curves.easeInOut.transform(phase);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment(-1 + 2 * (x - 0.3), -1),
        end: Alignment(-1 + 2 * (x + 0.3), 1),
        colors: [
          alpha(Colors.white, 0),
          alpha(Colors.white, strength),
          alpha(Colors.white, 0),
        ],
      ).createShader(rect),
  );
}

class _SheenPainter extends CustomPainter {
  final Animation<double> t;
  final double strength;
  _SheenPainter(this.t, {this.strength = 0.22}) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    // циклдің 40%-ында жарқыл өтеді, қалғаны — үзіліс
    paintSheen(canvas, size, t.value / 0.4, strength: strength);
  }

  @override
  bool shouldRepaint(covariant _SheenPainter old) => old.t != t;
}

/// Қозғалатын «аврора» фоны: жарық дақтары айналып жүзеді
class _AuroraPainter extends CustomPainter {
  final Animation<double> t;
  final List<Color> colors;
  final List<Color> glows;
  _AuroraPainter(this.t, this.colors, this.glows) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final a = t.value * 2 * math.pi;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: colors,
          begin: Alignment(-1 + 0.3 * math.sin(a), -1),
          end: Alignment(1, 1 + 0.3 * math.cos(a)),
        ).createShader(rect),
    );

    void glow(double cx, double cy, double r, Color c, double o) {
      final center = Offset(size.width * cx, size.height * cy);
      final radius = size.shortestSide * r;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [alpha(c, o), alpha(c, 0)])
              .createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }

    glow(0.85 + 0.18 * math.cos(a), 0.05 + 0.22 * math.sin(a), 1.1, glows[0], 0.55);
    glow(0.12 + 0.22 * math.sin(a + 1.3), 0.95 + 0.14 * math.cos(a + 1.3), 1.0,
        glows[1 % glows.length], 0.45);
    glow(0.6 + 0.28 * math.cos(-a * 2 + 2.4), 0.75 + 0.18 * math.sin(-a * 2 + 2.4), 0.8,
        glows[2 % glows.length], 0.35);

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = alpha(Colors.white, 0.12);
    final rc = Offset(size.width - 20 + 12 * math.sin(a), 6 + 10 * math.cos(a));
    canvas.drawCircle(rc, 100 + 6 * math.sin(a * 2), ring);
    canvas.drawCircle(rc, 58 + 5 * math.cos(a * 3), ring);

    // әр 7 секунд сайын жарқыл өтеді
    paintSheen(canvas, size, ((t.value * 2) % 1) / 0.3, strength: 0.16);
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter old) =>
      old.t != t || old.colors != colors || old.glows != glows;
}

class AppCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double radius;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.onTap,
    this.onLongPress,
    this.radius = 24,
  });

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final pal = context.pal;
    final plain = w.color == null;
    final interactive = w.onTap != null || w.onLongPress != null;
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(w.radius),
      side: w.borderColor != null
          ? BorderSide(color: w.borderColor!)
          : (plain && pal.dark ? BorderSide(color: pal.hairline) : BorderSide.none),
    );
    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(w.radius),
        boxShadow: plain ? softShadow(context) : null,
      ),
      child: Material(
        color: w.color ?? pal.card,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: w.onTap,
          onLongPress: w.onLongPress,
          onHighlightChanged: interactive ? (v) => setState(() => _pressed = v) : null,
          child: Padding(padding: w.padding, child: w.child),
        ),
      ),
    );
    if (!interactive) return card;
    return AnimatedScale(
      scale: _pressed ? 0.97 : 1,
      duration: Duration(milliseconds: _pressed ? 120 : 500),
      curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
      child: card,
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  final IconData? icon;
  final Color color;
  const SectionTitle(this.text,
      {super.key, this.trailing, this.icon, this.color = AppColors.warn});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 26, 0, 10),
      child: Row(
        children: [
          if (icon != null) ...[
            GradientIcon(icon!, color, size: 15, box: 28),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontFamily: kDisplay,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6)),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 170,
              height: 170,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [
                        alpha(AppColors.primary, 0.22),
                        alpha(AppColors.primary, 0),
                      ]),
                    ),
                  ),
                  Container(
                    width: 124,
                    height: 124,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: alpha(AppColors.primary, 0.16), width: 1.2),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: kBrandGradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                            color: alpha(AppColors.primary, 0.4),
                            blurRadius: 26,
                            offset: const Offset(0, 12)),
                      ],
                    ),
                    child: Icon(icon, size: 42, color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontFamily: kDisplay,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5)),
            const SizedBox(height: 8),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.pal.muted, height: 1.45, fontSize: 14.5)),
            if (action != null) ...[const SizedBox(height: 22), action!],
          ],
        ),
      ),
    );
  }
}

class IconBubble extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double pad;
  final bool circle;
  const IconBubble(this.icon, this.color,
      {super.key, this.size = 20, this.pad = 9, this.circle = true});

  @override
  Widget build(BuildContext context) {
    final dark = context.pal.dark;
    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [alpha(color, dark ? 0.32 : 0.18), alpha(color, dark ? 0.14 : 0.07)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: alpha(color, dark ? 0.24 : 0.12)),
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular((size + pad * 2) * 0.34),
      ),
      child: Icon(icon, color: dark ? lighten(color, 0.18) : color, size: size),
    );
  }
}

/// Градиентті «скверкл» белгіше (жарқырауымен)
class GradientIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double box;
  final bool glow;
  final List<Color>? colors;
  const GradientIcon(this.icon, this.color,
      {super.key, this.size = 20, this.box = 40, this.glow = true, this.colors});

  @override
  Widget build(BuildContext context) {
    final cs = colors ?? [lighten(color, 0.22), color, darken(color, 0.08)];
    return Container(
      width: box,
      height: box,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(box * 0.3),
          side: BorderSide(color: alpha(Colors.white, 0.22), width: 0.8),
        ),
        gradient: LinearGradient(
          colors: cs,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shadows: glow
            ? [
                BoxShadow(
                  color: alpha(cs[cs.length ~/ 2], 0.35),
                  blurRadius: box * 0.35,
                  offset: Offset(0, box * 0.14),
                ),
              ]
            : null,
      ),
      child: Icon(icon, color: Colors.white, size: size),
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Pill(this.text, this.color, {super.key, this.icon});

  @override
  Widget build(BuildContext context) {
    final dark = context.pal.dark;
    final fg = dark ? lighten(color, 0.2) : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: tint(context, color),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: alpha(color, dark ? 0.28 : 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg)),
          ),
        ],
      ),
    );
  }
}

class ProductAvatar extends StatelessWidget {
  final InventoryStore store;
  final Product product;
  final double size;
  const ProductAvatar({super.key, required this.store, required this.product, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final c = store.categoryColor(product.categoryId);
    final name = product.name.trim();
    final letter = name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          colors: [lighten(c, 0.3), c, darken(c, 0.12)],
          stops: const [0, 0.55, 1],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(size * 0.3),
          side: BorderSide(color: alpha(Colors.white, 0.22)),
        ),
        shadows: [
          BoxShadow(
            color: alpha(c, 0.3),
            blurRadius: size * 0.28,
            offset: Offset(0, size * 0.1),
          ),
        ],
      ),
      child: Text(letter,
          style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: size * 0.42,
              letterSpacing: -0.5)),
    );
  }
}

class KpiTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final num? amount;
  final String? sub;
  final List<double>? trend;
  const KpiTile(
      {super.key,
      required this.icon,
      required this.color,
      required this.label,
      this.value = '',
      this.amount,
      this.sub,
      this.trend});

  static const kpiStyle = TextStyle(
      fontFamily: kDisplay, fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.7);

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          Positioned(
            right: -30,
            top: -30,
            child: IgnorePointer(
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [
                    alpha(color, pal.dark ? 0.32 : 0.20),
                    alpha(color, 0),
                  ]),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GradientIcon(icon, color, size: 17, box: 32),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: pal.muted, fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: amount != null
                      ? CountUp(value: amount!, style: kpiStyle)
                      : Text(value, style: kpiStyle),
                ),
                if (sub != null) ...[
                  const SizedBox(height: 2),
                  Text(sub!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: pal.muted, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ],
                if (trend != null && trend!.length > 1) ...[
                  const SizedBox(height: 10),
                  SizedBox(height: 36, child: Sparkline(values: trend!, color: color)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HBarRow extends StatelessWidget {
  final String label;
  final String value;
  final double fraction;
  final Color color;
  final Widget? leading;
  final VoidCallback? onTap;
  const HBarRow(
      {super.key,
      required this.label,
      required this.value,
      required this.fraction,
      required this.color,
      this.leading,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 10)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      ),
                      const SizedBox(width: 8),
                      Text(value,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      height: 8,
                      child: Stack(
                        children: [
                          Positioned.fill(child: ColoredBox(color: context.pal.subtle)),
                          FractionallySizedBox(
                            widthFactor: f,
                            heightFactor: 1,
                            alignment: Alignment.centerLeft,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                gradient: LinearGradient(colors: [lighten(color, 0.3), color]),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const LegendDot(this.color, this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 8,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            gradient: LinearGradient(colors: [lighten(color, 0.3), color]),
          ),
        ),
        const SizedBox(width: 6),
        Text(label,
            style: TextStyle(
                fontSize: 12, color: context.pal.muted, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class SmallIconBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final String? tooltip;
  const SmallIconBtn(
      {super.key, required this.icon, required this.color, this.onTap, this.tooltip});

  @override
  Widget build(BuildContext context) {
    final c = onTap == null ? context.pal.muted : color;
    final btn = Material(
      color: tint(context, c),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: alpha(c, 0.14)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(width: 44, height: 38, child: Icon(icon, color: c, size: 20)),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

/// Шыны тәрізді дөңгелек батырма (басты беттің жоғарғы жағы)
class GlassIconBtn extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final int badge;
  const GlassIconBtn(
      {super.key, required this.icon, this.onTap, this.tooltip, this.badge = 0});

  @override
  State<GlassIconBtn> createState() => _GlassIconBtnState();
}

class _GlassIconBtnState extends State<GlassIconBtn> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final badge = widget.badge;
    final tooltip = widget.tooltip;
    Widget ic = Icon(widget.icon, color: pal.ink, size: 22);
    if (badge > 0) ic = Badge(label: Text('$badge'), child: Wiggle(child: ic));
    final b = LiquidGlass(
      borderRadius: BorderRadius.circular(23),
      blur: 16,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (v) => setState(() => _pressed = v),
          child: SizedBox(width: 46, height: 46, child: Center(child: ic)),
        ),
      ),
    );
    final scaled = AnimatedScale(
      scale: _pressed ? 0.88 : 1,
      duration: Duration(milliseconds: _pressed ? 100 : 420),
      curve: _pressed ? Curves.easeOut : Curves.elasticOut,
      child: b,
    );
    return tooltip == null ? scaled : Tooltip(message: tooltip, child: scaled);
  }
}

/// Градиентті негізгі батырма (жарқыраған көлеңкесімен)
class GradientButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final List<Color> colors;
  final double height;
  const GradientButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.colors = kBrandGradient,
    this.height = 56,
  });

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends _LoopState<GradientButton> {
  bool _pressed = false;

  @override
  Duration get period => const Duration(milliseconds: 3600);

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final colors = w.colors;
    final icon = w.icon;
    final enabled = w.onPressed != null;
    final r = BorderRadius.circular(w.height / 2);
    return AnimatedScale(
      scale: _pressed ? 0.95 : 1,
      duration: Duration(milliseconds: _pressed ? 110 : 450),
      curve: _pressed ? Curves.easeOut : Curves.elasticOut,
      child: Opacity(
      opacity: enabled ? 1 : 0.5,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: alpha(colors[colors.length ~/ 2], 0.4),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                    spreadRadius: -4,
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: r,
            onTap: w.onPressed,
            onHighlightChanged: (v) => setState(() => _pressed = v),
            child: ClipRRect(
              borderRadius: r,
              child: CustomPaint(
              foregroundPainter: enabled ? _SheenPainter(loop, strength: 0.3) : null,
              child: SizedBox(
              height: w.height,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: Colors.white, size: 20),
                    const SizedBox(width: 10),
                  ],
                  Flexible(
                    child: Text(w.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            letterSpacing: -0.2)),
                  ),
                ],
              ),
            ),
            ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// «Аврора» градиентті карточка — жарық дақтары үнемі қозғалып тұрады
class AuroraBox extends StatefulWidget {
  final Widget child;
  final List<Color> colors;
  final List<Color> glows;
  final double radius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool shadow;
  const AuroraBox({
    super.key,
    required this.child,
    this.colors = kAuroraBase,
    this.glows = kAuroraGlows,
    this.radius = 30,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
    this.shadow = true,
  });

  @override
  State<AuroraBox> createState() => _AuroraBoxState();
}

class _AuroraBoxState extends _LoopState<AuroraBox> {
  bool _pressed = false;

  @override
  Duration get period => const Duration(seconds: 14);

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final r = BorderRadius.circular(w.radius);
    final mid = w.colors[w.colors.length ~/ 2];
    return AnimatedScale(
      scale: _pressed ? 0.97 : 1,
      duration: Duration(milliseconds: _pressed ? 120 : 480),
      curve: _pressed ? Curves.easeOut : Curves.elasticOut,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: r,
          boxShadow: w.shadow
              ? [
                  BoxShadow(
                    color: alpha(mid, 0.4),
                    blurRadius: 34,
                    offset: const Offset(0, 16),
                    spreadRadius: -8,
                  ),
                ]
              : null,
        ),
        child: ClipRSuperellipse(
          borderRadius: r,
          child: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _AuroraPainter(loop, w.colors, w.glows)),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: w.onTap,
                  onHighlightChanged:
                      w.onTap == null ? null : (v) => setState(() => _pressed = v),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(painter: _GlassRimPainter(r, true)),
                        ),
                      ),
                      Padding(padding: w.padding, child: w.child),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Беттің жоғарғы жағындағы ақырын жүзетін жарқыл (фон)
class AuroraBackdrop extends StatefulWidget {
  final Widget child;
  final List<Color> colors;
  const AuroraBackdrop(
      {super.key, required this.child, this.colors = const [AppColors.primary, AppColors.violet]});

  @override
  State<AuroraBackdrop> createState() => _AuroraBackdropState();
}

class _AuroraBackdropState extends _LoopState<AuroraBackdrop> {
  @override
  Duration get period => const Duration(seconds: 22);

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 520,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _BackdropPainter(loop, widget.colors, context.pal.dark),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _BackdropPainter extends CustomPainter {
  final Animation<double> t;
  final List<Color> colors;
  final bool dark;
  _BackdropPainter(this.t, this.colors, this.dark) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final a = t.value * 2 * math.pi;
    void blob(Offset c, double r, Color col, double o) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(colors: [alpha(col, o), alpha(col, 0)])
              .createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    final w = size.width;
    blob(Offset(w * (0.05 + 0.18 * math.sin(a)), 40 + 60 * math.cos(a)), w * 0.95, colors[0],
        dark ? 0.24 : 0.15);
    blob(Offset(w * (0.95 - 0.2 * math.cos(a + 1)), 140 + 70 * math.sin(a + 1)), w * 0.85,
        colors[1 % colors.length], dark ? 0.2 : 0.11);
    blob(Offset(w * (0.5 + 0.3 * math.sin(-a * 2)), 320 + 40 * math.cos(a * 2)), w * 0.6,
        AppColors.cyan, dark ? 0.12 : 0.07);
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter old) =>
      old.t != t || old.colors != colors || old.dark != dark;
}

// =====================================================================
// iOS 27 «СҰЙЫҚ ШЫНЫ» (LIQUID GLASS)
// =====================================================================

/// Шыны қарқындылығы: 0 — мөлдір, 1 — күңгірт (iOS 27 баптауындағыдай)
final ValueNotifier<double> glassLevel = ValueNotifier(0.5);

/// Түс қанықтығын көтеретін матрица (шыны артындағы түстер жарқырап көрінеді)
List<double> _saturation(double s) {
  const r = 0.2126, g = 0.7152, b = 0.0722;
  final sr = (1 - s) * r, sg = (1 - s) * g, sb = (1 - s) * b;
  return [
    sr + s, sg, sb, 0, 0, //
    sr, sg + s, sb, 0, 0, //
    sr, sg, sb + s, 0, 0, //
    0, 0, 0, 1, 0, //
  ];
}

/// Сұйық шыны: артындағыны бұлдыратып, түсін қанықтырады, жиегі жарқырайды
class LiquidGlass extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final double blur;
  final Color? tint;
  final bool shadow;
  final bool rim;
  const LiquidGlass({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
    this.blur = 22,
    this.tint,
    this.shadow = true,
    this.rim = true,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.pal.dark;
    return ValueListenableBuilder<double>(
      valueListenable: glassLevel,
      builder: (context, level, _) {
        final base = tint ??
            (dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF));
        final a = tint != null
            ? 1.0
            : (dark ? 0.22 + 0.6 * level : 0.28 + 0.6 * level);
        final fill = tint != null ? base : alpha(base, a);
        final sigma = blur * (0.6 + 0.6 * level);
        return DecoratedBox(
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(borderRadius: borderRadius),
            shadows: shadow
                ? [
                    BoxShadow(
                      color: alpha(Colors.black, dark ? 0.5 : 0.12),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                      spreadRadius: -6,
                    ),
                  ]
                : null,
          ),
          child: ClipRSuperellipse(
            borderRadius: borderRadius,
            child: BackdropFilter(
              filter: ui.ImageFilter.compose(
                outer: ColorFilter.matrix(_saturation(1.8)),
                inner: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.alphaBlend(alpha(Colors.white, dark ? 0.10 : 0.30), fill),
                      fill,
                      fill,
                    ],
                    stops: const [0, 0.45, 1],
                  ),
                ),
                child: rim
                    ? CustomPaint(
                        foregroundPainter: _GlassRimPainter(borderRadius, dark),
                        child: child,
                      )
                    : child,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Шыны жиегіндегі жарық шағылысы (жоғарғы-сол және төменгі-оң бұрыштар)
class _GlassRimPainter extends CustomPainter {
  final BorderRadius radius;
  final bool dark;
  _GlassRimPainter(this.radius, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path =
        RoundedSuperellipseBorder(borderRadius: radius).getOuterPath(rect.deflate(0.6));
    final strong = dark ? 0.42 : 0.95;
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            alpha(Colors.white, strong),
            alpha(Colors.white, strong * 0.18),
            alpha(Colors.white, strong * 0.06),
            alpha(Colors.white, strong * 0.55),
          ],
          stops: const [0, 0.35, 0.65, 1],
        ).createShader(rect),
    );
    // ішкі жұмсақ жарқыл — шыныға «қалыңдық» береді
    canvas.drawPath(
      RoundedSuperellipseBorder(borderRadius: radius).getOuterPath(rect.deflate(2.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3)
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [alpha(Colors.white, dark ? 0.16 : 0.5), alpha(Colors.white, 0)],
          stops: const [0, 0.5],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _GlassRimPainter old) =>
      old.radius != radius || old.dark != dark;
}

/// Төменгі мәзір элементі
class NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badge;
  final Color? color;
  const NavItem(this.icon, this.activeIcon, this.label, {this.badge = 0, this.color});
}

/// iOS 27 стиліндегі сұйық шыны таб-бар:
/// • таңдалған бөлімге шыны «линза» серіппедей сырғып барады және қозғалғанда созылады
/// • саусақпен бар бойымен сырғытып бөлім таңдауға болады (линза «көтеріледі»)
/// • төмен айналдырғанда бар кішірейіп, жазулары жасырылады
class LiquidTabBar extends StatefulWidget {
  final int index;
  final ValueChanged<int> onTap;
  final List<NavItem> items;
  final bool compact;
  const LiquidTabBar({
    super.key,
    required this.index,
    required this.onTap,
    required this.items,
    this.compact = false,
  });

  @override
  State<LiquidTabBar> createState() => _LiquidTabBarState();
}

class _LiquidTabBarState extends State<LiquidTabBar> with TickerProviderStateMixin {
  static const double _h = 64;
  static const _spring = SpringDescription(mass: 1, stiffness: 420, damping: 24);

  late final AnimationController _pos =
      AnimationController.unbounded(vsync: this, value: widget.index.toDouble());
  late final AnimationController _lift =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
  late final AnimationController _mini = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 380), value: widget.compact ? 1 : 0);
  bool _dragging = false;

  void _springTo(double target, [double velocity = 0]) {
    if (reduceMotion(context)) {
      _pos.value = target;
      return;
    }
    _pos.animateWith(SpringSimulation(_spring, _pos.value, target, velocity));
  }

  @override
  void didUpdateWidget(covariant LiquidTabBar old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !_dragging) {
      _springTo(widget.index.toDouble(), _pos.velocity);
    }
    if (old.compact != widget.compact) {
      widget.compact
          ? _mini.animateTo(1, curve: Curves.easeOutCubic)
          : _mini.animateBack(0, curve: Curves.easeOutBack);
    }
  }

  @override
  void dispose() {
    _pos.dispose();
    _lift.dispose();
    _mini.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (i != widget.index) HapticFeedback.selectionClick();
    widget.onTap(i);
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final n = widget.items.length;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
        child: AnimatedBuilder(
          animation: _mini,
          builder: (context, child) {
            final k = _mini.value;
            return Transform.translate(
              offset: Offset(0, 6 * k),
              child: Transform.scale(
                scale: 1 - 0.1 * k,
                alignment: Alignment.bottomCenter,
                child: child,
              ),
            );
          },
          child: SizedBox(
            height: _h,
            child: LiquidGlass(
              borderRadius: BorderRadius.circular(_h / 2),
              blur: 24,
              child: LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth / n;
                  return GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragStart: (d) {
                      _dragging = true;
                      _pos.stop();
                      _lift.forward();
                      _pos.value = (d.localPosition.dx / w - 0.5).clamp(0.0, n - 1.0);
                    },
                    onHorizontalDragUpdate: (d) {
                      _pos.value = (_pos.value + d.delta.dx / w).clamp(0.0, n - 1.0);
                    },
                    onHorizontalDragEnd: (d) {
                      _dragging = false;
                      _lift.reverse();
                      final target = _pos.value.round();
                      _springTo(target.toDouble(), d.velocity.pixelsPerSecond.dx / w);
                      _select(target);
                    },
                    onHorizontalDragCancel: () {
                      _dragging = false;
                      _lift.reverse();
                      _springTo(widget.index.toDouble());
                    },
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_pos, _lift, _mini]),
                      builder: (context, _) {
                        final p = _pos.value;
                        final lift = Curves.easeOut.transform(_lift.value);
                        // қозғалыс жылдамдығына қарай линза созылады (сұйық әсер)
                        final stretch = _dragging ? 0.0 : (_pos.velocity.abs() / 14).clamp(0.0, 0.32);
                        final lensW = (w - 6) * (1 + stretch + 0.14 * lift);
                        final lensH = (_h - 10) * (1 - stretch * 0.35 + 0.12 * lift);
                        final cx = p * w + w / 2;
                        final accent = widget.items[widget.index].color ?? AppColors.primary;
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              left: cx - lensW / 2,
                              top: (_h - lensH) / 2,
                              width: lensW,
                              height: lensH,
                              child: _Lens(lift: lift, accent: accent),
                            ),
                            Row(
                              children: [
                                for (var i = 0; i < n; i++)
                                  Expanded(
                                    child: _TabItem(
                                      item: widget.items[i],
                                      on: (1 - (p - i).abs()).clamp(0.0, 1.0),
                                      mini: _mini.value,
                                      ink: pal.ink,
                                      onTap: () => _select(i),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Таңдалған бөлімнің артындағы шыны линза
class _Lens extends StatelessWidget {
  final double lift;
  final Color accent;
  const _Lens({required this.lift, required this.accent});

  @override
  Widget build(BuildContext context) {
    final dark = context.pal.dark;
    final fill = dark
        ? Color.lerp(alpha(Colors.white, 0.14), alpha(Colors.white, 0.22), lift)!
        : Color.lerp(alpha(Colors.black, 0.07), alpha(Colors.white, 0.75), lift)!;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: fill,
        shape: StadiumBorder(
          side: BorderSide(
            color: alpha(Colors.white, dark ? 0.18 + 0.3 * lift : 0.4 + 0.5 * lift),
            width: 1 + lift * 0.6,
          ),
        ),
        shadows: [
          BoxShadow(
            color: alpha(dark ? Colors.black : accent, 0.12 + 0.18 * lift),
            blurRadius: 10 + 14 * lift,
            offset: Offset(0, 2 + 6 * lift),
          ),
        ],
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  final NavItem item;
  final double on;
  final double mini;
  final Color ink;
  final VoidCallback onTap;
  const _TabItem({
    required this.item,
    required this.on,
    required this.mini,
    required this.ink,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.pal.dark;
    final accent = item.color ?? (dark ? AppColors.mint : AppColors.primary);
    final rest = item.color ?? ink;
    final color = Color.lerp(rest, accent, on)!;
    Widget icon = Icon(on > 0.5 ? item.activeIcon : item.icon, size: 24, color: color);
    if (item.badge > 0) {
      icon = Badge(
        label: Text('${item.badge}'),
        offset: const Offset(8, -6),
        child: icon,
      );
    }
    final labelK = (1 - mini).clamp(0.0, 1.0);
    return Semantics(
      button: true,
      selected: on > 0.5,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.translate(
              offset: Offset(0, 7 * mini),
              child: Transform.scale(scale: 1 + 0.08 * on + 0.06 * mini, child: icon),
            ),
            SizedBox(height: 2 * labelK),
            ClipRect(
              child: Align(
                heightFactor: labelK,
                child: Opacity(
                  opacity: labelK,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: TextStyle(
                      fontSize: 10.5,
                      letterSpacing: -0.1,
                      fontWeight: on > 0.5 ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget infoRow(BuildContext context, String label, String value,
    {Color? color, bool bold = false}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: context.pal.muted)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(value,
              textAlign: TextAlign.end,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w700,
                  fontSize: bold ? 16 : 14,
                  color: color)),
        ),
      ],
    ),
  );
}

// =====================================================================
// ДИАГРАММАЛАР (қосымша кітапханасыз)
// =====================================================================
/// Бет көрінген сәтте бір рет «өсу» анимациясын қосады (диаграммалар үшін)
mixin _ShowOnce<T extends StatefulWidget> on State<T> {
  bool shown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (shown) return;
    if (reduceMotion(context)) {
      shown = true;
      return;
    }
    if (!TickerMode.valuesOf(context).enabled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !shown) setState(() => shown = true);
    });
  }
}

fl.FlTitlesData _noTitles() => const fl.FlTitlesData(show: false);

Color _tipBg(BuildContext context) =>
    context.pal.dark ? const Color(0xF22C2C2E) : const Color(0xF21C1C1E);

/// Бағанды диаграмма (fl_chart): градиентті бағандар, өсу анимациясы, басқанда мән көрсетіледі
class BarChart extends StatefulWidget {
  final List<SeriesPoint> data;
  final Color colorA;
  final Color colorB;
  final bool showB;
  final double height;
  const BarChart(
      {super.key,
      required this.data,
      required this.colorA,
      required this.colorB,
      this.showB = true,
      this.height = 150});

  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> with _ShowOnce<BarChart> {
  @override
  Widget build(BuildContext context) {
    final w = widget;
    final pal = context.pal;
    final data = w.data;
    var maxV = 0.0;
    for (final p in data) {
      maxV = math.max(maxV, math.max(p.a, w.showB ? p.b : 0.0));
    }
    final top = maxV <= 0 ? 1.0 : maxV * 1.12;
    final every = math.max(1, (data.length / 7).ceil());
    final barW = (data.length <= 7 ? 13.0 : data.length <= 14 ? 8.0 : 4.5) * (w.showB ? 0.85 : 1.2);

    fl.BarChartRodData rod(double v, Color c) => fl.BarChartRodData(
          toY: shown ? v : 0,
          width: barW,
          borderRadius: BorderRadius.vertical(
              top: Radius.circular(barW / 2), bottom: const Radius.circular(2)),
          gradient: LinearGradient(
            colors: [darken(c, 0.05), lighten(c, 0.35)],
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
          ),
          backDrawRodData: fl.BackgroundBarChartRodData(
            show: data.length <= 10,
            toY: top,
            color: alpha(pal.ink, pal.dark ? 0.06 : 0.035),
          ),
        );

    return SizedBox(
      height: w.height,
      child: fl.BarChart(
        fl.BarChartData(
          minY: 0,
          maxY: top,
          alignment: fl.BarChartAlignment.spaceAround,
          borderData: fl.FlBorderData(show: false),
          gridData: fl.FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: top / 3,
            getDrawingHorizontalLine: (_) =>
                fl.FlLine(color: pal.border, strokeWidth: 0.8, dashArray: const [3, 5]),
          ),
          titlesData: fl.FlTitlesData(
            leftTitles: const fl.AxisTitles(),
            rightTitles: const fl.AxisTitles(),
            topTitles: const fl.AxisTitles(),
            bottomTitles: fl.AxisTitles(
              sideTitles: fl.SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i < 0 || i >= data.length || i % every != 0) {
                    return const SizedBox.shrink();
                  }
                  return fl.SideTitleWidget(
                    meta: meta,
                    space: 6,
                    child: Text(data[i].label,
                        style: TextStyle(
                            fontSize: 10.5, color: pal.muted, fontWeight: FontWeight.w500)),
                  );
                },
              ),
            ),
          ),
          barTouchData: fl.BarTouchData(
            touchTooltipData: fl.BarTouchTooltipData(
              getTooltipColor: (_) => _tipBg(context),
              tooltipBorderRadius: BorderRadius.circular(12),
              tooltipPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItem: (group, gi, rod, ri) => fl.BarTooltipItem(
                '${data[group.x].label}\n',
                const TextStyle(
                    fontFamily: kFont, color: Colors.white70, fontSize: 11, height: 1.4),
                children: [
                  TextSpan(
                    text: tg(rod.toY),
                    style: const TextStyle(
                        fontFamily: kDisplay,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < data.length; i++)
              fl.BarChartGroupData(
                x: i,
                barsSpace: 3,
                barRods: [
                  rod(data[i].a, w.colorA),
                  if (w.showB) rod(data[i].b, w.colorB),
                ],
              ),
          ],
        ),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutBack,
      ),
    );
  }
}

/// Сызықтық диаграмма (fl_chart): тегіс қисық, жарқыраған сызық, градиентті аймақ
class LineChart extends StatefulWidget {
  final List<double> values;
  final Color color;
  final double? threshold;
  final double height;
  const LineChart(
      {super.key, required this.values, required this.color, this.threshold, this.height = 90});

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart> with _ShowOnce<LineChart> {
  @override
  Widget build(BuildContext context) {
    final w = widget;
    final pal = context.pal;
    final v = w.values;
    if (v.length < 2) return SizedBox(height: w.height);
    var maxV = w.threshold ?? 0.0;
    for (final x in v) {
      maxV = math.max(maxV, x);
    }
    maxV = maxV <= 0 ? 1.0 : maxV * 1.2;
    final t = w.threshold;
    final last = v.length - 1;

    return SizedBox(
      height: w.height,
      child: fl.LineChart(
        fl.LineChartData(
          minX: 0,
          maxX: last.toDouble(),
          minY: 0,
          maxY: maxV,
          gridData: const fl.FlGridData(show: false),
          borderData: fl.FlBorderData(show: false),
          titlesData: _noTitles(),
          extraLinesData: t != null && t > 0
              ? fl.ExtraLinesData(horizontalLines: [
                  fl.HorizontalLine(
                    y: t,
                    color: alpha(AppColors.warn, 0.85),
                    strokeWidth: 1.4,
                    dashArray: const [6, 5],
                  ),
                ])
              : null,
          lineTouchData: fl.LineTouchData(
            touchTooltipData: fl.LineTouchTooltipData(
              getTooltipColor: (_) => _tipBg(context),
              tooltipBorderRadius: BorderRadius.circular(12),
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  fl.LineTooltipItem(
                    fmtQty(s.y),
                    const TextStyle(
                        fontFamily: kDisplay,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            fl.LineChartBarData(
              spots: [for (var i = 0; i < v.length; i++) fl.FlSpot(i.toDouble(), shown ? v[i] : 0)],
              isCurved: true,
              curveSmoothness: 0.32,
              preventCurveOverShooting: true,
              color: w.color,
              barWidth: 3,
              isStrokeCapRound: true,
              shadow: Shadow(color: alpha(w.color, 0.45), blurRadius: 10, offset: const Offset(0, 5)),
              dotData: fl.FlDotData(
                show: true,
                checkToShowDot: (spot, _) => spot.x == last,
                getDotPainter: (s, p, b, i) => fl.FlDotCirclePainter(
                  radius: 5,
                  color: w.color,
                  strokeWidth: 3,
                  strokeColor: pal.card,
                ),
              ),
              belowBarData: fl.BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [alpha(w.color, 0.32), alpha(w.color, 0)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeOutCubic,
      ),
    );
  }
}

/// KPI карточкасындағы шағын тренд сызығы (соңғы 7 күн)
class Sparkline extends StatefulWidget {
  final List<double> values;
  final Color color;
  const Sparkline({super.key, required this.values, required this.color});

  @override
  State<Sparkline> createState() => _SparklineState();
}

class _SparklineState extends State<Sparkline> with _ShowOnce<Sparkline> {
  @override
  Widget build(BuildContext context) {
    final v = widget.values;
    final c = widget.color;
    var maxV = 0.0;
    for (final x in v) {
      maxV = math.max(maxV, x);
    }
    maxV = maxV <= 0 ? 1.0 : maxV * 1.15;
    final last = v.length - 1;
    return IgnorePointer(
      child: fl.LineChart(
        fl.LineChartData(
          minX: 0,
          maxX: last.toDouble(),
          minY: 0,
          maxY: maxV,
          gridData: const fl.FlGridData(show: false),
          borderData: fl.FlBorderData(show: false),
          titlesData: _noTitles(),
          lineTouchData: const fl.LineTouchData(enabled: false),
          lineBarsData: [
            fl.LineChartBarData(
              spots: [
                for (var i = 0; i < v.length; i++)
                  fl.FlSpot(i.toDouble(), shown ? math.max(0, v[i]) : 0),
              ],
              isCurved: true,
              curveSmoothness: 0.35,
              preventCurveOverShooting: true,
              color: c,
              barWidth: 2.4,
              isStrokeCapRound: true,
              dotData: fl.FlDotData(
                show: true,
                checkToShowDot: (spot, _) => spot.x == last,
                getDotPainter: (s, p, b, i) =>
                    fl.FlDotCirclePainter(radius: 3.2, color: c, strokeWidth: 0),
              ),
              belowBarData: fl.BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [alpha(c, 0.28), alpha(c, 0)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
        duration: const Duration(milliseconds: 1100),
        curve: Curves.easeOutCubic,
      ),
    );
  }
}

/// Градиентті прогресс-жолақ (тауар қалдығы үшін)
class GradientBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;
  const GradientBar({super.key, required this.value, required this.color, this.height = 7});

  @override
  Widget build(BuildContext context) {
    final f = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: ColoredBox(color: context.pal.field)),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: f),
              duration: reduceMotion(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, x, _) => FractionallySizedBox(
                widthFactor: x,
                heightFactor: 1,
                alignment: Alignment.centerLeft,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(height),
                    gradient: LinearGradient(colors: [lighten(color, 0.35), color]),
                    boxShadow: [BoxShadow(color: alpha(color, 0.45), blurRadius: 6)],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// НЕГІЗГІ ЭКРАН (төменгі мәзір)
// =====================================================================
class MainScreen extends StatefulWidget {
  final InventoryStore store;
  const MainScreen({super.key, required this.store});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

const int kAiTab = 5;

/// ЖИ бөлімін ашу (қажет болса сұрақпен бірге)
void openAi(BuildContext context, InventoryStore store, [String? question]) {
  Navigator.of(context).popUntil((r) => r.isFirst);
  store.tabRequest.value = kAiTab;
  if (question != null) store.aiRequest.value = question;
}

class _MainScreenState extends State<MainScreen> with SingleTickerProviderStateMixin {
  int _index = 0;
  bool _compact = false;

  /// Төмен айналдырғанда таб-бар кішірейеді, жоғары айналдырғанда қайта үлкейеді
  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final c = n.direction == ScrollDirection.reverse
        ? true
        : n.direction == ScrollDirection.forward
            ? false
            : _compact;
    if (c != _compact) setState(() => _compact = c);
    return false;
  }

  /// Бөлімдер ауысқанда жаңа бет ақырын жылжып, жарқырап шығады
  late final AnimationController _tab =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  late final Animation<double> _tabCurve =
      CurvedAnimation(parent: _tab, curve: Curves.easeOutCubic);
  late final Animation<Offset> _tabSlide =
      Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(_tabCurve);

  void _go(int i) {
    if (i == _index) return;
    setState(() {
      _index = i;
      _compact = false;
    });
    if (!reduceMotion(context)) _tab.forward(from: 0);
  }

  void _onTabRequest() {
    final t = widget.store.tabRequest.value;
    if (t == null) return;
    widget.store.tabRequest.value = null;
    if (mounted) _go(t);
  }

  @override
  void initState() {
    super.initState();
    widget.store.tabRequest.addListener(_onTabRequest);
  }

  @override
  void dispose() {
    widget.store.tabRequest.removeListener(_onTabRequest);
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final lowCount = store.lowStock.length;
        return PopScope(
          canPop: _index == 0,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _go(0);
          },
          child: Scaffold(
            // мазмұн шыны таб-бардың астынан өтеді — шыны оны бұлдыратып көрсетеді
            extendBody: true,
            body: NotificationListener<UserScrollNotification>(
              onNotification: _onScroll,
              child: FadeTransition(
              opacity: _tabCurve,
              child: SlideTransition(
                position: _tabSlide,
                child: IndexedStack(
                  index: _index,
                  children: [
                    DashboardPage(store: store, goTo: _go),
                    ProductsPage(store: store),
                    SalePage(store: store),
                    HistoryPage(store: store),
                    ReportsPage(store: store),
                    AiPage(store: store),
                  ].indexed
                      // көрінбейтін бөлімдердің анимациясы тоқтап тұрады (батарея үнемі)
                      .map((e) => TickerMode(enabled: e.$1 == _index, child: e.$2))
                      .toList(),
                ),
              ),
            ),
            ),
            bottomNavigationBar: LiquidTabBar(
              index: _index,
              onTap: _go,
              compact: _compact,
              items: [
                const NavItem(CupertinoIcons.house, CupertinoIcons.house_fill, 'Басты'),
                NavItem(CupertinoIcons.cube_box, CupertinoIcons.cube_box_fill, 'Тауарлар',
                    badge: lowCount),
                const NavItem(CupertinoIcons.cart, CupertinoIcons.cart_fill, 'Касса'),
                const NavItem(CupertinoIcons.clock, CupertinoIcons.clock_fill, 'Тарих'),
                const NavItem(CupertinoIcons.chart_bar, CupertinoIcons.chart_bar_fill, 'Есептер'),
                const NavItem(CupertinoIcons.sparkles, CupertinoIcons.sparkles, 'ЖИ',
                    color: AppColors.violet),
              ],
            ),
          ),
        );
      },
    );
  }
}

// =====================================================================
// 1. БАСТЫ БЕТ
// =====================================================================
class DashboardPage extends StatelessWidget {
  final InventoryStore store;
  final ValueChanged<int> goTo;
  const DashboardPage({super.key, required this.store, required this.goTo});

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final isEmpty = store.products.isEmpty;
    final alerts = store.alerts;
    final low = store.lowStock;
    final today = store.stats(from: daysAgo(0));
    final week = store.stats(from: daysAgo(6));
    final days7 = [for (var i = 6; i >= 0; i--) store.stats(from: daysAgo(i), to: daysAgo(i - 1))];
    final tips = isEmpty ? <Tip>[] : store.tips;
    final recent = store.operations.reversed.take(5).toList();

    return Scaffold(
      body: AuroraBackdrop(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding:
                EdgeInsets.fromLTRB(16, 10, 16, 28 + MediaQuery.paddingOf(context).bottom),
            children: staggered([
              _header(context, alerts.length),
              const SizedBox(height: 18),
              _hero(context),
              const SizedBox(height: 16),
              _quickActions(context),
              const SizedBox(height: 14),
              _tools(context),
              if (isEmpty) ...[
                const SizedBox(height: 16),
                _onboarding(context),
              ] else ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: KpiTile(
                        icon: Icons.payments_rounded,
                        color: AppColors.primary,
                        label: 'Бүгінгі түсім',
                        amount: today.revenue,
                        trend: [for (final d in days7) d.revenue.toDouble()],
                        sub: '${today.sales} сату',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: KpiTile(
                        icon: Icons.savings_rounded,
                        color: AppColors.violet,
                        label: 'Бүгінгі пайда',
                        amount: today.profit,
                        trend: [for (final d in days7) d.profit.toDouble()],
                        sub: 'маржа ${today.margin.round()}%',
                      ),
                    ),
                  ],
                ),
                const SectionTitle('ЖИ шолуы',
                    icon: Icons.auto_awesome_rounded, color: AppColors.violet),
                AiBriefCard(store: store),
                if (tips.isNotEmpty) ...[
                  const SectionTitle('Ақылды кеңестер', icon: Icons.lightbulb_rounded),
                  _tipsCard(context, tips),
                ],
                SectionTitle(
                  'Қор жағдайы',
                  trailing: low.isEmpty
                      ? null
                      : TextButton(
                          onPressed: () => push(context, ReorderPage(store: store)),
                          child: const Text('Тапсырыс тізімі'),
                        ),
                ),
                low.isEmpty ? _allGood(context) : _lowCard(context, low),
                SectionTitle(
                  'Соңғы 7 күн',
                  trailing: TextButton(onPressed: () => goTo(4), child: const Text('Есептер')),
                ),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Сатылым',
                                    style: TextStyle(color: pal.muted, fontSize: 12)),
                                Text(tg(week.revenue),
                                    style: const TextStyle(
                                        fontSize: 22, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('Пайда', style: TextStyle(color: pal.muted, fontSize: 12)),
                              Text(tg(week.profit),
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.violet)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      BarChart(
                        data: store.series(days: 7),
                        colorA: AppColors.primary,
                        colorB: AppColors.info,
                        height: 140,
                      ),
                      const SizedBox(height: 8),
                      const Row(
                        children: [
                          LegendDot(AppColors.primary, 'Сатылым'),
                          SizedBox(width: 14),
                          LegendDot(AppColors.info, 'Сатып алу'),
                        ],
                      ),
                    ],
                  ),
                ),
                SectionTitle(
                  'Соңғы операциялар',
                  trailing: TextButton(onPressed: () => goTo(3), child: const Text('Барлығы')),
                ),
                if (recent.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: Text('Әзірге операциялар жоқ', style: TextStyle(color: pal.muted)),
                    ),
                  ),
                ...recent.map((o) => OperationTile(store: store, op: o)),
                const SizedBox(height: 8),
                _aiCard(context),
              ],
              if (isEmpty) ...[
                const SizedBox(height: 14),
                _aiCard(context),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, int alertCount) {
    final pal = context.pal;
    final first = RegExp(r'[\p{L}\p{N}]', unicode: true).firstMatch(store.shopName);
    final letter = first == null ? 'S' : first.group(0)!.toUpperCase();
    return Row(
      children: [
        Tooltip(
          message: 'Жеке кабинет',
          child: GestureDetector(
          onTap: () => push(context, ProfilePage(store: store)),
          child: Container(
          width: 50,
          height: 50,
          padding: const EdgeInsets.all(2.5),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(
              colors: [AppColors.mint, AppColors.cyan, AppColors.violet, AppColors.mint],
            ),
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: pal.card),
            child: Text(letter,
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700, color: pal.ink)),
          ),
        ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(greeting(),
                  style: TextStyle(
                      color: pal.muted, fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 1),
              Text(store.shopName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontFamily: kDisplay,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.7)),
            ],
          ),
        ),
        GlassIconBtn(
          icon: CupertinoIcons.bell_fill,
          tooltip: 'Хабарламалар',
          badge: alertCount,
          onTap: () => showAlertsSheet(context, store),
        ),
        const SizedBox(width: 8),
        GlassIconBtn(
          icon: CupertinoIcons.gear_alt_fill,
          tooltip: 'Баптаулар',
          onTap: () => push(context, SettingsPage(store: store)),
        ),
      ],
    );
  }

  Widget _hero(BuildContext context) {
    final profit = store.totalValue - store.totalCost;
    final margin = store.totalValue > 0 ? (profit / store.totalValue * 100).round() : null;
    final white70 = alpha(Colors.white, 0.75);
    Widget mini(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(label,
                    maxLines: 1,
                    style: TextStyle(
                        color: white70, fontSize: 11.5, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        letterSpacing: -0.3)),
              ),
            ],
          ),
        );
    Widget divider() => Container(
          width: 1,
          height: 30,
          margin: const EdgeInsets.symmetric(horizontal: 10),
          color: alpha(Colors.white, 0.18),
        );

    return AuroraBox(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: alpha(Colors.white, 0.18),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: alpha(Colors.white, 0.24)),
                ),
                child: const Icon(Icons.storefront_rounded, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('Smart Inventory',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        letterSpacing: -0.2)),
              ),
              Material(
                color: alpha(Colors.white, 0.16),
                shape: StadiumBorder(side: BorderSide(color: alpha(Colors.white, 0.24))),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => showHelp(context),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.help_outline_rounded, color: Colors.white, size: 16),
                        SizedBox(width: 4),
                        Text('Көмек',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Flexible(
                child: Text('Қордың жалпы құны',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: alpha(Colors.white, 0.82),
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ),
              if (margin != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: alpha(Colors.white, 0.16),
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(color: alpha(Colors.white, 0.2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.trending_up_rounded, color: AppColors.mint, size: 14),
                      const SizedBox(width: 4),
                      Text('маржа $margin%',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: CountUp(
                value: store.totalValue,
                duration: const Duration(milliseconds: 1800),
                style: const TextStyle(
                    fontFamily: kDisplay,
                    color: Colors.white,
                    fontSize: 42,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.4))
                .withMotion(
                  context,
                  (w) => w
                      .animate(onPlay: (c) => c.repeat())
                      .shimmer(delay: 3500.ms, duration: 1700.ms, color: const Color(0xFFB8FFE6)),
                ),
          ),
          const SizedBox(height: 16),
          LiquidGlass(
            borderRadius: BorderRadius.circular(20),
            blur: 12,
            shadow: false,
            tint: alpha(Colors.white, 0.12),
            child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                mini('Өзіндік құны', tg(store.totalCost)),
                divider(),
                mini('Күтілетін пайда', tg(profit)),
                divider(),
                mini('Тауар / санат',
                    '${store.products.length} / ${store.categories.length}'),
              ],
            ),
          ),
          ),
        ],
      ),
    );
  }

  Widget _quickActions(BuildContext context) {
    var n = 0;
    Widget tile(IconData icon, String label, Color color, VoidCallback onTap) {
      final k = n++;
      return Expanded(
        child: AppCard(
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 12),
          child: Column(
            children: [
              GradientIcon(icon, color, size: 22, box: 48).withMotion(
                context,
                (w) => w
                    .animate(delay: (450 + 110 * k).ms)
                    .scaleXY(begin: 0.2, end: 1, duration: 1000.ms, curve: Curves.elasticOut)
                    .rotate(begin: -0.12, end: 0, duration: 800.ms, curve: Curves.easeOutBack),
              ),
              const SizedBox(height: 10),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 12.5, letterSpacing: -0.2)),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        tile(Icons.point_of_sale_rounded, 'Сату', AppColors.info, () => goTo(2)),
        const SizedBox(width: 10),
        tile(Icons.south_west_rounded, 'Кіріс', AppColors.primary,
            () => pickProductForOperation(context, store, true)),
        const SizedBox(width: 10),
        tile(Icons.north_east_rounded, 'Шығыс', AppColors.danger,
            () => pickProductForOperation(context, store, false)),
        const SizedBox(width: 10),
        tile(Icons.add_box_rounded, 'Жаңа тауар', AppColors.violet,
            () => openProductForm(context, store, null)),
      ],
    );
  }

  Widget _tools(BuildContext context) {
    Widget chip(IconData i, String t, VoidCallback f) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ActionChip(
            avatar: Icon(i, size: 18, color: AppColors.primary),
            label: Text(t),
            onPressed: f,
          ),
        );
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip(Icons.fact_check_rounded, 'Түгендеу',
              () => push(context, StocktakePage(store: store))),
          chip(Icons.playlist_add_check_rounded, 'Тапсырыс тізімі',
              () => push(context, ReorderPage(store: store))),
          chip(Icons.folder_open_rounded, 'Санаттар',
              () => push(context, CategoriesPage(store: store))),
          chip(Icons.auto_awesome_rounded, 'ЖИ көмекші',
              () => openAi(context, store)),
          chip(Icons.help_outline_rounded, 'Нұсқаулық', () => showHelp(context)),
        ],
      ),
    );
  }

  Widget _onboarding(BuildContext context) {
    final pal = context.pal;
    final hasCat = store.categories.isNotEmpty;

    Widget step(int n, String title, String sub, bool done, bool active) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done
                    ? AppColors.primary
                    : active
                        ? tint(context, AppColors.primary)
                        : pal.subtle,
              ),
              child: Center(
                child: done
                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                    : Text('$n',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: active ? AppColors.primary : pal.muted)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          decoration: done ? TextDecoration.lineThrough : null,
                          color: done ? pal.muted : null)),
                  Text(sub, style: TextStyle(fontSize: 12, color: pal.muted)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Бастау үшін 3 қарапайым қадам',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Қойманы бірнеше минутта іске қосыңыз.', style: TextStyle(color: pal.muted)),
          const SizedBox(height: 18),
          step(1, 'Санат қосу', 'Мысалы: «Сусындар», «Нан өнімдері»', hasCat, !hasCat),
          step(2, 'Тауар қосу', 'Атауы, бағасы, қанша бар екені', false, hasCat),
          step(3, 'Сату / кіріс жазу', 'Касса арқылы сатыңыз — қалдық өзі азаяды', false,
              false),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.add_rounded),
              label: const Text('Бірінші тауарды қосу'),
              onPressed: () => openProductForm(context, store, null),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text('Үлгі деректермен танысу'),
              onPressed: () {
                store.loadDemo();
                toast(context, 'Үлгі деректер жүктелді. Қолданбаны еркін сынаңыз!');
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _tipsCard(BuildContext context, List<Tip> tips) {
    final pal = context.pal;
    return AppCard(
      padding: const EdgeInsets.all(6),
      child: Column(
        children: [
          for (final t in tips.take(4))
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: t.product == null ? null : () => openProduct(context, store, t.product!),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBubble(t.icon, t.color, size: 18, pad: 8),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(t.text,
                            style: const TextStyle(
                                height: 1.35, fontWeight: FontWeight.w600, fontSize: 13.5)),
                      ),
                    ),
                    if (t.product != null)
                      Icon(Icons.chevron_right_rounded, color: pal.muted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _lowCard(BuildContext context, List<Product> low) {
    final pal = context.pal;
    return AppCard(
      borderColor: alpha(AppColors.warn, 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GradientIcon(Icons.warning_amber_rounded, AppColors.warn, size: 16, box: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Аз қалған тауарлар (${low.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15.5, letterSpacing: -0.3)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final p in low.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                color: pal.subtle,
                radius: 14,
                padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                onTap: () => openProduct(context, store, p),
                child: Row(
                  children: [
                    ProductAvatar(store: store, product: p, size: 38),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(_lowLine(p),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: stockStatus(p).color,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: () => openOperation(context, store, p, true,
                          qty: store.suggestedOrder(p)),
                      style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          visualDensity: VisualDensity.compact),
                      child: const Text('+ Кіріс'),
                    ),
                  ],
                ),
              ),
            ),
          if (low.length > 5)
            TextButton(
              onPressed: () => goTo(1),
              child: Text('Тағы ${low.length - 5} тауар →'),
            ),
        ],
      ),
    );
  }

  String _lowLine(Product p) {
    final d = store.daysLeft(p);
    final base = p.isOut
        ? 'Таусылды!'
        : 'Қалды: ${fmtQty(p.quantity)} ${p.unit} • шек ${fmtQty(p.minStock)}';
    return d != null && !p.isOut ? '$base • ≈${d.floor()} күн' : base;
  }

  Widget _allGood(BuildContext context) {
    final pal = context.pal;
    return AppCard(
      child: Row(
        children: [
          const GradientIcon(Icons.check_rounded, AppColors.primary, size: 22, box: 42),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Бәрі жақсы!',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15.5, letterSpacing: -0.3)),
                const SizedBox(height: 2),
                Text('Барлық тауардың қоры жеткілікті.',
                    style: TextStyle(color: pal.muted, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _aiCard(BuildContext context) {
    return AuroraBox(
      colors: kAiGradient,
      glows: kAiGlows,
      radius: 26,
      padding: const EdgeInsets.all(18),
      onTap: () => openAi(context, store),
      child: Row(
        children: [
          Pulse(
            scale: 1.12,
            child: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: alpha(Colors.white, 0.18),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: alpha(Colors.white, 0.26)),
              ),
              child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 24),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ЖИ көмекшіге жазыңыз',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        letterSpacing: -0.3)),
                const SizedBox(height: 3),
                Text('«Коладан 3 дана саттым», «Нені тапсырыс берейін?»...',
                    style: TextStyle(
                        color: alpha(Colors.white, 0.85), fontSize: 12.5, height: 1.3)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(shape: BoxShape.circle, color: alpha(Colors.white, 0.2)),
            child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
          ),
        ],
      ),
    );
  }
}

void openProduct(BuildContext context, InventoryStore store, Product p) =>
    push(context, ProductDetailPage(store: store, productId: p.id));

// =====================================================================
// ХАБАРЛАМАЛАР ЖӘНЕ КӨМЕК
// =====================================================================
void showAlertsSheet(BuildContext context, InventoryStore store) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) {
      final alerts = store.alerts;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text('Хабарламалар (${alerts.length})',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            ),
            if (alerts.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 30),
                child: EmptyState(
                  icon: Icons.notifications_off_rounded,
                  title: 'Хабарлама жоқ',
                  subtitle: 'Барлық тауардың қоры мен мерзімі қалыпты.',
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: alerts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final a = alerts[i];
                    return AppCard(
                      color: ctx.pal.subtle,
                      padding: const EdgeInsets.all(12),
                      onTap: () {
                        Navigator.pop(ctx);
                        openProduct(context, store, a.product);
                      },
                      child: Row(
                        children: [
                          IconBubble(a.icon, a.color),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a.product.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(a.title,
                                    style: TextStyle(
                                        color: a.color,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5)),
                                Text(a.subtitle,
                                    style: TextStyle(color: ctx.pal.muted, fontSize: 12)),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: ctx.pal.muted),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      );
    },
  );
}

void showHelp(BuildContext context) {
  final pal = context.pal;
  Widget step(IconData i, Color c, String t, String s) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBubble(i, c, size: 20, pad: 9, circle: false),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(s, style: TextStyle(color: pal.muted, height: 1.35)),
                ],
              ),
            ),
          ],
        ),
      );

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Қолданбаны қалай қолдану керек?',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 18),
          step(Icons.inventory_2_rounded, AppColors.primary, '1. Тауар қосыңыз',
              '«Тауарлар» → «Тауар қосу». Атауын, санатын, бағасын, қалдығын және «аз қалу шегін» жазыңыз.'),
          step(Icons.point_of_sale_rounded, AppColors.info, '2. Кассада сатыңыз',
              'Тауарды басып себетке салыңыз, «Сатуды растау» басыңыз. Қалдық өзі азаяды, чек шығады.'),
          step(Icons.swap_vert_rounded, AppColors.primary, '3. Кіріс / Шығыс',
              'Тауар келсе «+», бүлінсе немесе қайтарылса «−» батырмасын басыңыз.'),
          step(Icons.notifications_rounded, AppColors.warn, '4. Ескертулерді қадағалаңыз',
              '🔔 белгісі аз қалған, таусылған, мерзімі өтетін және сатылмай жатқан тауарларды көрсетеді.'),
          step(Icons.insights_rounded, AppColors.violet, '5. Есептерді қараңыз',
              'Түсім, пайда, маржа, ең көп сатылатын тауарлар, ABC талдау және тапсырыс тізімі.'),
          step(Icons.undo_rounded, AppColors.danger, '6. Қателессеңіз',
              'Операциядан кейін «Болдырмау» басыңыз немесе «Тарих»-тан операцияны ашып жойыңыз.'),
          step(Icons.fact_check_rounded, AppColors.info, '7. Түгендеу',
              'Тауарды нақты санап, санын енгізіңіз — айырмашылық бір батырмамен түзетіледі.'),
          step(Icons.backup_rounded, AppColors.pink, '8. Резервтік көшірме',
              '«Баптаулар» бөлімінен деректердің көшірмесін алып, өзіңізге жіберіп қойыңыз.'),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Түсінікті'),
            ),
          ),
        ],
      ),
    ),
  );
}

// =====================================================================
// 2. ТАУАРЛАР БЕТІ
// =====================================================================
enum StockFilter { all, low, out, expiring, favorite }

enum ProductSort {
  name('Атауы бойынша (А→Я)'),
  qtyAsc('Қалдығы: аз → көп'),
  qtyDesc('Қалдығы: көп → аз'),
  value('Қор құны бойынша'),
  daysLeft('Тез таусылатындар алдымен'),
  newest('Жаңа қосылғандар');

  const ProductSort(this.label);
  final String label;
}

class ProductsPage extends StatefulWidget {
  final InventoryStore store;
  const ProductsPage({super.key, required this.store});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final _search = TextEditingController();
  String _query = '';
  StockFilter _filter = StockFilter.all;
  String? _cat;
  ProductSort _sort = ProductSort.name;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _match(Product p, StockFilter f) => switch (f) {
        StockFilter.all => true,
        StockFilter.low => p.isLow,
        StockFilter.out => p.isOut,
        StockFilter.expiring => (p.expiryDays ?? 9999) <= 7,
        StockFilter.favorite => p.favorite,
      };

  List<Product> _items() {
    final s = widget.store;
    final q = _query.trim().toLowerCase();
    final list = s.products.where((p) {
      if (q.isNotEmpty &&
          !(p.name.toLowerCase().contains(q) ||
              p.sku.toLowerCase().contains(q) ||
              p.description.toLowerCase().contains(q) ||
              s.categoryName(p.categoryId).toLowerCase().contains(q))) {
        return false;
      }
      if (_cat != null && p.categoryId != _cat) return false;
      return _match(p, _filter);
    }).toList();

    final dl = _sort == ProductSort.daysLeft
        ? {for (final p in list) p.id: p.isOut ? -1.0 : (s.daysLeft(p) ?? 1e9)}
        : const <String, double>{};
    list.sort((a, b) => switch (_sort) {
          ProductSort.name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          ProductSort.qtyAsc => a.quantity.compareTo(b.quantity),
          ProductSort.qtyDesc => b.quantity.compareTo(a.quantity),
          ProductSort.value => b.value.compareTo(a.value),
          ProductSort.daysLeft => dl[a.id]!.compareTo(dl[b.id]!),
          ProductSort.newest => b.createdAt.compareTo(a.createdAt),
        });
    return list;
  }

  void _toggle(StockFilter f) =>
      setState(() => _filter = _filter == f ? StockFilter.all : f);

  Widget _chip(String label, bool selected, VoidCallback onTap,
      {Color? color, IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: color == null ? null : tint(context, color),
        avatar: icon == null ? null : Icon(icon, size: 16, color: color ?? AppColors.primary),
        onSelected: (_) => onTap(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final pal = context.pal;
    final items = _items();
    final totalVal = items.fold(0.0, (a, p) => a + p.value);
    int count(StockFilter f) => s.products.where((p) => _match(p, f)).length;
    final lowN = count(StockFilter.low), outN = count(StockFilter.out);
    final expN = count(StockFilter.expiring), favN = count(StockFilter.favorite);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Тауарлар'),
        actions: [
          PopupMenuButton<ProductSort>(
            tooltip: 'Сұрыптау',
            icon: const Icon(Icons.sort_rounded),
            initialValue: _sort,
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (_) => [
              for (final x in ProductSort.values)
                PopupMenuItem(value: x, child: Text(x.label)),
            ],
          ),
          IconButton(
            tooltip: 'Түгендеу',
            icon: const Icon(Icons.fact_check_rounded),
            onPressed: () => push(context, StocktakePage(store: s)),
          ),
          IconButton(
            tooltip: 'Санаттар',
            icon: const Icon(Icons.folder_open_rounded),
            onPressed: () => push(context, CategoriesPage(store: s)),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: FloatingActionButton.extended(
          heroTag: 'fab-products',
          onPressed: () => openProductForm(context, s, null),
          icon: const Icon(CupertinoIcons.plus),
          label: const Text('Тауар қосу', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Атауы, коды немесе санаты бойынша іздеу...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              children: [
                _chip('Барлығы (${s.products.length})',
                    _filter == StockFilter.all && _cat == null,
                    () => setState(() {
                          _filter = StockFilter.all;
                          _cat = null;
                        })),
                if (lowN > 0)
                  _chip('Аз қалған ($lowN)', _filter == StockFilter.low,
                      () => _toggle(StockFilter.low),
                      color: AppColors.warn, icon: Icons.warning_amber_rounded),
                if (outN > 0)
                  _chip('Таусылған ($outN)', _filter == StockFilter.out,
                      () => _toggle(StockFilter.out),
                      color: AppColors.danger, icon: Icons.block_rounded),
                if (expN > 0)
                  _chip('Мерзімі жақын ($expN)', _filter == StockFilter.expiring,
                      () => _toggle(StockFilter.expiring),
                      color: AppColors.pink, icon: Icons.event_busy_rounded),
                if (favN > 0)
                  _chip('Таңдаулы ($favN)', _filter == StockFilter.favorite,
                      () => _toggle(StockFilter.favorite),
                      color: AppColors.star, icon: Icons.star_rounded),
                for (final c in s.categories)
                  _chip(c.name, _cat == c.id,
                      () => setState(() => _cat = _cat == c.id ? null : c.id),
                      color: c.col, icon: c.ico),
              ],
            ),
          ),
          if (s.products.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: Row(
                children: [
                  Text('${items.length} тауар',
                      style: TextStyle(
                          color: pal.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text('Құны: ${tg(totalVal)}',
                      style: TextStyle(
                          color: pal.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          Expanded(
            child: s.products.isEmpty
                ? EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'Әзірге тауар жоқ',
                    subtitle: 'Бірінші тауарыңызды қосыңыз – ол осында тізім болып шығады.',
                    action: FilledButton.icon(
                      onPressed: () => openProductForm(context, s, null),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Тауар қосу'),
                    ),
                  )
                : items.isEmpty
                    ? const EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'Ештеңе табылмады',
                        subtitle: 'Іздеуді немесе сүзгіні өзгертіп көріңіз.',
                      )
                    : ListView.builder(
                        padding: EdgeInsets.fromLTRB(
                            16, 0, 16, 100 + MediaQuery.paddingOf(context).bottom),
                        itemCount: items.length,
                        itemBuilder: (context, i) {
                          final tile = Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ProductTile(store: s, product: items[i]),
                          );
                          return i < 10 ? Reveal(index: i, child: tile) : tile;
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class ProductTile extends StatelessWidget {
  final InventoryStore store;
  final Product product;
  const ProductTile({super.key, required this.store, required this.product});

  @override
  Widget build(BuildContext context) {
    final p = product;
    final pal = context.pal;
    final st = stockStatus(p);
    final dl = store.daysLeft(p);
    final ratio = p.minStock <= 0
        ? (p.quantity > 0 ? 1.0 : 0.0)
        : (p.quantity / (p.minStock * 3)).clamp(0.0, 1.0);
    final ed = p.expiryDays;
    final parts = <String>[
      st.text,
      if (dl != null && !p.isOut) '≈${dl < 1 ? '<1' : dl.floor()} күнге жетеді',
      if (ed != null && ed <= 7 && p.quantity > 0) ed < 0 ? 'мерзімі өтті!' : 'мерзімі $ed күн',
    ];

    final r = BorderRadius.circular(24);
    // басқанда карточка «ашылып», тауар бетіне айналады (container transform)
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: r, boxShadow: softShadow(context)),
      child: OpenContainer(
        tappable: false,
        closedElevation: 0,
        openElevation: 0,
        closedColor: Colors.transparent,
        middleColor: pal.bg,
        openColor: pal.bg,
        closedShape: RoundedSuperellipseBorder(borderRadius: r),
        transitionType: ContainerTransitionType.fadeThrough,
        transitionDuration: const Duration(milliseconds: 520),
        openBuilder: (context, _) => ProductDetailPage(store: store, productId: p.id),
        closedBuilder: (context, open) => AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      borderColor: p.isOut
          ? alpha(AppColors.danger, 0.35)
          : p.isLow
              ? alpha(AppColors.warn, 0.4)
              : null,
      onTap: open,
      onLongPress: () => showProductActions(context, store, p),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductAvatar(store: store, product: p, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(p.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600, height: 1.2)),
                        ),
                        if (p.favorite) ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.star_rounded, size: 16, color: AppColors.star),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Pill(store.categoryName(p.categoryId), store.categoryColor(p.categoryId)),
                        Text('${tg(p.price)} / ${p.unit}',
                            style: TextStyle(
                                color: pal.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(fmtQty(p.quantity),
                      style: TextStyle(
                          fontFamily: kDisplay,
                          fontSize: 26,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          color: st.color)),
                  Text(p.unit, style: TextStyle(fontSize: 11, color: pal.muted)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          GradientBar(value: ratio, color: st.color),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(st.icon, size: 15, color: st.color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(parts.join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700, color: st.color)),
              ),
              SmallIconBtn(
                icon: Icons.remove_rounded,
                color: AppColors.danger,
                tooltip: 'Шығыс',
                onTap: p.isOut ? null : () => openOperation(context, store, p, false),
              ),
              const SizedBox(width: 8),
              SmallIconBtn(
                icon: Icons.add_rounded,
                color: AppColors.primary,
                tooltip: 'Кіріс',
                onTap: () => openOperation(context, store, p, true),
              ),
            ],
          ),
        ],
      ),
        ),
      ),
    );
  }
}

/// Тауарды ұзақ басқанда шығатын мәзір
void showProductActions(BuildContext context, InventoryStore store, Product p) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) {
      Widget item(IconData i, Color c, String t, VoidCallback f) => ListTile(
            leading: IconBubble(i, c, size: 20, pad: 8),
            title: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
            onTap: () {
              Navigator.pop(ctx);
              f();
            },
          );
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                children: [
                  ProductAvatar(store: store, product: p, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(p.name,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
            item(Icons.south_west_rounded, AppColors.primary, 'Кіріс',
                () => openOperation(context, store, p, true)),
            if (!p.isOut)
              item(Icons.north_east_rounded, AppColors.danger, 'Шығыс',
                  () => openOperation(context, store, p, false)),
            item(Icons.fact_check_rounded, AppColors.info, 'Түгендеу (нақты санын енгізу)',
                () => openStockCount(context, store, p)),
            item(Icons.edit_rounded, AppColors.violet, 'Өңдеу',
                () => openProductForm(context, store, p)),
            item(p.favorite ? Icons.star_outline_rounded : Icons.star_rounded, AppColors.star,
                p.favorite ? 'Таңдаулыдан алып тастау' : 'Таңдаулыға қосу',
                () => store.toggleFavorite(p)),
            item(Icons.copy_rounded, AppColors.info, 'Көшірмесін жасау', () {
              store.duplicateProduct(p);
              toast(context, 'Көшірме жасалды');
            }),
            item(Icons.delete_outline_rounded, AppColors.danger, 'Жою',
                () => deleteProductFlow(context, store, p)),
          ],
        ),
      );
    },
  );
}

Future<bool> deleteProductFlow(BuildContext context, InventoryStore store, Product p) async {
  final ok = await confirm(context,
      title: 'Тауарды жою',
      message: '«${p.name}» тізімнен өшіріледі. Операциялар тарихы сақталады.',
      ok: 'Жою',
      danger: true);
  if (!ok) return false;
  store.deleteProduct(p.id);
  if (context.mounted) toast(context, 'Тауар жойылды');
  return true;
}

/// Түгендеу: бір тауардың нақты санын енгізу
Future<void> openStockCount(BuildContext context, InventoryStore store, Product p) async {
  final t = await askText(context,
      title: 'Түгендеу: ${p.name}',
      label: 'Нақты саны (${p.unit})',
      hint: 'Жүйеде: ${fmtQty(p.quantity)}',
      initial: fmtQty(p.quantity),
      number: true,
      okText: 'Түзету');
  if (t == null || !context.mounted) return;
  final v = parseNum(t);
  if (v == null || v < 0) {
    toast(context, 'Санды дұрыс енгізіңіз', error: true);
    return;
  }
  final r = store.adjustTo(p, v);
  if (r.op == null) {
    toast(context, r.error ?? 'Өзгеріс жоқ');
    return;
  }
  final op = r.op!;
  toast(context,
      'Қалдық түзетілді: ${op.isIncome ? '+' : '−'}${fmtQty(op.quantity)} ${p.unit}',
      actionLabel: 'Болдырмау', onAction: () => undoOps(context, store, [op]));
}

// =====================================================================
// ТАУАР КАРТОЧКАСЫ (толық ақпарат)
// =====================================================================
class ProductDetailPage extends StatelessWidget {
  final InventoryStore store;
  final String productId;
  const ProductDetailPage({super.key, required this.store, required this.productId});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final p = store.productById(productId);
        if (p == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'Тауар табылмады',
              subtitle: 'Бұл тауар жойылған болуы мүмкін.',
            ),
          );
        }
        return _body(context, p);
      },
    );
  }

  Widget _body(BuildContext context, Product p) {
    final pal = context.pal;
    final st = stockStatus(p);
    final avg = store.avgDailyOut(p);
    final dl = store.daysLeft(p);
    final sug = store.suggestedOrder(p);
    final ops = store.operations.where((o) => o.productId == p.id).toList().reversed.toList();
    final from30 = daysAgo(29);
    var sold30 = 0.0, rev30 = 0.0, prof30 = 0.0;
    for (final o in ops) {
      if (o.type == OpType.sale && !o.date.isBefore(from30)) {
        sold30 += o.quantity;
        rev30 += o.amount;
        prof30 += o.profit;
      }
    }

    Widget fact(String label, String value) => Expanded(
          child: Column(
            children: [
              Text(value,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 2),
              Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: pal.muted, fontSize: 11.5)),
            ],
          ),
        );

    Widget bigAction(String label, IconData icon, Color color, VoidCallback? onTap) =>
        Expanded(
          child: Opacity(
            opacity: onTap == null ? 0.45 : 1,
            child: AppCard(
              onTap: onTap,
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(
                children: [
                  IconBubble(icon, color, size: 22, pad: 10),
                  const SizedBox(height: 6),
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Тауар'),
        actions: [
          IconButton(
            tooltip: 'ЖИ кеңесі',
            icon: const Icon(Icons.auto_awesome_rounded, color: AppColors.violet),
            onPressed: () => openAi(
                context,
                store,
                '«${p.name}» тауарын талда: қалдығы, сатылу жылдамдығы, бағасы мен маржасы. '
                'Не істеу керек? 3 нақты кеңес бер.'),
          ),
          IconButton(
            tooltip: 'Таңдаулы',
            icon: Icon(p.favorite ? Icons.star_rounded : Icons.star_outline_rounded,
                color: p.favorite ? AppColors.star : null),
            onPressed: () => store.toggleFavorite(p),
          ),
          IconButton(
            tooltip: 'Өңдеу',
            icon: const Icon(Icons.edit_rounded),
            onPressed: () => openProductForm(context, store, p),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'dup') {
                final c = store.duplicateProduct(p);
                if (context.mounted) openProductForm(context, store, c);
              } else if (v == 'del') {
                final ok = await deleteProductFlow(context, store, p);
                if (ok && context.mounted) Navigator.pop(context);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'dup', child: Text('Көшірмесін жасау')),
              PopupMenuItem(
                  value: 'del',
                  child: Text('Жою', style: TextStyle(color: AppColors.danger))),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProductAvatar(store: store, product: p, size: 64),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Pill(store.categoryName(p.categoryId),
                              store.categoryColor(p.categoryId),
                              icon: store.categoryIcon(p.categoryId)),
                          if (p.sku.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: p.sku));
                                toast(context, 'Код көшірілді');
                              },
                              child: Pill('Код: ${p.sku}', pal.muted, icon: Icons.qr_code_rounded),
                            ),
                        ],
                      ),
                      if (p.description.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(p.description, style: TextStyle(color: pal.muted, height: 1.35)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Қоймада', style: TextStyle(color: pal.muted)),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(fmtQty(p.quantity),
                                  style: TextStyle(
                                      fontSize: 40,
                                      fontWeight: FontWeight.w700,
                                      color: st.color)),
                              const SizedBox(width: 6),
                              Text(p.unit, style: TextStyle(color: pal.muted, fontSize: 16)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Pill(st.text, st.color, icon: st.icon),
                  ],
                ),
                const SizedBox(height: 8),
                LineChart(
                  values: store.stockHistory(p),
                  color: st.color,
                  threshold: p.minStock,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text('30 күн бұрын', style: TextStyle(color: pal.muted, fontSize: 10.5)),
                    const Spacer(),
                    Text('- - аз қалу шегі',
                        style: TextStyle(color: alpha(AppColors.warn, 0.9), fontSize: 10.5)),
                    const Spacer(),
                    Text('Бүгін', style: TextStyle(color: pal.muted, fontSize: 10.5)),
                  ],
                ),
                const Divider(height: 26),
                Row(
                  children: [
                    fact('Аз қалу шегі', '${fmtQty(p.minStock)} ${p.unit}'),
                    fact('Күніне орташа', avg > 0 ? '≈${fmtQty(r3(avg))}' : '—'),
                    fact(
                        'Жетеді',
                        dl == null || p.isOut
                            ? '—'
                            : dl < 1
                                ? '<1 күн'
                                : '≈${dl.floor()} күн'),
                  ],
                ),
              ],
            ),
          ),
          if (sug > 0) ...[
            const SizedBox(height: 10),
            AppCard(
              color: tint(context, AppColors.warn),
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Row(
                children: [
                  const Icon(Icons.lightbulb_rounded, color: AppColors.warn),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Ұсыныс: ${fmtQty(sug)} ${p.unit} тапсырыс беріңіз'
                      '${p.cost > 0 ? ' (≈${tg(sug * p.cost)})' : ''}.',
                      style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3),
                    ),
                  ),
                  TextButton(
                    onPressed: () => openOperation(context, store, p, true, qty: sug),
                    child: const Text('Кіріс'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              bigAction('Кіріс', Icons.south_west_rounded, AppColors.primary,
                  () => openOperation(context, store, p, true)),
              const SizedBox(width: 10),
              bigAction('Шығыс', Icons.north_east_rounded, AppColors.danger,
                  p.isOut ? null : () => openOperation(context, store, p, false)),
              const SizedBox(width: 10),
              bigAction('Түгендеу', Icons.fact_check_rounded, AppColors.info,
                  () => openStockCount(context, store, p)),
            ],
          ),
          const SectionTitle('Қаржы'),
          AppCard(
            child: Column(
              children: [
                infoRow(context, 'Сату бағасы', '${tg(p.price)} / ${p.unit}'),
                infoRow(context, 'Өзіндік құны',
                    p.cost > 0 ? '${tg(p.cost)} / ${p.unit}' : 'көрсетілмеген'),
                infoRow(
                    context,
                    'Маржа',
                    p.cost > 0
                        ? '${p.margin.round()}% (${tg(p.price - p.cost)} / ${p.unit})'
                        : '—',
                    color: p.cost > 0 && p.margin < 10 ? AppColors.danger : AppColors.primary),
                infoRow(context, 'Қор құны', tg(p.value), bold: true),
                const Divider(height: 22),
                infoRow(context, '30 күнде сатылды', '${fmtQty(sold30)} ${p.unit}'),
                infoRow(context, '30 күндік түсім', tg(rev30)),
                infoRow(context, '30 күндік пайда', tg(prof30), color: AppColors.violet),
              ],
            ),
          ),
          if (p.expiry != null) ...[
            const SectionTitle('Жарамдылық мерзімі'),
            AppCard(
              child: Row(
                children: [
                  IconBubble(Icons.event_rounded,
                      (p.expiryDays ?? 99) <= 7 ? AppColors.danger : AppColors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(fmtDay(p.expiry!),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        Text(expiryText(p.expiryDays!),
                            style: TextStyle(
                                color: (p.expiryDays ?? 99) <= 7
                                    ? AppColors.danger
                                    : pal.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          SectionTitle('Операциялар (${ops.length})'),
          if (ops.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text('Әзірге операция жоқ', style: TextStyle(color: pal.muted)),
            ),
          ...ops.take(60).map((o) => OperationTile(store: store, op: o, showProduct: false)),
        ],
      ),
    );
  }
}

// =====================================================================
// ТАУАР ҚОСУ / ӨҢДЕУ ПАРАҒЫ
// =====================================================================
Future<void> openProductForm(BuildContext context, InventoryStore store, Product? product) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => ProductFormSheet(store: store, product: product),
  );
}

class ProductFormSheet extends StatefulWidget {
  final InventoryStore store;
  final Product? product;
  const ProductFormSheet({super.key, required this.store, this.product});

  @override
  State<ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends State<ProductFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name, _unit, _price, _cost, _qty, _min, _desc, _sku;
  String? _categoryId;
  DateTime? _expiry;
  bool _catError = false;
  String? _newCat; // ЖИ ұсынған жаңа санат (сақтағанда жасалады)
  bool _aiBusy = false;
  String? _aiNote;
  bool get _isEdit => widget.product != null;

  /// ЖИ тауар атауына қарап санатын, бірлігін, бағасын, шегін ұсынады
  Future<void> _aiFill() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _aiNote = 'Алдымен тауар атауын жазыңыз, сосын ✨ басыңыз');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _aiBusy = true;
      _aiNote = null;
    });
    final s = widget.store;
    final r = await aiSuggestProduct(s, name);
    if (!mounted) return;
    if (r == null) {
      setState(() {
        _aiBusy = false;
        _aiNote = 'ЖИ жауап бере алмады. Интернетті тексеріп, қайта көріңіз.';
      });
      return;
    }
    setState(() {
      _aiBusy = false;
      final cat = '${r['category'] ?? ''}'.trim();
      if (cat.isNotEmpty) {
        final ex = s.categories.where((c) => c.name.toLowerCase() == cat.toLowerCase()).firstOrNull;
        if (ex != null) {
          _categoryId = ex.id;
          _newCat = null;
        } else {
          _categoryId = null;
          _newCat = cat;
        }
        _catError = false;
      }
      final unit = '${r['unit'] ?? ''}'.trim();
      if (unit.isNotEmpty) _unit.text = unit;
      final price = toD(r['price']);
      if (price > 0 && _price.text.trim().isEmpty) _price.text = fmtQty(price.roundToDouble());
      final cost = toD(r['cost']);
      if (cost > 0 && _cost.text.trim().isEmpty) _cost.text = fmtQty(cost.roundToDouble());
      final min = toD(r['minStock']);
      if (min > 0 && !_isEdit) _min.text = fmtQty(min.roundToDouble());
      final desc = '${r['description'] ?? ''}'.trim();
      if (desc.isNotEmpty && _desc.text.trim().isEmpty) _desc.text = desc;
      _aiNote = 'ЖИ толтырды ✓ Баға — ұсыныс қана, тексеріп шығыңыз.';
    });
  }

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    final s = widget.store;
    _name = TextEditingController(text: p?.name ?? '');
    _unit = TextEditingController(text: p?.unit ?? 'дана');
    _price = TextEditingController(text: p == null || p.price == 0 ? '' : fmtQty(p.price));
    _cost = TextEditingController(text: p == null || p.cost == 0 ? '' : fmtQty(p.cost));
    _qty = TextEditingController(text: '0');
    _min = TextEditingController(text: fmtQty(p?.minStock ?? s.defaultMinStock));
    _desc = TextEditingController(text: p?.description ?? '');
    _sku = TextEditingController(text: p?.sku ?? '');
    _categoryId = p?.categoryId;
    if (_categoryId == null || s.categoryById(_categoryId!) == null) {
      _categoryId = s.categories.isNotEmpty ? s.categories.first.id : null;
    }
    _expiry = p?.expiry;
  }

  @override
  void dispose() {
    for (final c in [_name, _unit, _price, _cost, _qty, _min, _desc, _sku]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _numV(String? v, {bool required = true}) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return required ? 'Толтырыңыз' : null;
    final n = parseNum(t);
    if (n == null) return 'Тек сан жазыңыз';
    if (n < 0) return 'Теріс сан болмайды';
    return null;
  }

  Future<void> _newCategory() async {
    final c = await openCategoryDialog(context, widget.store);
    if (c != null && mounted) {
      setState(() {
        _categoryId = c.id;
        _catError = false;
      });
    }
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final first = DateTime(now.year - 2);
    var init = _expiry ?? now.add(const Duration(days: 30));
    if (init.isBefore(first)) init = first;
    final d = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: first,
      lastDate: DateTime(now.year + 10),
      helpText: 'Жарамдылық мерзімі',
      cancelText: 'Болдырмау',
      confirmText: 'Таңдау',
    );
    if (d != null && mounted) setState(() => _expiry = d);
  }

  void _save() {
    final okForm = _formKey.currentState!.validate();
    final s = widget.store;
    if (_categoryId == null && _newCat == null) setState(() => _catError = true);
    if (!okForm || (_categoryId == null && _newCat == null)) return;
    if (_categoryId == null && _newCat != null) {
      final ex = s.categories.where((c) => c.name.toLowerCase() == _newCat!.toLowerCase()).firstOrNull;
      _categoryId = (ex ?? s.addCategory(_newCat!)).id;
    }
    final price = parseNum(_price.text) ?? 0;
    final cost = parseNum(_cost.text) ?? 0;
    final minStock = parseNum(_min.text) ?? 0;

    if (_isEdit) {
      final p = widget.product!;
      p
        ..name = _name.text.trim()
        ..categoryId = _categoryId!
        ..unit = _unit.text.trim()
        ..price = price
        ..cost = cost
        ..minStock = minStock
        ..description = _desc.text.trim()
        ..sku = _sku.text.trim()
        ..expiry = _expiry;
      s.updateProduct(p);
    } else {
      s.addProduct(Product(
        id: newId(),
        name: _name.text.trim(),
        categoryId: _categoryId!,
        unit: _unit.text.trim(),
        price: price,
        cost: cost,
        quantity: r3(parseNum(_qty.text) ?? 0),
        minStock: minStock,
        description: _desc.text.trim(),
        sku: _sku.text.trim(),
        expiry: _expiry,
      ));
    }
    toast(context, _isEdit ? 'Өзгерістер сақталды' : 'Тауар қосылды');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final pal = context.pal;
    final price = parseNum(_price.text) ?? 0;
    final cost = parseNum(_cost.text) ?? 0;
    final margin = price > 0 && cost > 0 ? (price - cost) / price * 100 : null;

    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
        );

    return Padding(
      padding: EdgeInsets.only(
          left: 20, right: 20, bottom: MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_isEdit ? 'Тауарды өңдеу' : 'Жаңа тауар',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('* белгіленген өрістер міндетті',
                  style: TextStyle(color: pal.muted, fontSize: 12.5)),
              const SizedBox(height: 18),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Тауар атауы *',
                  hintText: 'Мысалы: Кока-Кола 0.5 л',
                  prefixIcon: const Icon(Icons.inventory_2_rounded),
                  suffixIcon: _aiBusy
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.2, color: AppColors.violet)),
                        )
                      : IconButton(
                          tooltip: 'ЖИ толтырсын',
                          icon: const Icon(Icons.auto_awesome_rounded, color: AppColors.violet),
                          onPressed: _aiFill,
                        ),
                ),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return 'Атауын енгізіңіз';
                  final dup = s.products.any((x) =>
                      x.id != widget.product?.id && x.name.toLowerCase() == t.toLowerCase());
                  return dup ? 'Мұндай атаулы тауар бұрыннан бар' : null;
                },
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Row(
                  children: [
                    Icon(
                        _aiNote == null
                            ? Icons.auto_awesome_rounded
                            : _aiNote!.contains('✓')
                                ? Icons.check_circle_rounded
                                : Icons.info_outline_rounded,
                        size: 14,
                        color: AppColors.violet),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _aiNote ??
                            'Атауын жазып, ✨ басыңыз — ЖИ санатын, бірлігін, бағасын өзі толтырады',
                        style: const TextStyle(
                            color: AppColors.violet, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              label('Санат *'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in s.categories)
                    ChoiceChip(
                      avatar: Icon(c.ico, size: 16, color: c.col),
                      label: Text(c.name),
                      selected: _categoryId == c.id,
                      selectedColor: tint(context, c.col),
                      onSelected: (_) => setState(() {
                        _categoryId = c.id;
                        _catError = false;
                      }),
                    ),
                  if (_newCat != null)
                    ChoiceChip(
                      avatar: const Icon(Icons.auto_awesome_rounded,
                          size: 16, color: AppColors.violet),
                      label: Text('$_newCat (жаңа)'),
                      selected: _categoryId == null,
                      selectedColor: tint(context, AppColors.violet),
                      onSelected: (_) => setState(() {
                        _categoryId = null;
                        _catError = false;
                      }),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.add_rounded, size: 18, color: AppColors.primary),
                    label: Text(s.categories.isEmpty ? 'Бірінші санатты жасау' : 'Жаңа санат'),
                    onPressed: _newCategory,
                  ),
                ],
              ),
              if (_catError)
                const Padding(
                  padding: EdgeInsets.only(top: 6, left: 4),
                  child: Text('Санатты таңдаңыз немесе жаңасын жасаңыз',
                      style: TextStyle(color: AppColors.danger, fontSize: 12.5)),
                ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration:
                          const InputDecoration(labelText: 'Сату бағасы *', suffixText: '₸'),
                      validator: (v) => _numV(v),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _cost,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                          labelText: 'Өзіндік құны',
                          suffixText: '₸',
                          helperText: 'Сатып алу бағасы'),
                      validator: (v) => _numV(v, required: false),
                    ),
                  ),
                ],
              ),
              if (margin != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Row(
                    children: [
                      Icon(margin >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                          size: 16,
                          color: margin >= 10 ? AppColors.primary : AppColors.danger),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Маржа ${margin.round()}% • бір ${_unit.text.trim()} үшін пайда ${tg(price - cost)}',
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: margin >= 10 ? AppColors.primary : AppColors.danger),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _unit,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                    labelText: 'Өлшем бірлігі *', prefixIcon: Icon(Icons.straighten_rounded)),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Толтырыңыз' : null,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final u in kUnits)
                    ChoiceChip(
                      label: Text(u),
                      visualDensity: VisualDensity.compact,
                      selected: _unit.text.trim() == u,
                      onSelected: (_) => setState(() => _unit.text = u),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!_isEdit) ...[
                    Expanded(
                      child: TextFormField(
                        controller: _qty,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                            labelText: 'Қазір қанша бар *', helperText: 'Қоймадағы саны'),
                        validator: (v) => _numV(v),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: TextFormField(
                      controller: _min,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Аз қалу шегі *', helperText: 'Осыдан төмен — ескерту'),
                      validator: (v) => _numV(v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _sku,
                decoration: InputDecoration(
                  labelText: 'Коды / штрих-коды',
                  prefixIcon: const Icon(Icons.qr_code_rounded),
                  suffixIcon: IconButton(
                    tooltip: 'Код жасау',
                    icon: const Icon(Icons.shuffle_rounded),
                    onPressed: () => setState(() => _sku.text = genSku()),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: _pickExpiry,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Жарамдылық мерзімі',
                    prefixIcon: const Icon(Icons.event_rounded),
                    suffixIcon: _expiry == null
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(() => _expiry = null),
                          ),
                  ),
                  child: Text(
                    _expiry == null ? 'Белгіленбеген (міндетті емес)' : fmtDay(_expiry!),
                    style: TextStyle(color: _expiry == null ? pal.muted : null),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _desc,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Сипаттама',
                  hintText: 'Түсі, өлшемі, жеткізуші...',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(_isEdit ? 'Сақтау' : 'Тауарды қосу'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// САНАТТАР
// =====================================================================
Future<Category?> openCategoryDialog(BuildContext context, InventoryStore store,
        [Category? edit]) =>
    showDialog<Category>(
      context: context,
      builder: (_) => _CategoryDialog(store: store, edit: edit),
    );

class _CategoryDialog extends StatefulWidget {
  final InventoryStore store;
  final Category? edit;
  const _CategoryDialog({required this.store, this.edit});

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final TextEditingController _c = TextEditingController(text: widget.edit?.name ?? '');
  late int _color = widget.edit?.color ?? widget.store.categories.length % kCatColors.length;
  late int _icon = widget.edit?.icon ?? 0;
  String? _err;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ok() {
    final name = _c.text.trim();
    if (name.isEmpty) {
      setState(() => _err = 'Санат атауын жазыңыз');
      return;
    }
    if (widget.store.categoryExists(name, exceptId: widget.edit?.id)) {
      setState(() => _err = 'Мұндай санат бұрыннан бар');
      return;
    }
    final e = widget.edit;
    if (e != null) {
      e
        ..name = name
        ..color = _color
        ..icon = _icon;
      widget.store.updateCategory(e);
      Navigator.pop(context, e);
    } else {
      Navigator.pop(context, widget.store.addCategory(name, color: _color, icon: _icon));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final col = kCatColors[_color % kCatColors.length];
    return AlertDialog(
      title: Text(widget.edit == null ? 'Жаңа санат' : 'Санатты өңдеу'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconBubble(kCatIcons[_icon % kCatIcons.length], col,
                      size: 26, pad: 12, circle: false),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _c,
                      autofocus: widget.edit == null,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                          labelText: 'Санат атауы', hintText: 'Мысалы: Сусындар', errorText: _err),
                      onSubmitted: (_) => _ok(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Түсі', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < kCatColors.length; i++)
                    GestureDetector(
                      onTap: () => setState(() => _color = i),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: kCatColors[i],
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: _color == i ? pal.ink : Colors.transparent, width: 2.5),
                        ),
                        child: _color == i
                            ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                            : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Белгіше', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < kCatIcons.length; i++)
                    InkWell(
                      onTap: () => setState(() => _icon = i),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: _icon == i ? tint(context, col) : pal.subtle,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _icon == i ? col : Colors.transparent),
                        ),
                        child: Icon(kCatIcons[i], size: 20, color: _icon == i ? col : pal.muted),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Болдырмау')),
        FilledButton(onPressed: _ok, child: Text(widget.edit == null ? 'Қосу' : 'Сақтау')),
      ],
    );
  }
}

class CategoriesPage extends StatelessWidget {
  final InventoryStore store;
  const CategoriesPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Санаттар')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-categories',
        onPressed: () => openCategoryDialog(context, store),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Санат қосу', style: TextStyle(fontWeight: FontWeight.w600)),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.categories.isEmpty) {
            return const EmptyState(
              icon: Icons.folder_open_rounded,
              title: 'Санат әлі жоқ',
              subtitle: 'Санат тауарларды топтауға көмектеседі. «Санат қосу» батырмасын басыңыз.',
            );
          }
          final total = store.totalValue;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
            children: [
              for (final c in store.categories)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                    onTap: () => openCategoryDialog(context, store, c),
                    child: Row(
                      children: [
                        IconBubble(c.ico, c.col, size: 22, pad: 10, circle: false),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600, fontSize: 15.5)),
                              const SizedBox(height: 2),
                              Text(
                                '${store.productCount(c.id)} тауар • ${tg(store.categoryValue(c.id))}'
                                '${total > 0 ? ' • ${(store.categoryValue(c.id) / total * 100).round()}%' : ''}',
                                style: TextStyle(color: context.pal.muted, fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Жою',
                          icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                          onPressed: () async {
                            final ok = await confirm(context,
                                title: 'Санатты жою',
                                message: '«${c.name}» санаты жойылады.',
                                ok: 'Жою',
                                danger: true);
                            if (!ok || !context.mounted) return;
                            final err = store.deleteCategory(c.id);
                            toast(context, err ?? 'Санат жойылды', error: err != null);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// =====================================================================
// ТҮГЕНДЕУ (барлық тауарды санау)
// =====================================================================
class StocktakePage extends StatefulWidget {
  final InventoryStore store;
  const StocktakePage({super.key, required this.store});

  @override
  State<StocktakePage> createState() => _StocktakePageState();
}

class _StocktakePageState extends State<StocktakePage> {
  final Map<String, TextEditingController> _ctrls = {};
  String _q = '';

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrl(String id) => _ctrls.putIfAbsent(id, () => TextEditingController());

  Map<String, double> _changes() {
    final m = <String, double>{};
    _ctrls.forEach((id, c) {
      final v = parseNum(c.text);
      final p = widget.store.productById(id);
      if (v != null && v >= 0 && p != null && r3(v) != r3(p.quantity)) m[id] = v;
    });
    return m;
  }

  Future<void> _apply() async {
    final ch = _changes();
    if (ch.isEmpty) return;
    final ok = await confirm(context,
        title: 'Түгендеуді сақтау',
        message: '${ch.length} тауардың қалдығы нақты санға сәйкес түзетіледі.',
        ok: 'Сақтау');
    if (!ok || !mounted) return;
    final n = widget.store.applyStocktake(ch);
    toast(context, '$n тауардың қалдығы түзетілді');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final pal = context.pal;
    final q = _q.toLowerCase();
    final list = s.products
        .where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.sku.contains(q))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final changes = _changes();

    return Scaffold(
      appBar: AppBar(title: const Text('Түгендеу')),
      body: s.products.isEmpty
          ? const EmptyState(
              icon: Icons.fact_check_rounded,
              title: 'Тауар жоқ',
              subtitle: 'Түгендеу үшін алдымен тауар қосыңыз.',
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: AppCard(
                    color: tint(context, AppColors.info),
                    padding: const EdgeInsets.all(12),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline_rounded, color: AppColors.info),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Сөрелердегі нақты санды енгізіңіз. Бос қалдырылған тауар өзгермейді.',
                            style: TextStyle(fontWeight: FontWeight.w600, height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    onChanged: (v) => setState(() => _q = v.trim()),
                    decoration: const InputDecoration(
                        hintText: 'Тауарды іздеу...', prefixIcon: Icon(Icons.search_rounded)),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final p = list[i];
                      final changed = changes.containsKey(p.id);
                      final diff = changed ? r3(changes[p.id]! - p.quantity) : 0.0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          borderColor: changed ? AppColors.info : null,
                          child: Row(
                            children: [
                              ProductAvatar(store: s, product: p, size: 38),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(p.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Text(
                                      changed
                                          ? 'Жүйеде ${fmtQty(p.quantity)} → айырма ${diff > 0 ? '+' : ''}${fmtQty(diff)}'
                                          : 'Жүйеде: ${fmtQty(p.quantity)} ${p.unit}',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: changed
                                              ? (diff > 0 ? AppColors.primary : AppColors.danger)
                                              : pal.muted),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 92,
                                child: TextField(
                                  controller: _ctrl(p.id),
                                  textAlign: TextAlign.center,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(decimal: true),
                                  onChanged: (_) => setState(() {}),
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                  decoration: InputDecoration(
                                    hintText: fmtQty(p.quantity),
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 10),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: changes.isEmpty ? null : _apply,
                        icon: const Icon(Icons.check_rounded),
                        label: Text(changes.isEmpty
                            ? 'Өзгеріс жоқ'
                            : '${changes.length} өзгерісті сақтау'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

// =====================================================================
// КІРІС / ШЫҒЫС
// =====================================================================
Future<void> openOperation(BuildContext context, InventoryStore store, Product p, bool isIncome,
    {OpType? type, double? qty}) async {
  final op = await showModalBottomSheet<Operation>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => OperationSheet(
        store: store, product: p, isIncome: isIncome, initialType: type, initialQty: qty),
  );
  if (op != null && context.mounted) {
    toast(
      context,
      '${op.type.label}: ${op.isIncome ? '+' : '−'}${fmtQty(op.quantity)} ${p.unit}. '
      'Қалды: ${fmtQty(p.quantity)}',
      actionLabel: 'Болдырмау',
      onAction: () => undoOps(context, store, [op]),
    );
  }
}

void undoOps(BuildContext context, InventoryStore store, List<Operation> ops) {
  final err = store.deleteOperations(ops);
  if (!context.mounted) return;
  toast(context, err ?? 'Болдырылмады — қалдық қалпына келтірілді', error: err != null);
}

class OperationSheet extends StatefulWidget {
  final InventoryStore store;
  final Product product;
  final bool isIncome;
  final OpType? initialType;
  final double? initialQty;
  const OperationSheet(
      {super.key,
      required this.store,
      required this.product,
      required this.isIncome,
      this.initialType,
      this.initialQty});

  @override
  State<OperationSheet> createState() => _OperationSheetState();
}

class _OperationSheetState extends State<OperationSheet> {
  late OpType _type = widget.initialType ?? (widget.isIncome ? OpType.purchase : OpType.sale);
  late final TextEditingController _qty =
      TextEditingController(text: fmtQty(widget.initialQty ?? 1));
  late final TextEditingController _price = TextEditingController(text: _defaultPrice(_type));
  final _note = TextEditingController();
  String? _error;

  List<OpType> get _types => widget.isIncome
      ? const [OpType.purchase, OpType.returnIn]
      : const [OpType.sale, OpType.writeOff, OpType.returnOut];

  bool get _hasPrice =>
      _type == OpType.purchase || _type == OpType.sale || _type == OpType.returnIn;

  String _defaultPrice(OpType t) {
    final p = widget.product;
    final v = t == OpType.purchase ? p.cost : p.price;
    return v > 0 ? fmtQty(v) : '';
  }

  String _hint(OpType t) => switch (t) {
        OpType.purchase => 'Мысалы: «Алматы Дистрибьюшн»-нан',
        OpType.returnIn => 'Мысалы: клиент сапасыз деп қайтарды',
        OpType.sale => 'Мысалы: Асқар ағаға, қарызға',
        OpType.writeOff => 'Мысалы: мерзімі өтті, сынды',
        OpType.returnOut => 'Мысалы: ақаулы партия',
        _ => '',
      };

  @override
  void dispose() {
    _qty.dispose();
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  double get _q => parseNum(_qty.text) ?? 0;

  void _setQty(double v) => setState(() {
        _qty.text = fmtQty(math.max(0.0, r3(v)));
        _error = null;
      });

  void _submit() {
    final q = parseNum(_qty.text);
    if (q == null || q <= 0) {
      setState(() => _error = 'Санын дұрыс енгізіңіз (0-ден үлкен)');
      return;
    }
    double? price;
    if (_hasPrice && _price.text.trim().isNotEmpty) {
      price = parseNum(_price.text);
      if (price == null || price < 0) {
        setState(() => _error = 'Бағаны дұрыс енгізіңіз');
        return;
      }
    }
    final r = widget.store
        .addOperation(widget.product, _type, q, unitPrice: price, note: _note.text.trim());
    if (r.error != null) {
      setState(() => _error = r.error);
      return;
    }
    Navigator.pop(context, r.op);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final pal = context.pal;
    final color = widget.isIncome ? AppColors.primary : AppColors.danger;
    final q = _q;
    final newQty = r3(p.quantity + (widget.isIncome ? q : -q));
    final unitPrice = _hasPrice
        ? (parseNum(_price.text) ?? (_type == OpType.purchase ? p.cost : p.price))
        : p.cost;
    final total = q * unitPrice;

    return Padding(
      padding:
          EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBubble(
                    widget.isIncome ? Icons.south_west_rounded : Icons.north_east_rounded, color,
                    size: 22, pad: 10),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.isIncome ? 'Тауар кірісі' : 'Тауар шығысы',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      Text(p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: pal.muted, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Қоймада', style: TextStyle(color: pal.muted, fontSize: 11)),
                    Text('${fmtQty(p.quantity)} ${p.unit}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in _types)
                  ChoiceChip(
                    avatar: Icon(t.icon, size: 16, color: _type == t ? color : pal.muted),
                    label: Text(t.label),
                    selected: _type == t,
                    selectedColor: tint(context, color),
                    onSelected: (_) => setState(() {
                      _type = t;
                      _price.text = _defaultPrice(t);
                      _error = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                IconButton.filledTonal(
                    onPressed: () => _setQty(q - 1), icon: const Icon(Icons.remove_rounded)),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _qty,
                    textAlign: TextAlign.center,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() => _error = null),
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                    decoration: InputDecoration(
                      labelText: 'Саны (${p.unit})',
                      floatingLabelAlignment: FloatingLabelAlignment.center,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filledTonal(
                    onPressed: () => _setQty(q + 1), icon: const Icon(Icons.add_rounded)),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final d in const [5, 10, 20, 50])
                  ActionChip(
                    label: Text('+$d'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _setQty(q + d),
                  ),
                if (!widget.isIncome && p.quantity > 0)
                  ActionChip(
                    label: Text('Барлығы (${fmtQty(p.quantity)})'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _setQty(p.quantity),
                  ),
              ],
            ),
            if (_hasPrice) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: _type == OpType.purchase
                      ? 'Сатып алу бағасы (1 ${p.unit})'
                      : 'Бағасы (1 ${p.unit})',
                  suffixText: '₸',
                  prefixIcon: const Icon(Icons.sell_rounded),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration:
                  BoxDecoration(color: pal.subtle, borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  infoRow(context, 'Сомасы', tg(total), bold: true),
                  infoRow(context, 'Жаңа қалдық', '${fmtQty(newQty)} ${p.unit}',
                      color: newQty < 0
                          ? AppColors.danger
                          : newQty <= p.minStock
                              ? AppColors.warn
                              : AppColors.primary),
                  if (_type == OpType.sale && p.cost > 0)
                    infoRow(context, 'Пайда', tg(q * (unitPrice - p.cost)),
                        color: AppColors.violet),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Ескертпе (міндетті емес)',
                hintText: _hint(_type),
                prefixIcon: const Icon(Icons.sticky_note_2_rounded),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    const Icon(Icons.error_rounded, color: AppColors.danger, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(_error!,
                          style: const TextStyle(
                              color: AppColors.danger, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _submit,
                style: FilledButton.styleFrom(
                    backgroundColor: color, foregroundColor: Colors.white),
                icon: const Icon(Icons.check_rounded),
                label: Text('${_type.label} — сақтау'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Тауар таңдау (жылдам кіріс/шығыс үшін)
Future<Product?> pickProduct(BuildContext context, InventoryStore store,
    {required String title, bool needStock = false}) {
  return showModalBottomSheet<Product>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _ProductPicker(store: store, title: title, needStock: needStock),
  );
}

Future<void> pickProductForOperation(
    BuildContext context, InventoryStore store, bool isIncome) async {
  if (store.products.isEmpty) {
    toast(context, 'Алдымен тауар қосыңыз', error: true);
    return;
  }
  final p = await pickProduct(context, store,
      title: isIncome ? 'Қай тауар келді?' : 'Қай тауар шықты?', needStock: !isIncome);
  if (p != null && context.mounted) await openOperation(context, store, p, isIncome);
}

class _ProductPicker extends StatefulWidget {
  final InventoryStore store;
  final String title;
  final bool needStock;
  const _ProductPicker({required this.store, required this.title, required this.needStock});

  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final pal = context.pal;
    final mq = MediaQuery.of(context);
    final list = s.products
        .where((p) =>
            _q.isEmpty || p.name.toLowerCase().contains(_q) || p.sku.toLowerCase().contains(_q))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: SizedBox(
        height: (mq.size.height - mq.viewInsets.bottom) * 0.78,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(widget.title,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
                decoration: const InputDecoration(
                    hintText: 'Атауы немесе коды...', prefixIcon: Icon(Icons.search_rounded)),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: list.isEmpty
                  ? Center(
                      child: Text('Тауар табылмады', style: TextStyle(color: pal.muted)))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: list.length,
                      itemBuilder: (ctx, i) {
                        final p = list[i];
                        final disabled = widget.needStock && p.isOut;
                        final st = stockStatus(p);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Opacity(
                            opacity: disabled ? 0.45 : 1,
                            child: AppCard(
                              color: pal.subtle,
                              radius: 16,
                              padding: const EdgeInsets.all(10),
                              onTap: disabled ? null : () => Navigator.pop(context, p),
                              child: Row(
                                children: [
                                  ProductAvatar(store: s, product: p, size: 40),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(p.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontWeight: FontWeight.w600)),
                                        Text(
                                            '${s.categoryName(p.categoryId)} • ${tg(p.price)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(color: pal.muted, fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(fmtQty(p.quantity),
                                          style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 16,
                                              color: st.color)),
                                      Text(p.unit,
                                          style: TextStyle(color: pal.muted, fontSize: 11)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// ОПЕРАЦИЯ ЖОЛЫ ЖӘНЕ ТОЛЫҚ АҚПАРАТЫ
// =====================================================================
class OperationTile extends StatelessWidget {
  final InventoryStore store;
  final Operation op;
  final bool showProduct;
  final bool timeOnly;
  const OperationTile(
      {super.key,
      required this.store,
      required this.op,
      this.showProduct = true,
      this.timeOnly = false});

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final c = op.type.color;
    final unit = store.productById(op.productId)?.unit ?? '';
    final meta = <String>[
      if (showProduct) op.type.label,
      timeOnly ? fmtTime(op.date) : '${dayLabel(op.date)}, ${fmtTime(op.date)}',
      if (op.amount > 0) tg(op.amount),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        onTap: () => showOperationDetails(context, store, op),
        child: Row(
          children: [
            GradientIcon(op.type.icon, c, size: 18, box: 40, glow: false),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(showProduct ? op.productName : op.type.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  const SizedBox(height: 2),
                  Text(meta.join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: pal.muted, fontSize: 12)),
                  if (op.note.isNotEmpty)
                    Text(op.note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: pal.muted, fontSize: 12, fontStyle: FontStyle.italic)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text('${op.isIncome ? '+' : '−'}${fmtQty(op.quantity)}${unit.isEmpty ? '' : ' $unit'}',
                style: TextStyle(
                    fontFamily: kDisplay, color: c, fontWeight: FontWeight.w700, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

void showOperationDetails(BuildContext context, InventoryStore store, Operation op) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) {
      final p = store.productById(op.productId);
      final batchOps =
          op.batch.isEmpty ? <Operation>[] : store.operations.where((o) => o.batch == op.batch).toList();
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBubble(op.type.icon, op.type.color, size: 24, pad: 12),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(op.type.label,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      Text(op.productName,
                          style: TextStyle(
                              color: ctx.pal.muted, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AppCard(
              color: ctx.pal.subtle,
              child: Column(
                children: [
                  infoRow(ctx, 'Саны',
                      '${op.isIncome ? '+' : '−'}${fmtQty(op.quantity)} ${p?.unit ?? ''}',
                      color: op.type.color, bold: true),
                  infoRow(ctx, 'Бір бірлік бағасы', tg(op.unitPrice)),
                  infoRow(ctx, 'Сомасы', tg(op.amount)),
                  if (op.type == OpType.sale)
                    infoRow(ctx, 'Пайда', tg(op.profit), color: AppColors.violet),
                  infoRow(ctx, 'Уақыты', fmtDate(op.date)),
                  if (op.note.isNotEmpty) infoRow(ctx, 'Ескертпе', op.note),
                  if (batchOps.length > 1)
                    infoRow(ctx, 'Чек', '${batchOps.length} тауар, '
                        '${tg(batchOps.fold(0.0, (a, o) => a + o.amount))}'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (p != null) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        openProduct(context, store, p);
                      },
                      icon: const Icon(Icons.inventory_2_rounded),
                      label: const Text('Тауар'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                    onPressed: () async {
                      final ok = await confirm(ctx,
                          title: 'Операцияны жою',
                          message:
                              'Операция тарихтан өшіріліп, тауар қалдығы кері қайтарылады.',
                          ok: 'Жою',
                          danger: true);
                      if (!ok || !ctx.mounted) return;
                      final err = store.deleteOperation(op);
                      Navigator.pop(ctx);
                      if (context.mounted) {
                        toast(context, err ?? 'Операция жойылды', error: err != null);
                      }
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Жою'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

// =====================================================================
// 3. КАССА (бірнеше тауарды бір чекпен сату)
// =====================================================================
class SalePage extends StatefulWidget {
  final InventoryStore store;
  const SalePage({super.key, required this.store});

  @override
  State<SalePage> createState() => _SalePageState();
}

class _SalePageState extends State<SalePage> {
  final Map<String, double> _cart = {};
  final _search = TextEditingController();
  String _q = '';
  String? _cat;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  double _inCart(String id) => _cart[id] ?? 0;

  double get _total => _cart.entries
      .fold(0.0, (a, e) => a + e.value * (widget.store.productById(e.key)?.price ?? 0));

  double get _count => _cart.values.fold(0.0, (a, b) => a + b);

  void _add(Product p, [double d = 1]) {
    final next = r3(_inCart(p.id) + d);
    if (next > p.quantity + 1e-9) {
      toast(context, '«${p.name}» қоймада тек ${fmtQty(p.quantity)} ${p.unit}', error: true);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      if (next <= 0) {
        _cart.remove(p.id);
      } else {
        _cart[p.id] = next;
      }
    });
  }

  Future<void> _askQty(Product p) async {
    final cur = _inCart(p.id);
    final t = await askText(context,
        title: p.name,
        label: 'Саны (${p.unit})',
        hint: 'Қоймада: ${fmtQty(p.quantity)}',
        initial: fmtQty(cur == 0 ? 1 : cur),
        number: true,
        okText: 'Себетке');
    if (t == null || !mounted) return;
    final v = parseNum(t);
    if (v == null || v < 0) {
      toast(context, 'Санды дұрыс енгізіңіз', error: true);
      return;
    }
    _add(p, v - cur);
  }

  Future<void> _openCart() async {
    final ops = await showModalBottomSheet<List<Operation>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => CartSheet(
        store: widget.store,
        cart: _cart,
        onChanged: () {
          if (mounted) setState(() {});
        },
      ),
    );
    if (!mounted) return;
    setState(() {});
    if (ops != null && ops.isNotEmpty) {
      setState(_cart.clear);
      await showReceipt(context, widget.store, ops);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final pal = context.pal;
    _cart.removeWhere((id, _) => s.productById(id) == null);
    final q = _q.toLowerCase();
    final items = s.products
        .where((p) =>
            (_cat == null || p.categoryId == _cat) &&
            (q.isEmpty || p.name.toLowerCase().contains(q) || p.sku.toLowerCase().contains(q)))
        .toList()
      ..sort((a, b) {
        if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
        if (a.isOut != b.isOut) return a.isOut ? 1 : -1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Касса'),
        actions: [
          if (_cart.isNotEmpty)
            TextButton.icon(
              onPressed: () => setState(_cart.clear),
              icon: const Icon(Icons.remove_shopping_cart_rounded, color: AppColors.danger),
              label: const Text('Тазалау', style: TextStyle(color: AppColors.danger)),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _q = v.trim()),
              decoration: InputDecoration(
                hintText: 'Тауарды немесе кодын іздеу...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          setState(() => _q = '');
                        },
                      ),
              ),
            ),
          ),
          if (s.categories.isNotEmpty)
            SizedBox(
              height: 50,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: const Text('Барлығы'),
                      selected: _cat == null,
                      onSelected: (_) => setState(() => _cat = null),
                    ),
                  ),
                  for (final c in s.categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        avatar: Icon(c.ico, size: 16, color: c.col),
                        label: Text(c.name),
                        selected: _cat == c.id,
                        selectedColor: tint(context, c.col),
                        onSelected: (_) => setState(() => _cat = _cat == c.id ? null : c.id),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: s.products.isEmpty
                ? const EmptyState(
                    icon: Icons.point_of_sale_rounded,
                    title: 'Сататын тауар жоқ',
                    subtitle: 'Алдымен «Тауарлар» бөлімінде тауар қосыңыз.',
                  )
                : items.isEmpty
                    ? const EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'Ештеңе табылмады',
                        subtitle: 'Басқа сөзбен іздеп көріңіз.',
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 210,
                          mainAxisExtent: 160,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemCount: items.length,
                        itemBuilder: (context, i) => i < 12
                            ? Reveal(index: i, child: _tile(context, items[i]))
                            : _tile(context, items[i]),
                      ),
          ),
          Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
            child: _bottomBar(context, pal),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, Product p) {
    final pal = context.pal;
    final n = _inCart(p.id);
    final left = r3(p.quantity - n);
    final out = p.isOut;
    return Opacity(
      opacity: out ? 0.5 : 1,
      child: AppCard(
        padding: const EdgeInsets.all(12),
        borderColor: n > 0 ? AppColors.info : null,
        onTap: out ? null : () => _add(p),
        onLongPress: out ? null : () => _askQty(p),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ProductAvatar(store: widget.store, product: p, size: 38),
                const Spacer(),
                if (n > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                        color: AppColors.info, borderRadius: BorderRadius.circular(20)),
                    child: Text('× ${fmtQty(n)}',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Text(p.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13.5, height: 1.2)),
            ),
            Text(tg(p.price),
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.info)),
            const SizedBox(height: 2),
            Text(
              out ? 'Таусылды' : 'Қалды: ${fmtQty(left)} ${p.unit}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: out
                    ? AppColors.danger
                    : left <= p.minStock
                        ? AppColors.warn
                        : pal.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar(BuildContext context, Pal pal) {
    if (_cart.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
        child: Row(
          children: [
            Icon(Icons.touch_app_rounded, color: pal.muted, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Тауарды басып себетке қосыңыз. Ұзақ басу — санын енгізу.',
                  style: TextStyle(color: pal.muted, fontSize: 12.5)),
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
              color: alpha(Colors.black, 0.1), blurRadius: 16, offset: const Offset(0, -4)),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${_cart.length} тауар • ${fmtQty(_count)} бірлік',
                    style: TextStyle(
                        color: pal.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(tg(_total),
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: _openCart,
            style: FilledButton.styleFrom(backgroundColor: AppColors.info),
            icon: const Icon(Icons.shopping_cart_checkout_rounded),
            label: const Text('Себет'),
          ),
        ],
      ),
    );
  }
}

class CartSheet extends StatefulWidget {
  final InventoryStore store;
  final Map<String, double> cart;
  final VoidCallback onChanged;
  const CartSheet(
      {super.key, required this.store, required this.cart, required this.onChanged});

  @override
  State<CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends State<CartSheet> {
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _set(Product p, double v) {
    final nv = r3(v);
    if (nv > p.quantity + 1e-9) {
      setState(() => _error = '«${p.name}»: қоймада тек ${fmtQty(p.quantity)} ${p.unit}');
      return;
    }
    setState(() {
      _error = null;
      if (nv <= 0) {
        widget.cart.remove(p.id);
      } else {
        widget.cart[p.id] = nv;
      }
    });
    widget.onChanged();
  }

  void _checkout() {
    final r = widget.store.checkout(Map.of(widget.cart), note: _note.text.trim());
    if (r.error != null) {
      setState(() => _error = r.error);
      return;
    }
    Navigator.pop(context, r.ops);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final pal = context.pal;
    final lines = <(Product, double)>[];
    widget.cart.forEach((id, q) {
      final p = s.productById(id);
      if (p != null) lines.add((p, q));
    });
    var total = 0.0, profit = 0.0;
    for (final (p, q) in lines) {
      total += p.price * q;
      profit += (p.price - p.cost) * q;
    }

    if (lines.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 30),
        child: EmptyState(
          icon: Icons.shopping_cart_outlined,
          title: 'Себет бос',
          subtitle: 'Кассадағы тауарларды басып себетке қосыңыз.',
        ),
      );
    }

    return Padding(
      padding:
          EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('Себет', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${lines.length} тауар', style: TextStyle(color: pal.muted)),
            ],
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: lines.length,
              separatorBuilder: (_, _) => const Divider(height: 14),
              itemBuilder: (_, i) {
                final (p, q) = lines[i];
                return Row(
                  children: [
                    ProductAvatar(store: s, product: p, size: 38),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text('${tg(p.price)} × ${fmtQty(q)} = ${tg(p.price * q)}',
                              style: TextStyle(color: pal.muted, fontSize: 12)),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _set(p, q - 1),
                      icon: Icon(q <= 1 ? Icons.delete_outline_rounded : Icons.remove_rounded,
                          size: 18),
                    ),
                    SizedBox(
                      width: 42,
                      child: Text(fmtQty(q),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    ),
                    IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _set(p, q + 1),
                      icon: const Icon(Icons.add_rounded, size: 18),
                    ),
                  ],
                );
              },
            ),
          ),
          const Divider(height: 24),
          infoRow(context, 'Сіздің пайдаңыз', tg(profit), color: AppColors.violet),
          Row(
            children: [
              const Text('Жалпы сома',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text(tg(total), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Клиент / ескертпе (міндетті емес)',
              prefixIcon: Icon(Icons.person_rounded),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!,
                  style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700)),
            ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.info),
              onPressed: _checkout,
              icon: const Icon(Icons.check_circle_rounded),
              label: Text('Сатуды растау • ${tg(total)}'),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showReceipt(BuildContext context, InventoryStore store, List<Operation> ops) {
  final total = ops.fold(0.0, (a, o) => a + o.amount);
  final profit = ops.fold(0.0, (a, o) => a + o.profit);
  final date = ops.first.date;

  String receiptText() {
    final b = StringBuffer()
      ..writeln(store.shopName)
      ..writeln('Чек • ${fmtDate(date)}')
      ..writeln('------------------------------');
    for (final o in ops) {
      b
        ..writeln(o.productName)
        ..writeln('  ${fmtQty(o.quantity)} × ${money(o.unitPrice)} = ${tg(o.amount)}');
    }
    b
      ..writeln('------------------------------')
      ..writeln('БАРЛЫҒЫ: ${tg(total)}')
      ..writeln('Сатып алғаныңызға рақмет!');
    return b.toString();
  }

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 52),
      title: const Text('Сату сәтті өтті!'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: ctx.pal.subtle, borderRadius: BorderRadius.circular(14)),
                child: Column(
                  children: [
                    for (final o in ops)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('${o.productName} × ${fmtQty(o.quantity)}',
                                  style: const TextStyle(fontSize: 13.5)),
                            ),
                            Text(tg(o.amount),
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    const Divider(height: 18),
                    Row(
                      children: [
                        const Text('Барлығы',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        const Spacer(),
                        Text(tg(total),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text('Пайда: ${tg(profit)}',
                  style: const TextStyle(color: AppColors.violet, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  undoOps(context, store, ops);
                },
                icon: const Icon(Icons.undo_rounded, size: 18, color: AppColors.danger),
                label: const Text('Сатуды болдырмау',
                    style: TextStyle(color: AppColors.danger)),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: receiptText()));
            Navigator.pop(ctx);
            toast(context, 'Чек көшірілді — WhatsApp-қа қойып жіберуге болады');
          },
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: const Text('Көшіру'),
        ),
        FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Дайын')),
      ],
    ),
  );
}

// =====================================================================
// 4. ОПЕРАЦИЯЛАР ТАРИХЫ
// =====================================================================
enum Period {
  today('Бүгін', 1),
  week('7 күн', 7),
  month('30 күн', 30),
  quarter('90 күн', 90),
  all('Барлығы', 0);

  const Period(this.label, this.days);
  final String label;
  final int days;
  DateTime? get from => days == 0 ? null : daysAgo(days - 1);
}

class HistoryPage extends StatefulWidget {
  final InventoryStore store;
  const HistoryPage({super.key, required this.store});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final _search = TextEditingController();
  String _q = '';
  int _type = 0;
  Period _period = Period.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _sum(String label, String value, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
            color: tint(context, color), borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final from = _period.from;
    final q = _q.toLowerCase();
    final ops = s.operations.reversed.where((o) {
      if (from != null && o.date.isBefore(from)) return false;
      if (_type == 1 && !o.isIncome) return false;
      if (_type == 2 && o.isIncome) return false;
      if (q.isNotEmpty &&
          !(o.productName.toLowerCase().contains(q) ||
              o.note.toLowerCase().contains(q) ||
              o.type.label.toLowerCase().contains(q))) {
        return false;
      }
      return true;
    }).toList();

    var inSum = 0.0, saleSum = 0.0;
    for (final o in ops) {
      if (o.type == OpType.purchase) inSum += o.amount;
      if (o.type == OpType.sale) saleSum += o.amount;
    }

    final rows = <Object>[];
    DateTime? cur;
    for (final o in ops) {
      final d = dayOf(o.date);
      if (cur == null || d != cur) {
        rows.add(d);
        cur = d;
      }
      rows.add(o);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Тарих'),
        actions: [
          IconButton(
            tooltip: 'CSV ретінде көшіру',
            icon: const Icon(Icons.table_chart_rounded),
            onPressed: ops.isEmpty
                ? null
                : () {
                    Clipboard.setData(
                        ClipboardData(text: s.operationsCsv(ops.reversed.toList())));
                    toast(context, '${ops.length} операция CSV форматында көшірілді');
                  },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _q = v.trim()),
              decoration: InputDecoration(
                hintText: 'Тауар, түрі немесе ескертпе бойынша...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          setState(() => _q = '');
                        },
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('Барлығы')),
                  ButtonSegment(
                      value: 1, label: Text('Кіріс'), icon: Icon(Icons.south_west_rounded)),
                  ButtonSegment(
                      value: 2, label: Text('Шығыс'), icon: Icon(Icons.north_east_rounded)),
                ],
                selected: {_type},
                onSelectionChanged: (v) => setState(() => _type = v.first),
              ),
            ),
          ),
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              children: [
                for (final p in Period.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(p.label),
                      selected: _period == p,
                      onSelected: (_) => setState(() => _period = p),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(child: _sum('Сатып алу', tg(inSum), AppColors.primary)),
                const SizedBox(width: 8),
                Expanded(child: _sum('Сатылым', tg(saleSum), AppColors.info)),
                const SizedBox(width: 8),
                Expanded(child: _sum('Операция', '${ops.length}', AppColors.violet)),
              ],
            ),
          ),
          Expanded(
            child: ops.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Тарих бос',
                    subtitle:
                        'Сату, кіріс немесе шығыс жазған кезде барлық операциялар осында көрінеді.',
                  )
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                        16, 0, 16, 24 + MediaQuery.paddingOf(context).bottom),
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final r = rows[i];
                      if (r is DateTime) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                          child: Text(dayLabel(r),
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: context.pal.muted,
                                  fontSize: 13)),
                        );
                      }
                      return OperationTile(store: s, op: r as Operation, timeOnly: true);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// 5. ЕСЕПТЕР
// =====================================================================
class ReportsPage extends StatefulWidget {
  final InventoryStore store;
  const ReportsPage({super.key, required this.store});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  Period _period = Period.month;

  Widget _abcRow(BuildContext context, String letter, List<Product> list, Color color,
      String desc) {
    final pal = context.pal;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 10),
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: tint(context, color), shape: BoxShape.circle),
          child: Text(letter,
              style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 17)),
        ),
        title: Text('$letter тобы — ${list.length} тауар',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
        subtitle: Text(desc, style: TextStyle(color: pal.muted, fontSize: 12)),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: list.isEmpty
                ? Text('Бұл топта тауар жоқ', style: TextStyle(color: pal.muted))
                : Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final p in list) Pill(p.name, color)],
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final pal = context.pal;
    final from = _period.from;
    final st = s.stats(from: from);
    var days = _period.days;
    if (days == 0) {
      var first = DateTime.now();
      for (final o in s.operations) {
        if (o.date.isBefore(first)) first = o.date;
      }
      days = math.max(7, daysBetween(first, DateTime.now()) + 1);
    }
    final top = s.topSellers(from: from, n: 5);
    final topMax = top.isEmpty ? 1.0 : top.first.value;
    final catVals = [for (final c in s.categories) (c, s.categoryValue(c.id))]
      ..sort((a, b) => b.$2.compareTo(a.$2));
    final totalVal = s.totalValue;
    final abc = s.abc(from: from);
    final stale = s.staleProducts();
    final reorder = s.reorderList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Есептер'),
        actions: [
          TextButton.icon(
            onPressed: () => openAi(
              context,
              s,
              'Соңғы ${_period == Period.all ? 'барлық уақыт' : _period.label} бойынша '
              'бизнесімді талдап, 3 нақты кеңес бер.',
            ),
            icon: const Icon(Icons.auto_awesome_rounded, color: AppColors.violet),
            label: const Text('ЖИ талдауы', style: TextStyle(color: AppColors.violet)),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: s.products.isEmpty && s.operations.isEmpty
          ? const EmptyState(
              icon: Icons.insights_rounded,
              title: 'Есеп әлі бос',
              subtitle:
                  'Тауар қосып, сатылым жасағанда мұнда түсім, пайда және талдау пайда болады.',
            )
          : ListView(
              padding:
                  EdgeInsets.fromLTRB(16, 0, 16, 32 + MediaQuery.paddingOf(context).bottom),
              children: [
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final p in [Period.week, Period.month, Period.quarter, Period.all])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(p.label),
                            selected: _period == p,
                            onSelected: (_) => setState(() => _period = p),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: KpiTile(
                          icon: Icons.payments_rounded,
                          color: AppColors.primary,
                          label: 'Түсім',
                          amount: st.revenue,
                          sub: '${st.sales} сату • ${fmtQty(st.soldQty)} бірлік'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: KpiTile(
                          icon: Icons.savings_rounded,
                          color: AppColors.violet,
                          label: 'Таза пайда',
                          amount: st.profit,
                          sub: 'маржа ${st.margin.round()}%'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: KpiTile(
                          icon: Icons.local_shipping_rounded,
                          color: AppColors.info,
                          label: 'Сатып алу',
                          amount: st.purchases,
                          sub: '${st.incomes} кіріс операциясы'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: KpiTile(
                          icon: Icons.delete_sweep_rounded,
                          color: AppColors.danger,
                          label: 'Есептен шығару',
                          amount: st.writeOff,
                          sub: 'бүлінген / ескірген'),
                    ),
                  ],
                ),
                const SectionTitle('Сатылым динамикасы'),
                AppCard(
                  child: Column(
                    children: [
                      BarChart(
                        data: s.series(days: days),
                        colorA: AppColors.primary,
                        colorB: AppColors.info,
                        height: 170,
                      ),
                      const SizedBox(height: 10),
                      const Row(
                        children: [
                          LegendDot(AppColors.primary, 'Сатылым'),
                          SizedBox(width: 14),
                          LegendDot(AppColors.info, 'Сатып алу'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SectionTitle('Ең көп табыс әкелетін тауарлар'),
                AppCard(
                  child: top.isEmpty
                      ? Text('Бұл кезеңде сатылым болмады.', style: TextStyle(color: pal.muted))
                      : Column(
                          children: [
                            for (final (i, e) in top.indexed)
                              HBarRow(
                                leading: Container(
                                  width: 26,
                                  height: 26,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                      color: i == 0
                                          ? AppColors.star
                                          : tint(context, AppColors.primary),
                                      shape: BoxShape.circle),
                                  child: Text('${i + 1}',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                          color: i == 0 ? Colors.white : AppColors.primary)),
                                ),
                                label: e.key.name,
                                value: tg(e.value),
                                fraction: e.value / topMax,
                                color: AppColors.primary,
                                onTap: () => openProduct(context, s, e.key),
                              ),
                          ],
                        ),
                ),
                const SectionTitle('Санаттар бойынша қор құны'),
                AppCard(
                  child: catVals.isEmpty
                      ? Text('Санат жоқ', style: TextStyle(color: pal.muted))
                      : Column(
                          children: [
                            for (final (c, v) in catVals)
                              HBarRow(
                                leading: IconBubble(c.ico, c.col, size: 16, pad: 6),
                                label: c.name,
                                value:
                                    '${tg(v)} • ${totalVal <= 0 ? 0 : (v / totalVal * 100).round()}%',
                                fraction: totalVal <= 0 ? 0.0 : v / totalVal,
                                color: c.col,
                              ),
                          ],
                        ),
                ),
                const SectionTitle('ABC талдау'),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Тауарлар түсімге қосқан үлесі бойынша топталады:',
                          style: TextStyle(color: pal.muted, fontSize: 12.5)),
                      const SizedBox(height: 6),
                      _abcRow(context, 'A', abc['A']!, AppColors.primary,
                          'Түсімнің ~80%-ы. Бұлар ешқашан таусылмауы керек!'),
                      _abcRow(context, 'B', abc['B']!, AppColors.warn,
                          'Түсімнің ~15%-ы. Орташа маңызды тауарлар.'),
                      _abcRow(context, 'C', abc['C']!, pal.muted,
                          'Аз сатылатын тауарлар. Қорын азайтуды қарастырыңыз.'),
                    ],
                  ),
                ),
                if (stale.isNotEmpty) ...[
                  const SectionTitle('Ұзақ сатылмай жатқан тауарлар'),
                  AppCard(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      children: [
                        for (final p in stale.take(6))
                          ListTile(
                            dense: true,
                            leading: ProductAvatar(store: s, product: p, size: 36),
                            title: Text(p.name,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                                '${fmtQty(p.quantity)} ${p.unit} • ${tg(p.value)} «қатып» тұр'),
                            trailing: Icon(Icons.chevron_right_rounded, color: pal.muted),
                            onTap: () => openProduct(context, s, p),
                          ),
                      ],
                    ),
                  ),
                ],
                const SectionTitle('Тапсырыс'),
                AppCard(
                  onTap: () => push(context, ReorderPage(store: s)),
                  child: Row(
                    children: [
                      const IconBubble(Icons.playlist_add_check_rounded, AppColors.warn),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Тапсырыс тізімі',
                                style: TextStyle(fontWeight: FontWeight.w600)),
                            Text(
                                reorder.isEmpty
                                    ? 'Қазір тапсырыс қажет емес'
                                    : '${reorder.length} тауарға тапсырыс беру керек',
                                style: TextStyle(color: pal.muted, fontSize: 12.5)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: pal.muted),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

// =====================================================================
// ТАПСЫРЫС ТІЗІМІ
// =====================================================================
class ReorderPage extends StatefulWidget {
  final InventoryStore store;
  const ReorderPage({super.key, required this.store});

  @override
  State<ReorderPage> createState() => _ReorderPageState();
}

class _ReorderPageState extends State<ReorderPage> {
  final Map<String, double> _qty = {};
  final Set<String> _off = {};

  Future<void> _edit(Product p) async {
    final t = await askText(context,
        title: p.name,
        label: 'Тапсырыс саны (${p.unit})',
        initial: fmtQty(_qty[p.id] ?? 0),
        number: true);
    if (t == null || !mounted) return;
    final v = parseNum(t);
    if (v != null && v >= 0) setState(() => _qty[p.id] = v);
  }

  void _copy(List<Product> sel) {
    final b = StringBuffer()
      ..writeln('Тапсырыс — ${widget.store.shopName}')
      ..writeln(fmtDay(DateTime.now()))
      ..writeln();
    var total = 0.0;
    for (final (i, p) in sel.indexed) {
      final q = _qty[p.id] ?? 0;
      total += q * p.cost;
      b.writeln('${i + 1}. ${p.name} — ${fmtQty(q)} ${p.unit}');
    }
    if (total > 0) {
      b
        ..writeln()
        ..writeln('Шамамен сомасы: ${tg(total)}');
    }
    Clipboard.setData(ClipboardData(text: b.toString()));
    toast(context, 'Тапсырыс мәтіні көшірілді — жеткізушіге жіберіңіз');
  }

  Future<void> _receive(List<Product> sel) async {
    final ok = await confirm(context,
        title: 'Тауар келді ме?',
        message: 'Таңдалған ${sel.length} тауардың қалдығына тапсырыс саны қосылады.',
        ok: 'Иә, кіріс жазу');
    if (!ok || !mounted) return;
    final order = {for (final p in sel) p.id: _qty[p.id] ?? 0};
    final n = widget.store.receiveOrder(order);
    _qty.clear();
    toast(context, '$n тауарға кіріс жазылды');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final pal = context.pal;
        final list = s.reorderList();
        for (final p in list) {
          _qty.putIfAbsent(p.id, () => s.suggestedOrder(p));
        }
        final sel = list.where((p) => !_off.contains(p.id) && (_qty[p.id] ?? 0) > 0).toList();
        final total = sel.fold(0.0, (a, p) => a + (_qty[p.id] ?? 0) * p.cost);

        return Scaffold(
          appBar: AppBar(title: const Text('Тапсырыс тізімі')),
          body: list.isEmpty
              ? const EmptyState(
                  icon: Icons.check_circle_rounded,
                  title: 'Тапсырыс қажет емес',
                  subtitle: 'Барлық тауардың қоры жеткілікті. Жарайсыз!',
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: AppCard(
                        color: tint(context, AppColors.warn),
                        padding: const EdgeInsets.all(12),
                        child: const Row(
                          children: [
                            Icon(Icons.lightbulb_rounded, color: AppColors.warn),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Саны соңғы 30 күндегі сатылым мен «аз қалу шегіне» қарап, '
                                '~2 аптаға жететіндей есептелді. Санды басып өзгертуге болады.',
                                style: TextStyle(fontWeight: FontWeight.w600, height: 1.3),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        itemCount: list.length,
                        itemBuilder: (context, i) {
                          final p = list[i];
                          final on = !_off.contains(p.id);
                          final q = _qty[p.id] ?? 0;
                          final dl = s.daysLeft(p);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: AppCard(
                              padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
                              child: Row(
                                children: [
                                  Checkbox(
                                    value: on,
                                    onChanged: (v) => setState(() {
                                      if (v == true) {
                                        _off.remove(p.id);
                                      } else {
                                        _off.add(p.id);
                                      }
                                    }),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(p.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontWeight: FontWeight.w600)),
                                        Text(
                                          '${p.isOut ? 'Таусылды' : 'Қалды ${fmtQty(p.quantity)} ${p.unit}'}'
                                          '${dl != null && !p.isOut ? ' • ≈${dl.floor()} күн' : ''}',
                                          style: TextStyle(
                                              color: stockStatus(p).color,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Material(
                                    color: tint(context, AppColors.info),
                                    borderRadius: BorderRadius.circular(12),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => _edit(p),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 6),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text('${fmtQty(q)} ${p.unit}',
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    color: AppColors.info)),
                                            if (p.cost > 0)
                                              Text(tg(q * p.cost),
                                                  style: TextStyle(
                                                      color: pal.muted, fontSize: 11)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      decoration: BoxDecoration(
                        color: pal.card,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Text('${sel.length} тауар',
                                    style: TextStyle(
                                        color: pal.muted, fontWeight: FontWeight.w700)),
                                const Spacer(),
                                Text('≈${tg(total)}',
                                    style: const TextStyle(
                                        fontSize: 20, fontWeight: FontWeight.w700)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: sel.isEmpty ? null : () => _copy(sel),
                                    icon: const Icon(Icons.copy_rounded),
                                    label: const Text('Көшіру'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: sel.isEmpty ? null : () => _receive(sel),
                                    icon: const Icon(Icons.local_shipping_rounded),
                                    label: const Text('Келді'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

// =====================================================================
// БАПТАУЛАР
// =====================================================================
class SettingsPage extends StatelessWidget {
  final InventoryStore store;
  const SettingsPage({super.key, required this.store});

  Widget _tile(BuildContext context, IconData icon, Color color, String title, String sub,
      VoidCallback onTap) {
    return ListTile(
      leading: IconBubble(icon, color, size: 20, pad: 8, circle: false),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(sub, style: TextStyle(color: context.pal.muted, fontSize: 12.5)),
      trailing: Icon(Icons.chevron_right_rounded, color: context.pal.muted),
      onTap: onTap,
    );
  }

  Future<void> _import(BuildContext context) async {
    final text = await showDialog<String>(context: context, builder: (_) => const _ImportDialog());
    if (text == null || text.trim().isEmpty || !context.mounted) return;
    final ok = await confirm(context,
        title: 'Қалпына келтіру',
        message: 'Қазіргі барлық деректер көшірмедегі деректермен ауыстырылады. Жалғастырасыз ба?',
        ok: 'Иә, ауыстыру',
        danger: true);
    if (!ok || !context.mounted) return;
    final err = store.importJson(text);
    toast(context, err ?? 'Деректер сәтті қалпына келтірілді', error: err != null);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final pal = context.pal;
        return Scaffold(
          appBar: AppBar(title: const Text('Баптаулар')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              const SectionTitle('Аккаунт'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    _tile(
                        context,
                        CupertinoIcons.person_crop_circle_fill,
                        AppColors.info,
                        'Жеке кабинет',
                        (firebaseReady ? fa.FirebaseAuth.instance.currentUser?.email : null) ??
                            'Жүйеге кірмегенсіз',
                        () => push(context, ProfilePage(store: store))),
                    if (firebaseReady && fa.FirebaseAuth.instance.currentUser != null)
                      _tile(context, CupertinoIcons.cloud_fill, AppColors.cyan, 'Бұлттағы тауарлар',
                          'Firestore: қосу, оқу, өзгерту, жою',
                          () => push(context, CloudProductsPage(store: store))),
                  ],
                ),
              ),
              const SectionTitle('Дүкен'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    _tile(context, Icons.storefront_rounded, AppColors.primary, 'Дүкен атауы',
                        store.shopName, () async {
                      final t = await askText(context,
                          title: 'Дүкен атауы', initial: store.shopName, label: 'Атауы');
                      if (t != null && t.trim().isNotEmpty) store.setShopName(t.trim());
                    }),
                    _tile(
                        context,
                        Icons.warning_amber_rounded,
                        AppColors.warn,
                        'Әдепкі «аз қалу шегі»',
                        '${fmtQty(store.defaultMinStock)} — жаңа тауарларға қойылады', () async {
                      final t = await askText(context,
                          title: 'Әдепкі шек',
                          initial: fmtQty(store.defaultMinStock),
                          label: 'Саны',
                          number: true);
                      final v = t == null ? null : parseNum(t);
                      if (v != null && v >= 0) store.setDefaultMin(v);
                    }),
                  ],
                ),
              ),
              const SectionTitle('Көрініс'),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Тақырып', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ValueListenableBuilder<ThemeMode>(
                        valueListenable: store.themeMode,
                        builder: (context, mode, _) => SegmentedButton<ThemeMode>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: ThemeMode.system, label: Text('Авто')),
                            ButtonSegment(value: ThemeMode.light, label: Text('Жарық')),
                            ButtonSegment(value: ThemeMode.dark, label: Text('Қараңғы')),
                          ],
                          selected: {mode},
                          onSelectionChanged: (v) => store.setTheme(v.first),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text('Liquid Glass', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text('Мәзір мен батырмалардағы шыны қаншалықты мөлдір болатынын таңдаңыз',
                        style: TextStyle(color: context.pal.muted, fontSize: 12.5)),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<double>(
                      valueListenable: glassLevel,
                      builder: (context, v, _) => Row(
                        children: [
                          Text('Мөлдір',
                              style: TextStyle(color: context.pal.muted, fontSize: 12.5)),
                          Expanded(
                            child: Slider.adaptive(
                              value: v,
                              onChanged: (x) => store.setGlass(x, save: false),
                              onChangeEnd: (x) => store.setGlass(x),
                            ),
                          ),
                          Text('Күңгірт',
                              style: TextStyle(color: context.pal.muted, fontSize: 12.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SectionTitle('Деректер'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    _tile(context, Icons.backup_rounded, AppColors.info, 'Резервтік көшірме жасау',
                        'Барлық деректерді буферге көшіру (JSON)', () {
                      Clipboard.setData(ClipboardData(text: store.exportJson()));
                      toast(context,
                          'Көшірме буферде. Оны Telegram/WhatsApp-та өзіңізге жіберіп сақтаңыз.');
                    }),
                    _tile(context, Icons.settings_backup_restore_rounded, AppColors.info,
                        'Көшірмеден қалпына келтіру', 'Сақталған JSON мәтінін қою',
                        () => _import(context)),
                    _tile(context, Icons.table_chart_rounded, AppColors.primary,
                        'Тауарлар тізімі (CSV)', 'Excel / Google Sheets-ке қоюға болады', () {
                      Clipboard.setData(ClipboardData(text: store.productsCsv()));
                      toast(context, '${store.products.length} тауар CSV ретінде көшірілді');
                    }),
                    _tile(context, Icons.receipt_long_rounded, AppColors.primary,
                        'Операциялар (CSV)', 'Барлық кіріс-шығыс тарихы', () {
                      Clipboard.setData(ClipboardData(text: store.operationsCsv()));
                      toast(context, '${store.operations.length} операция CSV ретінде көшірілді');
                    }),
                  ],
                ),
              ),
              const SectionTitle('Жасанды интеллект (ЖИ)'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                                value: false,
                                icon: Icon(Icons.bolt_rounded),
                                label: Text('Жылдам')),
                            ButtonSegment(
                                value: true,
                                icon: Icon(Icons.psychology_rounded),
                                label: Text('Ақылды')),
                          ],
                          selected: {store.aiSmart},
                          onSelectionChanged: (v) => store.setAiSmart(v.first),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 16, 4),
                      child: Text(
                        store.aiSmart
                            ? 'Ақылды: тереңірек талдайды, бірақ сәл баяу жауап береді.'
                            : 'Жылдам: 2–4 секундта жауап береді, күнделікті жұмысқа ыңғайлы.',
                        style: TextStyle(color: pal.muted, fontSize: 12.5),
                      ),
                    ),
                    _tile(
                        context,
                        Icons.key_rounded,
                        AppColors.violet,
                        'API кілті (Gemini)',
                        store.aiKey.isEmpty
                            ? 'Кірістірілген кілт қолданылады'
                            : 'Өз кілтіңіз: ••••${store.aiKey.length > 4 ? store.aiKey.substring(store.aiKey.length - 4) : ''}',
                        () async {
                      final t = await askText(context,
                          title: 'Gemini API кілті',
                          initial: store.aiKey,
                          label: 'Кілт',
                          hint: 'Бос қалдырсаңыз — кірістірілген кілт');
                      if (t != null) store.setAiKey(t);
                    }),
                    _tile(context, Icons.wifi_tethering_rounded, AppColors.primary,
                        'Байланысты тексеру', 'ЖИ серверіне сынақ сұрау жіберу', () async {
                      toast(context, 'Тексеріп жатырмын...');
                      final r = await Ai.generate(store,
                          system: 'Қысқа жауап бер.',
                          contents: [
                            {
                              'role': 'user',
                              'parts': [
                                {'text': 'Бір сөзбен «Дайын» деп жауап бер.'}
                              ]
                            }
                          ]);
                      if (!context.mounted) return;
                      toast(context,
                          r.ok ? 'ЖИ жұмыс істеп тұр ✓ (${r.model})' : 'ЖИ қолжетімсіз: ${r.error}',
                          error: !r.ok);
                    }),
                  ],
                ),
              ),
              const SectionTitle('Басқа'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    _tile(context, Icons.school_rounded, AppColors.violet, 'Қалай қолдану керек?',
                        'Қысқа нұсқаулық', () => showHelp(context)),
                    _tile(context, Icons.rocket_launch_rounded, AppColors.pink,
                        'Үлгі деректерді жүктеу', 'Қолданбаның мүмкіндіктерімен танысу үшін',
                        () async {
                      if (store.products.isNotEmpty) {
                        final ok = await confirm(context,
                            title: 'Үлгі деректер',
                            message:
                                'Қазіргі деректер өшіріліп, орнына үлгі деректер жүктеледі. Алдымен резервтік көшірме жасаған жөн.',
                            ok: 'Жүктеу',
                            danger: true);
                        if (!ok) return;
                      }
                      store.loadDemo();
                      if (context.mounted) toast(context, 'Үлгі деректер жүктелді');
                    }),
                    _tile(context, Icons.delete_forever_rounded, AppColors.danger,
                        'Барлық деректерді өшіру', 'Тауар, санат және тарих толық өшеді',
                        () async {
                      final ok = await confirm(context,
                          title: 'Барлығын өшіру',
                          message:
                              'Барлық тауар, санат және операциялар біржола өшіріледі. Бұл әрекетті қайтару мүмкін емес!',
                          ok: 'Өшіру',
                          danger: true);
                      if (!ok) return;
                      store.clearAll();
                      if (context.mounted) toast(context, 'Деректер өшірілді');
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: Text(
                  'Smart Inventory 2.0 • ${store.products.length} тауар • ${store.operations.length} операция',
                  style: TextStyle(color: pal.muted, fontSize: 12),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ImportDialog extends StatefulWidget {
  const _ImportDialog();

  @override
  State<_ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<_ImportDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    if (d?.text != null && mounted) setState(() => _c.text = d!.text!);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Көшірмені қою'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            TextField(
              controller: _c,
              minLines: 4,
              maxLines: 8,
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
              decoration: const InputDecoration(hintText: '{ "version": 3, ... }'),
            ),
            TextButton.icon(
              onPressed: _paste,
              icon: const Icon(Icons.content_paste_rounded, size: 18),
              label: const Text('Буферден қою'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Болдырмау')),
        FilledButton(
            onPressed: () => Navigator.pop(context, _c.text), child: const Text('Жалғастыру')),
      ],
    );
  }
}

// =====================================================================
// ЖАСАНДЫ ИНТЕЛЛЕКТ (ЖИ)
//  • Чат: сұраққа нақты деректеріңізге сүйеніп жауап береді
//  • Командалар: «Коладан 3 дана саттым», «Нан 20 дана келді»,
//    «Сүттің бағасын 550 теңге қыл», «Жаңа тауар: Fanta 1 л, 600 теңге, 24 дана»
//    — бәрі «Орындау» батырмасын басқанда ғана жазылады
//  • Тауар карточкасын атауы бойынша автоматты толтыру
//  • Басты беттегі күндік ЖИ шолуы
//  • Интернет болмаса — қолданбаның өз талдауы мен командаларды тануы
// =====================================================================

/// Кілтті кодқа жазбаған дұрыс! Іске қосқанда беріңіз:
///   flutter run --dart-define=GEMINI_API_KEY=сіздің_кілтіңіз
/// немесе қолданбадағы «Баптаулар → Жасанды интеллект → API кілті».
const String kBuiltInAiKey = String.fromEnvironment(
  'GEMINI_API_KEY',
  defaultValue: 'AQ.Ab8RN6IRjPnebqfZVL0sUR1QND88SmAWtcV78dx0n6731JKbcA',
);

class AiResult {
  final String? text;
  final String error;
  final String model;
  const AiResult(this.text, this.error, this.model);
  bool get ok => text != null;
}

class Ai {
  static String key(InventoryStore s) =>
      s.aiKey.trim().isNotEmpty ? s.aiKey.trim() : kBuiltInAiKey;

  /// Бірінші модель жауап бермесе, келесісі қолданылады
  static List<String> models(InventoryStore s) => s.aiSmart
      ? const ['gemini-3.5-flash', 'gemini-3.1-flash-lite', 'gemini-flash-latest']
      : const ['gemini-3.1-flash-lite', 'gemini-flash-lite-latest', 'gemini-3.5-flash'];

  static Future<AiResult> generate(
    InventoryStore s, {
    required String system,
    required List<Map<String, dynamic>> contents,
    Map<String, dynamic>? schema,
    double temperature = 0.4,
  }) async {
    final k = key(s);
    if (k.isEmpty) return const AiResult(null, 'API кілті берілмеген', '');
    final body = jsonEncode({
      'system_instruction': {
        'parts': [
          {'text': system}
        ]
      },
      'contents': contents,
      'generationConfig': {
        'maxOutputTokens': 4096,
        'temperature': temperature,
        if (schema != null) 'responseMimeType': 'application/json',
        'responseSchema': ?schema,
      },
    });

    var err = '';
    for (final m in models(s)) {
      try {
        final r = await http
            .post(
              Uri.parse(
                  'https://generativelanguage.googleapis.com/v1beta/models/$m:generateContent'),
              headers: {'Content-Type': 'application/json', 'x-goog-api-key': k},
              body: body,
            )
            .timeout(const Duration(seconds: 30));
        dynamic data;
        try {
          data = jsonDecode(utf8.decode(r.bodyBytes));
        } catch (_) {}
        if (r.statusCode == 200 && data is Map) {
          final cands = data['candidates'];
          final parts = cands is List && cands.isNotEmpty
              ? ((cands[0]['content']?['parts'] as List?) ?? const [])
              : const [];
          final text = parts
              .map((p) =>
                  p is Map && p['thought'] != true && p['text'] is String ? p['text'] as String : '')
              .join();
          if (text.trim().isNotEmpty) return AiResult(text, '', m);
          err = 'бос жауап келді';
          continue;
        }
        final msg = data is Map && data['error'] is Map ? '${data['error']['message'] ?? ''}' : '';
        err = 'HTTP ${r.statusCode}${msg.isEmpty ? '' : ': ${msg.length > 120 ? msg.substring(0, 120) : msg}'}';
        if (r.statusCode == 401 || r.statusCode == 403) break; // кілт қате
        if (r.statusCode == 400 && msg.toLowerCase().contains('api key')) break;
      } catch (_) {
        err = 'интернет байланысы жоқ немесе сервер жауап бермеді';
      }
    }
    return AiResult(null, err, '');
  }

  static Map<String, dynamic>? decodeJson(String text) {
    var t = text.trim();
    if (t.startsWith('```')) {
      t = t.replaceAll(RegExp(r'^```[a-zA-Z]*'), '').replaceAll(RegExp(r'```$'), '').trim();
    }
    Map<String, dynamic>? tryParse(String x) {
      try {
        final d = jsonDecode(x);
        return d is Map ? Map<String, dynamic>.from(d) : null;
      } catch (_) {
        return null;
      }
    }

    final d = tryParse(t);
    if (d != null) return d;
    final a = t.indexOf('{'), b = t.lastIndexOf('}');
    return a >= 0 && b > a ? tryParse(t.substring(a, b + 1)) : null;
  }

  /// Markdown белгілерін тазалау
  static String clean(String t) => t
      .replaceAll('**', '')
      .replaceAll(RegExp(r'^\s*[\*\-]\s+', multiLine: true), '• ')
      .replaceAll(RegExp(r'^#+\s*', multiLine: true), '')
      .trim();
}

// ---------------------------------------------------------------------
// ЖИ-ге берілетін деректер мен нұсқаулар
// ---------------------------------------------------------------------
String aiDataContext(InventoryStore s) {
  final m = s.stats(from: daysAgo(29));
  final w = s.stats(from: daysAgo(6));
  final t = s.stats(from: daysAgo(0));
  final prods = s.products.map((p) {
    final dl = s.daysLeft(p);
    final sold = s.outflowQty(p, daysAgo(29));
    return '- ${p.name} | санат: ${s.categoryName(p.categoryId)} | қалдық: ${fmtQty(p.quantity)} ${p.unit}'
        ' | шек: ${fmtQty(p.minStock)} | баға: ${money(p.price)} ₸ | өзіндік құны: ${money(p.cost)} ₸'
        ' | 30 күнде шықты: ${fmtQty(sold)} | жетеді: ${dl == null ? 'белгісіз' : '${dl.floor()} күн'}'
        '${p.expiry != null ? ' | жарамдылық мерзімі: ${fmtDay(p.expiry!)}' : ''}';
  }).join('\n');
  final top = s
      .topSellers(from: daysAgo(29), n: 5)
      .map((e) => '${e.key.name} (${money(e.value)} ₸)')
      .join(', ');
  final low = s.lowStock.map((p) => p.name).join(', ');
  final cats = s.categories.map((c) => c.name).join(', ');

  return 'ДҮКЕН: ${s.shopName}. Бүгін: ${fmtDay(DateTime.now())}.\n'
      'Қор құны (сату бағасымен): ${money(s.totalValue)} ₸; өзіндік құны: ${money(s.totalCost)} ₸\n'
      'Бүгін: түсім ${money(t.revenue)} ₸, пайда ${money(t.profit)} ₸, ${t.sales} сату\n'
      '7 күн: түсім ${money(w.revenue)} ₸, пайда ${money(w.profit)} ₸\n'
      '30 күн: түсім ${money(m.revenue)} ₸, пайда ${money(m.profit)} ₸, маржа ${m.margin.round()}%, '
      'есептен шығару ${money(m.writeOff)} ₸\n'
      'Ең көп сатылатын (30 күн): ${top.isEmpty ? 'жоқ' : top}\n'
      'Аз қалғандар: ${low.isEmpty ? 'жоқ' : low}\n'
      'Санаттар: ${cats.isEmpty ? 'жоқ' : cats}\n\n'
      'ТАУАРЛАР:\n${prods.isEmpty ? '(әзірге тауар жоқ)' : prods}';
}

String aiChatSystem(InventoryStore s) =>
    'Сен «Smart Inventory» қойма қосымшасының ЖИ көмекшісісің. Тек қазақша жауап бер.\n'
    'ЕРЕЖЕЛЕР:\n'
    '1. Жауапты JSON түрінде бер: reply — пайдаланушыға қысқа, нақты жауап (тізім керек болса әр жолды «• » деп баста, '
    'сандарды ₸-пен жаз); actions — орындалатын әрекеттер тізімі.\n'
    '2. Пайдаланушы операция айтса (сатты, келді, бүлінді, қайтарды, бағаны өзгерт, шекті өзгерт, түгендеу, жаңа тауар қос), '
    'әрқайсысын actions-қа бөлек жаз. product өрісіне ТАУАРЛАР тізіміндегі атауды ДӘЛ көшір '
    '(addProduct болса — жаңа тауардың атауы).\n'
    '3. Түрлері: sale — сату; purchase — тауар келді/сатып алдық; writeOff — бүлінді, ескірді; '
    'returnIn — клиент қайтарды; returnOut — жеткізушіге қайтардық; stocktake — нақты қалдық (qty); '
    'setPrice — жаңа сату бағасы (price); setCost — жаңа өзіндік құн (price); setMinStock — жаңа аз қалу шегі (qty); '
    'addProduct — жаңа тауар (product, qty — бастапқы саны, price — сату бағасы, cost, category, unit).\n'
    '4. Әрекеттер пайдаланушы «Орындау» басқанда ғана жазылады. Сондықтан reply-да «жазылды» деме — '
    'не істелетінін қысқа айтып, «растаңыз» де.\n'
    '5. Сан айтылмаса, қисынды болса qty=1 қой. Бағасы айтылмаса price өрісін қоспа.\n'
    '6. Қоймадағы қалдықтан көп сату мүмкін емес — оны reply-да ескерт.\n'
    '7. Жай сұрақ қойылса, actions бос болсын. Деректерде жоқ нәрсені ойдан шығарма.\n\n'
    '${aiDataContext(s)}';

const Map<String, dynamic> kChatSchema = {
  'type': 'OBJECT',
  'properties': {
    'reply': {'type': 'STRING'},
    'actions': {
      'type': 'ARRAY',
      'items': {
        'type': 'OBJECT',
        'properties': {
          'type': {
            'type': 'STRING',
            'enum': [
              'sale', 'purchase', 'writeOff', 'returnIn', 'returnOut', 'stocktake',
              'setPrice', 'setCost', 'setMinStock', 'addProduct'
            ],
          },
          'product': {'type': 'STRING'},
          'qty': {'type': 'NUMBER'},
          'price': {'type': 'NUMBER'},
          'cost': {'type': 'NUMBER'},
          'category': {'type': 'STRING'},
          'unit': {'type': 'STRING'},
        },
        'required': ['type', 'product'],
      },
    },
  },
  'required': ['reply'],
};

const Map<String, dynamic> kBriefSchema = {
  'type': 'OBJECT',
  'properties': {
    'headline': {'type': 'STRING'},
    'points': {
      'type': 'ARRAY',
      'items': {'type': 'STRING'},
    },
  },
  'required': ['headline', 'points'],
};

const Map<String, dynamic> kProductSchema = {
  'type': 'OBJECT',
  'properties': {
    'category': {'type': 'STRING'},
    'unit': {'type': 'STRING'},
    'price': {'type': 'NUMBER'},
    'cost': {'type': 'NUMBER'},
    'minStock': {'type': 'NUMBER'},
    'description': {'type': 'STRING'},
  },
  'required': ['category', 'unit'],
};

// ---------------------------------------------------------------------
// ЖИ әрекеттері (командалар) және чат хабарламалары
// ---------------------------------------------------------------------
enum AiActStatus {
  pending('күтуде'),
  done('орындалды'),
  cancelled('бас тартылды'),
  failed('орындалмады');

  const AiActStatus(this.label);
  final String label;
}

class AiAction {
  final String type;
  final String product;
  final double? qty;
  final double? price;
  final double? cost;
  final String category;
  final String unit;
  AiActStatus status;
  String note;

  AiAction({
    required this.type,
    required this.product,
    this.qty,
    this.price,
    this.cost,
    this.category = '',
    this.unit = '',
    this.status = AiActStatus.pending,
    this.note = '',
  });

  static double? _n(dynamic v) => v == null ? null : toD(v);

  factory AiAction.fromJson(Map<String, dynamic> j) => AiAction(
        type: '${j['type'] ?? ''}',
        product: '${j['product'] ?? ''}'.trim(),
        qty: _n(j['qty']),
        price: _n(j['price']),
        cost: _n(j['cost']),
        category: '${j['category'] ?? ''}'.trim(),
        unit: '${j['unit'] ?? ''}'.trim(),
        status: AiActStatus.values.asNameMap()['${j['status']}'] ?? AiActStatus.pending,
        note: '${j['note'] ?? ''}',
      );

  Map<String, dynamic> toJson() => {
        'type': type,
        'product': product,
        'qty': qty,
        'price': price,
        'cost': cost,
        'category': category,
        'unit': unit,
        'status': status.name,
        'note': note,
      };

  String get label => switch (type) {
        'sale' => 'Сату',
        'purchase' => 'Кіріс (тауар келді)',
        'writeOff' => 'Есептен шығару',
        'returnIn' => 'Клиент қайтарды',
        'returnOut' => 'Жеткізушіге қайтару',
        'stocktake' => 'Түгендеу',
        'setPrice' => 'Сату бағасын өзгерту',
        'setCost' => 'Өзіндік құнын өзгерту',
        'setMinStock' => 'Аз қалу шегін өзгерту',
        'addProduct' => 'Жаңа тауар қосу',
        _ => 'Әрекет',
      };

  IconData get icon => switch (type) {
        'sale' => Icons.point_of_sale_rounded,
        'purchase' => Icons.local_shipping_rounded,
        'writeOff' => Icons.delete_sweep_rounded,
        'returnIn' => Icons.assignment_return_rounded,
        'returnOut' => Icons.undo_rounded,
        'stocktake' => Icons.fact_check_rounded,
        'setPrice' || 'setCost' => Icons.price_change_rounded,
        'setMinStock' => Icons.warning_amber_rounded,
        'addProduct' => Icons.add_box_rounded,
        _ => Icons.bolt_rounded,
      };

  Color get color => switch (type) {
        'sale' || 'writeOff' || 'returnOut' => AppColors.danger,
        'purchase' || 'returnIn' => AppColors.primary,
        'addProduct' => AppColors.violet,
        _ => AppColors.info,
      };
}

class AiMsg {
  final bool user;
  final String text;
  final List<AiAction> actions;
  final bool offline;
  AiMsg(this.user, this.text, {List<AiAction>? actions, this.offline = false})
      : actions = actions ?? [];

  factory AiMsg.fromJson(Map<String, dynamic> j) => AiMsg(
        j['user'] == true,
        '${j['text'] ?? ''}',
        offline: j['offline'] == true,
        actions: [
          for (final a in (j['actions'] as List? ?? const []))
            if (a is Map) AiAction.fromJson(Map<String, dynamic>.from(a)),
        ],
      );

  Map<String, dynamic> toJson() => {
        'user': user,
        'text': text,
        'offline': offline,
        'actions': actions.map((a) => a.toJson()).toList(),
      };

  /// ЖИ-ге контекст ретінде жіберілетін мәтін
  String historyText(InventoryStore s) {
    if (actions.isEmpty) return text;
    final acts = actions
        .map((a) => '${a.label}: ${describeAiAction(s, a)} — ${a.status.label}')
        .join('; ');
    return '$text\n[Ұсынылған әрекеттер: $acts]';
  }
}

// ---------------------------------------------------------------------
// Тауарды атауы бойынша табу (қазақша жалғауларды ескереді)
// ---------------------------------------------------------------------
String normName(String s) => s
    .toLowerCase()
    .replaceAll('ё', 'е')
    .replaceAll(RegExp(r'[^\p{L}\p{N}.\s]', unicode: true), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

List<String> _aiWords(String s) => normName(s).split(' ').where((w) => w.isNotEmpty).toList();

String _aiStem(String w) => w.length <= 3 ? w : w.substring(0, math.max(3, w.length - 2));

double _productScore(Product p, String text) {
  final words = _aiWords(text);
  final toks =
      _aiWords(p.name).where((t) => t.length >= 3 && !RegExp(r'^[\d.]+$').hasMatch(t)).toList();
  if (toks.isEmpty) return 0;
  var hit = 0;
  for (final t in toks) {
    final st = _aiStem(t);
    if (words.any((w) => w.startsWith(st) || (w.length >= 3 && t.startsWith(_aiStem(w))))) hit++;
  }
  return hit / toks.length + hit * 0.01;
}

Product? matchProduct(InventoryStore s, String name) {
  final n = normName(name);
  if (n.isEmpty) return null;
  for (final p in s.products) {
    if (normName(p.name) == n) return p;
  }
  Product? best;
  var bestScore = 0.0;
  for (final p in s.products) {
    final pn = normName(p.name);
    var sc = _productScore(p, name);
    if (pn.contains(n) || n.contains(pn)) sc += 0.5;
    if (sc > bestScore) {
      bestScore = sc;
      best = p;
    }
  }
  return bestScore >= 0.5 ? best : null;
}

// ---------------------------------------------------------------------
// Интернетсіз командаларды тану: «коладан 3 дана саттым, нан 10 келді»
// ---------------------------------------------------------------------
String? _verbType(String c) {
  if (c.contains('баға')) return 'setPrice';
  if (c.contains('қайтар')) return c.contains('жеткізуші') ? 'returnOut' : 'returnIn';
  if (RegExp(r'сатып ал|кел(ді|ген|еді)|әкел|алдым|алып келд|кіріс|түсті|қабылда').hasMatch(c)) {
    return 'purchase';
  }
  if (RegExp(r'бүлін|сын(ды|ған)|ескір|есептен|шіри|лақтыр|мерзімі өт|жарамсыз').hasMatch(c)) {
    return 'writeOff';
  }
  if (RegExp(r'сат|кетті').hasMatch(c)) return 'sale';
  return null;
}

List<AiAction> parseLocalCommands(InventoryStore s, String text) {
  final out = <AiAction>[];
  final parts =
      text.toLowerCase().split(RegExp(r'[,;\n]|\s+және\s+|\s+сосын\s+|\s+тағы\s+'));
  for (final c in parts) {
    final type = _verbType(c);
    if (type == null) continue;
    final p = matchProduct(s, c);
    if (p == null) continue;
    final nameNums = RegExp(r'\d+(?:[.,]\d+)?')
        .allMatches(p.name)
        .map((m) => m.group(0)!.replaceAll(',', '.'))
        .toSet();
    double? n;
    for (final m in RegExp(r'\d+(?:[.,]\d+)?').allMatches(c)) {
      final v = m.group(0)!.replaceAll(',', '.');
      if (nameNums.contains(v)) continue;
      n = double.tryParse(v);
      break;
    }
    if (type == 'setPrice') {
      if (n != null) out.add(AiAction(type: type, product: p.name, price: n));
    } else {
      out.add(AiAction(type: type, product: p.name, qty: n ?? 1));
    }
  }
  return out;
}

String describeAiAction(InventoryStore s, AiAction a) {
  final p = a.type == 'addProduct' ? null : matchProduct(s, a.product);
  final name = p?.name ?? a.product;
  final unit = p?.unit ?? (a.unit.isEmpty ? 'дана' : a.unit);
  switch (a.type) {
    case 'setPrice':
      return '$name: ${p == null ? '' : '${tg(p.price)} → '}${tg(a.price ?? 0)}';
    case 'setCost':
      return '$name: өзіндік құны ${tg(a.price ?? a.cost ?? 0)}';
    case 'setMinStock':
      return '$name: шек ${fmtQty(a.qty ?? 0)} $unit';
    case 'stocktake':
      return '$name: ${p == null ? '' : '${fmtQty(p.quantity)} → '}${fmtQty(a.qty ?? 0)} $unit';
    case 'addProduct':
      return '$name — ${fmtQty(a.qty ?? 0)} $unit, ${tg(a.price ?? 0)}'
          '${a.category.isEmpty ? '' : ' • ${a.category}'}';
    default:
      final q = a.qty ?? 1;
      final price = a.price ?? (a.type == 'sale' ? p?.price : p?.cost) ?? 0;
      return '$name — ${fmtQty(q)} $unit${price > 0 ? ' • ${tg(q * price)}' : ''}';
  }
}

/// ЖИ ұсынған әрекетті орындау. Қате болса — мәтінін қайтарады.
String? executeAiAction(InventoryStore s, AiAction a) {
  if (a.type == 'addProduct') {
    final name = a.product.trim();
    if (name.isEmpty) return 'Тауар атауы жоқ';
    if (s.products.any((p) => normName(p.name) == normName(name))) {
      return '«$name» тауары бұрыннан бар';
    }
    final catName = a.category.trim();
    Category? cat = s.categories.where((c) => normName(c.name) == normName(catName)).firstOrNull;
    cat ??= catName.isNotEmpty
        ? s.addCategory(catName)
        : (s.categories.isNotEmpty ? s.categories.first : s.addCategory('Жалпы'));
    s.addProduct(Product(
      id: newId(),
      name: name,
      categoryId: cat.id,
      unit: a.unit.isEmpty ? 'дана' : a.unit,
      price: a.price ?? 0,
      cost: a.cost ?? 0,
      quantity: r3(a.qty ?? 0),
      minStock: s.defaultMinStock,
    ));
    return null;
  }

  final p = matchProduct(s, a.product);
  if (p == null) return '«${a.product}» тауары табылмады';
  if (a.type == 'setPrice') {
    final v = a.price;
    if (v == null || v < 0) return 'Жаңа баға көрсетілмеген';
    p.price = v;
    s.updateProduct(p);
    return null;
  }
  if (a.type == 'setCost') {
    final v = a.price ?? a.cost;
    if (v == null || v < 0) return 'Өзіндік құн көрсетілмеген';
    p.cost = v;
    s.updateProduct(p);
    return null;
  }
  if (a.type == 'setMinStock') {
    final v = a.qty;
    if (v == null || v < 0) return 'Жаңа шек көрсетілмеген';
    p.minStock = v;
    s.updateProduct(p);
    return null;
  }
  if (a.type == 'stocktake') {
    final v = a.qty;
    if (v == null || v < 0) return 'Нақты саны көрсетілмеген';
    final r = s.adjustTo(p, v, note: 'ЖИ арқылы түгендеу');
    return r.op == null && r.error != 'Қалдық өзгерген жоқ' ? r.error : null;
  }
  final type = switch (a.type) {
    'sale' => OpType.sale,
    'purchase' => OpType.purchase,
    'writeOff' => OpType.writeOff,
    'returnIn' => OpType.returnIn,
    'returnOut' => OpType.returnOut,
    _ => null,
  };
  if (type == null) return 'Белгісіз әрекет';
  final r = s.addOperation(p, type, a.qty ?? 1,
      unitPrice: (a.price ?? 0) > 0 ? a.price : null, note: 'ЖИ командасы');
  return r.error;
}

// ---------------------------------------------------------------------
// Интернетсіз жауап (қолданбаның өз талдауы)
// ---------------------------------------------------------------------
String localAnswer(InventoryStore s, String question) {
  final q = question.toLowerCase();
  final b = StringBuffer();
  bool has(List<String> words) => words.any(q.contains);

  if (s.products.isEmpty) {
    return 'Қоймада әлі тауар жоқ. «Тауарлар» бөлімінде тауар қосыңыз немесе маған '
        '«Жаңа тауар: Fanta 1 л, 600 теңге, 24 дана» деп жазыңыз.';
  }
  if (has(['аз қал', 'таусыл', 'бітіп', 'қалдық', 'аз ма'])) {
    final low = s.lowStock;
    if (low.isEmpty) {
      b.writeln('✅ Қазір барлық тауардың қоры жеткілікті.');
    } else {
      b.writeln('⚠️ Аз қалған тауарлар (${low.length}):');
      for (final p in low.take(10)) {
        b.writeln('• ${p.name}: ${fmtQty(p.quantity)} ${p.unit} (шек ${fmtQty(p.minStock)})');
      }
    }
    b.writeln();
  }
  if (has(['тапсырыс', 'сатып ал', 'алу керек', 'заказ', 'не алу'])) {
    final list = s.reorderList();
    if (list.isEmpty) {
      b.writeln('📦 Қазір тапсырыс беру қажет емес.');
    } else {
      var sum = 0.0;
      b.writeln('📦 Ұсынылатын тапсырыс:');
      for (final p in list.take(10)) {
        final n = s.suggestedOrder(p);
        sum += n * p.cost;
        b.writeln('• ${p.name} — ${fmtQty(n)} ${p.unit}');
      }
      if (sum > 0) b.writeln('Шамамен сомасы: ${tg(sum)}');
    }
    b.writeln();
  }
  if (has(['сатылым', 'түсім', 'талда', 'апта', 'табыс', 'арттыр', 'көбейт', 'шолу'])) {
    final w = s.stats(from: daysAgo(6));
    final prev = s.stats(from: daysAgo(13), to: daysAgo(6));
    final m = s.stats(from: daysAgo(29));
    b.writeln('📊 Сатылым:');
    b.writeln('• 7 күн: ${tg(w.revenue)} (пайда ${tg(w.profit)})');
    if (prev.revenue > 0) {
      final ch = (w.revenue - prev.revenue) / prev.revenue * 100;
      b.writeln('• Өткен аптамен салыстырғанда: ${ch >= 0 ? '+' : ''}${ch.round()}%');
    }
    b.writeln('• 30 күн: ${tg(m.revenue)}, пайда ${tg(m.profit)}, маржа ${m.margin.round()}%');
    final top = s.topSellers(from: daysAgo(29), n: 3);
    if (top.isNotEmpty) b.writeln('• Көшбасшылар: ${top.map((e) => e.key.name).join(', ')}');
    b.writeln();
  }
  if (has(['пайдалы', 'тиімді', 'маржа', 'үстеме'])) {
    final list = s.products.where((p) => p.cost > 0 && p.price > 0).toList()
      ..sort((a, b) => b.margin.compareTo(a.margin));
    if (list.isEmpty) {
      b.writeln('💰 Маржаны есептеу үшін тауарлардың өзіндік құнын енгізіңіз.');
    } else {
      b.writeln('💰 Ең жоғары маржа:');
      for (final p in list.take(3)) {
        b.writeln('• ${p.name}: ${p.margin.round()}% (${tg(p.price - p.cost)} / ${p.unit})');
      }
      final worst = list.last;
      if (worst.margin < 10) b.writeln('Ескерту: «${worst.name}» маржасы тек ${worst.margin.round()}%.');
    }
    b.writeln();
  }
  if (has(['мерзім', 'жарамды', 'ескір'])) {
    final ex = s.expiring();
    if (ex.isEmpty) {
      b.writeln('📅 Жақын 7 күнде мерзімі бітетін тауар жоқ.');
    } else {
      b.writeln('📅 Мерзімі жақын тауарлар:');
      for (final p in ex.take(8)) {
        b.writeln('• ${p.name}: ${expiryText(p.expiryDays!).toLowerCase()}');
      }
    }
    b.writeln();
  }
  if (has(['құн', 'капитал', 'қанша тұр', 'ақша'])) {
    b.writeln('🏷️ Қордың құны: ${tg(s.totalValue)} (өзіндік құны ${tg(s.totalCost)}).');
    b.writeln('Барлығын сатсаңыз, күтілетін пайда: ${tg(s.totalValue - s.totalCost)}.');
    b.writeln();
  }
  if (b.isEmpty) {
    b.writeln('📋 Қысқаша шолу:');
    b.writeln('• ${s.products.length} тауар, қор құны ${tg(s.totalValue)}');
    b.writeln('• Аз қалғандар: ${s.lowStock.length}');
    b.writeln('• 7 күндік түсім: ${tg(s.stats(from: daysAgo(6)).revenue)}');
    final tips = s.tips;
    if (tips.isNotEmpty) {
      b.writeln();
      b.writeln('💡 Кеңестер:');
      for (final t in tips.take(3)) {
        b.writeln('• ${t.text}');
      }
    }
  }
  return b.toString().trim();
}

// ---------------------------------------------------------------------
// Тауар карточкасын ЖИ толтыруы
// ---------------------------------------------------------------------
Future<Map<String, dynamic>?> aiSuggestProduct(InventoryStore s, String name) async {
  final cats = s.categories.map((c) => c.name).join(', ');
  final r = await Ai.generate(
    s,
    system: 'Сен Қазақстандағы шағын дүкенге арналған тауар каталогының сарапшысысың. '
        'Қысқа әрі нақты толтыр, тек қазақша.',
    contents: [
      {
        'role': 'user',
        'parts': [
          {
            'text': 'Тауар атауы: «$name».\n'
                'Бар санаттар: ${cats.isEmpty ? '(әзірге жоқ)' : cats}.\n'
                'category — бар санаттардың бірін ДӘЛ сол жазылуымен таңда; ешқайсысы сәйкес келмесе, '
                'жаңа қысқа санат атауын қазақша ұсын.\n'
                'unit — тауар ҚАЛАЙ сатылады, мына тізімнен: дана, кг, л, м, қорап, пачка, жәшік. '
                'Бөтелке, банка, қаптама, пакет түрінде сатылса — «дана» (атауында «1.5 л», '
                '«400 г» деп жазылса да); салмақпен сатылса — «кг»; құйып сатылса — «л».\n'
                'price — Қазақстандағы әдеттегі бөлшек сату бағасы (теңге, бүтін сан).\n'
                'cost — шамамен көтерме / сатып алу бағасы (теңге).\n'
                'minStock — шағын дүкен үшін «аз қалу шегі» (бүтін сан).\n'
                'description — 1 қысқа сөйлем (көлемі, түрі).'
          }
        ]
      }
    ],
    schema: kProductSchema,
    temperature: 0.2,
  );
  if (!r.ok) return null;
  return Ai.decodeJson(r.text!);
}

// ---------------------------------------------------------------------
// Күндік ЖИ шолуы
// ---------------------------------------------------------------------
Future<void> generateBrief(InventoryStore s) async {
  final r = await Ai.generate(
    s,
    system: 'Сен шағын дүкеннің ЖИ кеңесшісісің. Тек қазақша, қысқа және нақты жаз. '
        'Тек берілген деректерге сүйен.\n\n${aiDataContext(s)}',
    contents: [
      {
        'role': 'user',
        'parts': [
          {
            'text': 'Бүгінгі бизнес жағдайыма шолу жаса. headline — бір сөйлем, ең маңызды жаңалық. '
                'points — дәл 3 нақты әрекет немесе кеңес, әрқайсысы бір сөйлем, сандармен.'
          }
        ]
      }
    ],
    schema: kBriefSchema,
    temperature: 0.4,
  );
  if (r.ok) {
    final d = Ai.decodeJson(r.text!);
    if (d != null) {
      final head = Ai.clean('${d['headline'] ?? ''}');
      final pts = [
        for (final p in (d['points'] as List? ?? const [])) Ai.clean('$p'),
      ].where((p) => p.isNotEmpty).take(4).toList();
      if (head.isNotEmpty || pts.isNotEmpty) {
        s.setBrief([head.isEmpty ? 'Бүгінгі шолу' : head, ...pts].join('\n'), offline: false);
        return;
      }
    }
  }
  final st = s.stats(from: daysAgo(0));
  final tips = s.tips;
  s.setBrief(
    [
      'Бүгін: ${tg(st.revenue)} түсім, ${tg(st.profit)} пайда',
      ...tips.take(3).map((t) => t.text),
      if (tips.isEmpty) 'Барлық көрсеткіш қалыпты — жарайсыз!',
    ].join('\n'),
    offline: true,
  );
}

class AiBriefCard extends StatefulWidget {
  final InventoryStore store;
  const AiBriefCard({super.key, required this.store});

  @override
  State<AiBriefCard> createState() => _AiBriefCardState();
}

class _AiBriefCardState extends State<AiBriefCard> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    await generateBrief(widget.store);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final pal = context.pal;
    final has = s.hasTodayBrief;
    final lines =
        has ? s.aiBrief.split('\n').where((l) => l.trim().isNotEmpty).toList() : <String>[];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: alpha(AppColors.violet, pal.dark ? 0.35 : 0.22)),
        gradient: LinearGradient(
          colors: [
            alpha(AppColors.violet, pal.dark ? 0.26 : 0.10),
            alpha(AppColors.info, pal.dark ? 0.18 : 0.06),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Pulse(
                child: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: kAiGradient),
                  ),
                  child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(has ? lines.first : 'Бүгінгі жағдайды ЖИ талдасын',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15, height: 1.3)),
                    const SizedBox(height: 2),
                    Text(
                      has
                          ? (s.aiBriefOffline ? 'Офлайн талдау • бүгін' : 'Gemini ЖИ • бүгін')
                          : 'Сатылым, қор және пайда бойынша 3 нақты кеңес',
                      style: TextStyle(color: pal.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (has)
                _busy
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.2, color: AppColors.violet)),
                      )
                    : IconButton(
                        tooltip: 'Жаңарту',
                        visualDensity: VisualDensity.compact,
                        onPressed: _run,
                        icon: const Icon(Icons.refresh_rounded, color: AppColors.violet),
                      ),
            ],
          ),
          if (has) ...[
            const SizedBox(height: 12),
            for (final l in lines.skip(1))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: Icon(Icons.check_circle_rounded, size: 16, color: AppColors.violet),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(l.replaceFirst(RegExp(r'^[•\-dart pub global run flutterfire_cli:flutterfire configure\*]\s*'), ''),
                          style: const TextStyle(
                              height: 1.35, fontWeight: FontWeight.w600, fontSize: 13.5)),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: has
                ? OutlinedButton.icon(
                    onPressed: () => openAi(context, s),
                    style: OutlinedButton.styleFrom(
                        side: BorderSide(color: alpha(AppColors.violet, 0.5))),
                    icon: const Icon(Icons.chat_rounded, color: AppColors.violet),
                    label: const Text('ЖИ-ге сұрақ қою немесе команда беру',
                        style: TextStyle(color: AppColors.violet)),
                  )
                : FilledButton.icon(
                    onPressed: _busy ? null : _run,
                    style: FilledButton.styleFrom(backgroundColor: AppColors.violet),
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                        : const Icon(Icons.auto_awesome_rounded),
                    label: Text(_busy ? 'Талдап жатыр...' : 'Талдау жасау'),
                  ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// ЖИ КӨМЕКШІ БЕТІ (төменгі мәзірдегі «ЖИ» бөлімі)
// ---------------------------------------------------------------------
class AiPage extends StatefulWidget {
  final InventoryStore store;
  const AiPage({super.key, required this.store});

  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  static const _greeting = 'Сәлеметсіз бе! Мен — қоймаңыздың ЖИ көмекшісімін 🤖\n\n'
      'Маған былай жаза аласыз:\n'
      '• Сұрақ: «Қандай тауар аз қалды?», «Аптаны талда»\n'
      '• Сату / кіріс: «Коладан 3 дана саттым, нан 20 дана келді»\n'
      '• Баға: «Сүттің бағасын 550 теңге қыл»\n'
      '• Жаңа тауар: «Жаңа тауар Fanta 1 л, 600 теңге, 24 дана»\n\n'
      'Командаларды сіз «Орындау» басқанда ғана жазамын. '
      'Интернет болмаса да, деректеріңізге қарап жауап беремін.';

  static const List<String> _suggestions = [
    'Қандай тауарлар аз қалды?',
    'Нені тапсырыс беруім керек?',
    'Осы аптаны талда',
    'Қай тауар ең пайдалы?',
    'Мерзімі өтетін тауарлар бар ма?',
    'Сатылымды қалай арттырамын?',
  ];

  final _controller = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false;

  InventoryStore get s => widget.store;
  List<AiMsg> get _msgs => s.aiChat;

  @override
  void initState() {
    super.initState();
    if (_msgs.isEmpty) _msgs.add(AiMsg(false, _greeting));
    s.aiRequest.addListener(_onRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onRequest();
      _scrollToBottom();
    });
  }

  @override
  void dispose() {
    s.aiRequest.removeListener(_onRequest);
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onRequest() {
    final q = s.aiRequest.value;
    if (q == null || !mounted) return;
    s.aiRequest.value = null;
    _send(q);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty) return;
    if (_busy) {
      _controller.text = text;
      return;
    }
    setState(() {
      _msgs.add(AiMsg(true, text));
      _controller.clear();
      _busy = true;
    });
    s.saveAi();
    _scrollToBottom();

    final recent = _msgs.length > 14 ? _msgs.sublist(_msgs.length - 14) : _msgs.toList();
    final contents = <Map<String, dynamic>>[];
    for (final m in recent) {
      if (contents.isEmpty && !m.user) continue; // тарих пайдаланушыдан басталуы керек
      contents.add({
        'role': m.user ? 'user' : 'model',
        'parts': [
          {'text': m.historyText(s)}
        ],
      });
    }

    final r = await Ai.generate(s,
        system: aiChatSystem(s), contents: contents, schema: kChatSchema, temperature: 0.3);

    AiMsg reply;
    final d = r.ok ? Ai.decodeJson(r.text!) : null;
    if (r.ok && d != null) {
      final acts = <AiAction>[
        for (final a in (d['actions'] as List? ?? const []))
          if (a is Map) AiAction.fromJson(Map<String, dynamic>.from(a)),
      ];
      for (final a in acts) {
        if (a.type != 'addProduct' && matchProduct(s, a.product) == null) {
          a
            ..status = AiActStatus.failed
            ..note = '«${a.product}» тауары қоймада табылмады';
        }
      }
      var t = Ai.clean('${d['reply'] ?? ''}');
      if (t.isEmpty && acts.isNotEmpty) t = 'Төмендегі әрекеттерді тексеріп, «Орындау» басыңыз 👇';
      reply = AiMsg(false, t, actions: acts);
    } else if (r.ok) {
      reply = AiMsg(false, Ai.clean(r.text!));
    } else {
      final acts = parseLocalCommands(s, text);
      reply = AiMsg(
        false,
        acts.isNotEmpty
            ? 'Командаңызды түсіндім, тексеріп «Орындау» басыңыз 👇'
            : '${localAnswer(s, text)}\n\nℹ️ ЖИ серверіне қосылу мүмкін болмады (${r.error}), '
                'сондықтан қолданбаның өз талдауы жауап берді.',
        actions: acts,
        offline: true,
      );
    }

    _msgs.add(reply);
    s.saveAi();
    if (!mounted) return;
    setState(() => _busy = false);
    _scrollToBottom();
  }

  bool _run(AiAction a, {bool quiet = false}) {
    final err = executeAiAction(s, a);
    setState(() {
      a.status = err == null ? AiActStatus.done : AiActStatus.failed;
      a.note = err ?? '';
    });
    s.saveAi();
    if (!quiet) {
      if (err == null) {
        HapticFeedback.lightImpact();
        toast(context, '${a.label}: орындалды');
      } else {
        toast(context, err, error: true);
      }
    }
    return err == null;
  }

  void _runAll(AiMsg m) {
    var ok = 0, bad = 0;
    for (final a in m.actions.where((a) => a.status == AiActStatus.pending).toList()) {
      if (_run(a, quiet: true)) {
        ok++;
      } else {
        bad++;
      }
    }
    HapticFeedback.lightImpact();
    toast(context, '$ok әрекет орындалды${bad > 0 ? ', $bad қате' : ''}', error: ok == 0);
  }

  void _clear() {
    setState(() {
      _msgs
        ..clear()
        ..add(AiMsg(false, _greeting));
    });
    s.saveAi();
  }

  Widget _actionCard(AiAction a) {
    final pal = context.pal;
    final c = a.color;
    final pending = a.status == AiActStatus.pending;
    final Widget statusPill = switch (a.status) {
      AiActStatus.done => const Pill('Орындалды', AppColors.primary, icon: Icons.check_rounded),
      AiActStatus.cancelled => Pill('Бас тартылды', pal.muted),
      _ => const Pill('Орындалмады', AppColors.danger),
    };
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 8),
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: alpha(c, pending ? 0.55 : 0.2), width: pending ? 1.4 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(a.icon, c, size: 18, pad: 8),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.label,
                        style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12)),
                    Text(describeAiAction(s, a),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    if (a.status == AiActStatus.failed && a.note.isNotEmpty)
                      Text(a.note,
                          style: const TextStyle(color: AppColors.danger, fontSize: 12)),
                  ],
                ),
              ),
              if (!pending) statusPill,
            ],
          ),
          if (pending)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () {
                    setState(() => a.status = AiActStatus.cancelled);
                    s.saveAi();
                  },
                  child: Text('Бас тарту', style: TextStyle(color: pal.muted)),
                ),
                const SizedBox(width: 6),
                FilledButton.icon(
                  onPressed: () => _run(a),
                  style: FilledButton.styleFrom(
                    backgroundColor: c,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Орындау'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _message(AiMsg m) {
    final pal = context.pal;
    final maxW = MediaQuery.sizeOf(context).width * 0.8;
    final pendingCount = m.actions.where((a) => a.status == AiActStatus.pending).length;

    final bubble = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxW),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: m.user ? AppColors.primary : pal.card,
          border: m.user ? null : Border.all(color: pal.border),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(m.user ? 18 : 4),
            bottomRight: Radius.circular(m.user ? 4 : 18),
          ),
        ),
        child: SelectableText(
          m.text,
          style: TextStyle(color: m.user ? Colors.white : pal.ink, height: 1.4, fontSize: 14.5),
        ),
      ),
    );

    if (m.user) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [Flexible(child: bubble)]),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: kAiGradient),
                ),
                child: const Icon(Icons.auto_awesome_rounded, size: 16, color: Colors.white),
              ),
              const SizedBox(width: 8),
              if (m.text.isNotEmpty) Flexible(child: bubble),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 38),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (m.offline)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Pill('Офлайн режим', AppColors.warn, icon: Icons.cloud_off_rounded),
                  ),
                for (final a in m.actions) _actionCard(a),
                if (pendingCount >= 2)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _runAll(m),
                        style: FilledButton.styleFrom(backgroundColor: AppColors.violet),
                        icon: const Icon(Icons.done_all_rounded),
                        label: Text('Барлығын орындау ($pendingCount)'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final example = s.products.isEmpty
        ? 'Жаңа тауар: Fanta 1 л, 600 теңге, 24 дана'
        : '${s.products.first.name} 2 дана сатылды';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Pulse(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: kAiGradient),
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ЖИ көмекші',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                Text(s.aiSmart ? 'Ақылды режим • Gemini' : 'Жылдам режим • Gemini',
                    style: TextStyle(fontSize: 11.5, color: pal.muted)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: s.aiSmart ? 'Жылдам режимге ауысу' : 'Ақылды режимге ауысу',
            icon: Icon(s.aiSmart ? Icons.psychology_rounded : Icons.bolt_rounded,
                color: AppColors.violet),
            onPressed: () {
              s.setAiSmart(!s.aiSmart);
              toast(context, s.aiSmart ? 'Ақылды режим қосылды' : 'Жылдам режим қосылды');
            },
          ),
          IconButton(
            tooltip: 'Чатты тазалау',
            icon: const Icon(Icons.delete_sweep_rounded),
            onPressed: _busy ? null : _clear,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              itemCount: _msgs.length,
              itemBuilder: (context, i) => i == _msgs.length - 1
                  ? Reveal(key: ObjectKey(_msgs[i]), offset: 18, child: _message(_msgs[i]))
                  : _message(_msgs[i]),
            ),
          ),
          if (_busy)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.violet)),
                  const SizedBox(width: 8),
                  Text('ЖИ ойланып жатыр...', style: TextStyle(color: pal.muted, fontSize: 12)),
                ],
              ),
            ),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: const Icon(Icons.receipt_long_rounded,
                        size: 16, color: AppColors.primary),
                    label: const Text('Команда мысалы', style: TextStyle(fontSize: 12.5)),
                    onPressed: () => setState(() {
                      _controller.text = example;
                      _controller.selection =
                          TextSelection.collapsed(offset: _controller.text.length);
                    }),
                  ),
                ),
                for (final q in _suggestions)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      avatar: const Icon(Icons.bolt_rounded, size: 16, color: AppColors.violet),
                      label: Text(q, style: const TextStyle(fontSize: 12.5)),
                      onPressed: _busy ? null : () => _send(q),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            decoration: BoxDecoration(
              color: pal.card,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              boxShadow: [
                BoxShadow(
                  color: alpha(Colors.black, pal.dark ? 0.4 : 0.06),
                  blurRadius: 22,
                  offset: const Offset(0, -6),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Сұрақ немесе команда жазыңыз...',
                        fillColor: pal.subtle,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(26),
                            borderSide: BorderSide.none),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(26),
                            borderSide: BorderSide.none),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                        backgroundColor: AppColors.violet, minimumSize: const Size(48, 48)),
                    icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    onPressed: _busy ? null : () => _send(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
