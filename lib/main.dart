import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const IspanakApp());
}

// ============================================================
// ıspanak - renkler ve sabitler
// ============================================================

const Color forest = Color(0xFF18392F);
const Color green = Color(0xFF587664);
const Color lime = Color(0xFFD8C6A0);
const Color cream = Color(0xFFF5F2EC);
const Color paleGreen = Color(0xFFE8EEE8);
const Color blue = Color(0xFFE8EEF0);
const Color orange = Color(0xFFF2E8DB);
const Color ink = Color(0xFF202923);
const Color muted = Color(0xFF818982);
const Color line = Color(0xFFE8E3DA);
const Color paper = Color(0xFFFFFEFC);
const Color gold = Color(0xFFC5A873);
const List<String> mealTypes = <String>[
  'Kahvaltı',
  'Öğle Yemeği',
  'Ara Öğün',
  'Akşam Yemeği',
];
const List<String> defaultSelectedMealTypes = <String>[
  'Kahvaltı', 'Öğle Yemeği', 'Akşam Yemeği',
];

// ============================================================
// İLK AÇILIŞ KİŞİSELLEŞTİRME AKIŞI (18 ADIM)
// ============================================================

class OnboardingAnswers {
  final String name;
  final List<String> stores;
  final String goalReason;
  final List<String> blockers;
  final String sex;
  final int age;
  final double heightCm;
  final double weightKg;
  final double activityFactor;
  final String activityLabel;
  final String goal;
  final List<String> selectedMeals;
  final Map<String, String> mealStyles;
  final String diet;
  final bool lowCarb;
  final List<String> allergies;
  final List<String> dislikedIngredients;
  final List<String> foodStyles;
  final List<String> kitchenTools;
  final int adults;
  final bool hasChildren;
  final List<String> selectedDays;
  final int weeklyBudget;
  final String repeatMode;
  final String cookingEffort;
  final DateTime planStartDate;

  const OnboardingAnswers({
    required this.name,
    required this.stores,
    required this.goalReason,
    required this.blockers,
    required this.sex,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.activityFactor,
    required this.activityLabel,
    required this.goal,
    required this.selectedMeals,
    required this.mealStyles,
    required this.diet,
    required this.lowCarb,
    required this.allergies,
    required this.dislikedIngredients,
    required this.foodStyles,
    required this.kitchenTools,
    required this.adults,
    required this.hasChildren,
    required this.selectedDays,
    required this.weeklyBudget,
    required this.repeatMode,
    required this.cookingEffort,
    required this.planStartDate,
  });

  int get dailyCalorieTarget {
    final double bmr = 10 * weightKg + 6.25 * heightCm - 5 * age +
        (sex == 'Erkek' ? 5 : -161);
    final double adjustment = goal == 'Kilo vermek'
        ? -300
        : (goal == 'Kilo almak' ? 200 : 0);
    return (bmr * activityFactor + adjustment).round().clamp(1200, 4000).toInt();
  }

  int get proteinTarget => (weightKg * (goal == 'Kilo almak' ? 1.8 : 1.6)).round();

  UserProfile toUserProfile() {
    final List<String> restrictions = <String>{
      ...allergies,
      ...dislikedIngredients,
    }.where((String value) => value.trim().isNotEmpty).toList();
    return UserProfile(
      name: name.trim(),
      age: age,
      heightCm: heightCm,
      weightKg: weightKg,
      sex: sex,
      activityFactor: activityFactor,
      goal: goal,
      diet: diet,
      allergies: restrictions.join(', '),
      selectedMeals: selectedMeals,
      cookingEffort: cookingEffort,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'stores': stores,
        'goalReason': goalReason,
        'blockers': blockers,
        'sex': sex,
        'age': age,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'activityFactor': activityFactor,
        'activityLabel': activityLabel,
        'goal': goal,
        'selectedMeals': selectedMeals,
        'mealStyles': mealStyles,
        'diet': diet,
        'lowCarb': lowCarb,
        'allergies': allergies,
        'dislikedIngredients': dislikedIngredients,
        'foodStyles': foodStyles,
        'kitchenTools': kitchenTools,
        'adults': adults,
        'hasChildren': hasChildren,
        'selectedDays': selectedDays,
        'weeklyBudget': weeklyBudget,
        'repeatMode': repeatMode,
        'cookingEffort': cookingEffort,
        'planStartDate': planStartDate.toIso8601String(),
      };

  factory OnboardingAnswers.fromJson(Map<String, dynamic> json) {
    return OnboardingAnswers(
      name: json['name'] as String? ?? '',
      stores: (json['stores'] as List?)?.whereType<String>().toList() ?? <String>['BİM', 'A101', 'ŞOK', 'Migros'],
      goalReason: json['goalReason'] as String? ?? 'Daha sağlıklı beslenmek',
      blockers: (json['blockers'] as List?)?.whereType<String>().toList() ?? <String>[],
      sex: json['sex'] as String? ?? 'Kadın',
      age: (json['age'] as num?)?.toInt() ?? 30,
      heightCm: (json['heightCm'] as num?)?.toDouble() ?? 170,
      weightKg: (json['weightKg'] as num?)?.toDouble() ?? 70,
      activityFactor: (json['activityFactor'] as num?)?.toDouble() ?? 1.2,
      activityLabel: json['activityLabel'] as String? ?? 'Çoğunlukla oturuyorum',
      goal: json['goal'] as String? ?? 'Korumak',
      selectedMeals: (json['selectedMeals'] as List?)?.whereType<String>().where(mealTypes.contains).toList() ?? defaultSelectedMealTypes,
      mealStyles: Map<String, String>.from(json['mealStyles'] as Map? ?? <String, String>{}),
      diet: json['diet'] as String? ?? 'Hepsi',
      lowCarb: json['lowCarb'] as bool? ?? false,
      allergies: (json['allergies'] as List?)?.whereType<String>().toList() ?? <String>[],
      dislikedIngredients: (json['dislikedIngredients'] as List?)?.whereType<String>().toList() ?? <String>[],
      foodStyles: (json['foodStyles'] as List?)?.whereType<String>().toList() ?? <String>[],
      kitchenTools: (json['kitchenTools'] as List?)?.whereType<String>().toList() ?? <String>[],
      adults: (json['adults'] as num?)?.toInt() ?? 1,
      hasChildren: json['hasChildren'] as bool? ?? false,
      selectedDays: (json['selectedDays'] as List?)?.whereType<String>().toList() ?? <String>['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'],
      weeklyBudget: (json['weeklyBudget'] as num?)?.toInt() ?? 1800,
      repeatMode: json['repeatMode'] as String? ?? 'Çoğu gün yeni bir şey',
      cookingEffort: json['cookingEffort'] as String? ?? 'Dengeli',
      planStartDate: DateTime.tryParse(json['planStartDate'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class AppEntryGate extends StatefulWidget {
  const AppEntryGate({super.key});

  @override
  State<AppEntryGate> createState() => _AppEntryGateState();
}

class _AppEntryGateState extends State<AppEntryGate> {
  bool checking = true;
  bool onboardingComplete = false;

  @override
  void initState() {
    super.initState();
    _checkFirstLaunch();
  }

  Future<void> _checkFirstLaunch() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      onboardingComplete = prefs.getBool('ispanak_onboarding_complete_v1') ?? false;
    } catch (_) {
      onboardingComplete = false;
    }
    if (mounted) setState(() => checking = false);
  }

  Future<void> _finishOnboarding(OnboardingAnswers answers) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('ispanak_onboarding_answers_v1', jsonEncode(answers.toJson()));
    await prefs.setString('ispanak_profile_v1', jsonEncode(answers.toUserProfile().toJson()));
    await prefs.setBool('ispanak_onboarding_complete_v1', true);
    if (mounted) setState(() => onboardingComplete = true);
  }

  @override
  Widget build(BuildContext context) {
    if (checking) {
      return const Scaffold(
        backgroundColor: cream,
        body: Center(child: CircularProgressIndicator(color: forest)),
      );
    }
    if (!onboardingComplete) {
      return OnboardingFlow(onFinish: _finishOnboarding);
    }
    return const MainShell();
  }
}

typedef OnboardingFinish = Future<void> Function(OnboardingAnswers answers);

class OnboardingFlow extends StatefulWidget {
  final OnboardingFinish onFinish;
  const OnboardingFlow({super.key, required this.onFinish});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  static const int totalSteps = 19;
  int step = 0;
  final TextEditingController nameController = TextEditingController();
  final TextEditingController dislikedController = TextEditingController();
  String storeQuery = '';

  final Set<String> stores = <String>{'BİM', 'A101', 'ŞOK', 'Migros'};
  String goalReason = 'Daha sağlıklı beslenmek';
  final Set<String> blockers = <String>{};
  String sex = 'Kadın';
  int age = 30;
  double height = 170;
  double weight = 70;
  String activityLabel = 'Çoğunlukla oturuyorum';
  double activityFactor = 1.2;
  String goal = 'Korumak';
  final Set<String> selectedMeals = <String>{'Kahvaltı', 'Öğle Yemeği', 'Akşam Yemeği'};
  final Map<String, String> mealStyles = <String, String>{
    'Öğle Yemeği': 'Sıcak',
    'Akşam Yemeği': 'Sıcak',
  };
  String diet = 'Hepsi';
  bool lowCarb = false;
  final Set<String> allergies = <String>{};
  final Set<String> dislikedIngredients = <String>{};
  final Set<String> foodStyles = <String>{'Ev yemeği', 'Akdeniz usulü'};
  final Set<String> kitchenTools = <String>{'Ocak', 'Fırın', 'Mikrodalga'};
  int adults = 1;
  bool hasChildren = false;
  final Set<String> selectedDays = <String>{'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'};
  double weeklyBudget = 1800;
  String repeatMode = 'Çoğu gün yeni bir şey';
  String cookingEffort = 'Dengeli';
  late DateTime planStartDate;

  static const List<String> allStores = <String>[
    'BİM', 'A101', 'ŞOK', 'Migros', 'CarrefourSA', 'Tarım Kredi', 'Hakmar', 'File', 'Metro', 'Macrocenter', 'Yerel market',
    'Yemeksepeti Market', 'Getir', 'Trendyol Go',
  ];
  static const List<String> dayNames = <String>[
    'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar',
  ];
  static const List<String> mealLabels = <String>['Kahvaltı', 'Öğle Yemeği', 'Akşam Yemeği', 'Ara Öğün'];
  static const List<String> allergyOptions = <String>[
    'Süt', 'Yumurta', 'Yer fıstığı', 'Kuruyemiş', 'Buğday / gluten',
    'Soya', 'Balık', 'Kabuklu deniz ürünleri', 'Susam', 'Kereviz',
  ];
  static const List<String> commonDislikes = <String>[
    'Mantar', 'Zeytin', 'Soğan', 'Sarımsak', 'Brokoli', 'Patlıcan', 'Kişniş', 'Ton balığı', 'Ispanak',
  ];
  static const List<String> cuisineOptions = <String>[
    'Asya usulü', 'Meksika usulü', 'Akdeniz usulü', 'Ev yemeği', 'Acılı',
    'Latin usulü', 'Hızlı ve kolay', 'Toplu pişirmeye uygun', 'Aileye uygun',
  ];
  static const List<String> toolOptions = <String>[
    'Ocak', 'Fırın', 'Mikrodalga', 'Air fryer', 'Yavaş pişirici',
    'Düdüklü tencere', 'Izgara / tost makinesi', 'Blender',
  ];

  @override
  void initState() {
    super.initState();
    final DateTime today = DateTime.now();
    planStartDate = DateTime(today.year, today.month, today.day).add(const Duration(days: 1));
  }

  @override
  void dispose() {
    nameController.dispose();
    dislikedController.dispose();
    super.dispose();
  }

  int get _calorieTarget {
    final double bmr = 10 * weight + 6.25 * height - 5 * age + (sex == 'Erkek' ? 5 : -161);
    final double adjustment = goal == 'Kilo vermek' ? -300 : (goal == 'Kilo almak' ? 200 : 0);
    return (bmr * activityFactor + adjustment).round().clamp(1200, 4000).toInt();
  }

  int get _proteinTarget => (weight * (goal == 'Kilo almak' ? 1.8 : 1.6)).round();

  bool get _canContinue {
    if (step == 0 && stores.isEmpty) return false;
    if (step == 7 && selectedMeals.isEmpty) return false;
    if (step == 14 && selectedDays.isEmpty) return false;
    if (step == 12 && kitchenTools.isEmpty) return false;
    return true;
  }

  void _toggle(Set<String> set, String value) {
    setState(() {
      if (set.contains(value)) {
        set.remove(value);
      } else {
        set.add(value);
      }
    });
  }

  Future<void> _next() async {
    if (!_canContinue) return;
    if (step < totalSteps - 1) {
      setState(() => step++);
      return;
    }
    final List<String> finalMeals = mealTypes.where(selectedMeals.contains).toList();
    final OnboardingAnswers answers = OnboardingAnswers(
      name: nameController.text.trim(),
      stores: allStores.where(stores.contains).toList(),
      goalReason: goalReason,
      blockers: blockers.toList(),
      sex: sex,
      age: age,
      heightCm: height,
      weightKg: weight,
      activityFactor: activityFactor,
      activityLabel: activityLabel,
      goal: goal,
      selectedMeals: finalMeals,
      mealStyles: Map<String, String>.from(mealStyles),
      diet: diet,
      lowCarb: lowCarb,
      allergies: allergies.toList(),
      dislikedIngredients: dislikedIngredients.toList(),
      foodStyles: foodStyles.toList(),
      kitchenTools: kitchenTools.toList(),
      adults: adults,
      hasChildren: hasChildren,
      selectedDays: dayNames.where(selectedDays.contains).toList(),
      weeklyBudget: weeklyBudget.round(),
      repeatMode: repeatMode,
      cookingEffort: cookingEffort,
      planStartDate: planStartDate,
    );
    await widget.onFinish(answers);
  }

  Widget _stepHeader() {
    final String storeText = stores.isEmpty ? 'Market seç' : stores.first + (stores.length > 1 ? ' +${stores.length - 1}' : '');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Column(children: <Widget>[
        Row(children: <Widget>[
          Material(
            color: paper,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: step == 0 ? null : () => setState(() => step--),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(step == 0 ? Icons.eco_outlined : Icons.arrow_back_rounded,
                    color: forest, size: 21),
              ),
            ),
          ),
          const Spacer(),
          if (step != 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(22), border: Border.all(color: line)),
              child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                const Icon(Icons.storefront_outlined, size: 14, color: green),
                const SizedBox(width: 5),
                Text(storeText, style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w800)),
              ]),
            ),
          const SizedBox(width: 10),
          Text('${step + 1} / $totalSteps', style: const TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 18),
        Row(children: List<Widget>.generate(totalSteps, (int index) => Expanded(
          child: Container(
            height: 5,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: index <= step ? green : const Color(0xFFE8E0CE),
              borderRadius: BorderRadius.circular(9),
            ),
          ),
        ))),
      ]),
    );
  }

  Widget _heading(String title, String subtitle) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
      Text(title, style: const TextStyle(color: ink, fontSize: 27, height: 1.12, fontWeight: FontWeight.w900, letterSpacing: -0.7)),
      const SizedBox(height: 10),
      Text(subtitle, style: const TextStyle(color: muted, fontSize: 14, height: 1.45)),
    ]),
  );

  Widget _choiceTile({
    required String title,
    String? subtitle,
    IconData icon = Icons.check_circle_outline_rounded,
    required bool selected,
    required VoidCallback onTap,
    bool compact = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 9),
        padding: EdgeInsets.all(compact ? 12 : 15),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE7EEE4) : paper,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: selected ? green : const Color(0xFFE0D9C8), width: selected ? 1.6 : 1),
        ),
        child: Row(children: <Widget>[
          Container(
            width: compact ? 38 : 46,
            height: compact ? 38 : 46,
            decoration: BoxDecoration(color: selected ? const Color(0xFFD7E6D7) : const Color(0xFFF3EFE4), borderRadius: BorderRadius.circular(13)),
            child: Icon(icon, color: forest, size: compact ? 19 : 22),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(title, style: TextStyle(color: ink, fontSize: compact ? 12 : 14, fontWeight: FontWeight.w800)),
            if (subtitle != null) ...<Widget>[
              const SizedBox(height: 3),
              Text(subtitle, style: const TextStyle(color: muted, fontSize: 11, height: 1.35)),
            ],
          ])),
          const SizedBox(width: 8),
          Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              color: selected ? green : const Color(0xFFD8D1C0), size: 22),
        ]),
      ),
    );
  }

  Widget _pillGrid(List<String> options, Set<String> selected) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((String option) {
        final bool active = selected.contains(option);
        return InkWell(
          onTap: () => _toggle(selected, option),
          borderRadius: BorderRadius.circular(24),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: active ? green : paper,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: active ? green : const Color(0xFFE0D9C8)),
            ),
            child: Text('${active ? '♥ ' : ''}$option', style: TextStyle(color: active ? Colors.white : ink, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        );
      }).toList(),
    );
  }

  Widget _marketTile(String store) {
    final bool active = stores.contains(store);
    Color brandColor = forest;
    if (store == 'BİM') brandColor = const Color(0xFFE32636);
    if (store == 'A101') brandColor = const Color(0xFF08A7C8);
    if (store == 'ŞOK') brandColor = const Color(0xFFE9B51E);
    if (store == 'Migros') brandColor = const Color(0xFFEF7D22);
    if (store == 'Yemeksepeti Market') brandColor = const Color(0xFFE83D55);
    if (store == 'Getir') brandColor = const Color(0xFF5D3EBC);
    if (store == 'Trendyol Go') brandColor = const Color(0xFFF27A1A);
    return InkWell(
      onTap: () => _toggle(stores, store),
      borderRadius: BorderRadius.circular(17),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 130),
        width: 160,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 17),
        decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(17), border: Border.all(color: active ? green : line, width: active ? 1.7 : 1)),
        child: Row(children: <Widget>[
          Expanded(child: Text(store, style: TextStyle(color: brandColor, fontSize: 15, fontWeight: FontWeight.w900))),
          Icon(active ? Icons.check_circle : Icons.add_circle_outline, color: active ? green : muted, size: 19),
        ]),
      ),
    );
  }

  Widget _stepContent() {
    switch (step) {
      case 0:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Alışverişi nereden yapıyorsun?', 'Kullandığın marketleri seç. Alışveriş listeni bu tercihlere göre hazırlayalım.'),
          TextField(
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Market ara...', filled: true, fillColor: paper, border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: line))),
            onChanged: (String value) => setState(() => storeQuery = value),
          ),
          const SizedBox(height: 18),
          const Text('POPÜLER MARKETLER  ·  TÜRKİYE', style: TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: allStores
                .where((String store) => _normalizeText(store).contains(_normalizeText(storeQuery)))
                .map(_marketTile).toList(),
          ),
          const SizedBox(height: 14),
          const Text('Fiziksel market tutarları örnek tahmindir. Online platformlar ayrı listelenir; canlı fiyat için platformun adres bazlı verisine ve entegrasyon iznine ihtiyaç vardır.', style: TextStyle(color: muted, fontSize: 10, height: 1.5)),
        ]);
      case 1:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Hedefin ne?', 'Sana gerçekten yardımcı olacak ana amacı seç.'),
          ...<MapEntry<String, IconData>>[
            const MapEntry('Sıkılaşmak', Icons.trending_down_rounded),
            const MapEntry('Kas kazanmak', Icons.fitness_center_rounded),
            const MapEntry('Ne yiyeceğimi düşünmemek', Icons.restaurant_menu_rounded),
            const MapEntry('Yemeğe daha az harcamak', Icons.savings_outlined),
            const MapEntry('Aileyi tek listeyle doyurmak', Icons.groups_2_outlined),
            const MapEntry('Daha sağlıklı beslenmek', Icons.favorite_border_rounded),
            const MapEntry('Henüz emin değilim', Icons.help_outline_rounded),
          ].map((MapEntry<String, IconData> item) => _choiceTile(
            title: item.key,
            icon: item.value,
            selected: goalReason == item.key,
            onTap: () => setState(() {
              goalReason = item.key;
              if (item.key == 'Sıkılaşmak') goal = 'Kilo vermek';
              else if (item.key == 'Kas kazanmak') goal = 'Kilo almak';
              else if (item.key == 'Henüz emin değilim') goal = 'Korumak';
              else if (goalReason == item.key) goal = 'Korumak';
            }),
          )),
        ]);
      case 2:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Genelde seni ne engelliyor?', 'Sana uyanların hepsini seç. Planı bu zorlukları azaltacak şekilde hazırlayalım.'),
          ...<MapEntry<String, IconData>>[
            const MapEntry('“Sağlıklı” aslında ne demek, bilmiyorum', Icons.help_outline_rounded),
            const MapEntry('Kaç kalori almam gerektiğini bilmiyorum', Icons.numbers_rounded),
            const MapEntry('Her öğün sıfırdan karar vermek', Icons.alt_route_rounded),
            const MapEntry('Güçlü başlıyorum, sonra kopuyorum', Icons.show_chart_rounded),
            const MapEntry('Alışveriş listesi hazırlamak zor geliyor', Icons.shopping_basket_outlined),
            const MapEntry('Bütçeyi aşmak', Icons.account_balance_wallet_outlined),
          ].map((MapEntry<String, IconData> item) => _choiceTile(
            title: item.key, icon: item.value, selected: blockers.contains(item.key),
            onTap: () => _toggle(blockers, item.key),
          )),
        ]);
      case 3:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Temel bilgiler', 'Sana ait yaklaşık beslenme hedeflerini hesaplamak için gerekli.'),
          TextField(controller: nameController, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Adın (isteğe bağlı)', hintText: 'Örn. Deniz')),
          const SizedBox(height: 16),
          Row(children: <Widget>[
            Expanded(child: _choiceTile(title: 'Erkek', icon: Icons.person_rounded, selected: sex == 'Erkek', onTap: () => setState(() => sex = 'Erkek'), compact: true)),
            const SizedBox(width: 8),
            Expanded(child: _choiceTile(title: 'Kadın', icon: Icons.person_outline_rounded, selected: sex == 'Kadın', onTap: () => setState(() => sex = 'Kadın'), compact: true)),
          ]),
          const SizedBox(height: 8),
          Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(17), border: Border.all(color: line)), child: Column(children: <Widget>[
            const Text('Yaşın', style: TextStyle(color: muted, fontSize: 12)),
            Text('$age yaş', style: const TextStyle(color: forest, fontSize: 37, fontWeight: FontWeight.w900)),
            Slider(value: age.toDouble(), min: 18, max: 90, divisions: 72, activeColor: green, onChanged: (double value) => setState(() => age = value.round())),
          ])),
        ]);
      case 4:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Boyun ve kilon', 'Sayıları kaydırarak seç. Dilersen profilinden daha sonra güncelleyebilirsin.'),
          Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(19), border: Border.all(color: line)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            const Text('Boy', style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w700)),
            Center(child: Text('${height.round()} cm', style: const TextStyle(color: forest, fontSize: 37, fontWeight: FontWeight.w900))),
            Slider(value: height, min: 140, max: 210, divisions: 70, activeColor: green, onChanged: (double value) => setState(() => height = value)),
            const Divider(height: 28),
            const Text('Kilo', style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w700)),
            Center(child: Text('${weight.toStringAsFixed(1)} kg', style: const TextStyle(color: forest, fontSize: 42, fontWeight: FontWeight.w900))),
            Slider(value: weight, min: 40, max: 180, divisions: 280, activeColor: green, onChanged: (double value) => setState(() => weight = double.parse(value.toStringAsFixed(1)))),
          ])),
        ]);
      case 5:
        final List<MapEntry<String, double>> activities = <MapEntry<String, double>>[
          const MapEntry('Çoğunlukla oturuyorum', 1.2),
          const MapEntry('Biraz hareket ediyorum', 1.375),
          const MapEntry('Aktifim', 1.55),
          const MapEntry('Çok aktifim', 1.725),
          const MapEntry('Yoğun spor yapıyorum', 1.9),
        ];
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Ne kadar aktifsin?', 'Günlük hareketini en iyi anlatan seçeneği işaretle.'),
          ...activities.map((MapEntry<String, double> item) => _choiceTile(
            title: item.key,
            subtitle: <String, String>{
              'Çoğunlukla oturuyorum': 'Masa başı günler, pek egzersiz yok',
              'Biraz hareket ediyorum': 'Haftada 1–2 antrenman',
              'Aktifim': 'Haftada 3–4 antrenman',
              'Çok aktifim': 'Haftada 5–6 yoğun antrenman',
              'Yoğun spor yapıyorum': 'Her gün antrenman veya hareketli iş',
            }[item.key],
            icon: Icons.directions_run_rounded,
            selected: activityLabel == item.key,
            onTap: () => setState(() { activityLabel = item.key; activityFactor = item.value; }),
          )),
        ]);
      case 6:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Hedeflerin', 'Bu sayılar yaşına, boyuna, kilona ve hareket düzeyine göre yaklaşık hesaplanır.'),
          Container(padding: const EdgeInsets.all(19), decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(19), border: Border.all(color: line)), child: Column(children: <Widget>[
            Row(children: <Widget>[
              Expanded(child: Column(children: <Widget>[
                Text('$_proteinTarget', style: const TextStyle(color: forest, fontSize: 36, fontWeight: FontWeight.w900)),
                const Text('g protein / gün', style: TextStyle(color: muted, fontSize: 12)),
              ])),
              Container(width: 1, height: 68, color: line),
              Expanded(child: Column(children: <Widget>[
                Text(_calorieTarget.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (Match m) => '.'), style: const TextStyle(color: forest, fontSize: 36, fontWeight: FontWeight.w900)),
                const Text('kcal / gün', style: TextStyle(color: muted, fontSize: 12)),
              ])),
            ]),
            const SizedBox(height: 17),
            const Row(children: <Widget>[Icon(Icons.check_circle, color: green), SizedBox(width: 8), Expanded(child: Text('Hesaplanan değerler başlangıç noktasıdır; hedefini daha sonra değiştirebilirsin.', style: TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w700)))]),
          ])),
          const SizedBox(height: 13),
          Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(19), border: Border.all(color: line)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            const Text('Hesaplama özeti', style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            _formulaRow('Bazal metabolizma (tahmini)', '${(10 * weight + 6.25 * height - 5 * age + (sex == 'Erkek' ? 5 : -161)).round()} kcal'),
            _formulaRow('Hareket katsayısı', '× ${activityFactor.toStringAsFixed(3)}'),
            _formulaRow('Günlük enerji hedefi', '$_calorieTarget kcal'),
            _formulaRow('Protein başlangıç hedefi', '$_proteinTarget g'),
            const SizedBox(height: 9),
            const Text('Bu değerler tıbbi öneri değildir. Hamilelik, hastalık veya özel beslenme gereksinimlerinde uzman desteği gerekir.', style: TextStyle(color: muted, fontSize: 10, height: 1.5)),
          ])),
        ]);
      case 7:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Hangi öğünleri planlayalım?', 'İstemediğin öğünleri kapat. Haftalık listen yalnızca seçtiklerinden oluşsun.'),
          ...mealLabels.map((String meal) {
            final bool active = selectedMeals.contains(meal);
            final String image = meal == 'Kahvaltı' ? 'assets/food/b10_akdeniz_kahvaltisi.jpg' :
                meal == 'Öğle Yemeği' ? 'assets/food/m01_chicken_salad_clean.jpg' :
                meal == 'Akşam Yemeği' ? 'assets/food/m13_salmon_plate.jpg' : 'assets/food/s13_oat_nut_bowl.jpg';
            return Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: active ? green : line)), child: Column(children: <Widget>[
              InkWell(onTap: () => _toggle(selectedMeals, meal), child: ClipRRect(borderRadius: BorderRadius.circular(13), child: Stack(children: <Widget>[
                Image.asset(image, width: double.infinity, height: 98, fit: BoxFit.cover),
                Container(height: 98, decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: <Color>[Colors.black.withAlpha(165), Colors.transparent]))),
                Positioned(left: 14, bottom: 13, child: Text(meal, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900))),
                Positioned(right: 12, top: 12, child: Icon(active ? Icons.check_circle : Icons.radio_button_unchecked, color: active ? const Color(0xFFB7E3C8) : Colors.white, size: 25)),
              ]))),
              if (active && (meal == 'Öğle Yemeği' || meal == 'Akşam Yemeği')) ...<Widget>[
                const SizedBox(height: 8),
                Row(children: <Widget>[
                  Expanded(child: _segmentedChoice('Sıcak', mealStyles[meal] ?? 'Sıcak', () => setState(() => mealStyles[meal] = 'Sıcak'))),
                  const SizedBox(width: 7),
                  Expanded(child: _segmentedChoice('Soğuk', mealStyles[meal] ?? 'Sıcak', () => setState(() => mealStyles[meal] = 'Soğuk'))),
                ]),
              ],
            ]));
          }),
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: orange, borderRadius: BorderRadius.circular(14)), child: const Text('Örnek: Yalnızca kahvaltı ve öğle yemeğini seçersen diğer öğünler haftalık plana eklenmez.', style: TextStyle(color: ink, fontSize: 11, height: 1.45))),
        ]);
      case 8:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Beslenme tercihin var mı?', 'Bir ana beslenme biçimi seç. Düşük karbonhidrat tercihini ayrıca açabilirsin.'),
          _choiceTile(title: 'Kısıtlama yok', subtitle: 'Tüm yiyecek grupları', icon: Icons.restaurant_rounded, selected: diet == 'Hepsi', onTap: () => setState(() => diet = 'Hepsi')),
          _choiceTile(title: 'Vejetaryen', subtitle: 'Et ve balık yok', icon: Icons.eco_outlined, selected: diet == 'Vejetaryen', onTap: () => setState(() => diet = 'Vejetaryen')),
          _choiceTile(title: 'Vegan', subtitle: 'Hayvansal ürün yok', icon: Icons.spa_outlined, selected: diet == 'Vegan', onTap: () => setState(() => diet = 'Vegan')),
          _choiceTile(title: 'Pesketaryen', subtitle: 'Balık var, et ve tavuk yok', icon: Icons.set_meal_outlined, selected: diet == 'Pesketaryen', onTap: () => setState(() => diet = 'Pesketaryen')),
          const SizedBox(height: 7),
          _choiceTile(title: 'Düşük karbonhidrat', subtitle: 'Karbonhidratı daha düşük seçeneklere öncelik ver', icon: Icons.monitor_heart_outlined, selected: lowCarb, onTap: () => setState(() => lowCarb = !lowCarb)),
        ]);
      case 9:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Gıda alerjin var mı?', 'Birden fazla seçebilirsin. Bildiğin alerjileri işaretle.'),
          _choiceTile(title: 'Yok', subtitle: 'Bilinen alerjim yok', icon: Icons.verified_user_outlined, selected: allergies.isEmpty, onTap: () => setState(() => allergies.clear())),
          const SizedBox(height: 5),
          _pillGrid(allergyOptions, allergies),
          const SizedBox(height: 12),
          const Text('Bu seçimler planlamaya yardımcı olur ancak tıbbi alerji kontrolünün yerine geçmez. Ürün etiketlerini mutlaka kontrol et.', style: TextStyle(color: muted, fontSize: 10, height: 1.5)),
        ]);
      case 10:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Hiç görmek istemediğin bir şey var mı?', 'Seçtiklerin tarif önerilerinden ve oluşturulan malzeme listesinden çıkarılır.'),
          Row(children: <Widget>[
            Expanded(child: TextField(
              controller: dislikedController,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Bir malzeme yaz...'),
              onSubmitted: (String value) {
                if (value.trim().isNotEmpty) {
                  _toggle(dislikedIngredients, value.trim());
                  dislikedController.clear();
                }
              },
            )),
            const SizedBox(width: 7),
            IconButton.filled(
              onPressed: () {
                final String value = dislikedController.text.trim();
                if (value.isNotEmpty) {
                  _toggle(dislikedIngredients, value);
                  dislikedController.clear();
                }
              },
              style: IconButton.styleFrom(backgroundColor: forest, foregroundColor: Colors.white),
              icon: const Icon(Icons.add_rounded),
            ),
          ]),
          const SizedBox(height: 14),
          _pillGrid(commonDislikes, dislikedIngredients),
          const SizedBox(height: 12),
          if (dislikedIngredients.isNotEmpty) Wrap(spacing: 6, runSpacing: 6, children: dislikedIngredients.map((String item) => Chip(label: Text(item), onDeleted: () => setState(() => dislikedIngredients.remove(item)))).toList()),
          const Text('Alerji olarak işaretlediklerin burada da otomatik dikkate alınır.', style: TextStyle(color: muted, fontSize: 10)),
        ]);
      case 11:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Nasıl bir hafta istersin?', 'Tercihlerin bir kural değil; tarif seçimini sana yaklaştıran ipuçlarıdır.'),
          Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(19), border: Border.all(color: line)), child: Column(children: <Widget>[
            const Icon(Icons.style_rounded, color: green, size: 36),
            const SizedBox(height: 5),
            const Text('Tercihlerin', style: TextStyle(color: ink, fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            const Text('Sevdiğin tatları ve yemek tarzını seç.', style: TextStyle(color: muted, fontSize: 12)),
            const SizedBox(height: 15),
            _pillGrid(cuisineOptions, foodStyles),
          ])),
        ]);
      case 12:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Mutfağında neler var?', 'Sahip olduğun ekipmanları seç. Tarif önerilerini buna göre sadeleştirelim.'),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 9,
            mainAxisSpacing: 9,
            childAspectRatio: 1.75,
            children: toolOptions.map((String tool) {
              final bool active = kitchenTools.contains(tool);
              final IconData icon = <String, IconData>{
                'Ocak': Icons.local_fire_department_outlined,
                'Fırın': Icons.kitchen_outlined,
                'Mikrodalga': Icons.devices_outlined,
                'Air fryer': Icons.air,
                'Yavaş pişirici': Icons.timelapse_rounded,
                'Düdüklü tencere': Icons.speed_rounded,
                'Izgara / tost makinesi': Icons.restaurant_rounded,
                'Blender': Icons.blender_outlined,
              }[tool] ?? Icons.kitchen_outlined;
              return InkWell(onTap: () => _toggle(kitchenTools, tool), borderRadius: BorderRadius.circular(17), child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: active ? paleGreen : paper, borderRadius: BorderRadius.circular(17), border: Border.all(color: active ? green : line, width: active ? 1.6 : 1)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                Icon(icon, color: forest, size: 26),
                const SizedBox(height: 7),
                Text(tool, textAlign: TextAlign.center, style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800)),
                if (active) const Icon(Icons.check_circle, color: green, size: 15),
              ])));
            }).toList(),
          ),
        ]);
      case 13:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Kimler yiyecek?', 'Malzeme miktarlarını ve alışveriş listesini sofradaki kişi sayısına göre ayarlayalım.'),
          Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(20), border: Border.all(color: line)), child: Column(children: <Widget>[
            const Text('Yetişkin sayısı', style: TextStyle(color: muted, fontSize: 13)),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
              _roundCounterButton(Icons.remove, adults > 1 ? () => setState(() => adults--) : null),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 28), child: Column(children: <Widget>[
                Text('$adults', style: const TextStyle(color: forest, fontSize: 48, fontWeight: FontWeight.w900)),
                const Text('yetişkin', style: TextStyle(color: muted, fontSize: 12)),
              ])),
              _roundCounterButton(Icons.add, adults < 12 ? () => setState(() => adults++) : null),
            ]),
          ])),
          const SizedBox(height: 12),
          _choiceTile(title: 'Çocuk var mı?', subtitle: 'Alışveriş miktarını planlarken dikkate alalım.', icon: Icons.child_care_outlined, selected: hasChildren, onTap: () => setState(() => hasChildren = !hasChildren)),
        ]);
      case 14:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Hangi günleri planlayalım?', 'Dışarıda yediğin veya plansız geçirdiğin günleri kapat.'),
          GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 9, mainAxisSpacing: 9, childAspectRatio: 2.2,
            children: dayNames.map((String day) {
              final bool active = selectedDays.contains(day);
              return InkWell(onTap: () => _toggle(selectedDays, day), borderRadius: BorderRadius.circular(16), child: Container(padding: const EdgeInsets.symmetric(horizontal: 14), decoration: BoxDecoration(color: active ? green : paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: active ? green : line)), child: Row(children: <Widget>[
                Expanded(child: Text(day, style: TextStyle(color: active ? Colors.white : ink, fontSize: 13, fontWeight: FontWeight.w800))),
                Icon(active ? Icons.check_circle : Icons.circle_outlined, color: active ? Colors.white : muted),
              ])));
            }).toList()),
          const SizedBox(height: 14),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(15), border: Border.all(color: line)), child: Text('${selectedDays.length} gün · ${selectedDays.length * selectedMeals.length} öğün planlanacak', style: const TextStyle(color: forest, fontSize: 14, fontWeight: FontWeight.w900))),
        ]);
      case 15:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Haftalık market bütçesi', '7 günlük plan için ayırmak istediğin yaklaşık tutarı belirle.'),
          const SizedBox(height: 14),
          Center(child: Text('${weeklyBudget.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (Match m) => '.')} ₺', style: const TextStyle(color: forest, fontSize: 51, fontWeight: FontWeight.w900, letterSpacing: -1.5))),
          const Center(child: Text('haftalık alışveriş bütçesi', style: TextStyle(color: muted, fontSize: 13))),
          const SizedBox(height: 30),
          Slider(value: weeklyBudget, min: 800, max: 4400, divisions: 36, activeColor: green, onChanged: (double value) => setState(() => weeklyBudget = value)),
          const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: <Widget>[Text('800 ₺', style: TextStyle(color: muted, fontSize: 11)), Text('4.400 ₺', style: TextStyle(color: muted, fontSize: 11))]),
          const SizedBox(height: 18),
          Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(17), border: Border.all(color: line)), child: Column(children: <Widget>[
            Text(weeklyBudget <= 1300 ? 'Ekonomik' : (weeklyBudget <= 2600 ? 'Dengeli' : 'Geniş çeşitli'), style: const TextStyle(color: forest, fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            const Text('Bütçeye göre tarifleri ve malzemeleri önceliklendireceğiz.', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 11)),
            const SizedBox(height: 11),
            Text('${selectedDays.length} gün · ${selectedDays.length * selectedMeals.length} öğün · $adults yetişkin${hasChildren ? ' + çocuk' : ''}', style: const TextStyle(color: forest, fontSize: 12, fontWeight: FontWeight.w800)),
          ])),
        ]);
      case 16:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Ne kadar tekrar sana uyar?', 'Bir kez pişirip tekrar yemek, haftayı kolaylaştırabilir. Sana uyanı seç.'),
          _choiceTile(title: 'Çoğu gün yeni bir şey', subtitle: 'Daha fazla çeşit, daha az tekrar.', icon: Icons.auto_awesome_rounded, selected: repeatMode == 'Çoğu gün yeni bir şey', onTap: () => setState(() => repeatMode = 'Çoğu gün yeni bir şey')),
          _choiceTile(title: 'İkisinden biraz', subtitle: 'Bazı öğünler tekrar eder, bazıları değişir.', icon: Icons.dashboard_customize_outlined, selected: repeatMode == 'İkisinden biraz', onTap: () => setState(() => repeatMode = 'İkisinden biraz')),
          _choiceTile(title: 'Bütün hafta aynı öğle yemeği', subtitle: 'Toplu pişirmeye uygun, daha az hazırlık.', icon: Icons.timelapse_rounded, selected: repeatMode == 'Bütün hafta aynı öğle yemeği', onTap: () => setState(() => repeatMode = 'Bütün hafta aynı öğle yemeği')),
        ]);
      case 17:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Mutfakta ne kadar uğraşmak istersin?', 'Haftalık planında yemeklerin hazırlanma süresini ve zorluk seviyesini buna göre ayarlayalım.'),
          _choiceTile(
            title: 'Çok pratik',
            subtitle: 'Genellikle 10–20 dakika · En fazla 30 dakika · Kolay tarifler',
            icon: Icons.bolt_rounded,
            selected: cookingEffort == 'Çok pratik',
            onTap: () => setState(() => cookingEffort = 'Çok pratik'),
          ),
          _choiceTile(
            title: 'Dengeli',
            subtitle: '20–40 dakika · Kolay ve orta zorlukta tarifler',
            icon: Icons.soup_kitchen_rounded,
            selected: cookingEffort == 'Dengeli',
            onTap: () => setState(() => cookingEffort = 'Dengeli'),
          ),
          _choiceTile(
            title: 'Uğraşmayı severim',
            subtitle: '40 dakika ve üzeri olabilir · Daha detaylı tarifler de gelsin',
            icon: Icons.restaurant_menu_rounded,
            selected: cookingEffort == 'Uğraşmayı severim',
            onTap: () => setState(() => cookingEffort = 'Uğraşmayı severim'),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(15), border: Border.all(color: line)),
            child: const Text('Bu tercih haftalık planı etkiler. İstediğin zaman Profilim bölümünden değiştirebilirsin.', style: TextStyle(color: muted, fontSize: 11, height: 1.45)),
          ),
        ]);
      case 18:
        final DateTime today = DateTime.now();
        final DateTime base = DateTime(today.year, today.month, today.day);
        final List<DateTime> dateOptions = List<DateTime>.generate(8, (int index) => base.add(Duration(days: index)));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          _heading('Planın ne zaman başlasın?', 'Bugün, yarın veya önümüzdeki günlerden birini seç.'),
          GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 9, mainAxisSpacing: 9, childAspectRatio: 2.15,
            children: dateOptions.map((DateTime date) {
              final bool active = _sameDay(date, planStartDate);
              final String label = _sameDay(date, base) ? 'Bugün' : (_sameDay(date, base.add(const Duration(days: 1))) ? 'Yarın' : '${date.day} ${_shortMonth(date.month)}');
              return InkWell(onTap: () => setState(() => planStartDate = date), borderRadius: BorderRadius.circular(16), child: Container(padding: const EdgeInsets.symmetric(horizontal: 14), decoration: BoxDecoration(color: active ? green : paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: active ? green : line)), child: Row(children: <Widget>[
                Expanded(child: Text(label, style: TextStyle(color: active ? Colors.white : ink, fontSize: 14, fontWeight: FontWeight.w800))),
                Icon(active ? Icons.check_circle : Icons.circle_outlined, color: active ? Colors.white : muted),
              ])));
            }).toList()),
          const SizedBox(height: 14),
          Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)), child: Row(children: <Widget>[
            const Icon(Icons.calendar_month_rounded, color: green),
            const SizedBox(width: 10),
            Expanded(child: Text('Plan ${planStartDate.day} ${_shortMonth(planStartDate.month)} tarihinde başlayacak. Seçtiğin günlerden 7 günlük liste oluşturulacak.', style: const TextStyle(color: ink, fontSize: 12, height: 1.45))),
          ])),
          const SizedBox(height: 10),
          const Text('Başlangıç tarihini ve tercihlerini profilinden daha sonra değiştirebilirsin.', style: TextStyle(color: muted, fontSize: 10)),
        ]);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _formulaRow(String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(children: <Widget>[
      Expanded(child: Text(title, style: const TextStyle(color: muted, fontSize: 11))),
      Text(value, style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w800)),
    ]),
  );

  Widget _segmentedChoice(String title, String current, VoidCallback onTap) {
    final bool selected = title == current;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(13), child: Container(padding: const EdgeInsets.symmetric(vertical: 10), decoration: BoxDecoration(color: selected ? green : const Color(0xFFF2EBDD), borderRadius: BorderRadius.circular(13)), child: Center(child: Text(title, style: TextStyle(color: selected ? Colors.white : ink, fontSize: 12, fontWeight: FontWeight.w800)))));
  }

  Widget _roundCounterButton(IconData icon, VoidCallback? onTap) => Material(
    color: paper,
    shape: CircleBorder(side: BorderSide(color: line)),
    child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: SizedBox(width: 48, height: 48, child: Icon(icon, color: onTap == null ? muted : forest))),
  );

  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  String _shortMonth(int month) {
    const List<String> months = <String>['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: cream,
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(children: <Widget>[
          _stepHeader(),
          Expanded(child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 9, 20, 20),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: KeyedSubtree(key: ValueKey<int>(step), child: _stepContent()),
            ),
          )),
          Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 16), child: SizedBox(
            width: double.infinity,
            height: 58,
            child: ElevatedButton(
              onPressed: _canContinue ? () { _next(); } : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF0A52F),
                disabledBackgroundColor: const Color(0xFFE8D7B6),
                foregroundColor: const Color(0xFF29281F),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
              child: Text(step == totalSteps - 1 ? 'Planımı oluştur' : 'Devam et', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            ),
          )),
        ]),
      ))),
    );
  }
}


