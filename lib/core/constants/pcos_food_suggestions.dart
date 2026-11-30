/// Curated Indian vegetarian food & recipe suggestion tailored for PCOS.
class PcosFoodSuggestion {
  final String name;
  final String category; // Breakfast | Lunch & Dinner | Snacks & Drinks
  final String bestPhase; // menstrual | follicular | ovulatory | luteal | all
  final String whyPcos;
  final String quickRecipe;
  final String approxNutrition;

  const PcosFoodSuggestion({
    required this.name,
    required this.category,
    required this.bestPhase,
    required this.whyPcos,
    required this.quickRecipe,
    required this.approxNutrition,
  });
}

/// Food or drink to limit/avoid with PCOS, along with a practical swap.
class PcosAvoidFood {
  final String name;
  final String category;
  final String whyAvoid;
  final String betterSwap;

  const PcosAvoidFood({
    required this.name,
    required this.category,
    required this.whyAvoid,
    required this.betterSwap,
  });
}

/// One slot in the full-day Indian vegetarian PCOS diet plan.
class DietPlanSlot {
  final String timeLabel;
  final String mealName;
  final String portionDetails;
  final String pcosBenefit;
  final int calories;
  final int protein;
  final int carbs;
  final int fat;
  final int fiber;

  const DietPlanSlot({
    required this.timeLabel,
    required this.mealName,
    required this.portionDetails,
    required this.pcosBenefit,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
  });
}