class IspanakApp extends StatelessWidget {
  const IspanakApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ıspanak',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: cream,
        colorScheme: ColorScheme.fromSeed(seedColor: forest).copyWith(
          primary: forest,
          secondary: gold,
          surface: paper,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: cream,
          foregroundColor: ink,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.3),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: forest,
          contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: cream,
          contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
          hintStyle: const TextStyle(color: muted, fontSize: 13),
          labelStyle: const TextStyle(color: muted, fontSize: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: line)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: forest, width: 1.4)),
        ),
        dividerColor: line,
      ),
      home: const AppEntryGate(),
    );
  }
}

// ============================================================
// YEMEK MODELİ VE YEMEK HAVUZU
// ============================================================

class FoodItem {
  final String id;
  final String name;
  final String category;
  final int calories;
  final int protein;
  final int carbs;
  final int fat;
  final int minutes;
  final String description;
  final String imageUrl;

  const FoodItem({
    required this.id,
    required this.name,
    required this.category,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.minutes,
    required this.description,
    required this.imageUrl,
  });

  String get displayImageUrl => _foodPhotoFor(id, category, imageUrl);

  // Zorluk, tarifin hazırlama süresine göre tahmin edilir. Ev yapımı pizza gibi
  // hamur hazırlığı isteyen tarifler ayrıca daha zor kabul edilir.
  String get difficultyLabel {
    if (id == 'l12' || minutes > 45) return 'Zor';
    if (minutes > 20) return 'Orta';
    return 'Kolay';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'category': category,
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'minutes': minutes,
        'description': description,
        'imageUrl': imageUrl,
      };

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    return FoodItem(
      id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: json['name'] as String? ?? 'Yeni yemek',
      category: json['category'] as String? ?? 'Ara Öğün',
      calories: (json['calories'] as num?)?.round() ?? 0,
      protein: (json['protein'] as num?)?.round() ?? 0,
      carbs: (json['carbs'] as num?)?.round() ?? 0,
      fat: (json['fat'] as num?)?.round() ?? 0,
      minutes: (json['minutes'] as num?)?.round() ?? 15,
      description: json['description'] as String? ?? '',
      imageUrl: json['imageUrl'] as String? ?? '',
    );
  }
}

class PlannedMeal {
  final FoodItem food;
  final String mealType;
  final int quantity;
  final String dayKey;

  const PlannedMeal({
    required this.food,
    required this.mealType,
    required this.quantity,
    required this.dayKey,
  });

  int get totalCalories => food.calories * quantity;
  int get totalProtein => food.protein * quantity;
  int get totalCarbs => food.carbs * quantity;
  int get totalFat => food.fat * quantity;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'food': food.toJson(),
        'mealType': mealType,
        'quantity': quantity,
        'dayKey': dayKey,
      };

  factory PlannedMeal.fromJson(Map<String, dynamic> json) {
    return PlannedMeal(
      food: FoodItem.fromJson(
        Map<String, dynamic>.from(json['food'] as Map),
      ),
      mealType: json['mealType'] as String? ?? 'Ara Öğün',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      dayKey: json['dayKey'] as String? ?? _todayKey(),
    );
  }
}


class UserProfile {
  final String name;
  final int age;
  final double heightCm;
  final double weightKg;
  final String sex;
  final double activityFactor;
  final String goal;
  final String diet;
  final String allergies;
  final List<String> selectedMeals;
  final String cookingEffort;

  const UserProfile({
    required this.name,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.sex,
    required this.activityFactor,
    required this.goal,
    required this.diet,
    required this.allergies,
    this.selectedMeals = defaultSelectedMealTypes,
    this.cookingEffort = 'Dengeli',
  });

  int get dailyCalorieTarget {
    final double bmr = 10 * weightKg + 6.25 * heightCm - 5 * age +
        (sex == 'Erkek' ? 5 : -161);
    final double maintenance = bmr * activityFactor;
    final double adjustment = goal == 'Kilo vermek'
        ? -300
        : (goal == 'Kilo almak' ? 250 : 0);
    return (maintenance + adjustment).round().clamp(1200, 4000).toInt();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'age': age,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'sex': sex,
        'activityFactor': activityFactor,
        'goal': goal,
        'diet': diet,
        'allergies': allergies,
        'selectedMeals': selectedMeals,
        'cookingEffort': cookingEffort,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        name: json['name'] as String? ?? '',
        age: (json['age'] as num?)?.toInt() ?? 30,
        heightCm: (json['heightCm'] as num?)?.toDouble() ?? 170,
        weightKg: (json['weightKg'] as num?)?.toDouble() ?? 70,
        sex: json['sex'] as String? ?? 'Kadın',
        activityFactor: (json['activityFactor'] as num?)?.toDouble() ?? 1.375,
        goal: json['goal'] as String? ?? 'Korumak',
        diet: json['diet'] as String? ?? 'Hepsi',
        allergies: json['allergies'] as String? ?? '',
        selectedMeals: json['selectedMeals'] is List
            ? (json['selectedMeals'] as List).whereType<String>().where(mealTypes.contains).toList()
            : defaultSelectedMealTypes,
        cookingEffort: json['cookingEffort'] as String? ?? 'Dengeli',
      );
}

String _todayKey() {
  final DateTime now = DateTime.now();
  return _dateKey(now);
}

// Tarif ID'sine göre eşleşen yerel yemek fotoğrafları.
// Uygulama fotoğrafları internet olmadan da açabilir.
const Map<String, String> _foodImagesById = <String, String>{
  'b01': 'assets/food/b01_menemen.jpg',
  'b02': 'assets/food/b02_peynirli_omlet.jpg',
  'b03': 'assets/food/tr01_sucuklu_yumurta.jpg',
  'b04': 'assets/food/b04_meyveli_yulaf.jpg',
  'b05': 'assets/food/b05_muzlu_pankek.jpg',
  'b06': 'assets/food/b06_lorlu_tost.jpg',
  'b07': 'assets/food/b07_ispanakli_mantarli_omlet.jpg',
  'b08': 'assets/food/b08_yumurta_tabagi.jpg',
  'b09': 'assets/food/tr02_patatesli_yumurta.jpg',
  'b10': 'assets/food/b10_akdeniz_kahvaltisi.jpg',
  'b11': 'assets/food/b11_fistik_ezmeli_muzlu_tost.jpg',
  'b12': 'assets/food/tr14_kabak_mucver.jpg',
  'b13': 'assets/food/b13_cilekli_yulaf.jpg',
  'b14': 'assets/food/tr03_peynirli_gozleme.jpg',
  'b15': 'assets/food/b06_lorlu_tost.jpg',
  'b16': 'assets/food/tr04_simit_peynir_zeytin.jpg',
  'b17': 'assets/food/tr15_patatesli_borek.jpg',
  'b18': 'assets/food/s13_oat_nut_bowl.jpg',
  'l01': 'assets/food/m01_chicken_salad_clean.jpg',
  'l02': 'assets/food/m14_lentil_soup.jpg',
  'l03': 'assets/food/m12_mediterranean_salad.jpg',
  'l04': 'assets/food/tr05_izmir_kofte.jpg',
  'l05': 'assets/food/tr06_nohut_pilav.jpg',
  'l06': 'assets/food/tr12_et_sote_bulgur.jpg',
  'l07': 'assets/food/new_pasta_tomato.jpg',
  'l08': 'assets/food/m18_chicken_wrap.jpg',
  'l09': 'assets/food/tr07_tavuklu_pilav.jpg',
  'l10': 'assets/food/tr13_taze_fasulye.jpg',
  'l11': 'assets/food/tr05_izmir_kofte.jpg',
  'l12': 'assets/food/tr09_ev_pizza.jpg',
  'l13': 'assets/food/m15_stuffed_peppers.jpg',
  'l14': 'assets/food/tr08_lahmacun.jpg',
  'd01': 'assets/food/m13_salmon_plate.jpg',
  'd02': 'assets/food/m17_grilled_chicken_greens.jpg',
  'd03': 'assets/food/m04_meatballs_clean.jpg',
  'd04': 'assets/food/m15_stuffed_peppers.jpg',
  'd05': 'assets/food/tr06_nohut_pilav.jpg',
  'd06': 'assets/food/m13_salmon_plate.jpg',
  'd07': 'assets/food/m17_grilled_chicken_greens.jpg',
  'd08': 'assets/food/m14_lentil_soup.jpg',
  'd09': 'assets/food/tr11_tavuk_fajita.jpg',
  'd10': 'assets/food/m16_grilled_beef.jpg',
  'd11': 'assets/food/m13_salmon_plate.jpg',
  'd12': 'assets/food/tr10_hamburger.jpg',
  's01': 'assets/food/b13_cilekli_yulaf.jpg',
  's02': 'assets/food/s13_oat_nut_bowl.jpg',
  's03': 'assets/food/b04_meyveli_yulaf.jpg',
  's04': 'assets/food/b04_meyveli_yulaf.jpg',
  's05': 'assets/food/b14_avokado_humus_tost.jpg',
  's06': 'assets/food/b06_lorlu_tost.jpg',
  's07': 'assets/food/b13_cilekli_yulaf.jpg',
  's08': 'assets/food/s11_date_energy_bites.jpg',
  's09': 'assets/food/b08_yumurta_tabagi.jpg',
  's10': 'assets/food/tr16_ayran_leblebi.jpg',
  's11': 'assets/food/s11_date_energy_bites.jpg',
  's12': 'assets/food/s13_oat_nut_bowl.jpg',
  's13': 'assets/food/b13_cilekli_yulaf.jpg',
  's14': 'assets/food/tr16_ayran_leblebi.jpg',
  's15': 'assets/food/b06_lorlu_tost.jpg',
  's16': 'assets/food/s13_oat_nut_bowl.jpg',
  's17': 'assets/food/s12_chia_pudding.jpg',
  's18': 'assets/food/s11_date_energy_bites.jpg',
  'l15': 'assets/food/new_pasta_tomato.jpg',
  'l16': 'assets/food/new_pasta_bolognese.jpg',
  'l17': 'assets/food/new_pasta_yogurt.jpg',
  'l18': 'assets/food/new_pasta_mushroom.jpg',
  'l19': 'assets/food/new_pasta_spaghetti_bolognese.jpg',
  'l20': 'assets/food/new_pasta_chicken_cream.jpg',
  'l21': 'assets/food/new_pasta_baked.jpg',
  'l22': 'assets/food/new_pasta_chicken_curry.jpg',
  'l23': 'assets/food/new_beef_chickpea.jpg',
  'l24': 'assets/food/new_chickpea_stew.jpg',
  'l25': 'assets/food/new_barbunya.jpg',
  'l26': 'assets/food/new_green_lentil.jpg',
  'l27': 'assets/food/new_moussaka.jpg',
  'l28': 'assets/food/new_karniyarik.jpg',
  'l29': 'assets/food/new_potato_casserole.jpg',
  'l30': 'assets/food/tr07_tavuklu_pilav.jpg',
  'l31': 'assets/food/new_beef_chickpea.jpg',
  'l32': 'assets/food/tr13_taze_fasulye.jpg',
  'l33': 'assets/food/tr13_taze_fasulye.jpg',
  'l34': 'assets/food/new_turlu.jpg',
  'l35': 'assets/food/m15_stuffed_peppers.jpg',
  'l36': 'assets/food/m15_stuffed_peppers.jpg',
  'l37': 'assets/food/m05_pasta_clean.jpg',
  'l38': 'assets/food/m14_lentil_soup.jpg',
  'l39': 'assets/food/m14_lentil_soup.jpg',
  'l40': 'assets/food/tr08_lahmacun.jpg',
  'l41': 'assets/food/tr09_ev_pizza.jpg',
  'l42': 'assets/food/tr07_tavuklu_pilav.jpg',
  'l43': 'assets/food/m15_stuffed_peppers.jpg',
  'l44': 'assets/food/tr13_taze_fasulye.jpg',
  'l45': 'assets/food/new_turlu.jpg',
  'd13': 'assets/food/new_chickpea_stew.jpg',
  'd14': 'assets/food/new_beef_chickpea.jpg',
  'd15': 'assets/food/new_barbunya.jpg',
  'd16': 'assets/food/new_green_lentil.jpg',
  'd17': 'assets/food/new_moussaka.jpg',
  'd18': 'assets/food/new_karniyarik.jpg',
  'd19': 'assets/food/new_potato_casserole.jpg',
  'd20': 'assets/food/tr07_tavuklu_pilav.jpg',
  'd21': 'assets/food/new_beef_chickpea.jpg',
  'd22': 'assets/food/new_moussaka.jpg',
  'd23': 'assets/food/tr13_taze_fasulye.jpg',
  'd24': 'assets/food/m15_stuffed_peppers.jpg',
  'd25': 'assets/food/m15_stuffed_peppers.jpg',
  'd26': 'assets/food/m05_pasta_clean.jpg',
  'd27': 'assets/food/new_pasta_baked.jpg',
  'd28': 'assets/food/new_pasta_yogurt.jpg',
  'd29': 'assets/food/new_pasta_bolognese.jpg',
  'd30': 'assets/food/new_pasta_mushroom.jpg',
  'd31': 'assets/food/new_pasta_chicken_curry.jpg',
  'd32': 'assets/food/m17_grilled_chicken_greens.jpg',
  'd33': 'assets/food/m15_stuffed_peppers.jpg',
  'd34': 'assets/food/m16_grilled_beef.jpg',
  'd35': 'assets/food/tr13_taze_fasulye.jpg',
  'd36': 'assets/food/new_turlu.jpg',
  'd37': 'assets/food/new_turlu.jpg',
  'd38': 'assets/food/tr12_et_sote_bulgur.jpg',
  'd39': 'assets/food/tr07_tavuklu_pilav.jpg',
  'd40': 'assets/food/new_potato_casserole.jpg',
  'd41': 'assets/food/tr13_taze_fasulye.jpg',
  'd42': 'assets/food/b02_peynirli_omlet.jpg',
  'd43': 'assets/food/tr13_taze_fasulye.jpg',
  'd44': 'assets/food/tr11_tavuk_fajita.jpg',
};

String _defaultImageForCategory(String category) {
  switch (category) {
    case 'Kahvaltı': return 'assets/food/b01_menemen.jpg';
    case 'Öğle Yemeği': return 'assets/food/m17_grilled_chicken_greens.jpg';
    case 'Akşam Yemeği': return 'assets/food/m13_salmon_plate.jpg';
    default: return 'assets/food/s13_oat_nut_bowl.jpg';
  }
}

String _foodPhotoFor(String id, String category, String fallback) {
  if (id.startsWith('custom_')) {
    return fallback.trim().isEmpty ? _defaultImageForCategory(category) : fallback.trim();
  }
  return _foodImagesById[id] ?? (fallback.trim().isEmpty ? _defaultImageForCategory(category) : fallback.trim());
}

String _normalizeText(String value) => value.toLowerCase()
    .replaceAll('ı', 'i').replaceAll('ğ', 'g').replaceAll('ü', 'u')
    .replaceAll('ş', 's').replaceAll('ö', 'o').replaceAll('ç', 'c');

String _dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

List<DateTime> _nextSevenDays() {
  final DateTime today = DateTime.now();
  final DateTime start = DateTime(today.year, today.month, today.day);
  return List<DateTime>.generate(7, (int index) => start.add(Duration(days: index)));
}

String _weekdayName(DateTime date) {
  const List<String> names = <String>['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];
  return names[date.weekday - 1];
}

String _monthName(int month) {
  const List<String> names = <String>[
    'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
    'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
  ];
  if (month < 1 || month > 12) return '';
  return names[month - 1];
}

// Uygulamada başlangıçta gelen geniş yemek kütüphanesi.
const List<FoodItem> defaultFoods = <FoodItem>[
  // Kahvaltı: Türkiye'de yaygın ev kahvaltıları ve pratik seçenekler
  FoodItem(id: 'b01', name: 'Menemen', category: 'Kahvaltı', calories: 280, protein: 17, carbs: 18, fat: 15, minutes: 15, description: 'Domates, yeşil biber ve yumurtayla hazırlanan klasik menemen.', imageUrl: ''),
  FoodItem(id: 'b02', name: 'Peynirli omlet', category: 'Kahvaltı', calories: 320, protein: 23, carbs: 4, fat: 23, minutes: 10, description: 'Yumurta, beyaz peynir ve maydanozla hazırlanan omlet.', imageUrl: ''),
  FoodItem(id: 'b03', name: 'Sucuklu yumurta', category: 'Kahvaltı', calories: 360, protein: 21, carbs: 3, fat: 28, minutes: 12, description: 'Az miktarda sucuk ve yumurtayla hazırlanan geleneksel kahvaltılık.', imageUrl: ''),
  FoodItem(id: 'b04', name: 'Meyveli yulaf kasesi', category: 'Kahvaltı', calories: 340, protein: 14, carbs: 54, fat: 8, minutes: 8, description: 'Yulaf, yoğurt, muz ve mevsim meyveleri.', imageUrl: ''),
  FoodItem(id: 'b05', name: 'Muzlu pankek', category: 'Kahvaltı', calories: 390, protein: 15, carbs: 59, fat: 10, minutes: 20, description: 'Muz, yumurta ve sütle hazırlanan yumuşak pankek.', imageUrl: ''),
  FoodItem(id: 'b06', name: 'Kaşarlı tost', category: 'Kahvaltı', calories: 330, protein: 19, carbs: 36, fat: 12, minutes: 8, description: 'Tam buğday ekmeği ve kaşar peyniriyle hazırlanan pratik tost.', imageUrl: ''),
  FoodItem(id: 'b07', name: 'Ispanaklı peynirli omlet', category: 'Kahvaltı', calories: 295, protein: 22, carbs: 8, fat: 19, minutes: 15, description: 'Ispanak, yumurta ve az miktarda peynirle hazırlanan omlet.', imageUrl: ''),
  FoodItem(id: 'b08', name: 'Haşlanmış yumurta kahvaltı tabağı', category: 'Kahvaltı', calories: 330, protein: 21, carbs: 29, fat: 13, minutes: 12, description: 'Haşlanmış yumurta, beyaz peynir, zeytin, domates ve ekmek.', imageUrl: ''),
  FoodItem(id: 'b09', name: 'Patatesli yumurta', category: 'Kahvaltı', calories: 350, protein: 16, carbs: 31, fat: 18, minutes: 18, description: 'Tavada az yağla pişirilmiş patates ve yumurta.', imageUrl: ''),
  FoodItem(id: 'b10', name: 'Peynirli zeytinli kahvaltı tabağı', category: 'Kahvaltı', calories: 370, protein: 20, carbs: 31, fat: 18, minutes: 10, description: 'Beyaz peynir, zeytin, domates, salatalık ve ekmek.', imageUrl: ''),
  FoodItem(id: 'b11', name: 'Tahin pekmezli tost', category: 'Kahvaltı', calories: 350, protein: 11, carbs: 52, fat: 12, minutes: 7, description: 'Tam tahıllı ekmek üzerinde tahin ve pekmez.', imageUrl: ''),
  FoodItem(id: 'b12', name: 'Kabak mücver ve yoğurt', category: 'Kahvaltı', calories: 340, protein: 17, carbs: 30, fat: 16, minutes: 22, description: 'Kabak, yumurta ve peynirle hazırlanan mücver; yanında yoğurt.', imageUrl: ''),
  FoodItem(id: 'b13', name: 'Çilekli yoğurt ve yulaf', category: 'Kahvaltı', calories: 330, protein: 16, carbs: 48, fat: 7, minutes: 8, description: 'Yoğurt, yulaf ve taze çilekle hazırlanan kolay kahvaltı.', imageUrl: ''),
  FoodItem(id: 'b14', name: 'Peynirli gözleme', category: 'Kahvaltı', calories: 390, protein: 17, carbs: 48, fat: 14, minutes: 20, description: 'İnce hamur ve beyaz peynirle hazırlanan gözleme.', imageUrl: ''),
  FoodItem(id: 'b15', name: 'Sucuklu kaşarlı tost', category: 'Kahvaltı', calories: 410, protein: 22, carbs: 38, fat: 19, minutes: 10, description: 'Kaşar peyniri ve az miktarda sucukla hazırlanan tost.', imageUrl: ''),
  FoodItem(id: 'b16', name: 'Simit, peynir ve zeytin', category: 'Kahvaltı', calories: 380, protein: 16, carbs: 49, fat: 14, minutes: 5, description: 'Yarım veya küçük boy simit, beyaz peynir, zeytin ve söğüş sebze.', imageUrl: ''),
  FoodItem(id: 'b17', name: 'Patatesli börek ve ayran', category: 'Kahvaltı', calories: 420, protein: 12, carbs: 52, fat: 18, minutes: 5, description: 'Ölçülü porsiyon patatesli börek ve bir bardak ayran.', imageUrl: ''),
  FoodItem(id: 'b18', name: 'Bal, ceviz ve yoğurt', category: 'Kahvaltı', calories: 310, protein: 13, carbs: 38, fat: 12, minutes: 3, description: 'Sade yoğurt, az miktarda bal ve ceviz.', imageUrl: ''),

  // Öğle yemeği: ev yemekleri, esnaf lokantası ve sevilen dünya mutfağı
  FoodItem(id: 'l01', name: 'Izgara tavuklu salata', category: 'Öğle Yemeği', calories: 420, protein: 36, carbs: 25, fat: 18, minutes: 25, description: 'Izgara tavuk, yeşillik, domates ve yoğurtlu sos.', imageUrl: ''),
  FoodItem(id: 'l02', name: 'Mercimek çorbası ve salata', category: 'Öğle Yemeği', calories: 390, protein: 19, carbs: 55, fat: 10, minutes: 30, description: 'Kırmızı mercimek çorbası ve mevsim salatası.', imageUrl: ''),
  FoodItem(id: 'l03', name: 'Ton balıklı salata', category: 'Öğle Yemeği', calories: 410, protein: 34, carbs: 22, fat: 19, minutes: 12, description: 'Ton balığı, marul, domates, salatalık ve limon.', imageUrl: ''),
  FoodItem(id: 'l04', name: 'İzmir köfte', category: 'Öğle Yemeği', calories: 480, protein: 30, carbs: 38, fat: 22, minutes: 40, description: 'Fırında köfte, patates ve domates sosu.', imageUrl: ''),
  FoodItem(id: 'l05', name: 'Nohut yemeği ve pilav', category: 'Öğle Yemeği', calories: 470, protein: 18, carbs: 72, fat: 11, minutes: 35, description: 'Ev usulü nohut yemeği ve ölçülü pirinç pilavı.', imageUrl: ''),
  FoodItem(id: 'l06', name: 'Et sote ve bulgur pilavı', category: 'Öğle Yemeği', calories: 490, protein: 33, carbs: 42, fat: 18, minutes: 30, description: 'Dana eti, biber, domates ve bulgur pilavı.', imageUrl: ''),
  FoodItem(id: 'l07', name: 'Domates soslu makarna', category: 'Öğle Yemeği', calories: 440, protein: 17, carbs: 70, fat: 11, minutes: 20, description: 'Domates soslu, az peynirli klasik makarna.', imageUrl: ''),
  FoodItem(id: 'l08', name: 'Tavuk dürüm', category: 'Öğle Yemeği', calories: 460, protein: 32, carbs: 48, fat: 14, minutes: 15, description: 'Tavuk, lavaş, domates, marul ve yoğurtlu sos.', imageUrl: ''),
  FoodItem(id: 'l09', name: 'Tavuklu pilav', category: 'Öğle Yemeği', calories: 490, protein: 32, carbs: 61, fat: 12, minutes: 25, description: 'Didiklenmiş tavuk ve pirinç pilavıyla hazırlanan klasik öğün.', imageUrl: ''),
  FoodItem(id: 'l10', name: 'Zeytinyağlı taze fasulye ve yoğurt', category: 'Öğle Yemeği', calories: 360, protein: 12, carbs: 42, fat: 15, minutes: 35, description: 'Domatesli taze fasulye, yoğurt ve küçük porsiyon ekmek.', imageUrl: ''),
  FoodItem(id: 'l11', name: 'Fırında köfte ve patates', category: 'Öğle Yemeği', calories: 490, protein: 31, carbs: 34, fat: 23, minutes: 35, description: 'Dana köfte, patates, domates ve biber.', imageUrl: ''),
  FoodItem(id: 'l12', name: 'Ev yapımı ince hamurlu pizza', category: 'Öğle Yemeği', calories: 470, protein: 21, carbs: 58, fat: 17, minutes: 60, description: 'Domates sosu, mozzarella peyniri ve sebzelerle hazırlanmış pizza.', imageUrl: ''),
  FoodItem(id: 'l13', name: 'Kıymalı kabak dolması', category: 'Öğle Yemeği', calories: 400, protein: 29, carbs: 23, fat: 20, minutes: 35, description: 'Kabak, az yağlı kıyma, pirinç ve domatesli iç harç.', imageUrl: ''),
  FoodItem(id: 'l14', name: 'Lahmacun ve ayran', category: 'Öğle Yemeği', calories: 460, protein: 23, carbs: 52, fat: 17, minutes: 15, description: 'Bir porsiyon lahmacun, bol maydanoz, limon ve ayran.', imageUrl: ''),

  // Akşam yemeği: Türk ev yemekleri ve Türkiye'de sevilen uluslararası seçenekler
  FoodItem(id: 'd01', name: 'Fırında somon ve sebze', category: 'Akşam Yemeği', calories: 520, protein: 39, carbs: 24, fat: 29, minutes: 35, description: 'Fırında somon, brokoli, havuç ve limon.', imageUrl: ''),
  FoodItem(id: 'd02', name: 'Fırında tavuk ve patates', category: 'Akşam Yemeği', calories: 490, protein: 42, carbs: 35, fat: 18, minutes: 40, description: 'Baharatlı tavuk, patates, soğan ve biber.', imageUrl: ''),
  FoodItem(id: 'd03', name: 'Izgara köfte ve çoban salata', category: 'Akşam Yemeği', calories: 510, protein: 35, carbs: 22, fat: 30, minutes: 25, description: 'Izgara köfte, çoban salata ve küçük porsiyon bulgur.', imageUrl: ''),
  FoodItem(id: 'd04', name: 'Kıymalı kabak dolması', category: 'Akşam Yemeği', calories: 430, protein: 28, carbs: 35, fat: 18, minutes: 40, description: 'Kabak, az yağlı kıyma, pirinç ve domatesli iç harç.', imageUrl: ''),
  FoodItem(id: 'd05', name: 'Kuru fasulye ve pilav', category: 'Akşam Yemeği', calories: 480, protein: 19, carbs: 72, fat: 12, minutes: 40, description: 'Domates salçalı kuru fasulye ve ölçülü pirinç pilavı.', imageUrl: ''),
  FoodItem(id: 'd06', name: 'Izgara levrek ve roka', category: 'Akşam Yemeği', calories: 450, protein: 38, carbs: 18, fat: 24, minutes: 25, description: 'Izgara levrek, roka salatası ve limon.', imageUrl: ''),
  FoodItem(id: 'd07', name: 'Mantarlı tavuk sote', category: 'Akşam Yemeği', calories: 470, protein: 40, carbs: 20, fat: 23, minutes: 25, description: 'Tavuk, mantar, biber ve domatesle hazırlanan sote.', imageUrl: ''),
  FoodItem(id: 'd08', name: 'Mercimek köftesi ve yeşillik', category: 'Akşam Yemeği', calories: 420, protein: 17, carbs: 63, fat: 11, minutes: 25, description: 'Kırmızı mercimek, ince bulgur, marul ve limon.', imageUrl: ''),
  FoodItem(id: 'd09', name: 'Tavuk fajita ve pilav', category: 'Akşam Yemeği', calories: 500, protein: 38, carbs: 48, fat: 17, minutes: 25, description: 'Biber ve soğanla sotelenmiş baharatlı tavuk, yanında pilav.', imageUrl: ''),
  FoodItem(id: 'd10', name: 'Kıymalı ıspanak ve yoğurt', category: 'Akşam Yemeği', calories: 410, protein: 30, carbs: 20, fat: 23, minutes: 25, description: 'Ispanak, az yağlı kıyma ve yoğurt.', imageUrl: ''),
  FoodItem(id: 'd11', name: 'Fırında alabalık ve patates', category: 'Akşam Yemeği', calories: 500, protein: 36, carbs: 39, fat: 21, minutes: 35, description: 'Fırında alabalık, patates ve limon.', imageUrl: ''),
  FoodItem(id: 'd12', name: 'Ev yapımı hamburger', category: 'Akşam Yemeği', calories: 560, protein: 34, carbs: 48, fat: 25, minutes: 30, description: 'Izgara dana köftesi, hamburger ekmeği, domates ve marul.', imageUrl: ''),

  // Ara öğün: Türkiye'de kolay bulunan günlük atıştırmalıklar
  FoodItem(id: 's01', name: 'Yoğurt ve mevsim meyveleri', category: 'Ara Öğün', calories: 180, protein: 13, carbs: 23, fat: 4, minutes: 3, description: 'Sade yoğurt ve mevsim meyveleri.', imageUrl: ''),
  FoodItem(id: 's02', name: 'Elma ve çiğ badem', category: 'Ara Öğün', calories: 190, protein: 5, carbs: 26, fat: 9, minutes: 2, description: 'Bir porsiyon elma ve ölçülü çiğ badem.', imageUrl: ''),
  FoodItem(id: 's03', name: 'Kefir ve muz', category: 'Ara Öğün', calories: 210, protein: 9, carbs: 34, fat: 5, minutes: 2, description: 'Sade kefir ve küçük boy muz.', imageUrl: ''),
  FoodItem(id: 's04', name: 'Süt ve muz', category: 'Ara Öğün', calories: 190, protein: 8, carbs: 31, fat: 5, minutes: 2, description: 'Bir bardak süt ve küçük boy muz.', imageUrl: ''),
  FoodItem(id: 's05', name: 'Havuç ve humus', category: 'Ara Öğün', calories: 175, protein: 6, carbs: 21, fat: 8, minutes: 5, description: 'Havuç çubukları ve küçük porsiyon humus.', imageUrl: ''),
  FoodItem(id: 's06', name: 'Lor peynirli salatalık', category: 'Ara Öğün', calories: 145, protein: 15, carbs: 8, fat: 6, minutes: 4, description: 'Lor peyniri, salatalık ve dereotu.', imageUrl: ''),
  FoodItem(id: 's07', name: 'Çilekli yoğurt', category: 'Ara Öğün', calories: 160, protein: 10, carbs: 22, fat: 3, minutes: 4, description: 'Sade yoğurt ve taze çilek.', imageUrl: ''),
  FoodItem(id: 's08', name: 'Bitter çikolata ve ceviz', category: 'Ara Öğün', calories: 185, protein: 3, carbs: 13, fat: 14, minutes: 1, description: 'Küçük porsiyon bitter çikolata ve ceviz.', imageUrl: ''),
  FoodItem(id: 's09', name: 'Haşlanmış yumurta', category: 'Ara Öğün', calories: 78, protein: 6, carbs: 1, fat: 5, minutes: 10, description: 'Pratik bir protein seçeneği.', imageUrl: ''),
  FoodItem(id: 's10', name: 'Leblebi', category: 'Ara Öğün', calories: 160, protein: 8, carbs: 27, fat: 3, minutes: 1, description: 'Ölçülü porsiyon sarı veya beyaz leblebi.', imageUrl: ''),
  FoodItem(id: 's11', name: 'Hurma ve ceviz', category: 'Ara Öğün', calories: 170, protein: 3, carbs: 25, fat: 8, minutes: 1, description: 'Hurma ve cevizden oluşan küçük ara öğün.', imageUrl: ''),
  FoodItem(id: 's12', name: 'Tarçınlı yoğurt', category: 'Ara Öğün', calories: 130, protein: 11, carbs: 14, fat: 3, minutes: 2, description: 'Sade yoğurt ve tarçın.', imageUrl: ''),
  FoodItem(id: 's13', name: 'Mevsim meyvesi tabağı', category: 'Ara Öğün', calories: 120, protein: 2, carbs: 29, fat: 1, minutes: 2, description: 'Mevsimine göre elma, mandalina, portakal veya armut.', imageUrl: ''),
  FoodItem(id: 's14', name: 'Ayran ve tam tahıllı galeta', category: 'Ara Öğün', calories: 160, protein: 7, carbs: 24, fat: 4, minutes: 2, description: 'Bir bardak ayran ve birkaç adet tam tahıllı galeta.', imageUrl: ''),
  FoodItem(id: 's15', name: 'Peynirli mini tost', category: 'Ara Öğün', calories: 210, protein: 12, carbs: 25, fat: 7, minutes: 5, description: 'Küçük porsiyon kaşarlı veya beyaz peynirli tost.', imageUrl: ''),
  FoodItem(id: 's16', name: 'Fındık ve mandalina', category: 'Ara Öğün', calories: 175, protein: 8, carbs: 22, fat: 7, minutes: 2, description: 'Ölçülü kabak çekirdeği ve bir mandalina.', imageUrl: ''),
  FoodItem(id: 's17', name: 'Sütlaç', category: 'Ara Öğün', calories: 190, protein: 5, carbs: 32, fat: 5, minutes: 5, description: 'Küçük kâsede, tarçınlı sütlaç.', imageUrl: ''),
  FoodItem(id: 's18', name: 'Yulaflı hurma topları', category: 'Ara Öğün', calories: 120, protein: 4, carbs: 22, fat: 2, minutes: 7, description: 'Az yağ ve az tuzla hazırlanmış patlamış mısır.', imageUrl: ''),

  // Yeni öğle yemekleri: soslu makarnalar, bakliyatlar ve klasik ev yemekleri
  FoodItem(id: 'l15', name: 'Salçalı makarna', category: 'Öğle Yemeği', calories: 420, protein: 14, carbs: 68, fat: 10, minutes: 18, description: 'Domates salçası, sarımsak ve az kaşarla hazırlanan günlük makarna.', imageUrl: ''),
  FoodItem(id: 'l16', name: 'Kıymalı makarna', category: 'Öğle Yemeği', calories: 520, protein: 28, carbs: 65, fat: 17, minutes: 30, description: 'Soğanlı, domatesli kıymalı sosla servis edilen makarna.', imageUrl: ''),
  FoodItem(id: 'l17', name: 'Yoğurtlu salçalı makarna', category: 'Öğle Yemeği', calories: 470, protein: 18, carbs: 68, fat: 13, minutes: 25, description: 'Sarımsaklı yoğurt ve tereyağlı salça sosuyla hazırlanan makarna.', imageUrl: ''),
  FoodItem(id: 'l18', name: 'Kremalı mantarlı makarna', category: 'Öğle Yemeği', calories: 520, protein: 17, carbs: 64, fat: 23, minutes: 25, description: 'Mantar, krema ve karabiberle hazırlanan yumuşak soslu makarna.', imageUrl: ''),
  FoodItem(id: 'l19', name: 'Bolonez soslu makarna', category: 'Öğle Yemeği', calories: 535, protein: 28, carbs: 65, fat: 18, minutes: 35, description: 'Dana kıymalı domates sosuyla hazırlanan klasik makarna.', imageUrl: ''),
  FoodItem(id: 'l20', name: 'Tavuklu kremalı makarna', category: 'Öğle Yemeği', calories: 560, protein: 38, carbs: 60, fat: 18, minutes: 30, description: 'Tavuk parçaları ve hafif kremalı sosla hazırlanan makarna.', imageUrl: ''),
  FoodItem(id: 'l21', name: 'Fırında makarna', category: 'Öğle Yemeği', calories: 540, protein: 24, carbs: 61, fat: 22, minutes: 40, description: 'Beşamel sos ve kaşar peyniriyle fırında kızartılan makarna.', imageUrl: ''),
  FoodItem(id: 'l22', name: 'Köri soslu tavuklu makarna', category: 'Öğle Yemeği', calories: 535, protein: 37, carbs: 61, fat: 16, minutes: 30, description: 'Köri baharatlı tavuk ve yoğurtlu-kremalı sosla hazırlanan makarna.', imageUrl: ''),
  FoodItem(id: 'l23', name: 'Etli nohut yemeği', category: 'Öğle Yemeği', calories: 520, protein: 32, carbs: 55, fat: 18, minutes: 50, description: 'Dana kuşbaşı, nohut, soğan ve salçayla pişirilen ev yemeği.', imageUrl: ''),
  FoodItem(id: 'l24', name: 'Nohut yemeği ve bulgur pilavı', category: 'Öğle Yemeği', calories: 500, protein: 20, carbs: 76, fat: 12, minutes: 40, description: 'Salçalı nohut yemeği ve yanında bulgur pilavı.', imageUrl: ''),
  FoodItem(id: 'l25', name: 'Barbunya pilaki', category: 'Öğle Yemeği', calories: 360, protein: 14, carbs: 48, fat: 11, minutes: 35, description: 'Zeytinyağlı barbunya; havuç, patates ve soğanla pişirilir.', imageUrl: ''),
  FoodItem(id: 'l26', name: 'Yeşil mercimek yemeği', category: 'Öğle Yemeği', calories: 390, protein: 22, carbs: 54, fat: 10, minutes: 40, description: 'Yeşil mercimek, soğan, havuç ve salçayla hazırlanan tencere yemeği.', imageUrl: ''),
  FoodItem(id: 'l27', name: 'Patlıcan musakka', category: 'Öğle Yemeği', calories: 480, protein: 28, carbs: 27, fat: 27, minutes: 45, description: 'Fırında patlıcan, kıymalı harç ve domates sosu.', imageUrl: ''),
  FoodItem(id: 'l28', name: 'Karnıyarık', category: 'Öğle Yemeği', calories: 460, protein: 27, carbs: 31, fat: 24, minutes: 55, description: 'Kıymalı iç harçla doldurulmuş fırın patlıcan.', imageUrl: ''),
  FoodItem(id: 'l29', name: 'Patates oturtma', category: 'Öğle Yemeği', calories: 470, protein: 25, carbs: 43, fat: 20, minutes: 45, description: 'Patates dilimleri, kıymalı harç ve domates sosuyla hazırlanır.', imageUrl: ''),
  FoodItem(id: 'l30', name: 'Tavuklu bezelye', category: 'Öğle Yemeği', calories: 460, protein: 36, carbs: 40, fat: 14, minutes: 35, description: 'Tavuk, bezelye, havuç ve patatesle pişirilen sulu yemek.', imageUrl: ''),
  FoodItem(id: 'l31', name: 'Etli bezelye', category: 'Öğle Yemeği', calories: 490, protein: 31, carbs: 43, fat: 17, minutes: 40, description: 'Dana kuşbaşı, bezelye, havuç ve patatesli ev yemeği.', imageUrl: ''),
  FoodItem(id: 'l32', name: 'Ispanak yemeği ve yoğurt', category: 'Öğle Yemeği', calories: 350, protein: 18, carbs: 35, fat: 15, minutes: 30, description: 'Soğanlı ıspanak yemeği, yanında sade yoğurt.', imageUrl: ''),
  FoodItem(id: 'l33', name: 'Pırasa yemeği', category: 'Öğle Yemeği', calories: 330, protein: 9, carbs: 42, fat: 14, minutes: 40, description: 'Havuç ve pirinçle zeytinyağlı usulü pişirilmiş pırasa.', imageUrl: ''),
  FoodItem(id: 'l34', name: 'Türlü', category: 'Öğle Yemeği', calories: 320, protein: 9, carbs: 44, fat: 12, minutes: 45, description: 'Patlıcan, kabak, patates, biber ve domatesle hazırlanan sebze yemeği.', imageUrl: ''),
  FoodItem(id: 'l35', name: 'Zeytinyağlı biber dolması', category: 'Öğle Yemeği', calories: 390, protein: 9, carbs: 57, fat: 15, minutes: 55, description: 'Pirinçli, soğanlı ve baharatlı içle doldurulmuş biber.', imageUrl: ''),
  FoodItem(id: 'l36', name: 'Yaprak sarma ve yoğurt', category: 'Öğle Yemeği', calories: 420, protein: 12, carbs: 54, fat: 17, minutes: 55, description: 'Pirinçli zeytinyağlı yaprak sarma, yanında yoğurt.', imageUrl: ''),
  FoodItem(id: 'l37', name: 'Mantı', category: 'Öğle Yemeği', calories: 570, protein: 25, carbs: 70, fat: 20, minutes: 60, description: 'Yoğurt, sarımsak ve tereyağlı pul biber sosuyla servis edilen mantı.', imageUrl: ''),
  FoodItem(id: 'l38', name: 'Yayla çorbası ve peynirli tost', category: 'Öğle Yemeği', calories: 430, protein: 18, carbs: 53, fat: 15, minutes: 25, description: 'Naneli yoğurt çorbası ve küçük kaşarlı tost.', imageUrl: ''),
  FoodItem(id: 'l39', name: 'Tarhana çorbası ve peynirli tost', category: 'Öğle Yemeği', calories: 450, protein: 17, carbs: 58, fat: 16, minutes: 25, description: 'Ev usulü tarhana çorbası ve küçük peynirli tost.', imageUrl: ''),
  FoodItem(id: 'l40', name: 'Kıymalı pide', category: 'Öğle Yemeği', calories: 560, protein: 27, carbs: 63, fat: 22, minutes: 40, description: 'İnce hamur üzerinde kıymalı, soğanlı ve biberli harç.', imageUrl: ''),
  FoodItem(id: 'l41', name: 'Kaşarlı pide', category: 'Öğle Yemeği', calories: 530, protein: 22, carbs: 62, fat: 18, minutes: 35, description: 'Fırında pişmiş, erimiş kaşar peynirli pide.', imageUrl: ''),
  FoodItem(id: 'l42', name: 'Tavuk şiş ve bulgur pilavı', category: 'Öğle Yemeği', calories: 500, protein: 42, carbs: 47, fat: 14, minutes: 35, description: 'Izgara tavuk şiş, bulgur pilavı ve közlenmiş biber.', imageUrl: ''),
  FoodItem(id: 'l43', name: 'Etli lahana sarması', category: 'Öğle Yemeği', calories: 490, protein: 29, carbs: 36, fat: 22, minutes: 65, description: 'Dana kıymalı ve pirinçli lahana sarması.', imageUrl: ''),
  FoodItem(id: 'l44', name: 'Zeytinyağlı enginar', category: 'Öğle Yemeği', calories: 320, protein: 8, carbs: 34, fat: 17, minutes: 45, description: 'Bezelye, havuç ve dereotuyla pişirilmiş zeytinyağlı enginar.', imageUrl: ''),
  FoodItem(id: 'l45', name: 'Kıymalı karnabahar', category: 'Öğle Yemeği', calories: 400, protein: 28, carbs: 22, fat: 22, minutes: 35, description: 'Karnabahar, kıyma, soğan ve domates salçasıyla pişirilir.', imageUrl: ''),

  // Yeni akşam yemekleri: tencere yemekleri, dolmalar, makarnalar ve fırın yemekleri
  FoodItem(id: 'd13', name: 'Nohut yemeği', category: 'Akşam Yemeği', calories: 430, protein: 18, carbs: 62, fat: 11, minutes: 40, description: 'Salçalı, soğanlı ve kimyonlu klasik nohut yemeği.', imageUrl: ''),
  FoodItem(id: 'd14', name: 'Etli nohut ve pilav', category: 'Akşam Yemeği', calories: 560, protein: 33, carbs: 66, fat: 17, minutes: 55, description: 'Dana kuşbaşılı nohut yemeği ve pirinç pilavı.', imageUrl: ''),
  FoodItem(id: 'd15', name: 'Barbunya pilaki', category: 'Akşam Yemeği', calories: 360, protein: 14, carbs: 48, fat: 11, minutes: 35, description: 'Zeytinyağlı barbunya, havuç, patates ve soğan.', imageUrl: ''),
  FoodItem(id: 'd16', name: 'Yeşil mercimek yemeği', category: 'Akşam Yemeği', calories: 390, protein: 22, carbs: 54, fat: 10, minutes: 40, description: 'Yeşil mercimekli, havuçlu ve salçalı tencere yemeği.', imageUrl: ''),
  FoodItem(id: 'd17', name: 'Patlıcan musakka', category: 'Akşam Yemeği', calories: 500, protein: 29, carbs: 28, fat: 29, minutes: 50, description: 'Kıymalı domates sosuyla fırınlanmış patlıcan dilimleri.', imageUrl: ''),
  FoodItem(id: 'd18', name: 'Karnıyarık', category: 'Akşam Yemeği', calories: 470, protein: 27, carbs: 31, fat: 25, minutes: 55, description: 'Kıymalı harçla doldurulan patlıcan, domates sosuyla pişirilir.', imageUrl: ''),
  FoodItem(id: 'd19', name: 'Patates oturtma', category: 'Akşam Yemeği', calories: 480, protein: 25, carbs: 43, fat: 21, minutes: 45, description: 'Patates, kıyma, domates ve biberle hazırlanan fırın yemeği.', imageUrl: ''),
  FoodItem(id: 'd20', name: 'Tavuklu bezelye', category: 'Akşam Yemeği', calories: 460, protein: 36, carbs: 40, fat: 14, minutes: 35, description: 'Tavuk, bezelye, havuç ve patatesli sulu yemek.', imageUrl: ''),
  FoodItem(id: 'd21', name: 'Etli bezelye', category: 'Akşam Yemeği', calories: 490, protein: 31, carbs: 43, fat: 17, minutes: 40, description: 'Dana kuşbaşı ve bezelyeyle pişirilen tencere yemeği.', imageUrl: ''),
  FoodItem(id: 'd22', name: 'İmam bayıldı', category: 'Akşam Yemeği', calories: 330, protein: 6, carbs: 31, fat: 21, minutes: 50, description: 'Soğanlı, domatesli ve sarımsaklı zeytinyağlı patlıcan.', imageUrl: ''),
  FoodItem(id: 'd23', name: 'Zeytinyağlı kabak yemeği', category: 'Akşam Yemeği', calories: 300, protein: 7, carbs: 30, fat: 17, minutes: 30, description: 'Kabak, domates, soğan ve dereotuyla hafif tencere yemeği.', imageUrl: ''),
  FoodItem(id: 'd24', name: 'Biber dolması', category: 'Akşam Yemeği', calories: 410, protein: 11, carbs: 58, fat: 16, minutes: 55, description: 'Pirinçli ve baharatlı içle doldurulmuş biber dolması.', imageUrl: ''),
  FoodItem(id: 'd25', name: 'Yaprak sarma', category: 'Akşam Yemeği', calories: 400, protein: 10, carbs: 52, fat: 16, minutes: 55, description: 'Zeytinyağlı, pirinçli asma yaprağı sarması.', imageUrl: ''),
  FoodItem(id: 'd26', name: 'Mantı', category: 'Akşam Yemeği', calories: 570, protein: 25, carbs: 70, fat: 20, minutes: 60, description: 'Sarımsaklı yoğurt ve tereyağlı pul biberle servis edilir.', imageUrl: ''),
  FoodItem(id: 'd27', name: 'Fırında makarna', category: 'Akşam Yemeği', calories: 540, protein: 24, carbs: 61, fat: 22, minutes: 40, description: 'Beşamel sos ve kaşar peyniriyle fırında makarna.', imageUrl: ''),
  FoodItem(id: 'd28', name: 'Yoğurtlu makarna', category: 'Akşam Yemeği', calories: 460, protein: 18, carbs: 67, fat: 13, minutes: 25, description: 'Sarımsaklı yoğurt ve tereyağlı salça sosuyla makarna.', imageUrl: ''),
  FoodItem(id: 'd29', name: 'Bolonez soslu makarna', category: 'Akşam Yemeği', calories: 535, protein: 28, carbs: 65, fat: 18, minutes: 35, description: 'Dana kıymalı domates sosuyla makarna.', imageUrl: ''),
  FoodItem(id: 'd30', name: 'Kremalı mantarlı makarna', category: 'Akşam Yemeği', calories: 520, protein: 17, carbs: 64, fat: 23, minutes: 25, description: 'Krema, mantar ve karabiberle hazırlanan makarna.', imageUrl: ''),
  FoodItem(id: 'd31', name: 'Köri soslu tavuklu makarna', category: 'Akşam Yemeği', calories: 535, protein: 37, carbs: 61, fat: 16, minutes: 30, description: 'Köri soslu tavuk parçalarıyla hazırlanan makarna.', imageUrl: ''),
  FoodItem(id: 'd32', name: 'Fırında tavuk baget ve patates', category: 'Akşam Yemeği', calories: 540, protein: 42, carbs: 38, fat: 22, minutes: 55, description: 'Baharatlı tavuk baget, patates ve soğanla fırında pişirilir.', imageUrl: ''),
  FoodItem(id: 'd33', name: 'Etli lahana sarması', category: 'Akşam Yemeği', calories: 490, protein: 29, carbs: 36, fat: 22, minutes: 65, description: 'Kıymalı ve pirinçli lahana sarması.', imageUrl: ''),
  FoodItem(id: 'd34', name: 'Hünkar beğendi', category: 'Akşam Yemeği', calories: 590, protein: 34, carbs: 38, fat: 32, minutes: 65, description: 'Köz patlıcan beğendi üzerinde dana etli yahni.', imageUrl: ''),
  FoodItem(id: 'd35', name: 'Kıymalı pırasa', category: 'Akşam Yemeği', calories: 390, protein: 25, carbs: 31, fat: 19, minutes: 40, description: 'Pırasa, kıyma, havuç ve pirinçle pişirilir.', imageUrl: ''),
  FoodItem(id: 'd36', name: 'Türlü', category: 'Akşam Yemeği', calories: 320, protein: 9, carbs: 44, fat: 12, minutes: 45, description: 'Patlıcan, kabak, patates, biber ve domatesle hazırlanan sebze yemeği.', imageUrl: ''),
  FoodItem(id: 'd37', name: 'Kıymalı karnabahar', category: 'Akşam Yemeği', calories: 400, protein: 28, carbs: 22, fat: 22, minutes: 35, description: 'Karnabahar ve kıymayla hazırlanan salçalı tencere yemeği.', imageUrl: ''),
  FoodItem(id: 'd38', name: 'Etli patlıcan kebabı', category: 'Akşam Yemeği', calories: 560, protein: 34, carbs: 28, fat: 34, minutes: 60, description: 'Patlıcan ve dana etiyle fırında pişirilen kebap.', imageUrl: ''),
  FoodItem(id: 'd39', name: 'Tavuk haşlama', category: 'Akşam Yemeği', calories: 430, protein: 38, carbs: 32, fat: 15, minutes: 45, description: 'Tavuk, patates, havuç ve soğanla hazırlanan sulu yemek.', imageUrl: ''),
  FoodItem(id: 'd40', name: 'Kıymalı patates yemeği', category: 'Akşam Yemeği', calories: 460, protein: 25, carbs: 42, fat: 21, minutes: 35, description: 'Patates, kıyma, soğan ve salçayla hazırlanan ev yemeği.', imageUrl: ''),
  FoodItem(id: 'd41', name: 'Zeytinyağlı enginar', category: 'Akşam Yemeği', calories: 320, protein: 8, carbs: 34, fat: 17, minutes: 45, description: 'Bezelye, havuç ve dereotuyla pişirilmiş enginar.', imageUrl: ''),
  FoodItem(id: 'd42', name: 'Ispanaklı yumurta', category: 'Akşam Yemeği', calories: 330, protein: 21, carbs: 15, fat: 19, minutes: 20, description: 'Ispanak ve yumurtayla tavada hazırlanan pratik öğün.', imageUrl: ''),
  FoodItem(id: 'd43', name: 'Etli taze fasulye', category: 'Akşam Yemeği', calories: 450, protein: 30, carbs: 32, fat: 19, minutes: 45, description: 'Dana eti, taze fasulye, domates ve soğanla pişirilir.', imageUrl: ''),
  FoodItem(id: 'd44', name: 'Biberli tavuk sote', category: 'Akşam Yemeği', calories: 470, protein: 40, carbs: 20, fat: 24, minutes: 25, description: 'Tavuk, kapya biber, yeşil biber ve soğanla sotelenir.', imageUrl: ''),
];

// ============================================================
// ANA UYGULAMA DURUMU, PLAN VE KAYIT
// ============================================================

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int selectedTab = 0;
  bool loading = true;
  List<FoodItem> customFoods = <FoodItem>[];
  List<PlannedMeal> plan = <PlannedMeal>[];
  UserProfile? userProfile;
  OnboardingAnswers? onboardingAnswers;

  List<DateTime> get planDays {
    final DateTime requested = onboardingAnswers?.planStartDate ?? DateTime.now();
    final DateTime today = DateTime.now();
    final DateTime requestedDay = DateTime(requested.year, requested.month, requested.day);
    final DateTime todayDay = DateTime(today.year, today.month, today.day);
    final DateTime normalized = requestedDay.isBefore(todayDay) ? todayDay : requestedDay;
    return List<DateTime>.generate(7, (int index) => normalized.add(Duration(days: index)));
  }

  bool _isSelectedPlanDay(DateTime date) => onboardingAnswers == null ||
      onboardingAnswers!.selectedDays.contains(_weekdayName(date));

  List<FoodItem> get allFoods => <FoodItem>[...defaultFoods, ...customFoods];
  List<PlannedMeal> get todayMeals =>
      plan.where((PlannedMeal item) => item.dayKey == _todayKey()).toList();
  List<PlannedMeal> get weekMeals {
    final Set<String> keys = planDays.map(_dateKey).toSet();
    return plan.where((PlannedMeal item) => keys.contains(item.dayKey)).toList();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    bool foodCatalogNeedsRefresh = false;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? savedFoods = prefs.getString('ispanak_custom_foods_v1');
      final String? savedPlan = prefs.getString('ispanak_daily_plan_v1');
      final String? savedProfile = prefs.getString('ispanak_profile_v1');
      final String? savedOnboarding = prefs.getString('ispanak_onboarding_answers_v1');
      foodCatalogNeedsRefresh = (prefs.getInt('ispanak_food_catalog_version') ?? 0) < 3;

      if (savedOnboarding != null && savedOnboarding.isNotEmpty) {
        onboardingAnswers = OnboardingAnswers.fromJson(
          Map<String, dynamic>.from(jsonDecode(savedOnboarding) as Map),
        );
      }
      if (savedProfile != null && savedProfile.isNotEmpty) {
        userProfile = UserProfile.fromJson(
          Map<String, dynamic>.from(jsonDecode(savedProfile) as Map),
        );
      }
      if (savedFoods != null && savedFoods.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(savedFoods) as List<dynamic>;
        customFoods = decoded
            .map((dynamic item) => FoodItem.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ))
            .toList();
      }
      if (savedPlan != null && savedPlan.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(savedPlan) as List<dynamic>;
        plan = decoded
            .map((dynamic item) => PlannedMeal.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ))
            .toList();
      }
    } catch (_) {
      // Kayıt okunamazsa uygulama varsayılan yemek havuzuyla çalışmaya devam eder.
    }

    if (foodCatalogNeedsRefresh && userProfile != null) {
      plan.clear();
      plan.addAll(_createWeeklyPlan());
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt('ispanak_food_catalog_version', 3);
      await _saveData();
    }

    final List<DateTime> dates = planDays;
    final List<DateTime> activeDates = dates.where(_isSelectedPlanDay).toList();
    final List<String> selectedMeals = userProfile?.selectedMeals ?? defaultSelectedMealTypes;
    final bool hasFullWeek = activeDates.every((DateTime date) =>
        selectedMeals.every((String type) => plan.any((PlannedMeal item) =>
            item.dayKey == _dateKey(date) && item.mealType == type)));
    final Set<String> loadedKeys = dates.map(_dateKey).toSet();
    final Set<String> allowedDayKeys = activeDates.map(_dateKey).toSet();
    final bool hasUnselectedMeals = plan.any((PlannedMeal item) =>
        loadedKeys.contains(item.dayKey) &&
        (!allowedDayKeys.contains(item.dayKey) || !selectedMeals.contains(item.mealType)));
    if (userProfile != null && (!hasFullWeek || hasUnselectedMeals)) {
      final Set<String> keys = dates.map(_dateKey).toSet();
      plan.removeWhere((PlannedMeal item) => keys.contains(item.dayKey));
      plan.addAll(_createWeeklyPlan());
      await _saveData();
    } else if (userProfile != null && onboardingAnswers == null && todayMeals.isEmpty) {
      plan.addAll(_createPlanFor(DateTime.now()));
      await _saveData();
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _saveData() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'ispanak_custom_foods_v1',
        jsonEncode(customFoods.map((FoodItem item) => item.toJson()).toList()),
      );
      await prefs.setString(
        'ispanak_daily_plan_v1',
        jsonEncode(plan.map((PlannedMeal item) => item.toJson()).toList()),
      );
      if (userProfile != null) {
        await prefs.setString('ispanak_profile_v1', jsonEncode(userProfile!.toJson()));
      }
    } catch (_) {
      if (mounted) _showMessage('Kayıt yapılamadı. Depolama iznini kontrol et.');
    }
  }

  List<FoodItem> _eligibleFoods(String type) {
    final UserProfile? profile = userProfile;
    final List<String> blockedWords = <String>[];
    if (profile != null && profile.diet != 'Hepsi') {
      blockedWords.addAll(<String>['tavuk', 'hindi', 'dana', 'kiyma', 'etli', 'sucuk']);
      if (profile.diet == 'Vejetaryen' || profile.diet == 'Vegan') {
        blockedWords.addAll(<String>['somon', 'ton baligi', 'levrek', 'alabalik', 'balik']);
      }
      if (profile.diet == 'Vegan') {
        blockedWords.addAll(<String>[
          'yumurta', 'peynir', 'yogurt', 'sut', 'kefir', 'hellim', 'lor',
          'bal', 'omlet', 'pankek', 'menemen', 'cacik',
        ]);
      }
    }
    if (profile != null && profile.allergies.trim().isNotEmpty) {
      blockedWords.addAll(profile.allergies
          .split(',')
          .map((String value) => _normalizeText(value.trim()))
          .where((String value) => value.isNotEmpty));
    }

    final String effort = profile?.cookingEffort ?? onboardingAnswers?.cookingEffort ?? 'Dengeli';

    return allFoods.where((FoodItem food) {
      if (food.category != type) return false;
      // Kullanıcının mutfakta ayırmak istediği zamana göre çok uzun tarifleri ele.
      if (effort == 'Çok pratik' && food.minutes > 30) return false;
      if (effort == 'Dengeli' && food.minutes > 45) return false;
      if (onboardingAnswers?.lowCarb == true && food.carbs > 35) return false;
      final String normalizedFood = _normalizeText('${food.name} ${food.description}');
      if (onboardingAnswers != null && !onboardingAnswers!.kitchenTools.contains('Fırın') &&
          normalizedFood.contains('firin')) return false;
      if (onboardingAnswers != null && !onboardingAnswers!.kitchenTools.contains('Blender') &&
          normalizedFood.contains('smoothie')) return false;
      final String searchable = _normalizeText('${food.name} ${food.description}');
      final bool plantBasedKofte = searchable.contains('mercimek kofte') || searchable.contains('etsiz kofte');
      if (profile != null && profile.diet != 'Hepsi' &&
          searchable.contains('kofte') && !plantBasedKofte) return false;
      return !blockedWords.any((String word) => word.isNotEmpty && searchable.contains(word));
    }).toList();
  }

  double _mealCalorieShare(String type) {
    const Map<String, double> weights = <String, double>{
      'Kahvaltı': 0.28, 'Öğle Yemeği': 0.34, 'Ara Öğün': 0.12, 'Akşam Yemeği': 0.36,
    };
    final List<String> selected = userProfile?.selectedMeals ?? defaultSelectedMealTypes;
    final double total = selected.fold<double>(0, (double sum, String item) => sum + (weights[item] ?? 0));
    if (total <= 0) return 1 / selected.length;
    return (weights[type] ?? 0) / total;
  }

  int _foodStyleScore(FoodItem food) {
    final Set<String> preferences = onboardingAnswers?.foodStyles.toSet() ?? <String>{};
    final String name = _normalizeText('${food.name} ${food.description}');
    int score = 0;
    if (preferences.contains('Akdeniz usulü') &&
        <String>['salata', 'zeytinyagli', 'balik', 'somon', 'hellim', 'sebze'].any(name.contains)) score += 3;
    if (preferences.contains('Asya usulü') &&
        <String>['noodle', 'wok', 'teriyaki', 'susam', 'tavuk'].any(name.contains)) score += 2;
    if ((preferences.contains('Meksika usulü') || preferences.contains('Latin usulü')) &&
        <String>['fajita', 'burger', 'pizza', 'biber', 'durum'].any(name.contains)) score += 2;
    if (preferences.contains('Ev yemeği') &&
        <String>['yemek', 'corba', 'guvec', 'dolma', 'menemen', 'sote'].any(name.contains)) score += 2;
    if (preferences.contains('Acılı') &&
        <String>['biber', 'baharat', 'kori', 'kimyon'].any(name.contains)) score += 1;
    return score;
  }

  int _difficultyRank(FoodItem food) {
    switch (food.difficultyLabel) {
      case 'Zor': return 3;
      case 'Orta': return 2;
      default: return 1;
    }
  }

  List<FoodItem> _rankFoodsForTarget(String type, Random random) {
    final List<FoodItem> choices = _eligibleFoods(type)..shuffle(random);
    final int target = ((userProfile?.dailyCalorieTarget ?? 2000) * _mealCalorieShare(type)).round();
    final String? temperature = onboardingAnswers?.mealStyles[type];
    choices.sort((FoodItem a, FoodItem b) {
      // Doğrulanmış canlı fiyat verisi olmadığı için tarifleri sahte maliyetlerle sıralama.
      // Bütçe değeri alışveriş ekranında hedef olarak gösterilir; fiyat sıralaması yapmaz.
      final String effort = userProfile?.cookingEffort ?? onboardingAnswers?.cookingEffort ?? 'Dengeli';
      if (effort == 'Çok pratik') {
        final int fastCompare = a.minutes.compareTo(b.minutes);
        if (fastCompare != 0) return fastCompare;
      } else if (effort == 'Uğraşmayı severim') {
        final int difficultyCompare = _difficultyRank(b).compareTo(_difficultyRank(a));
        if (difficultyCompare != 0) return difficultyCompare;
        final int timeCompare = b.minutes.compareTo(a.minutes);
        if (timeCompare != 0) return timeCompare;
      }
      if (temperature != null) {
        bool isCold(FoodItem food) {
          final String search = _normalizeText('${food.name} ${food.description}');
          return <String>['salata', 'kase', 'durum', 'kraker', 'yogurt'].any(search.contains);
        }
        final int temperatureCompare = isCold(a) == isCold(b)
            ? 0
            : (temperature == 'Soğuk'
                ? (isCold(a) ? -1 : 1)
                : (isCold(a) ? 1 : -1));
        if (temperatureCompare != 0) return temperatureCompare;
      }
      final int styleCompare = _foodStyleScore(b).compareTo(_foodStyleScore(a));
      if (styleCompare != 0) return styleCompare;
      return (a.calories - target).abs().compareTo((b.calories - target).abs());
    });
    return choices;
  }

  List<PlannedMeal> _createPlanFor(DateTime date) {
    final Random random = Random();
    final List<PlannedMeal> result = <PlannedMeal>[];
    final String key = _dateKey(date);
    final Map<String, Set<String>> used = <String, Set<String>>{};
    final List<String> slots = (userProfile?.selectedMeals ?? defaultSelectedMealTypes)
        .where(mealTypes.contains).toList();
    for (final String type in slots) {
      final List<FoodItem> choices = _rankFoodsForTarget(type, random);
      if (choices.isEmpty) continue;
      final Set<String> usedInCategory = used.putIfAbsent(type, () => <String>{});
      final List<FoodItem> notUsed = choices.where((FoodItem food) => !usedInCategory.contains(food.id)).toList();
      final List<FoodItem> available = notUsed.isEmpty ? choices : notUsed;
      final int shortlistLength = available.length < 3 ? available.length : 3;
      final FoodItem food = available[random.nextInt(shortlistLength)];
      usedInCategory.add(food.id);
      result.add(PlannedMeal(food: food, mealType: type, quantity: 1, dayKey: key));
    }
    return result;
  }

  List<PlannedMeal> _createWeeklyPlan() {
    final Random random = Random();
    final Map<String, List<FoodItem>> decks = <String, List<FoodItem>>{};
    final Map<String, int> cursors = <String, int>{};
    final List<String> slots = (userProfile?.selectedMeals ?? defaultSelectedMealTypes)
        .where(mealTypes.contains).toList();
    for (final String type in slots) {
      decks[type] = _rankFoodsForTarget(type, random);
      cursors[type] = 0;
    }

    final List<PlannedMeal> result = <PlannedMeal>[];
    FoodItem? batchLunch;
    if (onboardingAnswers?.repeatMode == 'Bütün hafta aynı öğle yemeği' && slots.contains('Öğle Yemeği')) {
      final List<FoodItem> lunchDeck = decks['Öğle Yemeği'] ?? <FoodItem>[];
      if (lunchDeck.isNotEmpty) batchLunch = lunchDeck.first;
    }
    for (final DateTime date in planDays) {
      if (!_isSelectedPlanDay(date)) continue;
      for (final String type in slots) {
        final List<FoodItem> deck = decks[type] ?? <FoodItem>[];
        if (deck.isEmpty) continue;
        final int cursor = cursors[type] ?? 0;
        final bool sameLunch = type == 'Öğle Yemeği' && batchLunch != null;
        final int effectiveCursor = onboardingAnswers?.repeatMode == 'İkisinden biraz' ? cursor ~/ 2 : cursor;
        final FoodItem food = sameLunch ? batchLunch! : deck[(sameLunch ? 0 : effectiveCursor) % deck.length];
        cursors[type] = cursor + 1;
        result.add(PlannedMeal(
          food: food,
          mealType: type,
          quantity: 1,
          dayKey: _dateKey(date),
        ));
      }
    }
    return result;
  }

  Future<void> _generatePlan() async {
    if (userProfile == null) {
      setState(() => selectedTab = 3);
      _showMessage('Önce profil bilgilerini doldur, sana uygun plan oluşturalım.');
      return;
    }
    setState(() {
      plan.removeWhere((PlannedMeal item) => item.dayKey == _todayKey());
      plan.addAll(_createPlanFor(DateTime.now()));
    });
    await _saveData();
    _showMessage('Bugünün yemek planı yenilendi. Afiyet olsun!');
  }

  Future<void> _generateWeeklyPlan() async {
    if (userProfile == null) {
      setState(() => selectedTab = 3);
      _showMessage('Haftalık plan için önce profilini tamamla.');
      return;
    }
    final Set<String> keys = planDays.map(_dateKey).toSet();
    setState(() {
      plan.removeWhere((PlannedMeal item) => keys.contains(item.dayKey));
      plan.addAll(_createWeeklyPlan());
    });
    await _saveData();
    setState(() => selectedTab = 0);
    _showMessage('7 günlük kişisel yemek listen hazır!');
  }

  Future<void> _saveProfile(UserProfile profile) async {
    setState(() => userProfile = profile);
    final Set<String> keys = planDays.map(_dateKey).toSet();
    setState(() {
      plan.removeWhere((PlannedMeal item) => keys.contains(item.dayKey));
      plan.addAll(_createWeeklyPlan());
      selectedTab = 0;
    });
    await _saveData();
    _showMessage('Profilin kaydedildi; haftalık planın oluşturuldu.');
  }

  Future<void> _addToPlan(FoodItem food, String type, int quantity) async {
    setState(() {
      plan.add(PlannedMeal(
        food: food,
        mealType: type,
        quantity: quantity,
        dayKey: _todayKey(),
      ));
    });
    await _saveData();
    _showMessage('${food.name} planına eklendi.');
  }

  Future<void> _removeFromPlan(PlannedMeal meal) async {
    setState(() => plan.remove(meal));
    await _saveData();
    _showMessage('Yemek günlük plandan kaldırıldı.');
  }

  Future<void> _replacePlannedMeal(PlannedMeal meal) async {
    final List<FoodItem> alternatives = _rankFoodsForTarget(meal.mealType, Random())
        .where((FoodItem food) => food.id != meal.food.id)
        .toList();
    if (alternatives.isEmpty) {
      _showMessage('Bu öğün için başka uygun tarif bulunamadı.');
      return;
    }

    final int index = plan.indexOf(meal);
    if (index < 0) return;
    final FoodItem replacementFood = alternatives.first;
    setState(() {
      plan[index] = PlannedMeal(
        food: replacementFood,
        mealType: meal.mealType,
        quantity: meal.quantity,
        dayKey: meal.dayKey,
      );
    });
    await _saveData();
    _showMessage('${meal.food.name}, ${replacementFood.name} ile değiştirildi.');
  }

  Future<void> _openAddFood() async {
    final FoodItem? food = await Navigator.push<FoodItem>(
      context,
      MaterialPageRoute<FoodItem>(builder: (_) => const AddFoodScreen()),
    );
    if (food == null || !mounted) return;
    setState(() {
      customFoods.add(food);
      plan.add(PlannedMeal(
        food: food,
        mealType: food.category,
        quantity: 1,
        dayKey: _todayKey(),
      ));
    });
    await _saveData();
    if (mounted) _showMessage('${food.name} eklendi ve bugünkü plana kaydedildi.');
  }


  void _openMarketComparison() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MarketCompareScreen(
          weeklyMeals: weekMeals,
          selectedStores: onboardingAnswers?.stores ?? const <String>[],
          householdCount: (onboardingAnswers?.adults ?? 1) + ((onboardingAnswers?.hasChildren ?? false) ? 1 : 0),
          weeklyBudget: onboardingAnswers?.weeklyBudget ?? 1800,
        ),
      ),
    );
  }

  Future<void> _openFood(FoodItem food) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MealDetailScreen(
          food: food,
          onAdd: (String type, int quantity) =>
              _addToPlan(food, type, quantity),
        ),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ));
  }

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.of(context).size.width;
    final double contentWidth = width < 520 ? width : 520;

    if (loading) {
      return const Scaffold(
        backgroundColor: cream,
        body: Center(child: CircularProgressIndicator(color: green)),
      );
    }

    return Scaffold(
      backgroundColor: cream,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: SizedBox(
            width: contentWidth,
            child: IndexedStack(
              index: selectedTab,
              children: <Widget>[
                DashboardScreen(
                  meals: todayMeals,
                  weeklyMeals: weekMeals,
                  dates: planDays,
                  weeklyBudget: onboardingAnswers?.weeklyBudget ?? 1800,
                  profile: userProfile,
                  onOpenFood: _openFood,
                  onGenerate: _generatePlan,
                  onGenerateWeek: _generateWeeklyPlan,
                  onOpenMarket: _openMarketComparison,
                  onOpenProgress: () => setState(() => selectedTab = 2),
                  onRemove: _removeFromPlan,
                  onReplace: _replacePlannedMeal,
                  onAdd: _openAddFood,
                  onEditProfile: () => setState(() => selectedTab = 3),
                ),
                RecipesScreen(foods: allFoods, onOpenFood: _openFood),
                ProgressScreen(meals: todayMeals, targetCalories: userProfile?.dailyCalorieTarget ?? 2000),
                ProfileScreen(profile: userProfile, onSave: _saveProfile),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          height: 80,
          color: cream,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: BottomDock(
                selectedIndex: selectedTab,
                onSelected: (int index) => setState(() => selectedTab = index),
                onAdd: _openAddFood,
                onOpenMarket: _openMarketComparison,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// ORTAK WIDGETLAR
// ============================================================

Widget foodImage(String url, {double? width, double? height, double radius = 14}) {
  final bool isLocalAsset = url.startsWith('assets/');
  final Widget image = isLocalAsset
      ? Image.asset(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _imageFallback(),
        )
      : Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _imageFallback(),
          loadingBuilder: (BuildContext context, Widget child,
              ImageChunkEvent? progress) {
            if (progress == null) return child;
            return Container(
              color: paleGreen,
              alignment: Alignment.center,
              child: const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: green),
              ),
            );
          },
        );
  return ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: SizedBox(width: width, height: height, child: image),
  );
}

Widget _imageFallback() => Container(
      color: paleGreen,
      alignment: Alignment.center,
      child: const Icon(Icons.restaurant, color: forest, size: 34),
    );

Widget sectionTitle(String title, {String? trailing, VoidCallback? onTap}) {
  return Row(
    children: <Widget>[
      Expanded(
        child: Text(title,
            style: const TextStyle(
                color: ink, fontSize: 17, fontWeight: FontWeight.w900)),
      ),
      if (trailing != null)
        TextButton(
          onPressed: onTap,
          child: Text(trailing,
              style: const TextStyle(color: green, fontSize: 12)),
        ),
    ],
  );
}

// ============================================================
// ANA SAYFA
// ============================================================

class DashboardScreen extends StatefulWidget {
  final List<PlannedMeal> meals;
  final List<PlannedMeal> weeklyMeals;
  final List<DateTime> dates;
  final int weeklyBudget;
  final UserProfile? profile;
  final ValueChanged<FoodItem> onOpenFood;
  final VoidCallback onGenerate;
  final VoidCallback onGenerateWeek;
  final VoidCallback onOpenMarket;
  final VoidCallback onOpenProgress;
  final ValueChanged<PlannedMeal> onRemove;
  final ValueChanged<PlannedMeal> onReplace;
  final VoidCallback onAdd;
  final VoidCallback onEditProfile;

  const DashboardScreen({
    super.key,
    required this.meals,
    required this.weeklyMeals,
    required this.dates,
    required this.weeklyBudget,
    required this.profile,
    required this.onOpenFood,
    required this.onGenerate,
    required this.onGenerateWeek,
    required this.onOpenMarket,
    required this.onOpenProgress,
    required this.onRemove,
    required this.onReplace,
    required this.onAdd,
    required this.onEditProfile,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String? selectedDayKey;

  DateTime _initialDate() {
    final DateTime today = DateTime.now();
    for (final DateTime date in widget.dates) {
      if (_dateKey(date) == _dateKey(today)) return date;
    }
    return widget.dates.isNotEmpty ? widget.dates.first : today;
  }

  @override
  void initState() {
    super.initState();
    selectedDayKey = _dateKey(_initialDate());
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final Set<String> availableDays = widget.dates.map(_dateKey).toSet();
    if (selectedDayKey == null || !availableDays.contains(selectedDayKey)) {
      selectedDayKey = _dateKey(_initialDate());
    }
  }

  @override
  Widget build(BuildContext context) {
    final UserProfile? profile = widget.profile;
    final int calorieTarget = profile?.dailyCalorieTarget ?? 2000;
    final int proteinTarget = ((profile?.weightKg ?? 70) * 1.6).round();
    final Set<String> plannedDayKeys = widget.weeklyMeals
        .map((PlannedMeal item) => item.dayKey)
        .toSet();
    final int averageDays = plannedDayKeys.isEmpty ? 1 : plannedDayKeys.length;
    final int weeklyCalories = widget.weeklyMeals.fold<int>(
        0, (int total, PlannedMeal item) => total + item.totalCalories);
    final int weeklyProtein = widget.weeklyMeals.fold<int>(
        0, (int total, PlannedMeal item) => total + item.totalProtein);
    final int averageCalories = (weeklyCalories / averageDays).round();
    final int averageProtein = (weeklyProtein / averageDays).round();
    final DateTime selectedDate = widget.dates.firstWhere(
      (DateTime date) => _dateKey(date) == selectedDayKey,
      orElse: _initialDate,
    );
    final List<PlannedMeal> selectedMeals = widget.weeklyMeals
        .where((PlannedMeal item) => item.dayKey == _dateKey(selectedDate))
        .toList()
      ..sort((PlannedMeal a, PlannedMeal b) =>
          mealTypes.indexOf(a.mealType).compareTo(mealTypes.indexOf(b.mealType)));
    final int selectedCalories = selectedMeals.fold<int>(
        0, (int total, PlannedMeal item) => total + item.totalCalories);

    return Container(
      color: cream,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(17, 14, 17, 28),
        children: <Widget>[
          _buildTopBar(),
          const SizedBox(height: 18),
          _buildProgressCard(
            averageCalories: averageCalories,
            averageProtein: averageProtein,
            calorieTarget: calorieTarget,
            proteinTarget: proteinTarget,
          ),
          const SizedBox(height: 17),
          _buildDaySelector(selectedDate),
          const SizedBox(height: 19),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Günün öğünleri',
                  style: TextStyle(
                    color: ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.35,
                  ),
                ),
              ),
              Text(
                '$selectedCalories kcal',
                style: const TextStyle(
                  color: forest,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${selectedDate.day} ${_monthName(selectedDate.month)} · ${_weekdayName(selectedDate)}',
            style: const TextStyle(color: muted, fontSize: 11),
          ),
          const SizedBox(height: 11),
          if (selectedMeals.isEmpty)
            _EmptyPlanMessage(
              message: 'Bu gün için henüz öğün oluşturulmamış. Haftalık planını yenileyebilir veya kendin yemek ekleyebilirsin.',
            )
          else
            ...selectedMeals.map(
              (PlannedMeal meal) => _DashboardMealCard(
                meal: meal,
                onTap: () => widget.onOpenFood(meal.food),
                onReplace: () => widget.onReplace(meal),
                onRemove: () => widget.onRemove(meal),
              ),
            ),
          const SizedBox(height: 5),
          _buildShoppingBanner(),
          const SizedBox(height: 11),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.onGenerateWeek,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Planı yenile'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: forest,
                    backgroundColor: paper,
                    side: const BorderSide(color: line),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: widget.onAdd,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Yemek ekle'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: forest,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Kalori ve besin değerleri yaklaşık tahminlerdir; tıbbi beslenme önerisi yerine geçmez.',
            style: TextStyle(color: muted, fontSize: 9, height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: <Widget>[
        const Expanded(
          child: Text(
            'ıspanak',
            style: TextStyle(
              color: forest,
              fontFamily: 'Georgia',
              fontSize: 29,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.1,
            ),
          ),
        ),
        Material(
          color: paleGreen,
          borderRadius: BorderRadius.circular(24),
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: widget.onOpenMarket,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.shopping_basket_outlined, color: forest, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    '₺${widget.weeklyBudget} / hafta',
                    style: const TextStyle(
                      color: forest,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 7),
        Material(
          color: paper,
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: 'Profil ve hedefler',
            onPressed: widget.onEditProfile,
            icon: const Icon(Icons.person_outline_rounded, color: forest, size: 21),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressCard({
    required int averageCalories,
    required int averageProtein,
    required int calorieTarget,
    required int proteinTarget,
  }) {
    final double calorieProgress =
        (averageCalories / calorieTarget).clamp(0.0, 1.0).toDouble();
    final double proteinProgress =
        (averageProtein / proteinTarget).clamp(0.0, 1.0).toDouble();
    final double combinedProgress =
        ((calorieProgress + proteinProgress) / 2).clamp(0.0, 1.0).toDouble();

    return Material(
      color: paper,
      borderRadius: BorderRadius.circular(23),
      child: InkWell(
        borderRadius: BorderRadius.circular(23),
        onTap: widget.onOpenProgress,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 15, 15, 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(23),
            border: Border.all(color: line),
            boxShadow: <BoxShadow>[
              BoxShadow(color: forest.withAlpha(7), blurRadius: 15, offset: const Offset(0, 5)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Haftalık ilerleme',
                      style: TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const Text(
                    'Detaylar',
                    style: TextStyle(color: green, fontSize: 10, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 3),
                  const Icon(Icons.chevron_right_rounded, color: green, size: 16),
                ],
              ),
              const SizedBox(height: 13),
              Row(
                children: <Widget>[
                  SizedBox(
                    width: 79,
                    height: 79,
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        SizedBox(
                          width: 78,
                          height: 78,
                          child: CircularProgressIndicator(
                            value: calorieProgress,
                            strokeWidth: 6,
                            backgroundColor: const Color(0xFFE8E4D9),
                            color: forest,
                          ),
                        ),
                        SizedBox(
                          width: 59,
                          height: 59,
                          child: CircularProgressIndicator(
                            value: proteinProgress,
                            strokeWidth: 5,
                            backgroundColor: const Color(0xFFF2E8C9),
                            color: const Color(0xFFE2BE63),
                          ),
                        ),
                        SizedBox(
                          width: 40,
                          height: 40,
                          child: CircularProgressIndicator(
                            value: combinedProgress,
                            strokeWidth: 4,
                            backgroundColor: const Color(0xFFEDE5EF),
                            color: const Color(0xFFA77BB6),
                          ),
                        ),
                        const Icon(Icons.eco_rounded, color: forest, size: 15),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(child: _ProgressMetric(
                              value: '$averageCalories',
                              label: 'kcal / gün',
                              progress: calorieProgress,
                              color: forest,
                            )),
                            const SizedBox(width: 12),
                            Expanded(child: _ProgressMetric(
                              value: '${averageProtein}g',
                              label: 'Protein / gün',
                              progress: proteinProgress,
                              color: const Color(0xFFE2BE63),
                            )),
                          ],
                        ),
                        const SizedBox(height: 9),
                        Row(
                          children: const <Widget>[
                            _ProgressLegendDot(color: forest, label: 'Enerji'),
                            SizedBox(width: 9),
                            _ProgressLegendDot(color: Color(0xFFE2BE63), label: 'Protein'),
                            SizedBox(width: 9),
                            _ProgressLegendDot(color: Color(0xFFA77BB6), label: 'Denge'),
                          ],
                        ),
                      ],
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

  Widget _buildDaySelector(DateTime selectedDate) {
    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: widget.dates.length,
        separatorBuilder: (_, __) => const SizedBox(width: 7),
        itemBuilder: (BuildContext context, int index) {
          final DateTime date = widget.dates[index];
          final bool selected = _dateKey(date) == _dateKey(selectedDate);
          return SizedBox(
            width: 47,
            child: InkWell(
              borderRadius: BorderRadius.circular(17),
              onTap: () => setState(() => selectedDayKey = _dateKey(date)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? forest : const Color(0xFFF0EBDD),
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      _weekdayName(date).substring(0, 3),
                      style: TextStyle(
                        color: selected ? Colors.white70 : muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${date.day}',
                      style: TextStyle(
                        color: selected ? Colors.white : ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildShoppingBanner() {
    return Material(
      color: forest,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: widget.onOpenMarket,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(20),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.shopping_bag_outlined, color: lime, size: 21),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Alışveriş listesi ve market karşılaştırması',
                      style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Evde olanları çıkar, kalan sepeti karşılaştır.',
                      style: TextStyle(color: Colors.white70, fontSize: 10),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 21),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressMetric extends StatelessWidget {
  final String value;
  final String label;
  final double progress;
  final Color color;

  const _ProgressMetric({
    required this.value,
    required this.label,
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(color: ink, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -0.6),
          ),
        ),
        Text(label, style: const TextStyle(color: muted, fontSize: 10)),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 5,
            backgroundColor: line,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _ProgressLegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _ProgressLegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(color: muted, fontSize: 8)),
    ],
  );
}

class _DashboardMealCard extends StatelessWidget {
  final PlannedMeal meal;
  final VoidCallback onTap;
  final VoidCallback onReplace;
  final VoidCallback onRemove;

  const _DashboardMealCard({
    required this.meal,
    required this.onTap,
    required this.onReplace,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: line),
        boxShadow: <BoxShadow>[
          BoxShadow(color: forest.withAlpha(6), blurRadius: 12, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 10, 9, 5),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    meal.mealType.toUpperCase(),
                    style: const TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.45),
                  ),
                ),
                TextButton.icon(
                  onPressed: onReplace,
                  icon: const Icon(Icons.autorenew_rounded, size: 15),
                  label: const Text('Değiştir'),
                  style: TextButton.styleFrom(
                    foregroundColor: forest,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 155),
                  tooltip: 'Diğer işlemler',
                  onSelected: (String value) {
                    if (value == 'remove') onRemove();
                    if (value == 'detail') onTap();
                  },
                  itemBuilder: (_) => const <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(value: 'detail', child: Text('Tarif detayını aç')),
                    PopupMenuItem<String>(value: 'remove', child: Text('Öğünü plandan kaldır')),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(7),
                    child: Icon(Icons.more_horiz_rounded, color: muted, size: 20),
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: onTap,
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 2, 13, 13),
              child: Row(
                children: <Widget>[
                  foodImage(meal.food.displayImageUrl, width: 88, height: 88, radius: 14),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          meal.food.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w800, height: 1.2),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: <Widget>[
                            _DashboardMacroChip(value: '${meal.totalCalories}', unit: 'kcal', color: const Color(0xFFF4EBDD)),
                            _DashboardMacroChip(value: '${meal.totalProtein}g', unit: 'Protein', color: const Color(0xFFDDECF4)),
                            _DashboardMacroChip(value: '${meal.totalFat}g', unit: 'Yağ', color: const Color(0xFFFFF0C8)),
                            _DashboardMacroChip(value: '${meal.totalCarbs}g', unit: 'Karb', color: const Color(0xFFF8DEDE)),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: <Widget>[
                            const Icon(Icons.schedule_rounded, size: 12, color: muted),
                            const SizedBox(width: 3),
                            Text('${meal.food.minutes} dk', style: const TextStyle(color: muted, fontSize: 9)),
                            const SizedBox(width: 8),
                            Text(meal.food.difficultyLabel, style: const TextStyle(color: muted, fontSize: 9)),
                          ],
                        ),
                      ],
                    ),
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

class _DashboardMacroChip extends StatelessWidget {
  final String value;
  final String unit;
  final Color color;
  const _DashboardMacroChip({required this.value, required this.unit, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 48),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(9)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(value, style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w900)),
        Text(unit, style: const TextStyle(color: muted, fontSize: 8)),
      ],
    ),
  );
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final bool filled;
  const _HeaderIconButton({required this.icon, required this.onTap, required this.tooltip, this.filled = false});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: filled ? forest : paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: BorderSide(color: filled ? forest : line)),
      child: InkWell(borderRadius: BorderRadius.circular(13), onTap: onTap,
        child: SizedBox(width: 42, height: 42, child: Icon(icon, color: filled ? Colors.white : forest, size: 19))),
    ),
  );
}

class _EmptyPlanMessage extends StatelessWidget {
  final String message;
  const _EmptyPlanMessage({required this.message});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(17), border: Border.all(color: line)),
    child: Text(message, textAlign: TextAlign.center,
        style: const TextStyle(color: muted, height: 1.5, fontSize: 12)),
  );
}

class _MacroPill extends StatelessWidget {
  final String label;
  final String value;
  const _MacroPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        decoration: BoxDecoration(color: Colors.white.withAlpha(18), border: Border.all(color: Colors.white24), borderRadius: BorderRadius.circular(11)),
        child: Column(
          children: <Widget>[
            Text(value, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 12)),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 9)),
          ],
        ),
      ),
    );
  }
}

class _PlannedMealCard extends StatelessWidget {
  final PlannedMeal meal;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  const _PlannedMealCard({required this.meal, required this.onTap, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(15), border: Border.all(color: line)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: <Widget>[
            foodImage(meal.food.displayImageUrl, width: 75, height: 70, radius: 11),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
              Text(meal.mealType.toUpperCase(), style: const TextStyle(color: green, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 0.8)),
              const SizedBox(height: 4),
              Text(meal.food.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w800, height: 1.25)),
              const SizedBox(height: 5),
              Text('${meal.totalCalories} kcal  ·  ${meal.quantity} porsiyon', style: const TextStyle(color: muted, fontSize: 10)),
            ])),
            PopupMenuButton<String>(
              tooltip: 'Öğün işlemleri',
              onSelected: (String value) { if (value == 'remove') onRemove(); },
              itemBuilder: (_) => const <PopupMenuEntry<String>>[
                PopupMenuItem<String>(value: 'remove', child: Text('Plana ekleneni kaldır')),
              ],
              child: const Padding(padding: EdgeInsets.all(7), child: Icon(Icons.more_horiz_rounded, color: muted, size: 20)),
            ),
          ]),
        ),
      ),
    );
  }
}