/// Diverse vegetarian PCOS-friendly foods and recipes (Indian, global & subtle Gujarati/Sindhi home touches)
/// with rotating daily meal plans so meals stay fresh and never boring.
abstract final class PcosFoodSuggestions {
  /// Multiple ~1,650 kcal high-protein vegetarian PCOS day plans that rotate daily
  /// (or on demand), each featuring 1 scoop The Whole Truth Protein Powder.
  static const List<List<DietPlanSlot>> dayPlans = [
    // Plan A: Balanced Indian + Light Home Comfort
    [
      DietPlanSlot(
        timeLabel: '8:00 AM · Morning Starter',
        mealName: 'Methi Water + Soaked Almonds',
        portionDetails: '1 glass soaked methi seeds water + 5 soaked almonds',
        pcosBenefit: 'Improves fasting insulin sensitivity and gently wakes up digestion.',
        calories: 55,
        protein: 2,
        carbs: 2,
        fat: 4,
        fiber: 2,
      ),
      DietPlanSlot(
        timeLabel: '9:00 AM · Breakfast',
        mealName: 'Moong Dal Chilla with Paneer + Mint Chutney',
        portionDetails: '2 medium moong dal chillas stuffed with 40g grated paneer + mint chutney',
        pcosBenefit: 'Low-GI, high-protein breakfast that keeps cravings away till lunch.',
        calories: 320,
        protein: 19,
        carbs: 34,
        fat: 11,
        fiber: 6,
      ),
      DietPlanSlot(
        timeLabel: '2:00 PM · Lunch',
        mealName: 'Jowar Roti + Palak Dal + Cucumber Raita',
        portionDetails: '2 jowar/multigrain rotis + 1 katori palak dal + 1 katori bhindi/lauki sabzi + raita',
        pcosBenefit: 'Steady afternoon energy with iron, fiber, and gut-friendly probiotics.',
        calories: 470,
        protein: 20,
        carbs: 72,
        fat: 11,
        fiber: 11,
      ),
      DietPlanSlot(
        timeLabel: '6:30 PM · Pre-Gym Protein Shake + Fruit',
        mealName: '1 Scoop The Whole Truth Protein + Fruit',
        portionDetails: '1 scoop Whole Truth Whey (in water or 150ml toned milk) + 1 small guava/apple',
        pcosBenefit: 'Clean-label 24g protein boost with zero artificial sweeteners; fuels your 8 PM gym session.',
        calories: 195,
        protein: 25,
        carbs: 15,
        fat: 3,
        fiber: 4,
      ),
      DietPlanSlot(
        timeLabel: '10:00 PM · Dinner (Post-Gym)',
        mealName: 'Paneer Tikka Bowl + Millet Khichdi',
        portionDetails: '100g grilled paneer & bell peppers + ½ katori foxtail millet khichdi + kachumber',
        pcosBenefit: 'High-protein, lighter-carb post-workout dinner for muscle recovery without glucose spikes.',
        calories: 420,
        protein: 24,
        carbs: 36,
        fat: 19,
        fiber: 6,
      ),
    ],
    // Plan B: Global + Modern Vegetarian Mix
    [
      DietPlanSlot(
        timeLabel: '8:00 AM · Morning Starter',
        mealName: 'Warm Cinnamon-Lemon Water + Walnuts',
        portionDetails: '1 glass warm water with a pinch of Ceylon cinnamon + 3 soaked walnuts',
        pcosBenefit: 'Supports insulin sensitivity and provides anti-inflammatory omega-3 fats.',
        calories: 65,
        protein: 2,
        carbs: 2,
        fat: 6,
        fiber: 1,
      ),
      DietPlanSlot(
        timeLabel: '9:00 AM · Breakfast',
        mealName: 'Avocado & Hummus Multigrain Toast + Roasted Chickpeas',
        portionDetails: '2 slices multigrain toast + ¼ mashed avocado + 2 tbsp hummus + 2 tbsp crispy chickpeas',
        pcosBenefit: 'Healthy monounsaturated fats and plant protein keep hormones and blood sugar balanced.',
        calories: 340,
        protein: 14,
        carbs: 36,
        fat: 15,
        fiber: 9,
      ),
      DietPlanSlot(
        timeLabel: '2:00 PM · Lunch',
        mealName: 'Rajma / Chole Quinoa & Kachumber Bowl',
        portionDetails: '1 katori rajma/chole + ½ cup cooked quinoa or brown rice + cucumber-tomato salad + curd',
        pcosBenefit: 'Resistant starch and complete plant protein curb afternoon fatigue.',
        calories: 460,
        protein: 20,
        carbs: 66,
        fat: 11,
        fiber: 12,
      ),
      DietPlanSlot(
        timeLabel: '6:30 PM · Pre-Gym Protein Shake + Fruit',
        mealName: '1 Scoop The Whole Truth Protein + Pear/Berries',
        portionDetails: '1 scoop Whole Truth Whey + 1 small pear or ½ cup berries',
        pcosBenefit: 'Fast-digesting clean protein before your 8 PM lift with antioxidant-rich fruit.',
        calories: 195,
        protein: 25,
        carbs: 15,
        fat: 3,
        fiber: 4,
      ),
      DietPlanSlot(
        timeLabel: '10:00 PM · Dinner (Post-Gym)',
        mealName: 'Asian Tofu & Broccoli Stir-Fry + Clear Veggie Soup',
        portionDetails: '120g crispy pan-seared tofu + broccoli, bell peppers & bok choy in light soy-ginger + soup',
        pcosBenefit: 'Cruciferous veggies support healthy estrogen metabolism and light late-night digestion.',
        calories: 390,
        protein: 23,
        carbs: 28,
        fat: 19,
        fiber: 7,
      ),
    ],
    // Plan C: South + Gujarati/Sindhi Home Comfort Sprinkle
    [
      DietPlanSlot(
        timeLabel: '8:00 AM · Morning Starter',
        mealName: 'Methi Seeds Water + Pumpkin Seeds',
        portionDetails: '1 glass methi water + 1 tbsp soaked/raw pumpkin seeds',
        pcosBenefit: 'Zinc & magnesium from pumpkin seeds help ease PCOS acne and cycle cravings.',
        calories: 65,
        protein: 3,
        carbs: 2,
        fat: 5,
        fiber: 1,
      ),
      DietPlanSlot(
        timeLabel: '9:00 AM · Breakfast',
        mealName: 'Ragi Dosa + Vegetable Sambar (or Methi Pudla)',
        portionDetails: '2 crisp ragi dosas with 1 bowl veggie sambar + coconut-mint chutney',
        pcosBenefit: 'Ragi is rich in calcium, iron, and slow-release fiber.',
        calories: 310,
        protein: 12,
        carbs: 46,
        fat: 8,
        fiber: 7,
      ),
      DietPlanSlot(
        timeLabel: '2:00 PM · Lunch',
        mealName: 'Sindhi Sai Bhaji + Jowar Bhakri + Chaas',
        portionDetails: '1 bowl Sai Bhaji (palak, chana dal, veggies) + 2 jowar bhakris + 1 glass jeera chaas',
        pcosBenefit: 'Iron-rich greens paired with chana dal & probiotic buttermilk.',
        calories: 465,
        protein: 19,
        carbs: 70,
        fat: 11,
        fiber: 12,
      ),
      DietPlanSlot(
        timeLabel: '6:30 PM · Pre-Gym Protein Shake + Fruit',
        mealName: '1 Scoop The Whole Truth Protein + Apple/Guava',
        portionDetails: '1 scoop Whole Truth Whey + 1 small apple or guava',
        pcosBenefit: 'Hits your daily protein target cleanly before workout.',
        calories: 195,
        protein: 25,
        carbs: 15,
        fat: 3,
        fiber: 4,
      ),
      DietPlanSlot(
        timeLabel: '10:00 PM · Dinner (Post-Gym)',
        mealName: 'Mediterranean Paneer & Chickpea Greek Salad',
        portionDetails: '100g grilled paneer + ½ cup boiled chickpeas + cucumber, olives, bell peppers & lemon-herb curd dressing',
        pcosBenefit: 'High-protein, low-GI post-gym dinner that feels fresh and satisfying.',
        calories: 425,
        protein: 26,
        carbs: 32,
        fat: 20,
        fiber: 8,
      ),
    ],
    // Plan D: High-Protein Cafe & Homestyle Fusion
    [
      DietPlanSlot(
        timeLabel: '8:00 AM · Morning Starter',
        mealName: 'Spearmint Tea + Soaked Almonds',
        portionDetails: '1 cup warm spearmint tea + 6 soaked almonds',
        pcosBenefit: 'Spearmint tea helps naturally balance elevated androgens.',
        calories: 50,
        protein: 2,
        carbs: 1,
        fat: 4,
        fiber: 1,
      ),
      DietPlanSlot(
        timeLabel: '9:00 AM · Breakfast',
        mealName: 'Hung Curd / Greek Yogurt Berry-Chia Parfait',
        portionDetails: '150g thick hung curd/Greek yogurt + 1 tbsp chia seeds + berries/pomegranate + 5 chopped almonds',
        pcosBenefit: 'Probiotic-rich protein & omega-3s with almost zero blood sugar spike.',
        calories: 310,
        protein: 18,
        carbs: 26,
        fat: 14,
        fiber: 7,
      ),
      DietPlanSlot(
        timeLabel: '2:00 PM · Lunch',
        mealName: 'Gujarati Handvo (or Dal) + Sprout Kachumber + Curd',
        portionDetails: '2 slices tawa veggie handvo + 1 bowl moong sprout salad + 1 small bowl dahi',
        pcosBenefit: 'Fermented lentils + sprouts provide gut-friendly prebiotics and steady energy.',
        calories: 450,
        protein: 20,
        carbs: 60,
        fat: 13,
        fiber: 10,
      ),
      DietPlanSlot(
        timeLabel: '6:30 PM · Pre-Gym Protein Shake + Fruit',
        mealName: '1 Scoop The Whole Truth Protein + Banana/Kiwi',
        portionDetails: '1 scoop Whole Truth Whey + 1 kiwi or ½ small banana',
        pcosBenefit: 'Quick pre-gym amino acids and potassium.',
        calories: 195,
        protein: 25,
        carbs: 15,
        fat: 3,
        fiber: 3,
      ),
      DietPlanSlot(
        timeLabel: '10:00 PM · Dinner (Post-Gym)',
        mealName: 'Paneer Bhurji + 1 Multigrain Roti & Sautéed Greens',
        portionDetails: '120g low-oil paneer bhurji with capsicum & peas + 1 multigrain phulka + sautéed greens',
        pcosBenefit: 'Comforting, high-protein dinner that hits macro goals without late-night carb overload.',
        calories: 430,
        protein: 27,
        carbs: 32,
        fat: 21,
        fiber: 6,
      ),
    ],
  ];