// ============================================================
// TARİFLERİ KEŞFET
// ============================================================

class RecipesScreen extends StatefulWidget {
  final List<FoodItem> foods;
  final ValueChanged<FoodItem> onOpenFood;
  const RecipesScreen({super.key, required this.foods, required this.onOpenFood});

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  String selectedCategory = 'Tümü';
  String selectedTimeFilter = 'Tümü';
  String selectedDifficultyFilter = 'Tümü';
  String search = '';
  final TextEditingController searchController = TextEditingController();

  @override
  void dispose() { searchController.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final List<String> categories = <String>['Tümü', ...mealTypes];
    final List<FoodItem> filtered = widget.foods.where((FoodItem food) {
      final bool categoryMatch = selectedCategory == 'Tümü' || food.category == selectedCategory;
      final bool searchMatch = _normalizeText(food.name).contains(_normalizeText(search));
      final bool timeMatch = selectedTimeFilter == 'Tümü' ||
          (selectedTimeFilter == '20 dk altı' && food.minutes <= 20) ||
          (selectedTimeFilter == '21–40 dk' && food.minutes >= 21 && food.minutes <= 40) ||
          (selectedTimeFilter == '40 dk+' && food.minutes > 40);
      final bool difficultyMatch = selectedDifficultyFilter == 'Tümü' || food.difficultyLabel == selectedDifficultyFilter;
      return categoryMatch && searchMatch && timeMatch && difficultyMatch;
    }).toList();

    return Container(
      color: cream,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 21, 20, 30), children: <Widget>[
        const Text('KEŞFET', style: TextStyle(color: green, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        const SizedBox(height: 6),
        const Text('Tarif arşivi', style: TextStyle(fontSize: 27, color: ink, fontWeight: FontWeight.w900, letterSpacing: -0.8)),
        const SizedBox(height: 5),
        Text('${widget.foods.length} tarif · Yeni lezzetler keşfet', style: const TextStyle(color: muted, fontSize: 11)),
        const SizedBox(height: 18),
        TextField(
          controller: searchController,
          onChanged: (String value) => setState(() => search = value),
          decoration: InputDecoration(
            hintText: 'Bir yemek veya malzeme ara',
            prefixIcon: const Icon(Icons.search_rounded, color: forest, size: 20),
            filled: true, fillColor: paper,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: line)),
            contentPadding: const EdgeInsets.symmetric(vertical: 15),
          ),
        ),
        const SizedBox(height: 13),
        SizedBox(height: 39, child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: 7),
          itemBuilder: (BuildContext context, int index) {
            final String category = categories[index];
            final bool active = category == selectedCategory;
            return ChoiceChip(
              label: Text(category), selected: active,
              onSelected: (_) => setState(() => selectedCategory = category),
              selectedColor: forest, backgroundColor: paper,
              labelStyle: TextStyle(color: active ? Colors.white : ink, fontSize: 10, fontWeight: FontWeight.w700),
              side: BorderSide(color: active ? forest : line), showCheckmark: false,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            );
          },
        )),
        const SizedBox(height: 11),
        const Text('HAZIRLAMA SÜRESİ', style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1)),
        const SizedBox(height: 6),
        SizedBox(height: 35, child: ListView(
          scrollDirection: Axis.horizontal,
          children: <String>['Tümü', '20 dk altı', '21–40 dk', '40 dk+'].map((String value) {
            final bool active = selectedTimeFilter == value;
            return Padding(padding: const EdgeInsets.only(right: 7), child: ChoiceChip(
              label: Text(value), selected: active,
              onSelected: (_) => setState(() => selectedTimeFilter = value),
              selectedColor: paleGreen, backgroundColor: paper,
              labelStyle: TextStyle(color: active ? forest : muted, fontSize: 9, fontWeight: FontWeight.w800),
              side: BorderSide(color: active ? green : line), showCheckmark: false,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
            ));
          }).toList(),
        )),
        const SizedBox(height: 9),
        const Text('ZORLUK SEVİYESİ', style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1)),
        const SizedBox(height: 6),
        SizedBox(height: 35, child: ListView(
          scrollDirection: Axis.horizontal,
          children: <String>['Tümü', 'Kolay', 'Orta', 'Zor'].map((String value) {
            final bool active = selectedDifficultyFilter == value;
            return Padding(padding: const EdgeInsets.only(right: 7), child: ChoiceChip(
              label: Text(value), selected: active,
              onSelected: (_) => setState(() => selectedDifficultyFilter = value),
              selectedColor: paleGreen, backgroundColor: paper,
              labelStyle: TextStyle(color: active ? forest : muted, fontSize: 9, fontWeight: FontWeight.w800),
              side: BorderSide(color: active ? green : line), showCheckmark: false,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
            ));
          }).toList(),
        )),
        const SizedBox(height: 17),
        if (filtered.isEmpty)
          const Padding(padding: EdgeInsets.all(25), child: Text('Aramana uygun yemek bulunamadı.', textAlign: TextAlign.center, style: TextStyle(color: muted)))
        else
          ...filtered.map((FoodItem food) => _RecipeCard(food: food, onTap: () => widget.onOpenFood(food))),
      ]),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  final FoodItem food;
  final VoidCallback onTap;
  const _RecipeCard({required this.food, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Row(children: <Widget>[
        foodImage(food.displayImageUrl, width: 116, height: 112, radius: 0),
        Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(13, 11, 8, 11), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(food.category.toUpperCase(), style: const TextStyle(color: green, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 0.9)),
            const SizedBox(height: 6),
            Text(food.name, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w900, height: 1.25)),
            const SizedBox(height: 7),
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: <Widget>[
              Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                const Icon(Icons.local_fire_department_outlined, color: gold, size: 14),
                const SizedBox(width: 3),
                Text('${food.calories} kcal', style: const TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w600)),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                const Icon(Icons.schedule_rounded, color: muted, size: 13),
                const SizedBox(width: 3),
                Text('${food.minutes} dk', style: const TextStyle(color: muted, fontSize: 10)),
              ]),
              Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: paleGreen, borderRadius: BorderRadius.circular(8)), child: Text(food.difficultyLabel, style: const TextStyle(color: forest, fontSize: 9, fontWeight: FontWeight.w800))),
            ]),
            const SizedBox(height: 6),
            Text('${food.protein} g protein', style: const TextStyle(color: forest, fontSize: 10, fontWeight: FontWeight.w800)),
          ],
        ))),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 9), child: Icon(Icons.chevron_right_rounded, color: muted, size: 19)),
      ])),
    );
  }
}

// ============================================================
// TARİF DETAYI - MALZEME, ADIM ADIM PİŞİRME VE BESİN BİLGİSİ
// ============================================================

class _RecipeStep {
  final String title;
  final String instruction;
  final String checkpoint;
  final int minutes;

  const _RecipeStep({
    required this.title,
    required this.instruction,
    required this.checkpoint,
    required this.minutes,
  });
}

List<_RecipeStep> _recipeStepsForFood(FoodItem food) {
  final String name = _normalizeText(food.name);

  // Makarna tarifleri: sosun türüne göre ayrı pişirme tekniği.
  if (name.contains('makarna')) {
    if (name.contains('yogurtlu')) {
      return const <_RecipeStep>[
        _RecipeStep(title: 'Yoğurt sosunu hazırla', instruction: 'Yoğurdu küçük bir kâseye al. Sarımsağı ezip ekle; tuzla birlikte pürüzsüz olana kadar çırp. Yoğurt çok koyuysa 1–2 yemek kaşığı makarna suyuyla aç. Sosu oda sıcaklığında beklet.', checkpoint: 'Sos akışkan ama makarnaya tutunacak kadar yoğun olmalı.', minutes: 4),
        _RecipeStep(title: 'Makarnayı doğru kıvamda haşla', instruction: 'Tencereye bol su koyup kaynat. Su kaynayınca tuz ekle ve makarnayı içine bırak. Paket süresinden yaklaşık 1 dakika önce kontrol et; diri ama ortası sert kalmamış olmalı. Süzmeden önce yarım çay bardağı haşlama suyu ayır.', checkpoint: 'Makarnayı fazla haşlama; sosla birleşirken biraz daha yumuşayacak.', minutes: 9),
        _RecipeStep(title: 'Salçalı tereyağı sosunu hazırla', instruction: 'Ayrı bir tavada tereyağını kısık-orta ateşte erit. Salçayı ekleyip kokusu çıkana kadar 1–2 dakika kavur. Pul biberi ekle; yanmaması için tavayı ocaktan kısa süre alıp karıştır.', checkpoint: 'Salçanın çiğ kokusu gitmeli, rengi koyulaşmalı ama kararmamalı.', minutes: 3),
        _RecipeStep(title: 'Makarnayı sosla buluştur', instruction: 'Süzdüğün makarnayı salçalı tavaya al. Birkaç kaşık ayırdığın makarna suyunu ekleyerek tavayı sallayıp karıştır. Sos makarnanın her yerine ince bir tabaka halinde yayılınca ocaktan al.', checkpoint: 'Tavada kuru salça birikmemeli; makarnalar parlak görünmeli.', minutes: 2),
        _RecipeStep(title: 'Yoğurdu servis sırasında ekle', instruction: 'Makarnayı tabaklara paylaştır. Sarımsaklı yoğurdu üzerine veya yanına koy; sıcak tereyağlı salça sosundan gezdir. Yoğurdu yüksek ateşte makarnayla birlikte kaynatma, kesilebilir.', checkpoint: 'Sıcak makarna, serin yoğurt ve tereyağlı sos katmanları belirgin kalmalı.', minutes: 2),
        _RecipeStep(title: 'Son kontrol ve servis', instruction: 'Tuzunu kontrol et. İstersen kuru nane veya ince kıyılmış maydanoz ekle. Bekletmeden servis et; bekledikçe yoğurt sosu koyulaşır.', checkpoint: 'En iyi sonuç için servis tabaklarını önceden hazırla.', minutes: 1),
      ];
    }
    if (name.contains('kremali') && name.contains('mantar')) {
      return const <_RecipeStep>[
        _RecipeStep(title: 'Malzemeleri hazırla', instruction: 'Mantarları nemli bezle temizle ve ince dilimle. Sarımsağı küçük doğra; kremayı ve rendelenmiş peyniri elinin altında tut. Mantarları yıkadıysan iyice kurula, aksi halde tavada sulanırlar.', checkpoint: 'Mantar yüzeyi kuru olmalı; tavaya su taşımamalı.', minutes: 5),
        _RecipeStep(title: 'Makarnayı haşla', instruction: 'Bol suyu kaynatıp tuz ekle. Makarnayı pakette yazan sürenin 1 dakika öncesine kadar haşla. Süzmeden önce bir su bardağı haşlama suyu ayır.', checkpoint: 'Makarnanın ortasında hafif direnç kalması sosla tamamlanmasını sağlar.', minutes: 9),
        _RecipeStep(title: 'Mantarları yüksek ateşte mühürle', instruction: 'Geniş tavayı iyice ısıt, az yağ ekle. Mantarları tavaya tek kat halinde koy; ilk 1–2 dakika sürekli karıştırma. Renk almaya başlayınca çevir ve sarımsağı son 30 saniyede ekle.', checkpoint: 'Mantarlar suyunu salıp tekrar çekmeli ve kenarları hafif kızarmalı.', minutes: 5),
        _RecipeStep(title: 'Kremalı sosu oluştur', instruction: 'Ateşi orta-düşük seviyeye indir. Kremayı ekleyip tavada biriken lezzetli parçaları spatulayla kaldır. Karabiber ve az tuzla tatlandır; sosu fokur fokur kaynatmadan 2–3 dakika koyulaştır.', checkpoint: 'Sos kaşığın arkasını ince bir tabaka halinde kaplamalı.', minutes: 3),
        _RecipeStep(title: 'Makarnayı sosla tamamla', instruction: 'Makarnayı tavaya aktar. Birkaç yemek kaşığı makarna suyu ekleyip maşa ile karıştır. Peynir kullanıyorsan ocağı kısarak ekle; eriyince sosla bütünleşmesini sağla.', checkpoint: 'Sos makarnaya tutunmalı, tavanın dibinde sulu kalmamalı.', minutes: 2),
        _RecipeStep(title: 'Dinlendir ve servis et', instruction: 'Ocağı kapatıp 1 dakika beklet. Kıvam çok koyuysa az makarna suyu, fazla akışkansa kısa süre daha düşük ateşte karıştır. Maydanoz ve karabiberle servis et.', checkpoint: 'Krema ayrışmamalı; makarna parlak ve yumuşak dokulu olmalı.', minutes: 1),
      ];
    }
    if (name.contains('bolonez') || name.contains('kiymali')) {
      return const <_RecipeStep>[
        _RecipeStep(title: 'Sebze tabanını hazırla', instruction: 'Soğanı çok küçük küpler halinde doğra. Domatesi rendele veya küçük doğra. Kıymayı buzdolabından çıkarıp 10 dakika beklet; soğuk kıyma tavayı hızla soğutabilir.', checkpoint: 'Soğan parçaları benzer büyüklükte olursa eşit pişer.', minutes: 5),
        _RecipeStep(title: 'Kıymayı renk alana kadar kavur', instruction: 'Geniş tavayı orta-yüksek ateşte ısıtıp az yağ ekle. Kıymayı tek seferde tavaya yay. İlk anda ezip suyunu çıkarmak yerine yüzeyinin renk almasını bekle; sonra tahta kaşıkla küçük parçalara ayır.', checkpoint: 'Kıyma gri ve sulu görünümden çıkıp kahverengi parçalar haline gelmeli.', minutes: 6),
        _RecipeStep(title: 'Soğan ve salçayı kavur', instruction: 'Soğanı kıymaya ekle ve yumuşayana kadar 3–4 dakika kavur. Salçayı ilave edip kokusu çıkana kadar karıştır. Tavaya yapışan parçaları az suyla çözerek sosa kat.', checkpoint: 'Salça çiğ kokmamalı; soğan şeffaflaşmalı.', minutes: 4),
        _RecipeStep(title: 'Domates sosunu ağır ağır pişir', instruction: 'Domatesi, karabiberi ve isteğe göre kekik ekle. Ateşi kıs, kapağı yarı kapalı şekilde sosu 12–15 dakika pişir. Ara sıra karıştır; çok koyulaşırsa birkaç kaşık sıcak su ekle.', checkpoint: 'Sosun suyu azalmalı, rengi koyulaşmalı ve yağ hafifçe yüzeye çıkmalı.', minutes: 14),
        _RecipeStep(title: 'Makarnayı ayrı tencerede haşla', instruction: 'Sosu pişerken bol kaynar tuzlu suda makarnayı paketteki sürenin 1 dakika öncesine kadar haşla. Süzmeden önce bir kepçe makarna suyu ayır.', checkpoint: 'Makarnayı soğuk suyla durulama; yüzeyindeki nişasta sosun tutunmasına yardım eder.', minutes: 9),
        _RecipeStep(title: 'Sos ve makarnayı birleştir', instruction: 'Makarnayı kıymalı sosa aktar. Biraz makarna suyu ekleyip 1 dakika birlikte çevir. Tuzunu kontrol et; maydanoz veya az rendelenmiş peynirle sıcak servis et.', checkpoint: 'Sos tabağın dibinde göllenmemeli, makarnanın her yerine dağılmalı.', minutes: 2),
      ];
    }
    if (name.contains('tavuklu') || name.contains('korili')) {
      return const <_RecipeStep>[
        _RecipeStep(title: 'Tavuğu eşit boyda doğra', instruction: 'Tavuk göğsünü yaklaşık 1,5 cm küpler halinde kes. Kâsede az yağ, tuz, karabiber ve tarifteki baharatla harmanla. Çiğ tavukla temas eden bıçak ve tahtayı diğer malzemeler için kullanma.', checkpoint: 'Parçalar aynı boyda olmalı ki tavuklar aynı anda pişsin.', minutes: 5),
        _RecipeStep(title: 'Makarnayı haşla', instruction: 'Bol suyu kaynatıp tuz ekle. Makarnayı diri kalacak şekilde haşla ve yarım bardak haşlama suyunu ayır. Süzdükten sonra bekletirken birbirine yapışmaması için çok az yağla harmanlayabilirsin.', checkpoint: 'Makarnayı tamamen yumuşatma; tavada sosla kısa süre daha pişecek.', minutes: 9),
        _RecipeStep(title: 'Tavuğu mühürle', instruction: 'Geniş tavayı ısıt. Tavukları üst üste yığmadan ekle; gerekirse iki partide pişir. İlk yüzü renk almadan sürekli çevirmemeye çalış, sonra parçaları çevirerek içi tamamen pişene kadar sotele.', checkpoint: 'Tavuğun içi pembe kalmamalı; en kalın parçanın merkezi tamamen pişmeli.', minutes: 7),
        _RecipeStep(title: 'Sebze ve baharatları ekle', instruction: 'Biber veya mantar kullanıyorsan tavaya ekleyip diri kalacak şekilde sotele. Köriyi yağa kısa süre temas ettirerek kokusunu çıkar; yakmamak için ateşi orta seviyede tut.', checkpoint: 'Baharatın kokusu belirginleşmeli ama rengi koyulaşıp yanmamalı.', minutes: 3),
        _RecipeStep(title: 'Sosu hazırla', instruction: 'Krema veya sütlü karışımı ekle. Kısık ateşte 2–3 dakika karıştırarak kıvam aldır. Sos çok yoğun olursa ayırdığın makarna suyundan azar azar ilave et.', checkpoint: 'Sos akışkan kalmalı; soğudukça koyulaşacağını unutma.', minutes: 3),
        _RecipeStep(title: 'Makarnayı tavada tamamla', instruction: 'Makarnayı tavaya alıp maşayla sosun içine yedir. Bir dakika birlikte çevir; tuz ve baharat dengesini kontrol et. Ocağı kapatıp sıcak servis et.', checkpoint: 'Tavuk ve makarna eşit dağılmalı, sos tabakta ayrışmamalı.', minutes: 2),
      ];
    }
    return const <_RecipeStep>[
      _RecipeStep(title: 'Hazırlık ve suyu kaynatma', instruction: 'Tencereye bol su koy. Su kaynamaya başlayınca tuz ekle. Sos için kullanılacak sarımsak, domates veya diğer malzemeleri önceden doğrayıp hazırla.', checkpoint: 'Makarnayı soğuk suya değil, tam kaynayan suya ekle.', minutes: 5),
      _RecipeStep(title: 'Makarnayı haşla', instruction: 'Makarnayı kaynar suya bırak ve ilk dakika birkaç kez karıştır. Paket üzerindeki süreyi takip et; son 2 dakikada tadına bakarak diri kıvamı kontrol et. Süzmeden önce bir bardak haşlama suyu ayır.', checkpoint: 'Dışı yumuşak, içi hafif diri olmalı; lapa hale gelmemeli.', minutes: 9),
      _RecipeStep(title: 'Sosun aromatik tabanını oluştur', instruction: 'Tavada zeytinyağı veya tereyağını ısıt. Sarımsak ve salçayı ekleyip orta-kısık ateşte kısa süre kavur. Domates kullanıyorsan ekleyip suyunun bir kısmı buharlaşana kadar pişir.', checkpoint: 'Sosun çiğ salça kokusu gitmeli ve rengi canlı kalmalı.', minutes: 5),
      _RecipeStep(title: 'Sosu kıvamlandır', instruction: 'Sos çok koyuysa makarna suyundan birkaç kaşık ekle. Tuz, karabiber, pul biber veya kekik ile lezzeti ayarla. Kısık ateşte 2–3 dakika karıştır.', checkpoint: 'Sos kaşıktan akmalı ama su gibi olmamalı.', minutes: 3),
      _RecipeStep(title: 'Makarnayı sosla birleştir', instruction: 'Süzülmüş makarnayı tavaya aktar. Maşa ile alttan üste çevirerek sosu her parçaya dağıt. Gerekirse bir miktar daha makarna suyu ekleyip parlak bir kıvam elde et.', checkpoint: 'Makarna sosu emmeli; tavada fazla sıvı kalmamalı.', minutes: 2),
      _RecipeStep(title: 'Son dokunuş ve servis', instruction: 'Ocağı kapat. Peynir veya taze otları ekle. Bir dakika bekletip sıcak tabaklara al; tuz ve baharatını son kez kontrol et.', checkpoint: 'Sos makarnanın üzerinde eşit dağılmış olmalı.', minutes: 1),
    ];
  }

  if (name.contains('nohut')) {
    return const <_RecipeStep>[
      _RecipeStep(title: 'Nohudu önceden ıslat', instruction: 'Kuru nohudu ayıklayıp bol suyla yıka. Üzerini en az 3–4 parmak geçecek kadar soğuk su ekleyip 8–12 saat beklet. Suyunu dök ve nohudu yeniden yıka. Konserve nohut kullanıyorsan bu adımı atla; nohudu süzüp durula.', checkpoint: 'Islatılmış nohut belirgin şekilde şişmiş olmalı; sert ve buruşuk taneleri ayıkla.', minutes: 5),
      _RecipeStep(title: 'Nohudu ön pişir', instruction: 'Nohudu tencereye alıp üzerini geçecek kadar temiz su ekle. Normal tencerede yumuşayana kadar yaklaşık 45–60 dakika, düdüklüde basınç oluştuktan sonra yaklaşık 20–25 dakika pişir. Süre nohutun cinsine göre değişebilir.', checkpoint: 'Bir taneyi parmak arasında bastırdığında ezilmeli, ancak tamamen dağılmamalı.', minutes: 25),
      _RecipeStep(title: 'Yemek tabanını hazırla', instruction: 'Ayrı tencerede zeytinyağını ısıt. Küçük doğranmış soğanı orta ateşte şeffaflaşana kadar kavur. Salçayı ekleyip 1–2 dakika kavur; isteğe göre pul biber ve kimyon ilave et.', checkpoint: 'Soğan yumuşamalı, salça kokusu çiğlikten çıkmalı.', minutes: 6),
      _RecipeStep(title: 'Nohutları sosla buluştur', instruction: 'Haşlanmış nohudu tencereye ekleyip salçalı tabanla karıştır. Nohutların üzerini yaklaşık bir parmak geçecek kadar sıcak su veya haşlama suyu koy. Etli yapıyorsan önceden mühürlenmiş ve yumuşamaya başlamış kuşbaşını bu aşamada ekle.', checkpoint: 'Nohutların çoğu bütün kalmalı; tencereyi sertçe karıştırma.', minutes: 3),
      _RecipeStep(title: 'Kısık ateşte lezzetleri birleştir', instruction: 'Kapağı hafif aralık bırakıp kısık ateşte 15–20 dakika pişir. Ara sıra tencereyi hafifçe sallayarak kontrol et. Suyu fazla azalırsa azar azar sıcak su ekle.', checkpoint: 'Sos kaşığın arkasını hafifçe kaplamalı; nohutlar yumuşak ama diri kalmalı.', minutes: 18),
      _RecipeStep(title: 'Dinlendir ve servis et', instruction: 'Tuzunu pişmenin sonuna doğru ayarla. Ocağı kapatıp kapağı kapalı şekilde 8–10 dakika dinlendir. Maydanozla tamamla; pilav, bulgur veya turşuyla servis edebilirsin.', checkpoint: 'Dinlenirken sos biraz daha koyulaşır; servis öncesi kıvamı kontrol et.', minutes: 10),
    ];
  }

  if (name.contains('kuru fasulye')) {
    return const <_RecipeStep>[
      _RecipeStep(title: 'Fasulyeyi ıslat', instruction: 'Kuru fasulyeyi ayıkla, yıka ve bol soğuk su içinde 8–12 saat beklet. Islatma suyunu döküp fasulyeyi tekrar durula. Vaktin yoksa daha uzun pişirme gerekeceğini hesaba kat.', checkpoint: 'Fasulyeler şişmiş olmalı; ıslatma suyu kullanılmamalı.', minutes: 5),
      _RecipeStep(title: 'Fasulyeyi ön haşla', instruction: 'Fasulyeyi temiz suyla tencereye al. Kaynamaya başlayınca üzerinde oluşan köpüğü al. Taneler dıştan yumuşamaya başlayana kadar 20–30 dakika ön haşla ve süz.', checkpoint: 'Fasulye tamamen pişmiş değil, yarı yumuşak olmalı.', minutes: 25),
      _RecipeStep(title: 'Soğanlı salçalı harcı kavur', instruction: 'Tencerede yağı ısıt, küçük doğranmış soğanı ekleyip pembeleşmeden yumuşat. Domates ve biber salçasını ekleyerek 2 dakika kavur. İsteğe göre az pul biber ilave et.', checkpoint: 'Salça yağla bütünleşmeli; tencerenin dibinde yanık tabaka oluşmamalı.', minutes: 6),
      _RecipeStep(title: 'Fasulye ve sıcak suyu ekle', instruction: 'Ön haşlanmış fasulyeyi tencereye alıp nazikçe karıştır. Üzerini 1–2 parmak geçecek kadar sıcak su koy. Etli yapılıyorsa önceden mühürlenmiş kuşbaşı eti bu aşamada ekle.', checkpoint: 'Fasulyeleri ezmeden karıştır; su seviyesi taneleri hafifçe örtmeli.', minutes: 3),
      _RecipeStep(title: 'Yavaşça pişir', instruction: 'Kapağı kapatıp kısık ateşte 25–35 dakika pişir. Sürenin sonunda birkaç fasulyeyi kontrol et. Sertse sıcak su ekleyip pişirmeyi sürdür; fazla karıştırmak taneleri parçalayabilir.', checkpoint: 'Fasulyenin içi tamamen yumuşamalı, dış kabuğu dağılmamalı.', minutes: 30),
      _RecipeStep(title: 'Kıvamı ayarla ve dinlendir', instruction: 'Tuzunu son aşamada ayarla. Suyu çok bolsa kapağı açık birkaç dakika kaynat; koyuysa az sıcak su ekle. Ocağı kapattıktan sonra 10 dakika dinlendir ve pilavla servis et.', checkpoint: 'Sos sulu çorba gibi değil, fasulyeyi saracak yoğunlukta olmalı.', minutes: 10),
    ];
  }

  if (name.contains('menemen')) {
    return const <_RecipeStep>[
      _RecipeStep(title: 'Sebzeleri doğru boyda doğra', instruction: 'Domateslerin kabuklarını isteğe göre soyup küçük küpler halinde doğra. Yeşil biberi ince halka veya küçük parçalar halinde kes. Domates çok suluysa çekirdekli kısmının bir bölümünü ayırabilirsin.', checkpoint: 'Biber ve domates benzer büyüklükte olursa tavada dengeli pişer.', minutes: 5),
      _RecipeStep(title: 'Biberleri yumuşat', instruction: 'Geniş tavayı orta ateşte ısıtıp zeytinyağını ekle. Biberleri ilave et ve 3–4 dakika, renkleri canlı kalıp hafif yumuşayana kadar sotele. Acı biber kullanacaksan miktarını damak tadına göre ayarla.', checkpoint: 'Biberler hafif yumuşamalı; kahverengileşip yanmamalı.', minutes: 4),
      _RecipeStep(title: 'Domatesi suyunu çektirerek pişir', instruction: 'Domatesleri tavaya ekle. Tuz, karabiber ve isteğe göre pul biber ilave et. Orta ateşte 6–8 dakika ara sıra karıştırarak pişir. Domatesin fazla suyu buharlaşınca sos yoğunlaşır.', checkpoint: 'Tavada kaşığı gezdirdiğinde açılan iz hemen kapanmıyorsa kıvam yaklaşmıştır.', minutes: 7),
      _RecipeStep(title: 'Yumurtaları ekle', instruction: 'Yumurtaları ayrı bir kâsede hafifçe çırpabilir veya doğrudan tavaya kırabilirsin. Daha bütünlüklü menemen için nazikçe karıştır; yumurta parçaları görmek istiyorsan daha az karıştır.', checkpoint: 'Yumurtalar tamamen kuru hale gelmeden ocaktan al; tava ısısıyla pişmeye devam eder.', minutes: 3),
      _RecipeStep(title: 'Kıvamı kişisel tercihe göre tamamla', instruction: 'Sulu seviyorsan yumurtayı kısa süre pişir; daha katı seviyorsan 1–2 dakika daha düşük ateşte tut. Tavayı sık sık ateşten alıp karıştırmak yumurtanın kontrolsüz sertleşmesini önler.', checkpoint: 'Yumurta parlak ve yumuşak görünmeli, tavada yanık tabaka oluşmamalı.', minutes: 2),
      _RecipeStep(title: 'Tavada servis et', instruction: 'Ocağı kapatıp ince kıyılmış maydanoz ekle. Menemeni bekletmeden sıcak tavada veya ısıtılmış tabaklarda servis et. Yanına tam tahıllı ekmek veya küçük porsiyon ekmek koyabilirsin.', checkpoint: 'Servis anında domates sosu yumurtayı hafifçe sarmalı.', minutes: 1),
    ];
  }

  if (name.contains('izmir kofte')) {
    return const <_RecipeStep>[
      _RecipeStep(title: 'Köfte harcını yoğur', instruction: 'Kıymayı rendelenmiş soğan, ezilmiş sarımsak, galeta unu veya ufalanmış ekmek içi, tuz, karabiber ve kimyonla bir kaba al. Harcı 3–4 dakika yoğur; aşırı sıkıştırmadan bütünleşmesini sağla.', checkpoint: 'Harcı eline aldığında dağılmamalı ama macun gibi de olmamalı.', minutes: 6),
      _RecipeStep(title: 'Harcı dinlendir ve şekillendir', instruction: 'Harcın üzerini kapatıp buzdolabında 10–15 dakika dinlendir. Elini hafifçe ıslatıp eşit boyda oval köfteler hazırla. Köftelerin kalınlığı benzer olursa aynı sürede pişer.', checkpoint: 'Köfteler yaklaşık aynı uzunluk ve kalınlıkta olmalı.', minutes: 12),
      _RecipeStep(title: 'Patatesleri hazırla', instruction: 'Patatesleri elma dilimi veya köfteye yakın kalınlıkta doğra. Yüzeydeki fazla nişastayı almak için durulayıp kurula. Tepsiye yayarak az yağ ve tuzla harmanla.', checkpoint: 'Patatesler çok kalın kesilirse köfteler pişmeden sert kalabilir.', minutes: 5),
      _RecipeStep(title: 'Köfteleri ve patatesleri ön renk aldır', instruction: 'Köfteleri kızgın tavada her yüzüne kısa süre renk vererek mühürle; tamamen pişirmeye çalışma. Patatesleri de tavada veya fırında hafifçe ön pişir. Ardından fırın kabına sırayla yerleştir.', checkpoint: 'Köftelerin dış yüzeyinde renk oluşmalı, içi fırında pişmeye devam etmeli.', minutes: 8),
      _RecipeStep(title: 'Domatesli sosu hazırla', instruction: 'Aynı tavada az salçayı yağla kavur. Rendelenmiş domates ve sıcak su ekleyip 2–3 dakika kaynat. Sosu köfte ve patateslerin üzerine eşitçe dök; biber ve domates dilimleri ekle.', checkpoint: 'Sos tepsinin tabanını kaplamalı ancak köfteleri tamamen boğmamalı.', minutes: 5),
      _RecipeStep(title: 'Fırında pişir ve dinlendir', instruction: 'Önceden ısıtılmış 190°C fırında yaklaşık 25–30 dakika pişir. Patatesin ortasına bıçak kolayca girmeli; köftenin içi tamamen pişmiş olmalı. Fırından çıkınca 5 dakika dinlendir.', checkpoint: 'Sos hafif koyulaşmalı, patatesler yumuşamalı ve köfteler kurumamalı.', minutes: 30),
    ];
  }

  if (name.contains('karniyarik') || name.contains('musakka') || name.contains('patlican')) {
    return const <_RecipeStep>[
      _RecipeStep(title: 'Patlıcanı hazırla', instruction: 'Patlıcanları yıkayıp alacalı soy. Karnıyarık yapıyorsan ortasına uzunlamasına kesik aç; musakka yapıyorsan yuvarlak dilimle. Acılığını azaltmak ve fazla suyu almak için tuzlu suda 15 dakika beklet, sonra iyice kurula.', checkpoint: 'Patlıcan yüzeyi kuru olmalı; ıslak kalırsa yağ sıçratır ve iyi kızarmaz.', minutes: 18),
      _RecipeStep(title: 'Patlıcanı ön pişir', instruction: 'Patlıcanları fırçayla çok az yağlayıp 200°C fırında yumuşayana kadar 15–20 dakika közle veya tavada kontrollü şekilde renk aldır. Musakkada dilimleri tek kat dizip iki yüzünü hafifçe kızart.', checkpoint: 'Patlıcan bükülebilecek kadar yumuşamalı ama dağılmamalı.', minutes: 18),
      _RecipeStep(title: 'Kıymalı iç harcı hazırla', instruction: 'Soğanı az yağda yumuşat. Kıymayı ekleyip suyunu salıp çekene ve renk alana kadar kavur. Biber, sarımsak ve salçayı ekleyerek birkaç dakika daha pişir; domatesi ilave edip suyunu biraz çektir.', checkpoint: 'İç harç sulu kalmamalı; kaşıkla alındığında formunu korumalı.', minutes: 12),
      _RecipeStep(title: 'Baharat ve kıvamı ayarla', instruction: 'Tuz, karabiber, kimyon ve pul biberi ekle. Harç çok kuruysa 2–3 yemek kaşığı sıcak su ilave et. Tadına bakıp baharat dengesini ayarla; sonra ocaktan al.', checkpoint: 'Harç domatesli ve aromatik olmalı, yağ içinde yüzmemeli.', minutes: 2),
      _RecipeStep(title: 'Fırın kabında birleştir', instruction: 'Karnıyarıkta patlıcanların kesiklerini kaşıkla açıp harcı paylaştır. Musakkada patlıcan ve kıymalı harcı kat kat diz. Üzerine salçalı sıcak suyu kenardan gezdir; istersen domates ve biberle süsle.', checkpoint: 'Tepside çok fazla boşluk kalmamalı; sos tabana yayılmalı.', minutes: 5),
      _RecipeStep(title: 'Fırında pişir ve dinlendir', instruction: 'Önceden ısıtılmış 190°C fırında yaklaşık 20–25 dakika, sos kaynayıp malzemeler bütünleşene kadar pişir. Fırından alınca 8–10 dakika dinlendir; yanında pirinç pilavı veya cacıkla servis et.', checkpoint: 'Patlıcan tamamen yumuşak, üst yüzey hafif kızarmış olmalı.', minutes: 25),
    ];
  }

  if (name.contains('dolma') || name.contains('sarma')) {
    return const <_RecipeStep>[
      _RecipeStep(title: 'Sebze veya yaprağı hazırla', instruction: 'Biber dolmasında biberlerin sap kısmını kapak gibi çıkarıp çekirdeklerini temizle. Sarma yapıyorsan yaprakları sıcak suda kısa süre yumuşatıp süz. Çok tuzlu salamura yaprağı kullanıyorsan önceden suda beklet.', checkpoint: 'Dolmalık sebzeler yırtılmamış, yapraklar sarılabilecek kadar esnek olmalı.', minutes: 8),
      _RecipeStep(title: 'İç harcın temelini kavur', instruction: 'Soğanı küçük küp doğra. Zeytinyağında yumuşayana kadar kavur; pirinci ekleyip taneler şeffaflaşmaya başlayana kadar çevir. Salça kullanıyorsan bu aşamada kısa süre kavur.', checkpoint: 'Pirinç tamamen pişmemeli; tencerede pişmeye devam edecek.', minutes: 6),
      _RecipeStep(title: 'İç harcı lezzetlendir', instruction: 'Rendelenmiş domates veya az sıcak su ekle. Karabiber, yenibahar, nane, dereotu ve tuzla tatlandır. Harç hafif nemli olmalı; çok sulu olmamalı. Etli dolma yapıyorsan kıymayı önceden kavurup ekle.', checkpoint: 'Harcın pirinci yarı diri kalmalı ve kaşıkla kolayca karıştırılmalı.', minutes: 5),
      _RecipeStep(title: 'Doldur veya sar', instruction: 'Biberleri harçla en fazla üçte iki–dörtte üç oranında doldur; pirinç şişeceği için üstte boşluk bırak. Yaprağa az harç koyup yanları içe katla ve sıkı ama ezmeden sar.', checkpoint: 'Dolmalar taşmayacak kadar boşluklu, sarmalar açılmayacak kadar sıkı olmalı.', minutes: 12),
      _RecipeStep(title: 'Tencereye düzenli yerleştir', instruction: 'Dolmaları dik şekilde, sarmaları ek yeri alta gelecek biçimde tencereye sıkıca diz. Üzerine az zeytinyağı ve limon suyu gezdir. Dağılmayı önlemek için üzerine ısıya dayanıklı düz bir tabak kapat.', checkpoint: 'Tencerede parçalar hareket edecek kadar boşluk bırakma.', minutes: 4),
      _RecipeStep(title: 'Kısık ateşte pişir ve dinlendir', instruction: 'Dolmaların yarısına gelecek kadar sıcak su ekle. Kaynamaya başlayınca ateşi kıs ve kapağı kapalı şekilde pirinç yumuşayana kadar yaklaşık 30–40 dakika pişir. Ocağı kapatıp 15 dakika dinlendir.', checkpoint: 'Pirinç yumuşamalı, sebze formunu korumalı; tabanda az miktarda sos kalmalı.', minutes: 40),
    ];
  }

  if (name.contains('tavuk') || name.contains('hindi')) {
    return const <_RecipeStep>[
      _RecipeStep(title: 'Tavuğu güvenli şekilde hazırla', instruction: 'Tavuk göğsünü yıkamadan kâğıt havluyla kurula ve eşit kalınlıkta doğra. Kesme tahtasını ve bıçağı işlem sonrası sıcak sabunlu suyla temizle. Tavukları az zeytinyağı, tuz, karabiber, kekik ve isteğe göre yoğurtla harmanla.', checkpoint: 'Parçalar benzer kalınlıkta olmalı; buzdolabında marine ediyorsan kapalı kap kullan.', minutes: 8),
      _RecipeStep(title: 'Tavayı veya fırını önceden ısıt', instruction: 'Tavada pişireceksen geniş tabanlı tavayı orta-yüksek ateşte ısıt. Fırında pişireceksen fırını 200°C’ye getir ve tepsiyi hazırla. Soğuk tavaya tavuk koymak kızarmak yerine suyunu salmasına neden olur.', checkpoint: 'Tavuk eklendiğinde hafif cızırtı duyulmalı.', minutes: 4),
      _RecipeStep(title: 'Tavuğun yüzeyini mühürle', instruction: 'Tavukları tavaya aralıklı yerleştir. İlk yüzü renk alana kadar dokunmadan 3–4 dakika pişir; sonra çevir. Tava küçükse iki parti halinde çalış, tavayı kalabalıklaştırma.', checkpoint: 'Dış yüzey altın rengi olmalı; tavuk parçaları birbirinin üzerinde durmamalı.', minutes: 8),
      _RecipeStep(title: 'Sebzeleri pişirme sırasıyla ekle', instruction: 'Önce soğan ve havuç gibi daha sert sebzeleri ekle. Birkaç dakika sonra biber, mantar veya kabak gibi daha çabuk pişenleri kat. Sebzeleri tamamen öldürmeden sotele.', checkpoint: 'Sebzeler renkli ve hafif diri kalmalı; tavada su birikmemeli.', minutes: 5),
      _RecipeStep(title: 'Sos ve iç pişmeyi tamamla', instruction: 'Tarife göre domates, salça, yoğurtlu veya kremalı sosu ekle. Kısık-orta ateşte tavuk tamamen pişene kadar devam et. Güvenli pişme için tavuğun merkez sıcaklığı 74°C’ye ulaşmalı; termometre yoksa en kalın parçanın içi pembe kalmamalı.', checkpoint: 'Tavuk kuru ve lif lif dağılmış değil, tamamen pişmiş ve sulu olmalı.', minutes: 6),
      _RecipeStep(title: 'Dinlendir ve tabağı tamamla', instruction: 'Tavayı ocaktan alıp 3 dakika dinlendir. Yanına tarifteki pilav, bulgur, salata veya yoğurdu ekle. Tavada kalan sosu servis sırasında üzerine gezdir.', checkpoint: 'Dinlendirme suyunun etin içinde kalmasına yardımcı olur; hemen kesip suyunu akıtma.', minutes: 3),
    ];
  }

  if (name.contains('somon') || name.contains('levrek') || name.contains('alabalik') || name.contains('balik')) {
    return const <_RecipeStep>[
      _RecipeStep(title: 'Balığı kontrol et ve kurula', instruction: 'Balık filetoda kılçık kontrolü yap. Derili kullanıyorsan deriyi kâğıt havluyla iyice kurula. Tuz, karabiber, limon kabuğu rendesi ve az zeytinyağıyla iki tarafını tatlandır.', checkpoint: 'Yüzeyin kuru olması tavada veya fırında güzel renk oluşmasını sağlar.', minutes: 5),
      _RecipeStep(title: 'Sebze garnitürünü hazırla', instruction: 'Brokoli, havuç veya patatesi benzer pişme sürelerine göre doğra. Patates gibi sert sebzeleri küçük kes veya ön haşla. Sebzeleri az yağ, tuz ve karabiberle harmanlayıp tepsiye yay.', checkpoint: 'Sebzeler tek kat durmalı; üst üste yığılırsa kızarmak yerine buharda kalır.', minutes: 8),
      _RecipeStep(title: 'Fırını ve tepsiyi ısıt', instruction: 'Fırını 200°C’ye önceden ısıt. Sebzeleri önce fırına verip 10–12 dakika ön pişir; balık daha kısa sürede piştiği için aynı anda eklersen kuruyabilir.', checkpoint: 'Patatesin dışı hafif yumuşamaya başlamalı, tamamen pişmesi gerekmiyor.', minutes: 12),
      _RecipeStep(title: 'Balığı sebzelerle birlikte pişir', instruction: 'Balığı tepsiye sebzelerin yanına yerleştir. Filetonun kalınlığına göre yaklaşık 10–15 dakika pişir. Kalın balıkta süre uzayabilir; ince filetoda daha erken kontrol et.', checkpoint: 'Balık opaklaşmalı ve çatalla bastırıldığında katmanlarına ayrılmalı; aşırı pişirip kurutma.', minutes: 12),
      _RecipeStep(title: 'Son lezzet dokunuşunu yap', instruction: 'Fırından çıkınca limon suyu, ince kıyılmış maydanoz veya dereotu ekle. Tepsideki sebze suyunu balığın üzerine gezdir. Gerekirse tuzunu son kez ayarla.', checkpoint: 'Limonu fırına vermeden çok erken eklemek yerine servis öncesi eklemek taze aroma verir.', minutes: 2),
      _RecipeStep(title: 'Kısa dinlendir ve servis et', instruction: 'Balığı 2 dakika dinlendir. Roka salatası, yoğurtlu sos veya küçük porsiyon bulgurla servis et. Artan balığı oda sıcaklığında uzun süre bekletme; uygun şekilde soğut.', checkpoint: 'Balık sıcak servis edilmeli ama dinlenme sırasında dağılmamalı.', minutes: 2),
    ];
  }

  if (name.contains('corba')) {
    return const <_RecipeStep>[
      _RecipeStep(title: 'Sebze ve bakliyatı hazırla', instruction: 'Mercimek veya diğer bakliyatı ayıklayıp birkaç su yıka. Soğanı doğra; havuç ve patates kullanıyorsan küçük küpler halinde kes. Malzemeleri benzer boyda hazırlamak eşit pişmelerini sağlar.', checkpoint: 'Mercimek suyu berraklaşana kadar durulanmalı.', minutes: 6),
      _RecipeStep(title: 'Aromatik tabanı kavur', instruction: 'Tencerede yağı ısıt. Soğanı orta ateşte şeffaflaşana kadar kavur. Havuç ve patatesi ekleyip 2–3 dakika çevir. Salça kullanıyorsan ekleyip kokusu çıkana kadar kavur.', checkpoint: 'Sebzeler hafif yumuşamalı ama kahverengileşmemeli.', minutes: 6),
      _RecipeStep(title: 'Bakliyat ve sıcak suyu ekle', instruction: 'Mercimeği tencereye aktar. Üzerine sıcak su veya tuzsuz et/tavuk suyu ekle. Kaynamaya başlayınca oluşan köpüğü al; kapağı hafif aralık bırakarak pişir.', checkpoint: 'Malzemeler suyun içinde rahatça hareket edebilmeli.', minutes: 3),
      _RecipeStep(title: 'Tamamen yumuşayana kadar pişir', instruction: 'Orta-kısık ateşte mercimek ve sebzeler dağılacak kadar yumuşayana kadar yaklaşık 20–25 dakika pişir. Dibi tutmaması için ara sıra karıştır; su azalırsa sıcak su ekle.', checkpoint: 'Bir mercimek tanesi kaşıkla kolayca ezilmeli.', minutes: 22),
      _RecipeStep(title: 'Kıvamı pürüzsüzleştir', instruction: 'El blenderını tencerenin içinde dikkatle kullanarak çorbayı pürüzsüz hale getir. Daha akışkan istiyorsan sıcak su ekle. Blender kullanırken sıçrama riskine karşı cihazı tamamen sıvıya batır.', checkpoint: 'Çorba kepçeden kesintisiz ama yoğun bir akışla dökülmeli.', minutes: 3),
      _RecipeStep(title: 'Terbiye veya son sosu ekle', instruction: 'Yayla gibi terbiyeli çorbalarda yoğurt, yumurta ve unu ayrı kapta çırp; sıcak çorba suyundan azar azar ekleyerek ılıt. Tencereye yavaşça dökerken karıştır ve kaynatmadan ısıt. Diğer çorbalarda tereyağlı nane veya pul biber sosu hazırlayıp üzerine gezdir.', checkpoint: 'Yoğurtlu terbiye eklenince harlı ateşte kaynatma; kesilme riskini azalt.', minutes: 5),
    ];
  }

  if (name.contains('omlet') || name.contains('yumurta')) {
    return const <_RecipeStep>[
      _RecipeStep(title: 'İç malzemeleri hazırla', instruction: 'Yumurtaları ayrı bir kâseye kır. Peynir, maydanoz, mantar veya ıspanak kullanıyorsan önceden doğra. Sulu sebzeleri tavaya eklemeden önce fazla suyunu çektir.', checkpoint: 'Yumurtaya eklenecek malzemeler çok iri olmamalı; omlet kolay katlanmalı.', minutes: 4),
      _RecipeStep(title: 'Yumurtayı havalandır', instruction: 'Yumurtayı tuz ve karabiberle 20–30 saniye çırp. Çok fazla köpürtme; sarı ve beyaz homojen biçimde birleşsin. Peynir ekleyeceksen tuz miktarını azalt.', checkpoint: 'Karışım tek renk olmalı, yoğun köpük oluşturmamalı.', minutes: 1),
      _RecipeStep(title: 'Sebzeleri ön pişir', instruction: 'Yapışmaz tavayı orta ateşte ısıtıp az yağ ekle. Mantar veya ıspanak gibi malzemeleri önce sotele; fazla suyu buharlaşınca tavadan al veya kenara çek.', checkpoint: 'Tavada sıvı birikmemeli; aksi halde omlet sulanır.', minutes: 4),
      _RecipeStep(title: 'Yumurtayı tavaya dök', instruction: 'Ateşi orta-düşüğe indir. Yumurtayı tavaya döküp tavayı hafifçe eğerek tabana yay. Kenarlar pişmeye başlayınca spatulayla kenarları içe doğru alıp sıvı yumurtanın boşluklara akmasını sağla.', checkpoint: 'Alt yüzey yavaşça tutmalı; yüksek ateş yumurtayı sertleştirir.', minutes: 3),
      _RecipeStep(title: 'İç harcı ekle ve katla', instruction: 'Peynir ve ön pişirdiğin malzemeleri omletin yarısına dağıt. Spatulayla diğer yarısını üzerine kapat. Kapağı 30–60 saniye kapatarak iç kısmın nazikçe pişmesini sağlayabilirsin.', checkpoint: 'İç kısım sulu çiğ yumurta kalmadan yumuşak olmalı.', minutes: 2),
      _RecipeStep(title: 'Dinlendir ve servis et', instruction: 'Omleti tavadan alıp 1 dakika dinlendir. Maydanoz veya dereotu ekle; yanında domates, salatalık ve küçük porsiyon ekmekle servis et.', checkpoint: 'Omlet kesildiğinde iç malzemeler dağılmadan bir arada kalmalı.', minutes: 1),
    ];
  }

  if (name.contains('pilav')) {
    return const <_RecipeStep>[
      _RecipeStep(title: 'Pirinç veya bulguru hazırla', instruction: 'Pirinç kullanıyorsan nişastası azalana kadar birkaç su yıka ve 10–15 dakika ılık suda bekletip süz. Bulgur kullanıyorsan taşını ayıkla ve gerekirse hızlıca durula.', checkpoint: 'Pirinç taneleri süzgeçten akan suda daha berrak görünmeli.', minutes: 12),
      _RecipeStep(title: 'Tencerenin tabanını hazırla', instruction: 'Tereyağı ve az zeytinyağını tencerede ısıt. Şehriye kullanıyorsan altın rengi olana kadar kavur. Nohutlu veya tavuklu pilavda önceden pişmiş ek malzemeyi bu aşamada kısa süre çevir.', checkpoint: 'Şehriye altın rengi olmalı, koyu kahverengiye dönmemeli.', minutes: 4),
      _RecipeStep(title: 'Pirinç veya bulguru kavur', instruction: 'Süzülmüş pirinci tencereye ekle ve taneler parlaklaşana kadar 2–3 dakika nazikçe kavur. Bulgur pilavında salça kullanıyorsan önce salçayı kavurup sonra bulguru ekle.', checkpoint: 'Pirinç tanelerini kırmadan karıştır; her tane yağla kaplanmalı.', minutes: 3),
      _RecipeStep(title: 'Sıcak suyu ölçülü ekle', instruction: 'Tarife uygun ölçüde sıcak su veya tavuk suyu ekle. Tuzunu ayarla ve bir kez karıştır. Kaynamaya başlayınca ateşi en kısığa indir.', checkpoint: 'Sıvı seviyesi tahıldan biraz yukarıda olmalı; fazla su lapa yapar.', minutes: 2),
      _RecipeStep(title: 'Kapağı kapalı pişir', instruction: 'Kapağı kapalı şekilde pirinç pilavını yaklaşık 12–15, bulgur pilavını 10–12 dakika pişir. Bu sırada kapağı sık açma ve sürekli karıştırma.', checkpoint: 'Suyun yüzeyde görünmemesi ve küçük buhar deliklerinin oluşması pişmenin sonuna yaklaşıldığını gösterir.', minutes: 13),
      _RecipeStep(title: 'Demlendir ve havalandır', instruction: 'Ocağı kapat. Tencere ile kapak arasına temiz bir kâğıt havlu veya bez koyup 10 dakika demlendir. Ardından çatalla alttan üste nazikçe havalandır ve servis et.', checkpoint: 'Taneler birbirine yapışmadan ayrılmalı; tencerenin dibinde su kalmamalı.', minutes: 10),
    ];
  }

  if (name.contains('kofte')) {
    return const <_RecipeStep>[
      _RecipeStep(title: 'Köfte harcını oluştur', instruction: 'Kıymayı rendelenmiş ve suyu hafif sıkılmış soğan, sarımsak, galeta unu, tuz, karabiber ve kimyonla birleştir. Harcı 4–5 dakika yoğur; malzemeler eşit dağılınca yoğurmayı bırak.', checkpoint: 'Harcın içinde büyük soğan parçaları kalmamalı; kıvamı şekil alabilecek kadar sıkı olmalı.', minutes: 6),
      _RecipeStep(title: 'Dinlendir ve porsiyonla', instruction: 'Harcın üzerini kapatıp buzdolabında en az 15 dakika dinlendir. Eşit büyüklükte parçalar alıp oval veya yuvarlak şekil ver. Yüzeyini çatlatmadan düzelt.', checkpoint: 'Köftelerin boyu benzer olursa aynı sürede pişer.', minutes: 15),
      _RecipeStep(title: 'Pişirme yüzeyini ısıt', instruction: 'Döküm tava veya ızgarayı orta-yüksek ateşte iyice ısıt. Çok az yağ sür. Köfteleri aralıklı yerleştir; tavayı kalabalıklaştırma.', checkpoint: 'Köfte tavaya değdiğinde cızırtı olmalı.', minutes: 3),
      _RecipeStep(title: 'Köfteleri kontrollü pişir', instruction: 'Köftelerin ilk yüzünü 3–4 dakika renk alana kadar pişir. Çevirip diğer yüzü de pişir; kalın köfteleri daha düşük ateşe alarak içinin de pişmesini sağla.', checkpoint: 'Dışı yanmadan kahverengi kabuk oluşmalı; içi tamamen pişmiş olmalı.', minutes: 8),
      _RecipeStep(title: 'Yan garnitürü tamamla', instruction: 'Çoban salata, bulgur pilavı veya fırın patatesi hazırla. Köfteyi pişirirken tavada kalan lezzeti az suyla açıp kısa bir tava sosu da hazırlayabilirsin.', checkpoint: 'Garnitür köfte hazır olduğunda servis edilebilecek durumda olmalı.', minutes: 5),
      _RecipeStep(title: 'Dinlendir ve servis et', instruction: 'Köfteleri tavadan alıp 3 dakika dinlendir. Böylece kesildiğinde suyu hemen akmaz. Sıcak garnitür ve salatayla servis et.', checkpoint: 'Köfte kesildiğinde içi sulu kalmalı, çiğ görünmemeli.', minutes: 3),
    ];
  }

  // Diğer tarifler için de kısa, genel ifadeler yerine uygulanabilir aşamalı rehber.
  return <_RecipeStep>[
    _RecipeStep(title: 'Malzemeleri hazırla', instruction: 'Tarifteki malzemeleri tezgâha çıkar. Sebzeleri yıka, kurulayıp eşit boyda doğra; konserve veya haşlanmış ürünleri süzüp durula. Et veya tavuk kullanıyorsan ayrı bir kesme tahtası ayır.', checkpoint: 'Pişirmeye başlamadan önce tüm malzemeler doğranmış ve ölçülmüş olmalı.', minutes: (food.minutes * 0.15).round().clamp(2, 8).toInt()),
    _RecipeStep(title: 'Aromatik tabanı oluştur', instruction: 'Tencere veya tavayı orta ateşte ısıt. Yağı ekleyip soğanı yumuşayana kadar kavur. Salça, sarımsak ve kuru baharatları ekliyorsan kısa süre yağda çevirerek aromalarını açığa çıkar.', checkpoint: 'Soğan şeffaflaşmalı; sarımsak ve salça yanmadan kokusunu vermeli.', minutes: (food.minutes * 0.15).round().clamp(2, 8).toInt()),
    _RecipeStep(title: 'Ana malzemeyi pişir', instruction: 'Tarifin ana malzemesini ekle ve tencereye yay. Et veya tavuk kullanıyorsan yüzeyine renk ver; sebze veya bakliyat kullanıyorsan parçaların şeklini koruyacak şekilde nazikçe karıştır.', checkpoint: 'Malzemeler tavada/tencerede renk veya kıvam değiştirmeye başlamalı; fazla sıvı birikmemeli.', minutes: (food.minutes * 0.25).round().clamp(4, 15).toInt()),
    _RecipeStep(title: 'Sıvı ve baharat dengesini kur', instruction: 'Tarife göre sıcak su, domates, yoğurtlu karışım veya diğer sosu ekle. Tuz ve baharatları azar azar ilave et. Kıvamı kontrol ederek sıvıyı tek seferde fazla koymamaya dikkat et.', checkpoint: 'Sos malzemeleri saracak yoğunlukta olmalı; gerekiyorsa sıcak suyu azar azar ekle.', minutes: (food.minutes * 0.10).round().clamp(2, 7).toInt()),
    _RecipeStep(title: 'Kısık ateşte lezzetleri birleştir', instruction: 'Ateşi kıs ve tarife uygun şekilde pişirmeye devam et. Sert sebzeleri veya bakliyatı yumuşayana kadar kontrol et; fırın tarifi ise önceden ısıtılmış fırında üzeri kızarana ve içi pişene kadar takip et.', checkpoint: 'Sebzeler çatalı kabul etmeli, bakliyat yumuşamalı veya fırın yüzeyi altın rengi almalı.', minutes: (food.minutes * 0.25).round().clamp(4, 18).toInt()),
    _RecipeStep(title: 'Son kontrol, dinlendirme ve servis', instruction: 'Tuz, ekşilik ve baharat dengesini son kez kontrol et. Gerekirse limon, yoğurt, taze ot veya az zeytinyağıyla tamamla. Ocaktan aldıktan sonra 3–5 dakika dinlendir ve uygun garnitürle servis et.', checkpoint: 'Yemek tabağa alındığında formunu korumalı, sosu dağılmadan malzemeleri sarmalı.', minutes: (food.minutes * 0.10).round().clamp(2, 7).toInt()),
  ];
}