  /// Returns the day plan for [rotationIndex] (defaults to today's rotating plan).
  static List<DietPlanSlot> planForDay([int? rotationIndex]) {
    final now = DateTime.now();
    final dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays;
    final idx = (rotationIndex ?? dayOfYear) % dayPlans.length;
    return dayPlans[idx];
  }

  static List<DietPlanSlot> get fullDayPlan => planForDay();

  static const List<PcosFoodSuggestion> items = [
    // ── Breakfast ───────────────────────────────────────────
    PcosFoodSuggestion(
      name: 'Moong Dal Chilla with Paneer',
      category: 'Breakfast',
      bestPhase: 'follicular',
      whyPcos:
          'High plant + dairy protein with low glycemic index keeps insulin spikes low and reduces mid-morning cravings.',
      quickRecipe:
          'Blend soaked yellow moong dal with ginger, green chilli & jeera. Spread on a tawa like dosa, stuff with grated paneer & coriander.',
      approxNutrition: '~310 kcal · 18g protein',
    ),
    PcosFoodSuggestion(
      name: 'Greek Yogurt / Hung Curd Berry-Chia Bowl',
      category: 'Breakfast',
      bestPhase: 'follicular',
      whyPcos:
          'Thick yogurt + chia seeds deliver probiotics, protein, and omega-3s with minimal glycemic impact.',
      quickRecipe:
          'Whisk 150g hung curd or Greek yogurt with a drop of vanilla/cinnamon, top with 1 tbsp chia seeds, pomegranate/berries & toasted seeds.',
      approxNutrition: '~300 kcal · 18g protein',
    ),
    PcosFoodSuggestion(
      name: 'Avocado & Hummus Multigrain Toast',
      category: 'Breakfast',
      bestPhase: 'ovulatory',
      whyPcos:
          'Healthy fats + fiber from avocado and chickpeas keep estrogen metabolism and energy steady.',
      quickRecipe:
          'Top 2 toasted multigrain slices with hummus, sliced avocado, chilli flakes, lemon juice & 2 tbsp roasted chickpeas.',
      approxNutrition: '~330 kcal · 13g protein',
    ),
    PcosFoodSuggestion(
      name: 'Ragi (Finger Millet) Dosa + Sambar',
      category: 'Breakfast',
      bestPhase: 'luteal',
      whyPcos:
          'Ragi is rich in calcium, iron, and slow-digesting fiber — great for PMS mood swings, bloating, and steady energy.',
      quickRecipe:
          'Mix ragi flour, a little curd, chopped onion & curry leaves into a thin batter. Crisp on tawa and serve with vegetable sambar.',
      approxNutrition: '~280 kcal · 10g protein',
    ),
    PcosFoodSuggestion(
      name: 'Gujarati Methi-Moong Pudla / Handvo',
      category: 'Breakfast',
      bestPhase: 'menstrual',
      whyPcos:
          'Fermented or moong-based Gujarati classics with methi leaves support blood sugar balance and gut health.',
      quickRecipe:
          'Mix besan/moong batter with chopped methi leaves, grated lauki & spices; cook thin on a lightly greased tawa and serve with curd.',
      approxNutrition: '~280 kcal · 14g protein',
    ),
    PcosFoodSuggestion(
      name: 'Vegetable Poha with Peanuts & Sprouts',
      category: 'Breakfast',
      bestPhase: 'ovulatory',
      whyPcos:
          'Adding moong sprouts & roasted peanuts lowers the glycemic load of poha and boosts protein + healthy fats.',
      quickRecipe:
          'Temper mustard seeds, curry leaves & haldi in 1 tsp oil; toss in peas, carrots, rinsed thick poha, steamed sprouts & lemon juice.',
      approxNutrition: '~290 kcal · 11g protein',
    ),

    // ── Lunch & Dinner ──────────────────────────────────────
    PcosFoodSuggestion(
      name: 'Paneer Tikka & Kachumber Salad Bowl',
      category: 'Lunch & Dinner',
      bestPhase: 'ovulatory',
      whyPcos:
          'High-protein, low-carb dinner that supports lean muscle recovery after gym workouts and curbs late-night hunger.',
      quickRecipe:
          'Marinate paneer cubes & bell peppers in hung curd, haldi, Kashmiri chilli & kasuri methi; pan-grill and serve over cucumber-tomato salad.',
      approxNutrition: '~380 kcal · 24g protein',
    ),
    PcosFoodSuggestion(
      name: 'Asian Tofu & Broccoli Stir-Fry',
      category: 'Lunch & Dinner',
      bestPhase: 'ovulatory',
      whyPcos:
          'Broccoli & cruciferous veggies aid liver estrogen clearance while tofu provides clean, dairy-free protein.',
      quickRecipe:
          'Pan-sear 120g tofu cubes until golden; toss with broccoli, bell peppers, garlic, ginger, 1 tsp sesame oil & light soy sauce.',
      approxNutrition: '~350 kcal · 22g protein',
    ),
    PcosFoodSuggestion(
      name: 'Mediterranean Chickpea & Paneer Salad',
      category: 'Lunch & Dinner',
      bestPhase: 'follicular',
      whyPcos:
          'Crunchy, refreshing change from daily rotis — packed with soluble fiber, olive oil, and 25g+ protein.',
      quickRecipe:
          'Toss boiled chickpeas, grilled paneer, cucumber, cherry tomatoes, olives & parsley with lemon-olive oil-oregano dressing.',
      approxNutrition: '~410 kcal · 25g protein',
    ),
    PcosFoodSuggestion(
      name: 'Sindhi Sai Bhaji + Jowar Bhakri',
      category: 'Lunch & Dinner',
      bestPhase: 'menstrual',
      whyPcos:
          'Spinach, chana dal, and veggies make Sai Bhaji an iron & fiber powerhouse for period recovery.',
      quickRecipe:
          'Pressure-cook palak, chana dal, tomato, lauki, ginger & garlic; finish with jeera tadka and pair with 2 jowar bhakris.',
      approxNutrition: '~430 kcal · 18g protein',
    ),
    PcosFoodSuggestion(
      name: 'Rajma / Chole with Quinoa or Brown Rice',
      category: 'Lunch & Dinner',
      bestPhase: 'follicular',
      whyPcos:
          'Resistant starch and soluble fiber in kidney beans/chickpeas feed healthy gut bacteria and improve insulin response.',
      quickRecipe:
          'Simmer boiled rajma/chole in onion-tomato-ginger gravy (minimal oil). Pair 1 katori with ½ cup quinoa or brown rice & salad.',
      approxNutrition: '~410 kcal · 16g protein',
    ),
    PcosFoodSuggestion(
      name: 'Foxtail Millet Khichdi + Curd',
      category: 'Lunch & Dinner',
      bestPhase: 'menstrual',
      whyPcos:
          'Easy on digestion during cramps and bloating; millets + moong dal give complete amino acids without sugar spikes.',
      quickRecipe:
          'Pressure-cook soaked millet & yellow moong dal (1:1) with lauki, haldi & ginger. Top with 1 tsp ghee & jeera.',
      approxNutrition: '~360 kcal · 14g protein',
    ),

    // ── Snacks & Drinks ─────────────────────────────────────
    PcosFoodSuggestion(
      name: 'Roasted Makhana & Pumpkin Seeds',
      category: 'Snacks & Drinks',
      bestPhase: 'luteal',
      whyPcos:
          'Makhana is low-calorie & crunchy; pumpkin seeds are packed with magnesium & zinc to ease PCOS acne and cravings.',
      quickRecipe:
          'Dry-roast 1 bowl makhana with ½ tsp ghee, black salt & black pepper. Toss with 1 tbsp roasted pumpkin & flax seeds.',
      approxNutrition: '~160 kcal · 6g protein',
    ),
    PcosFoodSuggestion(
      name: 'Sprouted Kala Chana Chaat',
      category: 'Snacks & Drinks',
      bestPhase: 'all',
      whyPcos:
          'Very low GI and high fiber/protein — ideal 5 PM snack to prevent evening sugar crashes.',
      quickRecipe:
          'Mix boiled/steamed kala chana sprouts with chopped onion, tomato, cucumber, chaat masala, roasted jeera & fresh lemon juice.',
      approxNutrition: '~190 kcal · 11g protein',
    ),
    PcosFoodSuggestion(
      name: 'Spearmint + Cinnamon Herbal Tea',
      category: 'Snacks & Drinks',
      bestPhase: 'all',
      whyPcos:
          'Spearmint tea helps naturally lower elevated androgens (helpful for facial hair/acne), while cinnamon supports insulin sensitivity.',
      quickRecipe:
          'Steep fresh/dried spearmint (pudina/pahadi pudina) leaves with a small piece of Ceylon cinnamon (dalchini) in hot water for 5 mins.',
      approxNutrition: '~5 kcal · Zero sugar',
    ),
    PcosFoodSuggestion(
      name: 'Methi Seeds Water & Soaked Almonds',
      category: 'Snacks & Drinks',
      bestPhase: 'all',
      whyPcos:
          'Fenugreek (methi) slows carbohydrate absorption and improves fasting glucose; soaked almonds provide vitamin E & healthy fats.',
      quickRecipe:
          'Soak 1 tsp methi seeds and 5–6 almonds overnight. Have first thing in the morning on an empty stomach.',
      approxNutrition: '~65 kcal · Healthy fats',
    ),
  ];