String _chefNoteForFood(FoodItem food) {
  final String name = _normalizeText(food.name);
  if (name.contains('makarna')) return 'Makarna suyundan bir miktar ayır. İçindeki nişasta sosun makarnaya daha iyi tutunmasını sağlar. Makarnayı sosla son 1 dakika birlikte çevirmek restoran kıvamına yaklaşmana yardımcı olur.';
  if (name.contains('nohut') || name.contains('fasulye')) return 'Bakliyatı önceden ıslatmak pişme süresini kısaltır ve daha eşit yumuşamasını sağlar. Tanelerin dağılmaması için pişerken sertçe karıştırma.';
  if (name.contains('tavuk')) return 'Tavuğu tavaya eklemeden önce kurulamak ve tavayı önceden ısıtmak kızarmayı kolaylaştırır. Tavayı kalabalıklaştırırsan tavuk mühürlenmek yerine suyunu salar.';
  if (name.contains('balik') || name.contains('somon') || name.contains('levrek')) return 'Balık kısa sürede kuruyabilir. Pişirme süresini filetonun kalınlığına göre ayarla ve opaklaşıp kolayca katmanlarına ayrıldığı anda kontrol et.';
  if (name.contains('corba')) return 'Çorbanın kıvamını suyu bir anda ekleyerek değil, azar azar ilave ederek ayarla. Terbiyeli çorbalarda yoğurtlu karışımı sıcak suyla ılıtmak kesilme riskini azaltır.';
  if (name.contains('kofte') || name.contains('kiyma')) return 'Köfte harcını kısa süre dinlendirmek şekil vermeyi kolaylaştırır. Tavaya koyduktan sonra ilk yüzü renk almadan sürekli çevirmemek daha iyi kızarma sağlar.';
  if (name.contains('dolma') || name.contains('sarma')) return 'Pirinç pişerken şişeceği için iç harcı sebze veya yaprağa çok sıkı doldurma. Tencereye düzenli dizmek açılmayı önler.';
  return 'Malzemeleri benzer büyüklükte doğramak eşit pişme sağlar. Tuzu ve baharatı aşamalı ekle; son dokunuşu servis etmeden hemen önce yap.';
}

class MealDetailScreen extends StatefulWidget {
  final FoodItem food;
  final void Function(String type, int quantity) onAdd;
  const MealDetailScreen({super.key, required this.food, required this.onAdd});

  @override
  State<MealDetailScreen> createState() => _MealDetailScreenState();
}

class _MealDetailScreenState extends State<MealDetailScreen> {
  late String selectedType;
  int quantity = 1;
  int activeRecipeTab = 1; // Tarif detayında ilk açılışta yapılışı göster.
  final Set<int> checkedIngredients = <int>{};

  @override
  void initState() {
    super.initState();
    selectedType = widget.food.category;
    if (!mealTypes.contains(selectedType)) selectedType = 'Ara Öğün';
  }

  String _amountText(_IngredientUse item) {
    final double value = item.amount * quantity;
    final String formatted = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1).replaceAll('.', ',');
    return '$formatted ${item.unit}';
  }

  Widget _tabButton(String label, int index) {
    final bool active = activeRecipeTab == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => activeRecipeTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: active ? forest : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(label, style: TextStyle(
              color: active ? Colors.white : muted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            )),
          ),
        ),
      ),
    );
  }

  Widget _buildIngredients(List<_IngredientUse> ingredients) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(children: <Widget>[
          const Expanded(child: Text('Gerekli malzemeler', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: ink))),
          Text('${checkedIngredients.length}/${ingredients.length} hazır', style: const TextStyle(fontSize: 10, color: green, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 6),
        const Text('Miktarlar seçtiğin porsiyon sayısına göre güncellenir.', style: TextStyle(color: muted, fontSize: 11)),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: ingredients.isEmpty ? 0 : checkedIngredients.length / ingredients.length,
            minHeight: 6,
            backgroundColor: line,
            color: green,
          ),
        ),
        const SizedBox(height: 12),
        ...List<Widget>.generate(ingredients.length, (int index) {
          final _IngredientUse item = ingredients[index];
          final bool checked = checkedIngredients.contains(index);
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(13), border: Border.all(color: line)),
            child: CheckboxListTile(
              value: checked,
              onChanged: (bool? value) => setState(() {
                if (value == true) { checkedIngredients.add(index); }
                else { checkedIngredients.remove(index); }
              }),
              activeColor: forest,
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
              title: Text(item.name, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: checked ? muted : ink, decoration: checked ? TextDecoration.lineThrough : TextDecoration.none)),
              secondary: Text(_amountText(item), style: const TextStyle(fontSize: 11, color: forest, fontWeight: FontWeight.w800)),
            ),
          );
        }),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: paleGreen, borderRadius: BorderRadius.circular(14)),
          child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Icon(Icons.shopping_basket_outlined, color: forest, size: 18),
            SizedBox(width: 9),
            Expanded(child: Text('Bu malzemeler haftalık planının alışveriş hesabında da kullanılır. Eksiklerini işaretleyerek hazırlığını takip edebilirsin.', style: TextStyle(color: forest, fontSize: 11, height: 1.45))),
          ]),
        ),
      ],
    );
  }

  Widget _buildInstructions(List<_RecipeStep> steps) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(children: <Widget>[
          const Expanded(child: Text('Adım adım yapılışı', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: ink))),
          _RecipeMetaPill(icon: Icons.list_alt_rounded, label: '${steps.length} aşama'),
        ]),
        const SizedBox(height: 7),
        Text('${widget.food.minutes} dakikalık tarif için kontrollü hazırlık ve pişirme rehberi.', style: const TextStyle(color: muted, fontSize: 11, height: 1.45)),
        const SizedBox(height: 15),
        ...List<Widget>.generate(steps.length, (int index) => _RecipeStepCard(step: steps[index], number: index + 1, isLast: index == steps.length - 1)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(color: const Color(0xFFFFF5DF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFEEDBB5))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            const Icon(Icons.lightbulb_outline_rounded, color: Color(0xFF9B6B19), size: 21),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
              const Text('Şefin püf noktası', style: TextStyle(color: Color(0xFF7D571B), fontSize: 12, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(_chefNoteForFood(widget.food), style: const TextStyle(color: ink, fontSize: 11, height: 1.5)),
            ])),
          ]),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: paleGreen, borderRadius: BorderRadius.circular(14)),
          child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Icon(Icons.restaurant_menu_rounded, color: forest, size: 18),
            SizedBox(width: 9),
            Expanded(child: Text('Pişirme süreleri ocak, tava ve malzeme kalınlığına göre değişebilir. Et, tavuk ve balığın tamamen piştiğini kontrol et; süreyi tek ölçüt olarak kullanma.', style: TextStyle(color: forest, fontSize: 10, height: 1.45))),
          ]),
        ),
      ],
    );
  }

  Widget _buildNutrition(FoodItem food) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
      const Text('Besin değerleri', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: ink)),
      const SizedBox(height: 7),
      const Text('Değerler yaklaşık olarak hesaplanmıştır ve seçilen porsiyon sayısına göre çarpılır.', style: TextStyle(color: muted, fontSize: 11, height: 1.45)),
      const SizedBox(height: 14),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 9,
        crossAxisSpacing: 9,
        childAspectRatio: 1.9,
        children: <Widget>[
          _NutritionDetailTile(icon: Icons.local_fire_department_rounded, value: '${food.calories * quantity} kcal', label: 'Enerji'),
          _NutritionDetailTile(icon: Icons.fitness_center_rounded, value: '${food.protein * quantity} g', label: 'Protein'),
          _NutritionDetailTile(icon: Icons.grain_rounded, value: '${food.carbs * quantity} g', label: 'Karbonhidrat'),
          _NutritionDetailTile(icon: Icons.water_drop_outlined, value: '${food.fat * quantity} g', label: 'Yağ'),
        ],
      ),
      const SizedBox(height: 12),
      Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(14)),
        child: const Text('Gerçek değerler kullanılan ürünlere, marka tercihlerine ve pişirme sırasında eklenen yağ miktarına göre değişebilir.', style: TextStyle(color: muted, fontSize: 11, height: 1.5))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final FoodItem food = widget.food;
    final List<_IngredientUse> ingredients = _ingredientsForFood(food);
    final List<_RecipeStep> steps = _recipeStepsForFood(food);
    return Scaffold(
      backgroundColor: cream,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                Stack(children: <Widget>[
                  foodImage(food.displayImageUrl, width: double.infinity, height: 270, radius: 0),
                  Positioned(top: 13, left: 13, child: _CircleAction(icon: Icons.arrow_back, onTap: () => Navigator.pop(context))),
                  Positioned(top: 13, right: 13, child: _CircleAction(icon: Icons.favorite_border_rounded, onTap: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Favorilere ekleme yakında hazır olacak.'))))),
                ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(19, 19, 19, 25),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                    Text(food.category.toUpperCase(), style: const TextStyle(color: green, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.0)),
                    const SizedBox(height: 7),
                    Text(food.name, style: const TextStyle(color: ink, fontSize: 24, fontWeight: FontWeight.w900, height: 1.15)),
                    const SizedBox(height: 8),
                    Text(food.description, style: const TextStyle(color: muted, height: 1.5, fontSize: 13)),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, children: <Widget>[
                      _RecipeMetaPill(icon: Icons.schedule_rounded, label: '${food.minutes} dakika'),
                      _RecipeMetaPill(icon: Icons.signal_cellular_alt_rounded, label: food.difficultyLabel),
                      _RecipeMetaPill(icon: Icons.restaurant_rounded, label: '1 porsiyon'),
                    ]),
                    const SizedBox(height: 18),
                    Row(children: <Widget>[
                      _NutritionTile(value: '${food.calories * quantity}', label: 'kcal'),
                      _NutritionTile(value: '${food.protein * quantity} g', label: 'Protein'),
                      _NutritionTile(value: '${food.carbs * quantity} g', label: 'Karbonhidrat'),
                      _NutritionTile(value: '${food.fat * quantity} g', label: 'Yağ'),
                    ]),
                    const SizedBox(height: 22),
                    const Text('Porsiyon ayarı', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: ink)),
                    const SizedBox(height: 9),
                    Row(children: <Widget>[
                      Container(decoration: BoxDecoration(color: paper, border: Border.all(color: line), borderRadius: BorderRadius.circular(12)),
                        child: Row(children: <Widget>[
                          IconButton(onPressed: quantity > 1 ? () => setState(() => quantity--) : null, icon: const Icon(Icons.remove)),
                          Text('$quantity', style: const TextStyle(fontWeight: FontWeight.w900)),
                          IconButton(onPressed: quantity < 12 ? () => setState(() => quantity++) : null, icon: const Icon(Icons.add)),
                        ])),
                      const SizedBox(width: 10),
                      Expanded(child: DropdownButtonFormField<String>(
                        initialValue: selectedType,
                        decoration: InputDecoration(contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14), filled: true, fillColor: paper, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: line))),
                        items: mealTypes.map((String type) => DropdownMenuItem<String>(value: type, child: Text(type, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (String? value) { if (value != null) setState(() => selectedType = value); },
                      )),
                    ]),
                    const SizedBox(height: 21),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(color: const Color(0xFFECE8DF), borderRadius: BorderRadius.circular(15)),
                      child: Row(children: <Widget>[
                        _tabButton('Malzemeler', 0),
                        _tabButton('Yapılışı', 1),
                        _tabButton('Besin Değerleri', 2),
                      ]),
                    ),
                    const SizedBox(height: 18),
                    if (activeRecipeTab == 0) _buildIngredients(ingredients),
                    if (activeRecipeTab == 1) _buildInstructions(steps),
                    if (activeRecipeTab == 2) _buildNutrition(food),
                    const SizedBox(height: 22),
                    SizedBox(width: double.infinity, height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () { widget.onAdd(selectedType, quantity); Navigator.pop(context); },
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Bugünkü planıma ekle', style: TextStyle(fontWeight: FontWeight.w900)),
                        style: ElevatedButton.styleFrom(backgroundColor: forest, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      )),
                    const SizedBox(height: 9),
                    const Center(child: Text('Besin değerleri seçilen porsiyon miktarına göre güncellenir.', style: TextStyle(color: muted, fontSize: 10))),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecipeStepCard extends StatelessWidget {
  final _RecipeStep step;
  final int number;
  final bool isLast;
  const _RecipeStepCard({required this.step, required this.number, required this.isLast});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Column(children: <Widget>[
          Container(width: 34, height: 34, decoration: const BoxDecoration(color: forest, shape: BoxShape.circle),
            alignment: Alignment.center, child: Text('$number', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900))),
          if (!isLast) Container(width: 2, height: 20, color: line),
        ]),
        const SizedBox(width: 10),
        Expanded(child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
              Expanded(child: Text(step.title, style: const TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w900, height: 1.3))),
              const SizedBox(width: 8),
              Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5), decoration: BoxDecoration(color: paleGreen, borderRadius: BorderRadius.circular(8)),
                child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  const Icon(Icons.schedule_rounded, color: forest, size: 11),
                  const SizedBox(width: 4),
                  Text('${step.minutes} dk', style: const TextStyle(color: forest, fontSize: 9, fontWeight: FontWeight.w800)),
                ])),
            ]),
            const SizedBox(height: 8),
            Text(step.instruction, style: const TextStyle(color: ink, fontSize: 11, height: 1.55)),
            const SizedBox(height: 10),
            Container(width: double.infinity, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(11)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                const Icon(Icons.visibility_outlined, color: green, size: 15),
                const SizedBox(width: 7),
                Expanded(child: Text(step.checkpoint, style: const TextStyle(color: muted, fontSize: 10, height: 1.45))),
              ])),
          ]),
        )),
      ]),
    );
  }
}

class _NutritionDetailTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _NutritionDetailTile({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
    decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
    child: Row(children: <Widget>[
      Icon(icon, color: green, size: 19),
      const SizedBox(width: 9),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(value, style: const TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w900)),
        Text(label, style: const TextStyle(color: muted, fontSize: 10)),
      ])),
    ]),
  );
}


class _RecipeMetaPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _RecipeMetaPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(10), border: Border.all(color: line)),
    child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
      Icon(icon, size: 14, color: green),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(color: forest, fontSize: 10, fontWeight: FontWeight.w800)),
    ]),
  );
}

class _NutritionTile extends StatelessWidget {
  final String value;
  final String label;
  const _NutritionTile({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
        decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
        child: Column(
          children: <Widget>[
            FittedBox(child: Text(value, style: const TextStyle(fontSize: 13, color: ink, fontWeight: FontWeight.w900))),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: muted, fontSize: 9)),
          ],
        ),
      ),
    );
  }
}

class _CircleAction extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _CircleAction({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 43, height: 43, child: Icon(icon, color: ink)),
      ),
    );
  }
}

// ============================================================
// HAFTALIK ALIŞVERİŞ LİSTESİ VE CANLI MARKET FİYAT KARŞILAŞTIRMASI
// Fiyat akışı GitHub Actions tarafından üretilen prices.json dosyasından okunur.
// ============================================================

class _IngredientUse {
  final String name;
  final double amount;
  final String unit;
  const _IngredientUse(this.name, this.amount, this.unit);
}

class _BasketLine {
  double amount;
  final String unit;
  _BasketLine(this.amount, this.unit);
}

// Ürün fiyatları burada sabit tutulmaz. Canlı fiyat için resmî kaynağa yönlendirilir.


List<_IngredientUse> _ingredientsForFood(FoodItem food) {
  final String name = _normalizeText(food.name);

  if (name.contains('menemen')) return const <_IngredientUse>[
    _IngredientUse('Yumurta', 2, 'adet'), _IngredientUse('Domates', 140, 'g'),
    _IngredientUse('Yeşil biber', 35, 'g'), _IngredientUse('Zeytinyağı', 5, 'ml'),
    _IngredientUse('Tam tahıllı ekmek', 40, 'g'),
  ];
  if (name.contains('sucuk') && name.contains('tost')) return const <_IngredientUse>[
    _IngredientUse('Tam tahıllı ekmek', 70, 'g'), _IngredientUse('Kaşar peyniri', 25, 'g'),
    _IngredientUse('Sucuk', 25, 'g'),
  ];
  if (name.contains('sucuk')) return const <_IngredientUse>[
    _IngredientUse('Yumurta', 2, 'adet'), _IngredientUse('Sucuk', 35, 'g'),
    _IngredientUse('Domates', 60, 'g'), _IngredientUse('Tam tahıllı ekmek', 40, 'g'),
  ];
  if (name.contains('patatesli yumurta')) return const <_IngredientUse>[
    _IngredientUse('Yumurta', 2, 'adet'), _IngredientUse('Patates', 120, 'g'),
    _IngredientUse('Zeytinyağı', 5, 'ml'), _IngredientUse('Soğan', 20, 'g'),
  ];
  if (name.contains('simit')) return const <_IngredientUse>[
    _IngredientUse('Simit', 0.5, 'adet'), _IngredientUse('Beyaz peynir', 40, 'g'),
    _IngredientUse('Zeytin', 20, 'g'), _IngredientUse('Domates', 80, 'g'),
  ];
  if (name.contains('borek')) return const <_IngredientUse>[
    _IngredientUse('Yufka', 90, 'g'), _IngredientUse('Patates', 80, 'g'),
    _IngredientUse('Yoğurt', 30, 'g'), _IngredientUse('Zeytinyağı', 5, 'ml'),
  ];
  if (name.contains('gozleme')) return const <_IngredientUse>[
    _IngredientUse('Yufka', 90, 'g'), _IngredientUse('Beyaz peynir', 45, 'g'),
    _IngredientUse('Maydanoz', 10, 'g'), _IngredientUse('Zeytinyağı', 5, 'ml'),
  ];
  if (name.contains('tahin')) return const <_IngredientUse>[
    _IngredientUse('Tam tahıllı ekmek', 45, 'g'), _IngredientUse('Tahin', 15, 'g'),
    _IngredientUse('Pekmez', 15, 'g'),
  ];
  if (name.contains('bal') && food.category == 'Kahvaltı') return const <_IngredientUse>[
    _IngredientUse('Yoğurt', 150, 'g'), _IngredientUse('Bal', 10, 'g'),
    _IngredientUse('Ceviz', 10, 'g'),
  ];
  if (name.contains('pizza')) return const <_IngredientUse>[
    _IngredientUse('Un', 90, 'g'), _IngredientUse('Mozzarella', 55, 'g'),
    _IngredientUse('Domates salçası', 20, 'g'), _IngredientUse('Mantar', 35, 'g'),
    _IngredientUse('Yeşil biber', 25, 'g'),
  ];
  if (name.contains('lahmacun')) return const <_IngredientUse>[
    _IngredientUse('Un', 65, 'g'), _IngredientUse('Dana kıyma', 65, 'g'),
    _IngredientUse('Domates', 45, 'g'), _IngredientUse('Soğan', 25, 'g'),
    _IngredientUse('Maydanoz', 10, 'g'), _IngredientUse('Ayran', 200, 'ml'),
  ];
  if (name.contains('hamburger')) return const <_IngredientUse>[
    _IngredientUse('Dana hamburger köftesi', 130, 'g'), _IngredientUse('Hamburger ekmeği', 1, 'adet'),
    _IngredientUse('Marul', 25, 'g'), _IngredientUse('Domates', 40, 'g'),
    _IngredientUse('Patates', 80, 'g'),
  ];
  if (name.contains('yulaf') || name.contains('pankek')) return const <_IngredientUse>[
    _IngredientUse('Yulaf', 45, 'g'), _IngredientUse('Yoğurt', 100, 'g'),
    _IngredientUse('Muz', 0.5, 'adet'), _IngredientUse('Süt', 50, 'ml'),
  ];
  if ((name.contains('yumurta') || name.contains('omlet')) && !name.contains('ispanakli')) return const <_IngredientUse>[
    _IngredientUse('Yumurta', 2, 'adet'), _IngredientUse('Beyaz peynir', 30, 'g'),
    _IngredientUse('Domates', 70, 'g'), _IngredientUse('Mantar', 30, 'g'),
  ];
  if (name.contains('tost') && !name.contains('corbasi')) return const <_IngredientUse>[
    _IngredientUse('Tam tahıllı ekmek', 70, 'g'), _IngredientUse('Kaşar peyniri', 30, 'g'),
    _IngredientUse('Domates', 40, 'g'),
  ];
  if (name.contains('elma') && name.contains('badem')) return const <_IngredientUse>[
    _IngredientUse('Elma', 1, 'adet'), _IngredientUse('Badem', 15, 'g'),
  ];
  if (name.contains('kefir')) return const <_IngredientUse>[
    _IngredientUse('Kefir', 200, 'ml'), _IngredientUse('Muz', 0.5, 'adet'),
  ];
  if (name.contains('sut ve muz')) return const <_IngredientUse>[
    _IngredientUse('Süt', 200, 'ml'), _IngredientUse('Muz', 0.5, 'adet'),
  ];
  if (name.contains('lor peynir')) return const <_IngredientUse>[
    _IngredientUse('Lor peyniri', 70, 'g'), _IngredientUse('Salatalık', 80, 'g'),
    _IngredientUse('Dereotu', 3, 'g'),
  ];
  if (name.contains('cilekli yogurt')) return const <_IngredientUse>[
    _IngredientUse('Yoğurt', 150, 'g'), _IngredientUse('Çilek', 60, 'g'),
  ];
  if (name.contains('bitter')) return const <_IngredientUse>[
    _IngredientUse('Bitter çikolata', 15, 'g'), _IngredientUse('Ceviz', 12, 'g'),
  ];
  if (name.contains('hurma')) return const <_IngredientUse>[
    _IngredientUse('Hurma', 25, 'g'), _IngredientUse('Ceviz', 10, 'g'),
  ];
  if (name.contains('tarcinli yogurt')) return const <_IngredientUse>[
    _IngredientUse('Yoğurt', 150, 'g'),
  ];
  if (name.contains('meyvesi tabagi')) return const <_IngredientUse>[
    _IngredientUse('Elma', 0.5, 'adet'), _IngredientUse('Mandalina', 1, 'adet'),
    _IngredientUse('Armut', 0.5, 'adet'),
  ];
  if (name.contains('findik')) return const <_IngredientUse>[
    _IngredientUse('Fındık', 15, 'g'), _IngredientUse('Mandalina', 1, 'adet'),
  ];
  if (name.contains('kabak cekirdegi')) return const <_IngredientUse>[
    _IngredientUse('Kabak çekirdeği', 15, 'g'), _IngredientUse('Mandalina', 1, 'adet'),
  ];
  if (name.contains('ayran') && name.contains('galeta')) return const <_IngredientUse>[
    _IngredientUse('Ayran', 250, 'ml'), _IngredientUse('Galeta', 25, 'g'),
  ];
  if (name.contains('leblebi')) return const <_IngredientUse>[
    _IngredientUse('Leblebi', 30, 'g'),
  ];
  if (name.contains('sutlac')) return const <_IngredientUse>[
    _IngredientUse('Süt', 180, 'ml'), _IngredientUse('Pirinç', 25, 'g'),
    _IngredientUse('Şeker', 10, 'g'),
  ];
  if (name.contains('patlamis misir')) return const <_IngredientUse>[
    _IngredientUse('Mısır', 25, 'g'), _IngredientUse('Zeytinyağı', 3, 'ml'),
  ];
  if (name.contains('fasulye') && name.contains('zeytinyagli')) return const <_IngredientUse>[
    _IngredientUse('Taze fasulye', 180, 'g'), _IngredientUse('Domates', 70, 'g'),
    _IngredientUse('Soğan', 25, 'g'), _IngredientUse('Zeytinyağı', 8, 'ml'),
    _IngredientUse('Yoğurt', 80, 'g'),
  ];
  if (name.contains('nohut') && name.contains('pilav')) return const <_IngredientUse>[
    _IngredientUse('Nohut', 70, 'g'), _IngredientUse('Pirinç', 50, 'g'),
    _IngredientUse('Soğan', 25, 'g'), _IngredientUse('Domates salçası', 10, 'g'),
  ];
  if ((name.contains('tavuk') || name.contains('hindi')) && !name.contains('makarna') && !name.contains('bezelye') && !name.contains('tavuk haslama') && !name.contains('tavuk sis') && !name.contains('tavuklu patates') && !name.contains('biberli tavuk sote')) return const <_IngredientUse>[
    _IngredientUse('Tavuk göğsü', 140, 'g'), _IngredientUse('Yeşillik', 60, 'g'),
    _IngredientUse('Domates', 70, 'g'), _IngredientUse('Pirinç', 45, 'g'),
    _IngredientUse('Yoğurt', 40, 'g'), _IngredientUse('Kırmızı biber', 25, 'g'),
  ];
  if (name.contains('somon')) return const <_IngredientUse>[
    _IngredientUse('Somon', 140, 'g'), _IngredientUse('Patates', 100, 'g'),
    _IngredientUse('Yeşillik', 50, 'g'), _IngredientUse('Limon', 0.25, 'adet'),
    _IngredientUse('Zeytinyağı', 5, 'ml'),
  ];
  if (name.contains('levrek')) return const <_IngredientUse>[
    _IngredientUse('Levrek', 140, 'g'), _IngredientUse('Patates', 100, 'g'),
    _IngredientUse('Yeşillik', 50, 'g'), _IngredientUse('Limon', 0.25, 'adet'),
    _IngredientUse('Zeytinyağı', 5, 'ml'),
  ];
  if (name.contains('alabalik')) return const <_IngredientUse>[
    _IngredientUse('Alabalık', 140, 'g'), _IngredientUse('Patates', 100, 'g'),
    _IngredientUse('Yeşillik', 50, 'g'), _IngredientUse('Limon', 0.25, 'adet'),
    _IngredientUse('Zeytinyağı', 5, 'ml'),
  ];
  if (name.contains('ton bal')) return const <_IngredientUse>[
    _IngredientUse('Ton balığı', 80, 'g'), _IngredientUse('Yeşillik', 90, 'g'),
    _IngredientUse('Domates', 70, 'g'), _IngredientUse('Salatalık', 60, 'g'),
    _IngredientUse('Limon', 0.25, 'adet'),
  ];
  if (name.contains('makarna') && name.contains('yogurtlu')) return const <_IngredientUse>[
    _IngredientUse('Makarna', 85, 'g'), _IngredientUse('Yoğurt', 100, 'g'),
    _IngredientUse('Sarımsak', 1, 'diş'), _IngredientUse('Domates salçası', 15, 'g'),
    _IngredientUse('Tereyağı', 5, 'g'), _IngredientUse('Pul biber', 1, 'g'),
  ];
  if (name.contains('makarna') && name.contains('kremali') && name.contains('mantar')) return const <_IngredientUse>[
    _IngredientUse('Makarna', 85, 'g'), _IngredientUse('Mantar', 70, 'g'),
    _IngredientUse('Krema', 40, 'ml'), _IngredientUse('Kaşar peyniri', 12, 'g'),
    _IngredientUse('Sarımsak', 1, 'diş'),
  ];
  if (name.contains('makarna') && name.contains('bolonez')) return const <_IngredientUse>[
    _IngredientUse('Makarna', 85, 'g'), _IngredientUse('Dana kıyma', 80, 'g'),
    _IngredientUse('Domates', 100, 'g'), _IngredientUse('Soğan', 25, 'g'),
    _IngredientUse('Domates salçası', 12, 'g'),
  ];
  if (name.contains('makarna') && name.contains('firinda')) return const <_IngredientUse>[
    _IngredientUse('Makarna', 85, 'g'), _IngredientUse('Süt', 60, 'ml'),
    _IngredientUse('Un', 8, 'g'), _IngredientUse('Kaşar peyniri', 25, 'g'),
    _IngredientUse('Tereyağı', 5, 'g'),
  ];
  if (name.contains('makarna') && name.contains('kiymali')) return const <_IngredientUse>[
    _IngredientUse('Makarna', 85, 'g'), _IngredientUse('Dana kıyma', 75, 'g'),
    _IngredientUse('Domates salçası', 18, 'g'), _IngredientUse('Soğan', 25, 'g'),
    _IngredientUse('Domates', 70, 'g'),
  ];
  if (name.contains('makarna') && name.contains('tavuklu') && name.contains('kremali')) return const <_IngredientUse>[
    _IngredientUse('Makarna', 85, 'g'), _IngredientUse('Tavuk göğsü', 90, 'g'),
    _IngredientUse('Krema', 35, 'ml'), _IngredientUse('Mantar', 25, 'g'),
    _IngredientUse('Sarımsak', 1, 'diş'),
  ];
  if (name.contains('makarna') && name.contains('korili')) return const <_IngredientUse>[
    _IngredientUse('Makarna', 85, 'g'), _IngredientUse('Tavuk göğsü', 90, 'g'),
    _IngredientUse('Krema', 30, 'ml'), _IngredientUse('Köri', 2, 'g'),
    _IngredientUse('Kırmızı biber', 30, 'g'),
  ];
  if (name.contains('makarna') && name.contains('salcali')) return const <_IngredientUse>[
    _IngredientUse('Makarna', 85, 'g'), _IngredientUse('Domates salçası', 18, 'g'),
    _IngredientUse('Domates', 80, 'g'), _IngredientUse('Sarımsak', 1, 'diş'),
    _IngredientUse('Tereyağı', 5, 'g'),
  ];
  if (name.contains('makarna')) return const <_IngredientUse>[
    _IngredientUse('Tam buğday makarna', 80, 'g'), _IngredientUse('Domates', 100, 'g'),
    _IngredientUse('Domates salçası', 15, 'g'), _IngredientUse('Kaşar peyniri', 15, 'g'),
    _IngredientUse('Zeytinyağı', 5, 'ml'),
  ];
  if (name.contains('mercimek kofte')) return const <_IngredientUse>[
    _IngredientUse('Kırmızı mercimek', 45, 'g'), _IngredientUse('Bulgur', 35, 'g'),
    _IngredientUse('Soğan', 25, 'g'), _IngredientUse('Maydanoz', 15, 'g'),
    _IngredientUse('Marul', 30, 'g'),
  ];
  if (name.contains('mercimek')) return const <_IngredientUse>[
    _IngredientUse('Kırmızı mercimek', 65, 'g'), _IngredientUse('Soğan', 40, 'g'),
    _IngredientUse('Havuç', 50, 'g'), _IngredientUse('Domates salçası', 10, 'g'),
    _IngredientUse('Zeytinyağı', 5, 'ml'),
  ];
  if (name.contains('etli nohut') && name.contains('pilav')) return const <_IngredientUse>[
    _IngredientUse('Nohut', 70, 'g'), _IngredientUse('Dana kuşbaşı', 70, 'g'),
    _IngredientUse('Pirinç', 45, 'g'), _IngredientUse('Soğan', 25, 'g'),
    _IngredientUse('Domates salçası', 12, 'g'),
  ];
  if (name.contains('etli nohut')) return const <_IngredientUse>[
    _IngredientUse('Nohut', 75, 'g'), _IngredientUse('Dana kuşbaşı', 75, 'g'),
    _IngredientUse('Soğan', 25, 'g'), _IngredientUse('Domates salçası', 12, 'g'),
  ];
  if (name.contains('nohut') && name.contains('bulgur')) return const <_IngredientUse>[
    _IngredientUse('Nohut', 75, 'g'), _IngredientUse('Bulgur', 50, 'g'),
    _IngredientUse('Soğan', 25, 'g'), _IngredientUse('Domates salçası', 12, 'g'),
  ];
  if (name.contains('barbunya')) return const <_IngredientUse>[
    _IngredientUse('Barbunya', 80, 'g'), _IngredientUse('Havuç', 35, 'g'),
    _IngredientUse('Patates', 50, 'g'), _IngredientUse('Soğan', 25, 'g'),
    _IngredientUse('Zeytinyağı', 7, 'ml'),
  ];
  if (name.contains('yesil mercimek')) return const <_IngredientUse>[
    _IngredientUse('Yeşil mercimek', 75, 'g'), _IngredientUse('Soğan', 30, 'g'),
    _IngredientUse('Havuç', 40, 'g'), _IngredientUse('Domates salçası', 12, 'g'),
  ];
  if (name.contains('musakka') || name.contains('karniyarik') || name.contains('patlican kebabi')) return const <_IngredientUse>[
    _IngredientUse('Patlıcan', 180, 'g'), _IngredientUse('Dana kıyma', 85, 'g'),
    _IngredientUse('Domates', 70, 'g'), _IngredientUse('Soğan', 25, 'g'),
    _IngredientUse('Yeşil biber', 20, 'g'),
  ];
  if (name.contains('patates oturtma') || name.contains('kiymali patates')) return const <_IngredientUse>[
    _IngredientUse('Patates', 180, 'g'), _IngredientUse('Dana kıyma', 75, 'g'),
    _IngredientUse('Domates', 60, 'g'), _IngredientUse('Soğan', 25, 'g'),
    _IngredientUse('Domates salçası', 10, 'g'),
  ];
  if (name.contains('tavuklu bezelye')) return const <_IngredientUse>[
    _IngredientUse('Bezelye', 100, 'g'), _IngredientUse('Patates', 50, 'g'),
    _IngredientUse('Havuç', 35, 'g'), _IngredientUse('Soğan', 20, 'g'),
    _IngredientUse('Tavuk göğsü', 75, 'g'),
  ];
  if (name.contains('etli bezelye')) return const <_IngredientUse>[
    _IngredientUse('Bezelye', 100, 'g'), _IngredientUse('Patates', 50, 'g'),
    _IngredientUse('Havuç', 35, 'g'), _IngredientUse('Soğan', 20, 'g'),
    _IngredientUse('Dana kuşbaşı', 75, 'g'),
  ];
  if (name.contains('ispanakli yumurta')) return const <_IngredientUse>[
    _IngredientUse('Ispanak', 120, 'g'), _IngredientUse('Yumurta', 2, 'adet'),
    _IngredientUse('Soğan', 20, 'g'), _IngredientUse('Zeytinyağı', 5, 'ml'),
  ];
  if (name.contains('ispanak')) return const <_IngredientUse>[
    _IngredientUse('Ispanak', 180, 'g'), _IngredientUse('Soğan', 25, 'g'),
    _IngredientUse('Pirinç', 20, 'g'), _IngredientUse('Yoğurt', 80, 'g'),
    _IngredientUse('Zeytinyağı', 6, 'ml'),
  ];
  if (name.contains('pirasa')) return const <_IngredientUse>[
    _IngredientUse('Pırasa', 180, 'g'), _IngredientUse('Havuç', 40, 'g'),
    _IngredientUse('Pirinç', 20, 'g'), _IngredientUse('Limon', 0.15, 'adet'),
    _IngredientUse('Zeytinyağı', 7, 'ml'),
  ];
  if (name.contains('turlu')) return const <_IngredientUse>[
    _IngredientUse('Patlıcan', 50, 'g'), _IngredientUse('Kabak', 60, 'g'),
    _IngredientUse('Patates', 50, 'g'), _IngredientUse('Domates', 60, 'g'),
    _IngredientUse('Yeşil biber', 25, 'g'), _IngredientUse('Soğan', 20, 'g'),
  ];
  if (name.contains('biber dolmasi')) return const <_IngredientUse>[
    _IngredientUse('Dolmalık biber', 1, 'adet'), _IngredientUse('Pirinç', 55, 'g'),
    _IngredientUse('Soğan', 25, 'g'), _IngredientUse('Domates', 35, 'g'),
    _IngredientUse('Zeytinyağı', 7, 'ml'),
  ];
  if (name.contains('lahana sarmasi')) return const <_IngredientUse>[
    _IngredientUse('Lahana', 130, 'g'), _IngredientUse('Pirinç', 45, 'g'),
    _IngredientUse('Dana kıyma', 55, 'g'), _IngredientUse('Soğan', 20, 'g'),
    _IngredientUse('Domates salçası', 8, 'g'),
  ];
  if (name.contains('yaprak sarma')) return const <_IngredientUse>[
    _IngredientUse('Asma yaprağı', 100, 'g'), _IngredientUse('Pirinç', 55, 'g'),
    _IngredientUse('Soğan', 25, 'g'), _IngredientUse('Zeytinyağı', 6, 'ml'),
    _IngredientUse('Yoğurt', 50, 'g'),
  ];
  if (name.contains('mantı')) return const <_IngredientUse>[
    _IngredientUse('Mantı', 160, 'g'), _IngredientUse('Yoğurt', 100, 'g'),
    _IngredientUse('Sarımsak', 1, 'diş'), _IngredientUse('Tereyağı', 8, 'g'),
    _IngredientUse('Domates salçası', 8, 'g'),
  ];
  if (name.contains('yayla corbasi')) return const <_IngredientUse>[
    _IngredientUse('Yoğurt', 100, 'g'), _IngredientUse('Pirinç', 25, 'g'),
    _IngredientUse('Yumurta', 0.25, 'adet'), _IngredientUse('Kaşar peyniri', 15, 'g'),
    _IngredientUse('Tam tahıllı ekmek', 35, 'g'),
  ];
  if (name.contains('tarhana')) return const <_IngredientUse>[
    _IngredientUse('Tarhana', 35, 'g'), _IngredientUse('Süt', 20, 'ml'),
    _IngredientUse('Kaşar peyniri', 15, 'g'), _IngredientUse('Tam tahıllı ekmek', 35, 'g'),
  ];
  if (name.contains('kiymali pide')) return const <_IngredientUse>[
    _IngredientUse('Un', 100, 'g'), _IngredientUse('Dana kıyma', 65, 'g'),
    _IngredientUse('Domates', 35, 'g'), _IngredientUse('Soğan', 20, 'g'),
    _IngredientUse('Yeşil biber', 20, 'g'),
  ];
  if (name.contains('kasarli pide')) return const <_IngredientUse>[
    _IngredientUse('Un', 100, 'g'), _IngredientUse('Kaşar peyniri', 65, 'g'),
    _IngredientUse('Domates', 25, 'g'), _IngredientUse('Yeşil biber', 15, 'g'),
  ];
  if (name.contains('tavuk sis')) return const <_IngredientUse>[
    _IngredientUse('Tavuk göğsü', 150, 'g'), _IngredientUse('Bulgur', 50, 'g'),
    _IngredientUse('Yeşil biber', 25, 'g'), _IngredientUse('Soğan', 20, 'g'),
    _IngredientUse('Yoğurt', 40, 'g'),
  ];
  if (name.contains('zeytinyagli enginar')) return const <_IngredientUse>[
    _IngredientUse('Enginar', 1, 'adet'), _IngredientUse('Bezelye', 35, 'g'),
    _IngredientUse('Havuç', 35, 'g'), _IngredientUse('Patates', 30, 'g'),
    _IngredientUse('Zeytinyağı', 7, 'ml'), _IngredientUse('Dereotu', 3, 'g'),
  ];
  if (name.contains('karnabahar')) return const <_IngredientUse>[
    _IngredientUse('Karnabahar', 180, 'g'), _IngredientUse('Dana kıyma', 65, 'g'),
    _IngredientUse('Soğan', 20, 'g'), _IngredientUse('Domates salçası', 10, 'g'),
  ];
  if (name.contains('hunkar begendi')) return const <_IngredientUse>[
    _IngredientUse('Dana kuşbaşı', 110, 'g'), _IngredientUse('Patlıcan', 140, 'g'),
    _IngredientUse('Süt', 40, 'ml'), _IngredientUse('Kaşar peyniri', 20, 'g'),
    _IngredientUse('Un', 8, 'g'),
  ];
  if (name.contains('imam bayildi')) return const <_IngredientUse>[
    _IngredientUse('Patlıcan', 180, 'g'), _IngredientUse('Soğan', 40, 'g'),
    _IngredientUse('Domates', 80, 'g'), _IngredientUse('Sarımsak', 1, 'diş'),
    _IngredientUse('Zeytinyağı', 10, 'ml'),
  ];
  if (name.contains('tavuk haslama') || name.contains('tavuklu patates')) return const <_IngredientUse>[
    _IngredientUse('Tavuk göğsü', 120, 'g'), _IngredientUse('Patates', 90, 'g'),
    _IngredientUse('Havuç', 45, 'g'), _IngredientUse('Soğan', 20, 'g'),
  ];
  if (name.contains('etli patlican kebabi')) return const <_IngredientUse>[
    _IngredientUse('Dana kuşbaşı', 120, 'g'), _IngredientUse('Patlıcan', 120, 'g'),
    _IngredientUse('Domates', 50, 'g'), _IngredientUse('Yeşil biber', 20, 'g'),
  ];
  if (name.contains('kiymali pirasa')) return const <_IngredientUse>[
    _IngredientUse('Pırasa', 150, 'g'), _IngredientUse('Dana kıyma', 60, 'g'),
    _IngredientUse('Havuç', 40, 'g'), _IngredientUse('Pirinç', 15, 'g'),
  ];
  if (name.contains('etli taze fasulye')) return const <_IngredientUse>[
    _IngredientUse('Taze fasulye', 170, 'g'), _IngredientUse('Dana kuşbaşı', 70, 'g'),
    _IngredientUse('Domates', 50, 'g'), _IngredientUse('Soğan', 20, 'g'),
  ];
  if (name.contains('biberli tavuk sote')) return const <_IngredientUse>[
    _IngredientUse('Tavuk göğsü', 140, 'g'), _IngredientUse('Kırmızı biber', 45, 'g'),
    _IngredientUse('Yeşil biber', 35, 'g'), _IngredientUse('Soğan', 25, 'g'),
  ];
  if (name.contains('nohut') || name.contains('humus')) return const <_IngredientUse>[
    _IngredientUse('Nohut', 75, 'g'), _IngredientUse('Domates', 60, 'g'),
    _IngredientUse('Soğan', 25, 'g'), _IngredientUse('Zeytinyağı', 5, 'ml'),
  ];
  if (name.contains('kuru fasulye')) return const <_IngredientUse>[
    _IngredientUse('Kuru fasulye', 75, 'g'), _IngredientUse('Soğan', 35, 'g'),
    _IngredientUse('Domates salçası', 12, 'g'), _IngredientUse('Pirinç', 45, 'g'),
  ];
  if (name.contains('izmir kofte') || (name.contains('kofte') && name.contains('patates'))) return const <_IngredientUse>[
    _IngredientUse('Dana kıyma', 120, 'g'), _IngredientUse('Patates', 100, 'g'),
    _IngredientUse('Domates', 70, 'g'), _IngredientUse('Soğan', 25, 'g'),
  ];
  if (name.contains('kofte') || name.contains('kiyma') || name.contains('etli') || name.contains('et sote')) return const <_IngredientUse>[
    _IngredientUse('Dana kıyma', 120, 'g'), _IngredientUse('Bulgur', 45, 'g'),
    _IngredientUse('Soğan', 35, 'g'), _IngredientUse('Domates', 70, 'g'),
    _IngredientUse('Yeşillik', 40, 'g'),
  ];
  if (food.category == 'Ara Öğün') return const <_IngredientUse>[
    _IngredientUse('Yoğurt', 100, 'g'), _IngredientUse('Elma', 0.5, 'adet'),
    _IngredientUse('Ceviz', 10, 'g'),
  ];
  if (food.category == 'Kahvaltı') return const <_IngredientUse>[
    _IngredientUse('Yumurta', 1, 'adet'), _IngredientUse('Beyaz peynir', 25, 'g'),
    _IngredientUse('Domates', 60, 'g'), _IngredientUse('Salatalık', 50, 'g'),
    _IngredientUse('Tam tahıllı ekmek', 35, 'g'),
  ];
  if (name.contains('salata')) return const <_IngredientUse>[
    _IngredientUse('Yeşillik', 90, 'g'), _IngredientUse('Domates', 80, 'g'),
    _IngredientUse('Salatalık', 60, 'g'), _IngredientUse('Beyaz peynir', 20, 'g'),
    _IngredientUse('Zeytinyağı', 5, 'ml'),
  ];
  return const <_IngredientUse>[
    _IngredientUse('Patates', 100, 'g'), _IngredientUse('Havuç', 50, 'g'),
    _IngredientUse('Yoğurt', 60, 'g'), _IngredientUse('Zeytinyağı', 5, 'ml'),
  ];
}

List<Widget> _sortedBasketRows(
  Map<String, _BasketLine> basket, {
  required bool alreadyAtHome,
  required ValueChanged<String> onToggle,
}) {
  final List<MapEntry<String, _BasketLine>> rows = basket.entries.toList()
    ..sort((MapEntry<String, _BasketLine> a, MapEntry<String, _BasketLine> b) => a.key.compareTo(b.key));

  return rows.map((MapEntry<String, _BasketLine> entry) {
    final double amount = entry.value.amount;
    final String formatted = amount == amount.roundToDouble()
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(1);

    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: alreadyAtHome ? paleGreen : paper,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: alreadyAtHome ? green : line),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  entry.key,
                  style: TextStyle(
                    color: alreadyAtHome ? muted : ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    decoration: alreadyAtHome ? TextDecoration.lineThrough : TextDecoration.none,
                  ),
                ),
                if (alreadyAtHome)
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Text(
                      'Evde var · alışverişten çıkarıldı',
                      style: TextStyle(color: forest, fontSize: 9, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Text(
            '$formatted ${entry.value.unit}',
            style: const TextStyle(color: muted, fontSize: 10),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => onToggle(entry.key),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              decoration: BoxDecoration(
                color: alreadyAtHome ? forest : cream,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: alreadyAtHome ? forest : line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    alreadyAtHome ? Icons.add_shopping_cart_rounded : Icons.home_outlined,
                    size: 13,
                    color: alreadyAtHome ? Colors.white : forest,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    alreadyAtHome ? 'Listeye ekle' : 'Evde var',
                    style: TextStyle(
                      color: alreadyAtHome ? Colors.white : forest,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }).toList();
}

class _OnlineMarketPlatform {
  final String name;
  final String description;
  final String url;
  final Color brandColor;
  final IconData icon;

  const _OnlineMarketPlatform({
    required this.name,
    required this.description,
    required this.url,
    required this.brandColor,
    required this.icon,
  });
}

const List<_OnlineMarketPlatform> _onlineMarketPlatforms = <_OnlineMarketPlatform>[
  _OnlineMarketPlatform(
    name: 'Yemeksepeti Market',
    description: 'Adresine hizmet veren market ve mahalle mağazalarını aç.',
    url: 'https://www.yemeksepeti.com/',
    brandColor: Color(0xFFE83D55),
    icon: Icons.shopping_basket_outlined,
  ),
  _OnlineMarketPlatform(
    name: 'Getir',
    description: 'Getir Market ve GetirBüyük alışveriş seçeneklerini aç.',
    url: 'https://getir.com/',
    brandColor: Color(0xFF5D3EBC),
    icon: Icons.local_mall_outlined,
  ),
  _OnlineMarketPlatform(
    name: 'Trendyol Go',
    description: 'Hızlı Market üzerinden uygun mağazaları ve ürünleri gör.',
    url: 'https://www.trendyol.com/s/hizli-market',
    brandColor: Color(0xFFF27A1A),
    icon: Icons.delivery_dining_outlined,
  ),
];

const String _officialMarketPriceUrl = 'https://neredeucuz.com.tr/fiyat';


// ============================================================
// CANLI MARKET FİYAT AKIŞI
// prices.json yalnızca doğrulanmış ve güncel kayıtları karşılaştırmaya alır.
// ============================================================

class _MarketFeedPrice {
  final String productKey;
  final String retailer;
  final String sourceId;
  final String name;
  final String quantity;
  final double? regularPrice;
  final double? displayedPrice;
  final double? loyaltyPrice;
  final String availability;
  final String? sourceStatus;
  final DateTime? observedAt;
  final String? region;
  final String? priceNote;

  const _MarketFeedPrice({
    required this.productKey,
    required this.retailer,
    required this.sourceId,
    required this.name,
    required this.quantity,
    required this.regularPrice,
    required this.displayedPrice,
    required this.loyaltyPrice,
    required this.availability,
    required this.sourceStatus,
    required this.observedAt,
    required this.region,
    required this.priceNote,
  });

  factory _MarketFeedPrice.fromJson(
    Map<String, dynamic> json,
    Map<String, String> sourceStatuses,
  ) {
    double? numberValue(dynamic value) {
      if (value is num) return value.toDouble();
      if (value is String) {
        return double.tryParse(value.replaceAll(',', '.'));
      }
      return null;
    }

    final String sourceId = json['sourceId']?.toString() ?? '';
    return _MarketFeedPrice(
      productKey: json['productKey']?.toString() ?? '',
      retailer: json['retailer']?.toString() ?? '',
      sourceId: sourceId,
      name: json['name']?.toString() ?? '',
      quantity: json['quantity']?.toString() ?? '',
      regularPrice: numberValue(json['regularPrice']),
      displayedPrice: numberValue(json['displayedPrice']),
      loyaltyPrice: numberValue(json['loyaltyPrice']),
      availability: json['availability']?.toString() ?? 'unknown',
      sourceStatus: sourceStatuses[sourceId],
      observedAt: DateTime.tryParse(json['observedAt']?.toString() ?? ''),
      region: json['region']?.toString(),
      priceNote: json['priceNote']?.toString(),
    );
  }

  // Eski kayıtlar, fiyatı bugün yeniden doğrulanmış gibi gösterilmez.
  bool get isCurrent {
    if (availability != 'page_price_visible' || sourceStatus != 'ok') {
      return false;
    }
    final DateTime? date = observedAt;
    if (date == null) return false;
    final Duration age = DateTime.now().toUtc().difference(date.toUtc());
    return !age.isNegative && age <= const Duration(days: 3);
  }

  double? get price {
    final double? displayed = displayedPrice;
    if (displayed != null && displayed > 0) return displayed;
    final double? loyalty = loyaltyPrice;
    if (loyalty != null && loyalty > 0) return loyalty;
    final double? regular = regularPrice;
    if (regular != null && regular > 0) return regular;
    return null;
  }
}

String? _productKeyForIngredient(String ingredientName) {
  final String normalized = _normalizeText(ingredientName);

  // Önce özel türleri ele: salça domatesle, yeşil mercimek kırmızı mercimekle karışmasın.
  if (normalized.contains('domates salcasi')) return 'salca';
  if (normalized.contains('pirinc unu') || normalized.contains('pirinc patlagi')) {
    return null;
  }
  if (normalized.contains('tam bugday makarna')) return null;

  if (normalized.contains('beyaz peynir')) return 'peynir';
  if (normalized.contains('peynir')) return 'peynir';
  if (normalized.contains('tavuk gogsu') || normalized.contains('tavuk fileto')) return 'tavuk_gogsu';
  if (normalized.contains('yumurta')) return 'yumurta';
  if (normalized == 'havuc') return 'havuc';
  if (normalized.contains('barbunya')) return 'barbunya';
  if (normalized == 'somon') return 'somon';
  if (normalized.contains('nohut')) return 'nohut_1kg';
  if (normalized.contains('kirmizi mercimek')) return 'kirmizi_mercimek_1kg';
  if (normalized.contains('yesil mercimek')) return null;
  if (RegExp(r'(^|[^a-z0-9])pirinc([^a-z0-9]|$)').hasMatch(normalized)) {
    return 'pirinc_1kg';
  }
  if (normalized.contains('makarna')) return 'makarna_500g';
  if (normalized.contains('yogurt')) return 'yogurt_1500g';

  // Neredeucuz'un herkese açık ürün/kategori sayfalarındaki diğer temel malzemeler.
  if (normalized.contains('sut')) return 'sut';
  if (normalized.contains('aycicek yagi')) return 'aycicek_yagi';
  if (normalized.contains('zeytinyagi')) return 'zeytinyagi';
  if (normalized == 'domates' || normalized.startsWith('domates ')) return 'domates';
  if (normalized.contains('patates')) return 'patates';
  if (normalized.contains('sogan')) return 'sogan';
  if (normalized.contains('zeytin')) return 'zeytin';
  if (normalized.contains('tereyagi')) return 'tereyagi';
  if (normalized.contains('bal') && !normalized.contains('balik')) return 'bal';
  if (normalized == 'un' || normalized.endsWith(' unu')) return 'un';
  if (normalized.contains('ayran')) return 'ayran';
  if (normalized == 'muz') return 'muz';
  if (normalized == 'elma') return 'elma';
  if (normalized == 'limon') return 'limon';
  if (normalized == 'findik') return 'findik';
  if (normalized == 'seker' || normalized.contains('toz seker')) return 'seker';
  if (normalized == 'bulgur') return 'bulgur';
  if (normalized.contains('kuru fasulye')) return 'kuru_fasulye';
  return null;
}

double? _packageSizeInIngredientUnit(String packageQuantity, String ingredientUnit) {
  final String cleaned = packageQuantity.trim();
  final RegExpMatch? multi = RegExp(
    r'(\d+(?:[.,]\d+)?)\s*[x×]\s*(\d+(?:[.,]\d+)?)\s*(kg|g|gr|lt|l|ml|adet)',
    caseSensitive: false,
  ).firstMatch(cleaned);
  final RegExpMatch? match = multi ?? RegExp(
    r'(\d+(?:[.,]\d+)?)\s*(kg|g|gr|lt|l|ml|adet)',
    caseSensitive: false,
  ).firstMatch(cleaned);
  if (match == null) return null;

  double amount;
  String unit;
  if (multi != null) {
    final double count = double.tryParse(multi.group(1)!.replaceAll(',', '.')) ?? 0;
    final double each = double.tryParse(multi.group(2)!.replaceAll(',', '.')) ?? 0;
    amount = count * each;
    unit = multi.group(3)!.toLowerCase();
  } else {
    amount = double.tryParse(match.group(1)!.replaceAll(',', '.')) ?? 0;
    unit = match.group(2)!.toLowerCase();
  }
  if (amount <= 0) return null;

  final String target = ingredientUnit.toLowerCase().trim();
  if (target == 'g' || target == 'gr') {
    if (unit == 'kg') return amount * 1000;
    if (unit == 'g' || unit == 'gr') return amount;
  }
  if (target == 'kg') {
    if (unit == 'kg') return amount;
    if (unit == 'g' || unit == 'gr') return amount / 1000;
  }
  if (target == 'ml') {
    if (unit == 'l' || unit == 'lt') return amount * 1000;
    if (unit == 'ml') return amount;
  }
  if (target == 'l' || target == 'lt') {
    if (unit == 'l' || unit == 'lt') return amount;
    if (unit == 'ml') return amount / 1000;
  }
  if (target == 'adet' && unit == 'adet') return amount;
  return null;
}

class MarketCompareScreen extends StatefulWidget {
  final List<PlannedMeal> weeklyMeals;
  final List<String> selectedStores;
  final int householdCount;
  final int weeklyBudget;

  const MarketCompareScreen({
    super.key,
    required this.weeklyMeals,
    this.selectedStores = const <String>[],
    this.householdCount = 1,
    this.weeklyBudget = 1800,
  });

  @override
  State<MarketCompareScreen> createState() => _MarketCompareScreenState();
}

class _MarketCompareScreenState extends State<MarketCompareScreen> {
  // Market names supported by the official public price feed.
  // Kept in this State class because the shopping-screen filters use it.
  static const Set<String> _officialMarketPriceRetailers = <String>{
    'BİM',
    'A101',
    'ŞOK',
    'Migros',
    'CarrefourSA',
    'Tarım Kredi',
    'Hakmar',
  };
  static const String _itemsAtHomePreferenceKey = 'ispanak_market_items_at_home';
  static const String _priceFeedUrl = String.fromEnvironment(
    'ISPANAK_PRICE_FEED_URL',
    defaultValue: 'https://raw.githubusercontent.com/halitatalaay/ispanak-price-feed/main/data/prices.json',
  );

  final Set<String> _itemsAtHome = <String>{};
  List<_MarketFeedPrice> _priceItems = <_MarketFeedPrice>[];
  Map<String, String> _priceSourceStatuses = <String, String>{};
  DateTime? _priceFeedUpdatedAt;
  bool _priceLoading = false;
  bool _priceFeedLoaded = false;
  String? _priceLoadError;

  @override
  void initState() {
    super.initState();
    _loadItemsAtHome();
    _loadPriceFeed();
  }

  Future<void> _loadPriceFeed() async {
    if (!mounted) return;
    setState(() {
      _priceLoading = true;
      _priceLoadError = null;
    });

    try {
      final Uri baseUri = Uri.parse(_priceFeedUrl);
      // Tek kullanımlık sorgu parametresi, tarayıcı/CDN önbelleğinde eski JSON kalmasını azaltır.
      // İstek yalnızca CORS izinli Accept başlığını gönderir; gereksiz OPTIONS preflight oluşturmaz.
      final Uri requestUri = baseUri.replace(
        queryParameters: <String, String>{
          ...baseUri.queryParameters,
          'v': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );
      final http.Response response = await http
          .get(
            requestUri,
            headers: const <String, String>{
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Fiyat dosyası alınamadı (HTTP ${response.statusCode}).');
      }

      final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const FormatException('Fiyat dosyasının JSON biçimi beklenenden farklı.');
      }

      final Map<String, dynamic> root = Map<String, dynamic>.from(decoded);
      final Map<String, String> statuses = <String, String>{};
      final dynamic rawSources = root['sources'];
      if (rawSources is List) {
        for (final dynamic row in rawSources) {
          if (row is Map) {
            final Map<String, dynamic> source = Map<String, dynamic>.from(row);
            final String id = source['sourceId']?.toString() ?? '';
            if (id.isNotEmpty) {
              statuses[id] = source['status']?.toString() ?? 'unknown';
            }
          }
        }
      }

      final List<_MarketFeedPrice> parsedItems = <_MarketFeedPrice>[];
      final dynamic rawItems = root['items'];
      if (rawItems is List) {
        for (final dynamic row in rawItems) {
          if (row is Map) {
            parsedItems.add(
              _MarketFeedPrice.fromJson(
                Map<String, dynamic>.from(row),
                statuses,
              ),
            );
          }
        }
      }

      final DateTime? updatedAt =
          DateTime.tryParse(root['updatedAt']?.toString() ?? '');

      if (!mounted) return;
      setState(() {
        _priceItems = parsedItems;
        _priceSourceStatuses = statuses;
        _priceFeedUpdatedAt = updatedAt;
        _priceFeedLoaded = true;
        _priceLoading = false;
        _priceLoadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _priceFeedLoaded = true;
        _priceLoading = false;
        _priceLoadError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String _formatPriceDate(DateTime? date) {
    if (date == null) return 'Tarih bilgisi yok';
    final DateTime local = date.toLocal();
    final String day = local.day.toString().padLeft(2, '0');
    final String month = local.month.toString().padLeft(2, '0');
    final String hour = local.hour.toString().padLeft(2, '0');
    final String minute = local.minute.toString().padLeft(2, '0');
    return '$day.$month.${local.year} $hour:$minute';
  }

  String _optionalPriceNote(String? value) {
    if (value == null || value.trim().isEmpty) return '';
    return ' · ${value.trim()}';
  }

  Future<void> _loadItemsAtHome() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<String> saved = prefs.getStringList(_itemsAtHomePreferenceKey) ?? <String>[];
      if (!mounted) return;
      setState(() {
        _itemsAtHome
          ..clear()
          ..addAll(saved);
      });
    } catch (_) {
      // Alışveriş listesi bu oturumda çalışmaya devam eder.
    }
  }

  Future<void> _toggleItemAtHome(String name) async {
    setState(() {
      if (_itemsAtHome.contains(name)) {
        _itemsAtHome.remove(name);
      } else {
        _itemsAtHome.add(name);
      }
    });

    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_itemsAtHomePreferenceKey, _itemsAtHome.toList());
    } catch (_) {
      // Kaydetme başarısız olsa bile seçim mevcut ekranda uygulanır.
    }
  }

  Future<void> _openOnlinePlatform(_OnlineMarketPlatform platform) async {
    final Uri uri = Uri.parse(platform.url);
    try {
      final bool opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${platform.name} açılamadı. Bağlantıyı tarayıcıda deneyebilirsin.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${platform.name} bağlantısı açılamadı.')),
        );
      }
    }
  }

  String _formatBasketLine(_BasketLine line) {
    final String amount = line.amount == line.amount.roundToDouble()
        ? line.amount.toStringAsFixed(0)
        : line.amount.toStringAsFixed(1);
    return '$amount ${line.unit}';
  }

  Future<void> _copyShoppingList(Map<String, _BasketLine> items) async {
    if (items.isEmpty) return;
    final List<String> lines = <String>[
      'ıspanak · Haftalık alışveriş listesi',
      'Kişi sayısı: ${widget.householdCount}',
      '',
      ...items.entries.map((MapEntry<String, _BasketLine> entry) =>
          '• ${entry.key}: ${_formatBasketLine(entry.value)}'),
    ];

    try {
      await Clipboard.setData(ClipboardData(text: lines.join('\n')));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Alışveriş listesi panoya kopyalandı.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Liste kopyalanamadı; ürünleri ekrandan görüntüleyebilirsin.')),
      );
    }
  }


  Widget _buildLivePriceComparison(
    Map<String, _BasketLine> toBuy,
  ) {
    final List<String> comparisonRetailers =
        _officialMarketPriceRetailers.toList()..sort();
    final Map<String, Map<String, _MarketFeedPrice>> byRetailer =
        <String, Map<String, _MarketFeedPrice>>{
      for (final String retailer in comparisonRetailers)
        retailer: <String, _MarketFeedPrice>{},
    };
    final Map<String, List<MapEntry<String, _BasketLine>>> basketLinesByProduct =
        <String, List<MapEntry<String, _BasketLine>>>{};
    final Map<String, String> productLabels = <String, String>{};
    final List<MapEntry<String, _BasketLine>> unmatchedIngredients =
        <MapEntry<String, _BasketLine>>[];
    final Map<String, _MarketFeedPrice> staleBySource =
        <String, _MarketFeedPrice>{};

    for (final MapEntry<String, _BasketLine> entry in toBuy.entries) {
      final String? productKey = _productKeyForIngredient(entry.key);
      if (productKey == null) {
        unmatchedIngredients.add(entry);
        continue;
      }
      basketLinesByProduct.putIfAbsent(
        productKey,
        () => <MapEntry<String, _BasketLine>>[],
      ).add(entry);
      productLabels.putIfAbsent(productKey, () => entry.key);
    }

    double? requiredAmountCost(
      _MarketFeedPrice item,
      String productKey,
    ) {
      final double? packagePrice = item.price;
      final List<MapEntry<String, _BasketLine>>? lines =
          basketLinesByProduct[productKey];
      if (packagePrice == null || lines == null || lines.isEmpty) return null;
      double total = 0;
      for (final MapEntry<String, _BasketLine> line in lines) {
        final double? packageSize = _packageSizeInIngredientUnit(
          item.quantity,
          line.value.unit,
        );
        if (packageSize == null || packageSize <= 0) return null;
        // Sepette tarifte gereken gramaj değil, satın alınması gereken tam paket sayısı ücretlendirilir.
        // Aynı ürün birden fazla tarifte geçiyorsa ihtiyaç miktarları önce toplanır.
        final double requiredAmount = lines.fold<double>(
          0,
          (double sum, MapEntry<String, _BasketLine> row) => sum + row.value.amount,
        );
        final int packageCount = (requiredAmount / packageSize).ceil();
        total = packageCount * packagePrice;
        break;
      }
      return total;
    }

    String purchasePlanLabel(_MarketFeedPrice item, String productKey) {
      final List<MapEntry<String, _BasketLine>> lines =
          basketLinesByProduct[productKey] ?? <MapEntry<String, _BasketLine>>[];
      if (item.price == null || lines.isEmpty) return '';
      final double? packageSize =
          _packageSizeInIngredientUnit(item.quantity, lines.first.value.unit);
      if (packageSize == null || packageSize <= 0) return '';
      final double requiredAmount = lines.fold<double>(
        0,
        (double sum, MapEntry<String, _BasketLine> row) => sum + row.value.amount,
      );
      final int packageCount = (requiredAmount / packageSize).ceil();
      return 'Satın alınacak: $packageCount × ${item.quantity}';
    }

    bool isCompatibleProductVariant(_MarketFeedPrice item, String productKey) {
      final List<MapEntry<String, _BasketLine>> lines =
          basketLinesByProduct[productKey] ?? <MapEntry<String, _BasketLine>>[];
      final bool wantsWhiteCheese = lines.any(
        (line) => _normalizeText(line.key).contains('beyaz peynir'),
      );
      if (wantsWhiteCheese) {
        final String productName = _normalizeText(item.name);
        return productName.contains('beyaz peynir') &&
            !productName.contains('taze peynir');
      }
      return true;
    }

    String formatTl(double value) =>
        '${value.toStringAsFixed(2).replaceAll('.', ',')} TL';

    String unitPriceLabel(_MarketFeedPrice item, String productKey) {
      final List<MapEntry<String, _BasketLine>> lines =
          basketLinesByProduct[productKey] ?? <MapEntry<String, _BasketLine>>[];
      if (item.price == null || lines.isEmpty) return '';
      final String unit = lines.first.value.unit.toLowerCase().trim();
      final double? packageSize =
          _packageSizeInIngredientUnit(item.quantity, unit);
      if (packageSize == null || packageSize <= 0) return '';
      double unitPrice = item.price! / packageSize;
      String suffix;
      if (unit == 'g' || unit == 'gr') {
        unitPrice *= 1000;
        suffix = 'kg başına';
      } else if (unit == 'kg') {
        suffix = 'kg başına';
      } else if (unit == 'ml') {
        unitPrice *= 1000;
        suffix = 'litre başına';
      } else if (unit == 'l' || unit == 'lt') {
        suffix = 'litre başına';
      } else if (unit == 'adet') {
        suffix = 'adet başına';
      } else {
        suffix = '${lines.first.value.unit} başına';
      }
      return '${formatTl(unitPrice)} / $suffix';
    }

    // Her mağaza için aynı sepetteki ürün anahtarları aranır.
    // Aynı mağazada bir anahtara birden çok sayfa düşerse gereken miktar
    // maliyeti en düşük olan doğrulanmış kayıt seçilir.
    for (final _MarketFeedPrice item in _priceItems) {
      if (item.isCurrent && item.price != null &&
          byRetailer.containsKey(item.retailer) &&
          basketLinesByProduct.containsKey(item.productKey) &&
          isCompatibleProductVariant(item, item.productKey)) {
        final double? candidateCost =
            requiredAmountCost(item, item.productKey);
        if (candidateCost == null) continue;
        final _MarketFeedPrice? existing =
            byRetailer[item.retailer]![item.productKey];
        final double? existingCost = existing == null
            ? null
            : requiredAmountCost(existing, item.productKey);
        if (existing == null ||
            existingCost == null ||
            candidateCost < existingCost) {
          byRetailer[item.retailer]![item.productKey] = item;
        }
      } else if (item.price != null &&
          item.availability == 'stale_last_success' &&
          basketLinesByProduct.containsKey(item.productKey)) {
        staleBySource[item.sourceId] = item;
      }
    }

    // Yalnızca yedi marketin tamamında fiyatı bulunan ürünler adil
    // karşılaştırmaya girer. Bir markette eksik olan ürün tüm market
    // sıralamasından çıkarılır ve aşağıdaki eksikler bölümünde gösterilir.
    final Set<String> commonProductKeys =
        basketLinesByProduct.keys.toSet();
    for (final String retailer in comparisonRetailers) {
      commonProductKeys.retainWhere(
        (String key) => byRetailer[retailer]!.containsKey(key),
      );
    }

    final List<MapEntry<String, double>> fairRetailerTotals =
        <MapEntry<String, double>>[];
    if (commonProductKeys.isNotEmpty) {
      for (final String retailer in comparisonRetailers) {
        double total = 0;
        bool complete = true;
        for (final String productKey in commonProductKeys) {
          final _MarketFeedPrice? item = byRetailer[retailer]![productKey];
          final double? itemCost = item == null
              ? null
              : requiredAmountCost(item, productKey);
          if (itemCost == null) {
            complete = false;
            break;
          }
          total += itemCost;
        }
        if (complete) {
          fairRetailerTotals.add(MapEntry<String, double>(retailer, total));
        }
      }
    }
    fairRetailerTotals.sort(
      (MapEntry<String, double> a, MapEntry<String, double> b) =>
          a.value.compareTo(b.value),
    );

    final int successfulSources =
        _priceSourceStatuses.values.where((status) => status == 'ok').length;
    final int failedSources =
        _priceSourceStatuses.values.where((status) => status == 'failed').length;
    final List<String> orderedCommonKeys = commonProductKeys.toList()
      ..sort((String a, String b) =>
          (productLabels[a] ?? a).compareTo(productLabels[b] ?? b));
    final List<String> notCommonKeys = basketLinesByProduct.keys
        .where((String key) => !commonProductKeys.contains(key))
        .toList()
      ..sort((String a, String b) =>
          (productLabels[a] ?? a).compareTo(productLabels[b] ?? b));

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: paleGreen,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.price_check_rounded,
                  color: forest,
                  size: 23,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'ıspanak market karşılaştırması',
                      style: TextStyle(
                        color: ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Neredeucuz günlük fiyat akışından',
                      style: TextStyle(
                        color: muted,
                        fontSize: 9,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Fiyatları yenile',
                onPressed: _priceLoading ? null : _loadPriceFeed,
                icon: _priceLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: forest,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded, color: forest),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_priceLoading && !_priceFeedLoaded)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 15),
              child: Center(child: CircularProgressIndicator(color: forest)),
            )
          else if (_priceLoadError != null && _priceItems.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5DF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Fiyat akışı şu anda alınamadı: $_priceLoadError',
                    style: const TextStyle(color: ink, fontSize: 10, height: 1.45),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _loadPriceFeed,
                    icon: const Icon(Icons.refresh_rounded, size: 15),
                    label: const Text('Tekrar dene'),
                  ),
                ],
              ),
            )
          else ...<Widget>[
            if (_priceFeedUpdatedAt != null)
              Text(
                'Son bot güncellemesi: ${_formatPriceDate(_priceFeedUpdatedAt)}',
                style: const TextStyle(
                  color: muted,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (_priceSourceStatuses.isNotEmpty) ...<Widget>[
              const SizedBox(height: 5),
              Text(
                '$successfulSources kaynak başarılı · $failedSources kaynak başarısız',
                style: const TextStyle(color: muted, fontSize: 9),
              ),
            ],
            const SizedBox(height: 12),
            if (toBuy.isEmpty)
              const Text(
                'Alınacak ürün yok. Evde olanlar karşılaştırmaya dahil edilmez.',
                style: TextStyle(color: muted, fontSize: 11, height: 1.45),
              )
            else ...<Widget>[
              Text(
                '${commonProductKeys.length} ortak ürün · ${comparisonRetailers.length} market birlikte karşılaştırılıyor',
                style: const TextStyle(
                  color: ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (commonProductKeys.isEmpty)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF5DF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Şu an yedi marketin tamamında fiyatı bulunan ortak ürün yok. Bu yüzden adil toplam sıralaması oluşturulmadı. Fiyatı eksik ürünler aşağıda listeleniyor.',
                    style: TextStyle(color: ink, fontSize: 10, height: 1.5),
                  ),
                )
              else ...<Widget>[
                const SizedBox(height: 5),
                const Text(
                  'Her ürünün en düşük birim fiyatı',
                  style: TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w800),
                ),
                ...orderedCommonKeys.map((String productKey) {
                  final MapEntry<String, _BasketLine> firstLine =
                      basketLinesByProduct[productKey]!.first;
                  final List<MapEntry<String, _MarketFeedPrice>> prices =
                      <MapEntry<String, _MarketFeedPrice>>[
                    for (final String retailer in comparisonRetailers)
                      MapEntry<String, _MarketFeedPrice>(
                        retailer,
                        byRetailer[retailer]![productKey]!,
                      ),
                  ];
                  prices.sort((a, b) {
                    final double aCost = requiredAmountCost(a.value, productKey)!;
                    final double bCost = requiredAmountCost(b.value, productKey)!;
                    return aCost.compareTo(bCost);
                  });
                  final _MarketFeedPrice cheapestItem = prices.first.value;
                  final String needed = basketLinesByProduct[productKey]!
                      .map((line) => _formatBasketLine(line.value))
                      .join(' + ');
                  final String unitLabel = unitPriceLabel(cheapestItem, productKey);
                  return Container(
                    margin: const EdgeInsets.only(top: 7),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: paleGreen,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFD5E2D7)),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(Icons.check_circle_rounded, color: forest, size: 17),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                productLabels[productKey] ?? firstLine.key,
                                style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w900),
                              ),
                              Text(
                                'Sepet ihtiyacı: $needed',
                                style: const TextStyle(color: muted, fontSize: 9),
                              ),
                              Text(
                                'En ucuz: ${prices.first.key} · ${formatTl(cheapestItem.price!)} / ${cheapestItem.quantity}',
                                style: const TextStyle(color: forest, fontSize: 10, fontWeight: FontWeight.w900),
                              ),
                              Text(
                                purchasePlanLabel(cheapestItem, productKey),
                                style: const TextStyle(color: ink, fontSize: 9, fontWeight: FontWeight.w800),
                              ),
                              if (unitLabel.isNotEmpty)
                                Text(
                                  unitLabel,
                                  style: const TextStyle(color: muted, fontSize: 9),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 14),
                const Text(
                  'Aynı ürünlerden adil market sıralaması',
                  style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 3),
                Text(
                  'Her markette tarif ihtiyacını karşılayan tam paket sayısı ve gerçek paket fiyatı hesaplandı.',
                  style: const TextStyle(color: muted, fontSize: 9, height: 1.4),
                ),
                ...fairRetailerTotals.asMap().entries.map((indexed) {
                  final int index = indexed.key;
                  final MapEntry<String, double> total = indexed.value;
                  final bool cheapest = index == 0;
                  return Container(
                    margin: const EdgeInsets.only(top: 7),
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                    decoration: BoxDecoration(
                      color: cheapest ? paleGreen : cream,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: cheapest ? green : line),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '${index + 1}. ${total.key}',
                                style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w900),
                              ),
                              Text(
                                '${commonProductKeys.length} ortak ürünün aynı miktardaki maliyeti',
                                style: const TextStyle(color: muted, fontSize: 9),
                              ),
                            ],
                          ),
                        ),
                        if (cheapest)
                          const Padding(
                            padding: EdgeInsets.only(right: 7),
                            child: Text(
                              'En düşük',
                              style: TextStyle(color: forest, fontSize: 9, fontWeight: FontWeight.w900),
                            ),
                          ),
                        Text(
                          formatTl(total.value),
                          style: const TextStyle(color: forest, fontSize: 14, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 7),
                const Text(
                  'Toplamlar, tarif ihtiyacını karşılamak için alınması gereken tam paketlerin gerçek fiyatlarıyla hesaplanır. Paket gramajları marketler arasında farklı olabilir; ürün türü eşleşmeyen kayıtlar karşılaştırmaya alınmaz. Yalnızca yedi markette de fiyatı bulunan ürünler sıralamaya girer.',
                  style: TextStyle(color: muted, fontSize: 9, height: 1.5),
                ),
              ],
              if (notCommonKeys.isNotEmpty || unmatchedIngredients.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                const Text(
                  'Eksik ürünler · adil karşılaştırmaya dahil değil',
                  style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 5),
                ...notCommonKeys.map((String productKey) {
                  final List<String> available = comparisonRetailers
                      .where((String retailer) => byRetailer[retailer]!.containsKey(productKey))
                      .toList();
                  final List<String> missing = comparisonRetailers
                      .where((String retailer) => !byRetailer[retailer]!.containsKey(productKey))
                      .toList();
                  final String needed = basketLinesByProduct[productKey]!
                      .map((line) => '${line.key}: ${_formatBasketLine(line.value)}')
                      .join(' · ');
                  final String availableDetails = available.map((String retailer) {
                    final _MarketFeedPrice item = byRetailer[retailer]![productKey]!;
                    return '$retailer ${formatTl(item.price!)} / ${item.quantity}';
                  }).join(' · ');
                  final String status = available.isEmpty
                      ? 'Hiçbir markette güncel fiyat bulunamadı.'
                      : '${available.length}/${comparisonRetailers.length} markette fiyat var: $availableDetails. Eksik: ${missing.join(', ')}.';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(Icons.remove_circle_outline_rounded, color: muted, size: 15),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '$needed — $status',
                            style: const TextStyle(color: muted, fontSize: 9, height: 1.45),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                ...unmatchedIngredients.map((MapEntry<String, _BasketLine> line) => Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Icon(Icons.help_outline_rounded, color: muted, size: 15),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${line.key}: ${_formatBasketLine(line.value)} — Neredeucuz kataloğunda eşleşen ürün bulunamadı.',
                          style: const TextStyle(color: muted, fontSize: 9, height: 1.45),
                        ),
                      ),
                    ],
                  ),
                )),
              ],
            ],
            if (staleBySource.isNotEmpty) ...<Widget>[
              const SizedBox(height: 13),
              const Text(
                'Eski fiyat kayıtları · karşılaştırmaya dahil değil',
                style: TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 5),
              ...staleBySource.values.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  '${item.retailer} · ${item.name}: ${formatTl(item.price!)} · ${_formatPriceDate(item.observedAt)}',
                  style: const TextStyle(color: muted, fontSize: 9, height: 1.4),
                ),
              )),
            ],
            if (_priceLoadError != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                'Son yenilemede uyarı: $_priceLoadError',
                style: const TextStyle(color: muted, fontSize: 9),
              ),
            ],
          ],
          const SizedBox(height: 12),
          const Divider(color: line, height: 1),
          const SizedBox(height: 9),
          const Text(
            'Fiyatlar Neredeucuz Türkiye geneli günlük referans verisidir. Ürün adı, paket miktarı ve güncelleme tarihi doğrulanır; eski fiyatlar karşılaştırmaya katılmaz. Şube fiyatı değişebilir.',
            style: TextStyle(color: muted, fontSize: 9, height: 1.5),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _openOfficialMarketPriceSite,
              icon: const Icon(Icons.open_in_new_rounded, size: 15),
              label: const Text('Neredeucuz fiyatlarını aç'),
              style: OutlinedButton.styleFrom(
                foregroundColor: forest,
                side: const BorderSide(color: line),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openOfficialMarketPriceSite() async {
    try {
      final bool opened = await launchUrl(
        Uri.parse(_officialMarketPriceUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Neredeucuz fiyat sayfası açılamadı. Bağlantıyı tarayıcıda deneyebilirsin.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Neredeucuz fiyat kaynağı açılamadı.')),
        );
      }
    }
  }

  Widget _onlinePlatformCard(_OnlineMarketPlatform platform) {
    final bool selected = widget.selectedStores.contains(platform.name);
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: selected ? green : line, width: selected ? 1.4 : 1),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: platform.brandColor.withOpacity(0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(platform.icon, color: platform.brandColor, size: 21),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(platform.name, style: const TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w900)),
                const SizedBox(height: 3),
                Text(platform.description, style: const TextStyle(color: muted, fontSize: 9, height: 1.35)),
                const SizedBox(height: 3),
                const Text('Canlı fiyat bağlantısı henüz yok', style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: paleGreen,
            borderRadius: BorderRadius.circular(11),
            child: InkWell(
              onTap: () => _openOnlinePlatform(platform),
              borderRadius: BorderRadius.circular(11),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const <Widget>[
                    Icon(Icons.open_in_new_rounded, size: 13, color: forest),
                    SizedBox(width: 4),
                    Text('Aç', style: TextStyle(color: forest, fontSize: 10, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, _BasketLine> basket = <String, _BasketLine>{};

    for (final PlannedMeal meal in widget.weeklyMeals) {
      for (final _IngredientUse use in _ingredientsForFood(meal.food)) {
        final double quantity = use.amount * meal.quantity * widget.householdCount;
        final _BasketLine? current = basket[use.name];
        if (current == null) {
          basket[use.name] = _BasketLine(quantity, use.unit);
        } else {
          current.amount += quantity;
        }
      }
    }

    // Evde bulunan ürünler alınacaklar listesinden çıkarılır; miktarları korunur.
    final Map<String, _BasketLine> toBuy = <String, _BasketLine>{
      for (final MapEntry<String, _BasketLine> entry in basket.entries)
        if (!_itemsAtHome.contains(entry.key)) entry.key: entry.value,
    };
    final Map<String, _BasketLine> alreadyAtHome = <String, _BasketLine>{
      for (final MapEntry<String, _BasketLine> entry in basket.entries)
        if (_itemsAtHome.contains(entry.key)) entry.key: entry.value,
    };

    final List<String> selectedOfficialRetailers = widget.selectedStores
        .where(_officialMarketPriceRetailers.contains)
        .toList();
    final List<String> selectedWithoutOfficialPriceSource = widget.selectedStores
        .where((String store) =>
            !_officialMarketPriceRetailers.contains(store) &&
            !_onlineMarketPlatforms.any((_OnlineMarketPlatform platform) => platform.name == store))
        .toList();

    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(title: const Text('Alışveriş sepetin')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(19),
                decoration: BoxDecoration(
                  color: forest,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'AKILLI ALIŞVERİŞ',
                      style: TextStyle(
                        color: lime,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Haftanın mutfak\nalışverişi.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        height: 1.12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${widget.weeklyMeals.length} öğün · ${widget.householdCount} kişi için ${toBuy.length} ürün alınacak, ${alreadyAtHome.length} ürün evde var.',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 13),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: paleGreen,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: line),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(Icons.account_balance_outlined, color: forest, size: 19),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Haftalık hedef bütçen: ${widget.weeklyBudget} TL. Bu tutar senin belirlediğin bütçedir; canlı sepet toplamı veya market fiyatı değildir.',
                        style: const TextStyle(color: forest, fontSize: 10, height: 1.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Güncel market fiyatları',
                style: TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              _buildLivePriceComparison(toBuy),
              const SizedBox(height: 20),
              const Text(
                'Online market platformları',
                style: TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              const Text(
                'Adresini bu uygulamalarda seçerek ürün ve teslimat seçeneklerini kontrol edebilirsin.',
                style: TextStyle(color: muted, fontSize: 10, height: 1.4),
              ),
              const SizedBox(height: 10),
              ..._onlineMarketPlatforms.map(_onlinePlatformCard),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFFFF5DF), borderRadius: BorderRadius.circular(13)),
                child: const Text(
                  'Yemeksepeti ve Trendyol’un yayımladığı entegrasyon dokümanları iş ortağı/satıcı hesaplarına yöneliktir. Bu nedenle bu sürümde online market fiyatlarını uygulama içine otomatik aktarmıyoruz; yalnızca ilgili platformları açıyoruz.',
                  style: TextStyle(color: ink, fontSize: 10, height: 1.45),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Alınacak ürünler',
                      style: TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900),
                    ),
                  ),
                  Text(
                    '${toBuy.length} ürün',
                    style: const TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (basket.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Önce haftalık yemek planını oluştur. Alışveriş listen burada görünecek.',
                    style: TextStyle(color: muted, fontSize: 11, height: 1.5),
                  ),
                )
              else if (toBuy.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Alınacak ürün kalmadı. Evde olanları aşağıdan tekrar listeye ekleyebilirsin.',
                    style: TextStyle(color: muted, fontSize: 11),
                  ),
                )
              else
                ..._sortedBasketRows(
                  toBuy,
                  alreadyAtHome: false,
                  onToggle: _toggleItemAtHome,
                ),
              if (alreadyAtHome.isNotEmpty) ...<Widget>[
                const SizedBox(height: 15),
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Evde olanlar',
                        style: TextStyle(color: forest, fontSize: 16, fontWeight: FontWeight.w900),
                      ),
                    ),
                    Text(
                      '${alreadyAtHome.length} ürün · alışveriş dışında',
                      style: const TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Yanlışlıkla işaretlediysen tekrar alışveriş listene ekleyebilirsin.',
                  style: TextStyle(color: muted, fontSize: 10),
                ),
                const SizedBox(height: 8),
                ..._sortedBasketRows(
                  alreadyAtHome,
                  alreadyAtHome: true,
                  onToggle: _toggleItemAtHome,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// YENİ YEMEK EKLEME FORMU
// ============================================================

class AddFoodScreen extends StatefulWidget {
  const AddFoodScreen({super.key});

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController caloriesController = TextEditingController();
  final TextEditingController proteinController = TextEditingController(text: '0');
  final TextEditingController carbsController = TextEditingController(text: '0');
  final TextEditingController fatController = TextEditingController(text: '0');
  final TextEditingController minutesController = TextEditingController(text: '15');
  final TextEditingController descriptionController = TextEditingController();
  final TextEditingController imageUrlController = TextEditingController();
  String category = 'Kahvaltı';

  @override
  void dispose() {
    nameController.dispose();
    caloriesController.dispose();
    proteinController.dispose();
    carbsController.dispose();
    fatController.dispose();
    minutesController.dispose();
    descriptionController.dispose();
    imageUrlController.dispose();
    super.dispose();
  }

  int _number(TextEditingController controller) => int.tryParse(controller.text.trim()) ?? 0;

  void saveFood() {
    if (!formKey.currentState!.validate()) return;
    final FoodItem food = FoodItem(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      name: nameController.text.trim(),
      category: category,
      calories: _number(caloriesController),
      protein: _number(proteinController),
      carbs: _number(carbsController),
      fat: _number(fatController),
      minutes: _number(minutesController),
      description: descriptionController.text.trim().isEmpty ? 'Kendi eklediğin yemek.' : descriptionController.text.trim(),
      imageUrl: imageUrlController.text.trim().isEmpty
          ? _defaultImageForCategory(category)
          : imageUrlController.text.trim(),
    );
    Navigator.pop(context, food);
  }

  String? validateRequired(String? value) {
    if (value == null || value.trim().isEmpty) return 'Bu alanı doldur.';
    return null;
  }

  String? validateNumber(String? value, {bool mustBePositive = false}) {
    final int? parsed = int.tryParse((value ?? '').trim());
    if (parsed == null || parsed < 0 || (mustBePositive && parsed == 0)) {
      return mustBePositive ? '0’dan büyük bir sayı gir.' : 'Geçerli bir sayı gir.';
    }
    return null;
  }

  Widget numberField(String label, TextEditingController controller, {bool requiredPositive = false}) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      validator: (String? value) => validateNumber(value, mustBePositive: requiredPositive),
      decoration: InputDecoration(labelText: label, filled: true, fillColor: cream,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(title: const Text('Yeni yemek ekle', style: TextStyle(fontWeight: FontWeight.w900))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Form(
            key: formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
              children: <Widget>[
                const Text('Kendi tarifini yemek listene ekle. Eklediğin yemek tarifler bölümünde ve günlük planında saklanır.',
                    style: TextStyle(color: muted, height: 1.5, fontSize: 12)),
                const SizedBox(height: 18),
                TextFormField(
                  controller: nameController,
                  validator: validateRequired,
                  decoration: InputDecoration(labelText: 'Yemek adı', hintText: 'Örn. Fırında sebzeli tavuk', filled: true, fillColor: cream,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                ),
                const SizedBox(height: 13),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: InputDecoration(labelText: 'Öğün kategorisi', filled: true, fillColor: cream,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                  items: mealTypes.map((String type) => DropdownMenuItem<String>(value: type, child: Text(type))).toList(),
                  onChanged: (String? value) { if (value != null) setState(() => category = value); },
                ),
                const SizedBox(height: 13),
                numberField('Kalori (kcal)', caloriesController, requiredPositive: true),
                const SizedBox(height: 13),
                Row(children: <Widget>[
                  Expanded(child: numberField('Protein (g)', proteinController)),
                  const SizedBox(width: 10),
                  Expanded(child: numberField('Karbonhidrat (g)', carbsController)),
                ]),
                const SizedBox(height: 13),
                Row(children: <Widget>[
                  Expanded(child: numberField('Yağ (g)', fatController)),
                  const SizedBox(width: 10),
                  Expanded(child: numberField('Hazırlama (dk)', minutesController)),
                ]),
                const SizedBox(height: 13),
                TextFormField(
                  controller: descriptionController,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: 'Açıklama (isteğe bağlı)', filled: true, fillColor: cream,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                ),
                const SizedBox(height: 13),
                TextFormField(
                  controller: imageUrlController,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(labelText: 'Yemek fotoğrafı bağlantısı (isteğe bağlı)',
                    hintText: 'https://...', filled: true, fillColor: cream,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                ),
                const SizedBox(height: 6),
                const Text('Fotoğraf bağlantısı girmezsen öğün türüne uygun bir görsel kullanılır.',
                    style: TextStyle(color: muted, fontSize: 10)),
                const SizedBox(height: 22),
                SizedBox(
                  height: 51,
                  child: ElevatedButton.icon(
                    onPressed: saveFood,
                    icon: const Icon(Icons.check),
                    label: const Text('Yemeği kaydet ve plana ekle', style: TextStyle(fontWeight: FontWeight.w900)),
                    style: ElevatedButton.styleFrom(backgroundColor: forest, foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// İLERLEME
// ============================================================

class ProgressScreen extends StatelessWidget {
  final List<PlannedMeal> meals;
  final int targetCalories;
  const ProgressScreen({super.key, required this.meals, required this.targetCalories});

  @override
  Widget build(BuildContext context) {
    final int calories = meals.fold<int>(0, (int sum, PlannedMeal item) => sum + item.totalCalories);
    final int protein = meals.fold<int>(0, (int sum, PlannedMeal item) => sum + item.totalProtein);
    final int carbs = meals.fold<int>(0, (int sum, PlannedMeal item) => sum + item.totalCarbs);
    final int fat = meals.fold<int>(0, (int sum, PlannedMeal item) => sum + item.totalFat);
    return Container(color: cream, child: ListView(padding: const EdgeInsets.fromLTRB(20, 23, 20, 30), children: <Widget>[
      const Text('ÖZETİN', style: TextStyle(color: green, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
      const SizedBox(height: 6),
      const Text('İlerlemen', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: ink, letterSpacing: -0.8)),
      const SizedBox(height: 5),
      const Text('Bugün planladığın öğünlerin besin özeti.', style: TextStyle(color: muted, fontSize: 11)),
      const SizedBox(height: 19),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: forest, borderRadius: BorderRadius.circular(23)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          const Text('GÜNLÜK ENERJİ', style: TextStyle(color: lime, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: <Widget>[
            Expanded(child: Text('$calories', style: const TextStyle(color: Colors.white, fontSize: 39, fontWeight: FontWeight.w900, letterSpacing: -1.3))),
            Padding(padding: const EdgeInsets.only(bottom: 7), child: Text('/ $targetCalories kcal', style: const TextStyle(color: Colors.white70, fontSize: 11))),
          ]),
          const SizedBox(height: 12),
          ClipRRect(borderRadius: BorderRadius.circular(10), child: LinearProgressIndicator(
            value: (calories / targetCalories).clamp(0.0, 1.0), minHeight: 8,
            color: lime, backgroundColor: Colors.white24)),
          const SizedBox(height: 10),
          const Text('Değerler eklediğin yemeklerin kayıtlı besin bilgilerinden hesaplanır.',
            style: TextStyle(color: Colors.white70, fontSize: 10, height: 1.45)),
        ]),
      ),
      const SizedBox(height: 21),
      const Text('Besin dağılımı', style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w900)),
      const SizedBox(height: 10),
      Row(children: <Widget>[
        Expanded(child: _ProgressStat(title: 'Protein', value: '$protein g', icon: Icons.fitness_center_rounded, color: paleGreen)),
        const SizedBox(width: 9),
        Expanded(child: _ProgressStat(title: 'Karbonhidrat', value: '$carbs g', icon: Icons.grain_rounded, color: blue)),
      ]),
      const SizedBox(height: 9),
      _ProgressStat(title: 'Yağ', value: '$fat g', icon: Icons.opacity_rounded, color: orange),
      const SizedBox(height: 19),
      Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
        child: const Row(children: <Widget>[
          Icon(Icons.info_outline_rounded, color: gold, size: 22),
          SizedBox(width: 11),
          Expanded(child: Text('Beslenme hedefleri kişiye göre değişir. Bu ekrandaki toplamlar tıbbi veya diyetisyen önerisi yerine geçmez.',
            style: TextStyle(color: muted, fontSize: 10, height: 1.5))),
        ])),
    ]));
  }
}

class _ProgressStat extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  const _ProgressStat({required this.title, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(17), border: Border.all(color: line)),
    child: Row(children: <Widget>[
      Container(width: 38, height: 38, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: forest, size: 18)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(title, style: const TextStyle(color: muted, fontSize: 10)),
        const SizedBox(height: 3),
        Text(value, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900)),
      ])),
    ]),
  );
}

// ============================================================
// PROFİL
// ============================================================

class ProfileScreen extends StatefulWidget {
  final UserProfile? profile;
  final ValueChanged<UserProfile> onSave;
  const ProfileScreen({super.key, required this.profile, required this.onSave});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  late final TextEditingController nameController;
  late final TextEditingController ageController;
  late final TextEditingController heightController;
  late final TextEditingController weightController;
  late final TextEditingController allergiesController;
  String sex = 'Kadın';
  double activity = 1.375;
  String goal = 'Korumak';
  String diet = 'Hepsi';
  String cookingEffort = 'Dengeli';
  Set<String> selectedMeals = <String>{...defaultSelectedMealTypes};

  @override
  void initState() {
    super.initState();
    final UserProfile? p = widget.profile;
    nameController = TextEditingController(text: p?.name ?? '');
    ageController = TextEditingController(text: (p?.age ?? 30).toString());
    heightController = TextEditingController(text: (p?.heightCm ?? 170).toStringAsFixed(0));
    weightController = TextEditingController(text: (p?.weightKg ?? 70).toStringAsFixed(1));
    allergiesController = TextEditingController(text: p?.allergies ?? '');
    sex = p?.sex ?? 'Kadın';
    activity = p?.activityFactor ?? 1.375;
    goal = p?.goal ?? 'Korumak';
    diet = p?.diet ?? 'Hepsi';
    cookingEffort = p?.cookingEffort ?? 'Dengeli';
    selectedMeals = <String>{...(p?.selectedMeals ?? defaultSelectedMealTypes)};
  }

  @override
  void dispose() {
    nameController.dispose(); ageController.dispose(); heightController.dispose();
    weightController.dispose(); allergiesController.dispose();
    super.dispose();
  }

  String? _required(String? value) => value == null || value.trim().isEmpty ? 'Bu alan gerekli.' : null;
  String? _validAge(String? value) {
    final int? age = int.tryParse((value ?? '').trim());
    if (age == null || age < 18 || age > 100) return '18 ile 100 arasında tam yaş gir.';
    return null;
  }
  String? _validNumber(String? value, double min, double max) {
    final double? number = double.tryParse((value ?? '').replaceAll(',', '.'));
    if (number == null || number < min || number > max) return '$min ile $max arasında değer gir.';
    return null;
  }

  void _submit() {
    if (!formKey.currentState!.validate()) return;
    if (selectedMeals.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Haftalık plana en az bir öğün seçmelisin.'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    widget.onSave(UserProfile(
      name: nameController.text.trim(),
      age: int.parse(ageController.text.trim()),
      heightCm: double.parse(heightController.text.replaceAll(',', '.')),
      weightKg: double.parse(weightController.text.replaceAll(',', '.')),
      sex: sex,
      activityFactor: activity,
      goal: goal,
      diet: diet,
      allergies: allergiesController.text.trim(),
      selectedMeals: mealTypes.where(selectedMeals.contains).toList(),
      cookingEffort: cookingEffort,
    ));
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
    labelText: label, hintText: hint, filled: true, fillColor: cream,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
  );

  @override
  Widget build(BuildContext context) {
    final UserProfile? p = widget.profile;
    return Container(color: cream, child: ListView(padding: const EdgeInsets.fromLTRB(20, 23, 20, 30), children: <Widget>[
      const Text('KİŞİSELLEŞTİR', style: TextStyle(color: green, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
      const SizedBox(height: 6),
      const Text('Profilin', style: TextStyle(fontSize: 27, color: ink, fontWeight: FontWeight.w900, letterSpacing: -0.8)),
      const SizedBox(height: 5),
      const Text('Sana uygun bir yemek planı hazırlamak için bilgilerini güncelle.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
      const SizedBox(height: 17),
      Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: forest, borderRadius: BorderRadius.circular(18)),
        child: Row(children: <Widget>[
          const Icon(Icons.shield_outlined, color: lime, size: 22),
          const SizedBox(width: 11),
          const Expanded(child: Text('Bilgilerin bu cihazda saklanır; herhangi bir sunucuya gönderilmez.',
            style: TextStyle(color: Colors.white, fontSize: 11, height: 1.45))),
        ])),
      const SizedBox(height: 14),
      Form(key: formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        _ProfileSectionCard(title: 'Temel bilgiler', subtitle: 'Seni tanımamıza yardımcı olacak bilgiler', children: <Widget>[
          TextFormField(controller: nameController, decoration: _decoration('Adın (isteğe bağlı)')),
          const SizedBox(height: 11),
          Row(children: <Widget>[
            Expanded(child: TextFormField(controller: ageController, keyboardType: TextInputType.number,
              validator: _validAge, decoration: _decoration('Yaş'))),
            const SizedBox(width: 8),
            Expanded(child: TextFormField(controller: heightController, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (String? v) => _validNumber(v, 120, 230), decoration: _decoration('Boy (cm)'))),
            const SizedBox(width: 8),
            Expanded(child: TextFormField(controller: weightController, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (String? v) => _validNumber(v, 30, 300), decoration: _decoration('Kilo (kg)'))),
          ]),
          const SizedBox(height: 11),
          DropdownButtonFormField<String>(initialValue: sex, decoration: _decoration('Biyolojik cinsiyet'),
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem(value: 'Kadın', child: Text('Kadın')),
              DropdownMenuItem(value: 'Erkek', child: Text('Erkek')),
            ], onChanged: (String? v) { if (v != null) setState(() => sex = v); }),
        ]),
        const SizedBox(height: 12),
        _ProfileSectionCard(title: 'Beslenme tercihleri', subtitle: 'Planın hedeflerine ve yaşam tarzına uyum sağlasın', children: <Widget>[
          DropdownButtonFormField<double>(initialValue: activity, decoration: _decoration('Günlük hareket düzeyi'),
            items: const <DropdownMenuItem<double>>[
              DropdownMenuItem(value: 1.2, child: Text('Hareketsiz / masa başı')),
              DropdownMenuItem(value: 1.375, child: Text('Az hareketli (haftada 1–3 gün)')),
              DropdownMenuItem(value: 1.55, child: Text('Orta hareketli (haftada 3–5 gün)')),
              DropdownMenuItem(value: 1.725, child: Text('Çok hareketli (haftada 6–7 gün)')),
            ], onChanged: (double? v) { if (v != null) setState(() => activity = v); }),
          const SizedBox(height: 11),
          DropdownButtonFormField<String>(initialValue: goal, decoration: _decoration('Hedefin'),
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem(value: 'Kilo vermek', child: Text('Kilo vermek')),
              DropdownMenuItem(value: 'Korumak', child: Text('Kilomu korumak')),
              DropdownMenuItem(value: 'Kilo almak', child: Text('Kilo almak')),
            ], onChanged: (String? v) { if (v != null) setState(() => goal = v); }),
          const SizedBox(height: 11),
          DropdownButtonFormField<String>(initialValue: diet, decoration: _decoration('Beslenme biçimi'),
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem(value: 'Hepsi', child: Text('Her türlü besin')),
              DropdownMenuItem(value: 'Vejetaryen', child: Text('Vejetaryen')),
              DropdownMenuItem(value: 'Vegan', child: Text('Vegan')),
            ], onChanged: (String? v) { if (v != null) setState(() => diet = v); }),
        ]),
        const SizedBox(height: 12),
        _ProfileSectionCard(title: 'Yemek hazırlama tercihin', subtitle: 'Planın süre ve zorluk seviyesini buna göre seçsin', children: <Widget>[
          DropdownButtonFormField<String>(
            initialValue: cookingEffort,
            decoration: _decoration('Mutfakta ne kadar uğraşmak istersin?'),
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem(value: 'Çok pratik', child: Text('Çok pratik · 30 dk’ya kadar')),
              DropdownMenuItem(value: 'Dengeli', child: Text('Dengeli · 45 dk’ya kadar')),
              DropdownMenuItem(value: 'Uğraşmayı severim', child: Text('Uğraşmayı severim · Süre sınırı yok')),
            ],
            onChanged: (String? value) { if (value != null) setState(() => cookingEffort = value); },
          ),
        ]),
        const SizedBox(height: 12),
        _ProfileSectionCard(title: 'Öğün düzenin', subtitle: 'Haftalık planda görmek istediğin öğünleri seç', children: <Widget>[
          Wrap(spacing: 8, runSpacing: 8, children: mealTypes.map((String type) {
            final bool selected = selectedMeals.contains(type);
            return FilterChip(
              label: Text(type), selected: selected,
              onSelected: (bool checked) => setState(() { if (checked) { selectedMeals.add(type); } else { selectedMeals.remove(type); } }),
              selectedColor: paleGreen, backgroundColor: cream,
              checkmarkColor: forest, side: BorderSide(color: selected ? green : line),
              labelStyle: TextStyle(color: selected ? forest : muted, fontSize: 10, fontWeight: FontWeight.w700),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            );
          }).toList()),
        ]),
        const SizedBox(height: 12),
        _ProfileSectionCard(title: 'Kaçındığın besinler', subtitle: 'Virgülle ayırarak yazabilirsin', children: <Widget>[
          TextFormField(controller: allergiesController, maxLines: 2,
            decoration: _decoration('Örn. süt, fındık, karides', hint: 'Besinleri virgülle ayır')),
          const SizedBox(height: 7),
          const Text('Bu alan, tarif adında veya açıklamasında belirttiğin kelimeleri içeren seçenekleri çıkarır. Tıbbi alerji kontrolünün yerine geçmez.',
            style: TextStyle(color: muted, fontSize: 10, height: 1.45)),
        ]),
        if (p != null) ...<Widget>[
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: orange, borderRadius: BorderRadius.circular(16)),
            child: Row(children: <Widget>[
              const Icon(Icons.bolt_rounded, color: forest, size: 22),
              const SizedBox(width: 10),
              Expanded(child: Text('Tahmini günlük enerji hedefin  ${p.dailyCalorieTarget} kcal',
                style: const TextStyle(color: forest, fontSize: 12, fontWeight: FontWeight.w800))),
            ])),
        ],
        const SizedBox(height: 15),
        SizedBox(width: double.infinity, height: 52, child: ElevatedButton.icon(
          onPressed: _submit, icon: const Icon(Icons.check_rounded, size: 19),
          label: const Text('Kaydet ve haftalık planımı oluştur', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
          style: ElevatedButton.styleFrom(backgroundColor: forest, foregroundColor: Colors.white, elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
        )),
      ])),
      const SizedBox(height: 13),
      const Text('Kalori hesabı yetişkinler için yaklaşık bir tahmindir. Özel tıbbi beslenme gereksinimlerinde profesyonel destek alınmalıdır.',
        style: TextStyle(color: muted, fontSize: 10, height: 1.5)),
    ]));
  }

}

class _ProfileSectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;
  const _ProfileSectionCard({required this.title, required this.subtitle, required this.children});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(19), border: Border.all(color: line)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
      Text(title, style: const TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w900)),
      const SizedBox(height: 3),
      Text(subtitle, style: const TextStyle(color: muted, fontSize: 10)),
      const SizedBox(height: 13),
      ...children,
    ]),
  );
}