  static const List<PcosAvoidFood> foodsToAvoid = [
    PcosAvoidFood(
      name: 'Sugary Drinks, Cold Coffee & Packaged Juices',
      category: 'Drinks & Sweeteners',
      whyAvoid:
          'Liquid sugar spikes blood glucose and insulin within minutes, worsening androgen production, cravings, and belly fat storage.',
      betterSwap:
          'Jeera chaas, lemon-mint sparkling water, spearmint tea, or unsweetened cold coffee with 1 scoop Whole Truth protein.',
    ),
    PcosAvoidFood(
      name: 'Refined Maida (Naan, White Bread, Pav, Pastries)',
      category: 'Refined Carbs',
      whyAvoid:
          'Stripped of fiber, maida digests rapidly into glucose, triggering insulin resistance and post-meal energy crashes.',
      betterSwap:
          'Jowar/bajra bhakri, multigrain phulka, sourdough/multigrain toast, or moong dal chilla.',
    ),
    PcosAvoidFood(
      name: 'Deep-Fried Farsan, Chips & Trans Fats',
      category: 'Fried & Processed',
      whyAvoid:
          'Reheated cooking oils and trans fats drive systemic inflammation, worsen PCOS acne, and impair insulin signaling.',
      betterSwap:
          'Roasted makhana, roasted chana, air-fried/tawa handvo, or sprouted kala chana chaat.',
    ),
    PcosAvoidFood(
      name: 'Sweetened Protein Bars & Flavored Yogurts',
      category: 'Hidden Sugars',
      whyAvoid:
          'Many commercial bars and yogurts pack maltitol, corn syrup, or 15–20g added sugar that trigger bloating and glucose spikes.',
      betterSwap:
          'Plain hung curd/Greek yogurt with berries & chia seeds, or clean-label Whole Truth Protein.',
    ),
    PcosAvoidFood(
      name: 'Mithai & Desserts on an Empty Stomach',
      category: 'Sweets',
      whyAvoid:
          'Eating sweets alone causes a sharp glucose-insulin rollercoaster; pairing sweets after protein/fiber blunts the spike.',
      betterSwap:
          'Have 1–2 squares of 70%+ dark chocolate or dates + almonds right after a balanced meal instead of on an empty stomach.',
    ),
    PcosAvoidFood(
      name: 'Heavy Refined-Carb Dinners Late at Night',
      category: 'Timing & Digestion',
      whyAvoid:
          'Insulin sensitivity naturally drops at night; large white-rice or maida meals at 10–11 PM disturb sleep and morning fasting sugar.',
      betterSwap:
          'Keep dinner protein-forward & lighter on carbs (paneer/tofu + veggies + small portion millet khichdi or 1 multigrain roti).',
    ),
    PcosAvoidFood(
      name: 'Excess Caffeine on an Empty Stomach',
      category: 'Hormones & Cortisol',
      whyAvoid:
          'Coffee/strong chai first thing in the morning can spike cortisol and worsen anxiety, jitteriness, and hormone imbalance.',
      betterSwap:
          'Start with methi water + soaked almonds first, then have chai/coffee alongside or after breakfast.',
    ),
  ];
}