class _ProfileInfo extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _ProfileInfo({required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
      child: Row(children: <Widget>[
        Icon(icon, color: forest),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Text(title, style: const TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(subtitle, style: const TextStyle(color: muted, fontSize: 10)),
        ])),
      ]),
    );
  }
}

// ============================================================
// ALT MENÜ
// ============================================================

class BottomDock extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;
  final VoidCallback onOpenMarket;

  const BottomDock({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.onAdd,
    required this.onOpenMarket,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 70,
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: line),
        boxShadow: <BoxShadow>[
          BoxShadow(color: forest.withAlpha(13), blurRadius: 17, offset: const Offset(0, 5)),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            child: Row(
              children: <Widget>[
                Expanded(child: _dockItem(Icons.calendar_today_rounded, 0, 'Plan')),
                Expanded(child: _dockAction(Icons.shopping_bag_outlined, 'Alışveriş', onOpenMarket)),
                const SizedBox(width: 58),
                Expanded(child: _dockItem(Icons.menu_book_rounded, 1, 'Tarifler')),
                Expanded(child: _dockItem(Icons.person_outline_rounded, 3, 'Profil')),
              ],
            ),
          ),
          Positioned(
            top: -14,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: forest,
                  borderRadius: BorderRadius.circular(19),
                  boxShadow: <BoxShadow>[
                    BoxShadow(color: forest.withAlpha(48), blurRadius: 13, offset: const Offset(0, 5)),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(19),
                    onTap: onAdd,
                    child: const Icon(Icons.add_rounded, color: Colors.white, size: 29),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dockItem(IconData icon, int index, String label) {
    final bool active = selectedIndex == index;
    return InkWell(
      onTap: () => onSelected(index),
      borderRadius: BorderRadius.circular(16),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, color: active ? forest : muted, size: 19),
              const SizedBox(height: 3),
              Text(label, style: TextStyle(color: active ? forest : muted, fontSize: 9, fontWeight: active ? FontWeight.w900 : FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dockAction(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, color: muted, size: 19),
              const SizedBox(height: 3),
              Text(label, style: const TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
