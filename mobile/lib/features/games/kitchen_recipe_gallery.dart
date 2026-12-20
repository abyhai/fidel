import 'package:flutter/material.dart';

import '../../core/design/fidel_theme.dart';
import '../../core/design/mascot.dart';
import '../../core/games/life_play.dart';
import '../../core/localization/fidel_strings.dart';

/// Presentation only: the owning screen supplies saved state and guarded starts.
class KitchenWelcome extends StatelessWidget {
  const KitchenWelcome(
      {super.key, required this.amharic, required this.completed});
  final bool amharic;
  final Set<LifeMissionId> completed;

  @override
  Widget build(BuildContext context) {
    final strings = FidelStrings(amharic);
    final recipes = [
      for (final meal in KitchenMeal.values)
        ...lifeMissions.where((mission) => mission.meal == meal),
    ];
    final count =
        recipes.where((mission) => completed.contains(mission.id)).length;
    final badge = count >= 9
        ? 'master'
        : count >= 6
            ? 'builder'
            : count >= 3
                ? 'explorer'
                : 'start';
    final copy =
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(strings.message('life.world.kitchen'),
          style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 8),
      Text(strings.message('life.kitchen.choose')),
    ]);
    const friend = ExcludeSemantics(
        child: ClipOval(
            child: ColoredBox(
                color: FidelColors.sunbeam,
                child: MascotImage(
                    mascot: FidelMascot.buna,
                    size: 118,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter))));
    return Container(
      key: const ValueKey('kitchen-welcome'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: FidelColors.peach,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white, width: 2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (MediaQuery.textScalerOf(context).scale(16) > 21) ...[
          const Center(child: friend),
          const SizedBox(height: 12),
          copy,
        ] else
          Row(children: [
            Expanded(child: copy),
            const SizedBox(width: 16),
            friend
          ]),
        const SizedBox(height: 20),
        Text(strings.message('life.kitchen.chef.$badge'),
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(strings.message('life.kitchen.recipes_done', [count, 9])),
        const SizedBox(height: 10),
        ExcludeSemantics(child: LayoutBuilder(builder: (context, box) {
          final size = ((box.maxWidth - 32) / 9).clamp(16.0, 30.0);
          return Wrap(spacing: 4, runSpacing: 4, children: [
            for (final recipe in recipes)
              Container(
                  key: ValueKey('kitchen-sticker-${recipe.id.name}'),
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                      color: completed.contains(recipe.id)
                          ? FidelColors.primary
                          : Colors.white,
                      borderRadius: BorderRadius.circular(10)),
                  child: Icon(
                      completed.contains(recipe.id)
                          ? Icons.star_rounded
                          : Icons.restaurant_rounded,
                      size: (size - 6).clamp(10.0, 20.0),
                      color: completed.contains(recipe.id)
                          ? FidelColors.sunbeam
                          : FidelColors.muted)),
          ]);
        })),
      ]),
    );
  }
}

class KitchenRecipeGallery extends StatelessWidget {
  const KitchenRecipeGallery(
      {super.key,
      required this.amharic,
      required this.completed,
      required this.isUnlocked,
      required this.onOpen});
  final bool amharic;
  final Set<LifeMissionId> completed;
  final bool Function(LifeMission) isUnlocked;
  final ValueChanged<LifeMission>? onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = FidelStrings(amharic);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final meal in KitchenMeal.values) ...[
        const SizedBox(height: 24),
        Row(children: [
          ExcludeSemantics(
              child: CircleAvatar(
                  backgroundColor: mealColor(meal),
                  child: Icon(
                      switch (meal) {
                        KitchenMeal.breakfast => Icons.wb_sunny_rounded,
                        KitchenMeal.lunch => Icons.restaurant_rounded,
                        KitchenMeal.dinner => Icons.nightlight_round,
                      },
                      color: FidelColors.ink))),
          const SizedBox(width: 10),
          Expanded(
              child: Text(strings.message('life.kitchen.meal.${meal.name}'),
                  style: Theme.of(context).textTheme.titleLarge)),
        ]),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, box) {
          final largeText = MediaQuery.textScalerOf(context).scale(16) > 21;
          final columns = largeText || box.maxWidth < 560
              ? 1
              : box.maxWidth >= 900
                  ? 3
                  : 2;
          final width = (box.maxWidth - 14 * (columns - 1)) / columns;
          return Wrap(spacing: 14, runSpacing: 16, children: [
            for (final mission
                in lifeMissions.where((mission) => mission.meal == meal))
              SizedBox(
                  width: width,
                  child: _RecipeCard(
                      mission: mission,
                      strings: strings,
                      completed: completed.contains(mission.id),
                      unlocked: isUnlocked(mission),
                      onTap: onOpen != null && isUnlocked(mission)
                          ? () => onOpen!(mission)
                          : null)),
          ]);
        }),
      ],
    ]);
  }
}

Color mealColor(KitchenMeal meal) => switch (meal) {
      KitchenMeal.breakfast => FidelColors.peach,
      KitchenMeal.lunch => FidelColors.mint,
      KitchenMeal.dinner => FidelColors.lavender,
    };

class _RecipeCard extends StatelessWidget {
  const _RecipeCard(
      {required this.mission,
      required this.strings,
      required this.completed,
      required this.unlocked,
      required this.onTap});
  final LifeMission mission;
  final FidelStrings strings;
  final bool completed, unlocked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final status = completed
        ? strings.message('life.star_earned')
        : unlocked
            ? strings.message('life.level', [mission.level])
            : strings.message('life.locked', [mission.requiredStars]);
    return MergeSemantics(
        child: Semantics(
      key: ValueKey('kitchen-card-${mission.id.name}'),
      button: true,
      enabled: onTap != null,
      label: '${strings.message(mission.titleKey)}. $status',
      onTap: onTap,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration:
            BoxDecoration(borderRadius: BorderRadius.circular(24), boxShadow: [
          BoxShadow(color: mealColor(mission.meal!), offset: const Offset(0, 5))
        ]),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(
                  color: completed ? FidelColors.primary : FidelColors.border,
                  width: completed ? 2 : 1)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ExcludeSemantics(
                      child: ColoredBox(
                          color: mealColor(mission.meal!),
                          child: SizedBox(
                              height: 140,
                              child: Center(
                                  child: KitchenDishArt(mission.id,
                                      size: const Size(200, 140)))))),
                  ListTile(
                    key: ValueKey('life-mission-${mission.id.name}'),
                    enabled: onTap != null,
                    contentPadding: const EdgeInsets.all(16),
                    title: Text(strings.message(mission.titleKey),
                        style: const TextStyle(
                            color: FidelColors.ink,
                            fontSize: 19,
                            fontWeight: FontWeight.w800)),
                    subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(status,
                            style: const TextStyle(
                                color: FidelColors.muted, fontSize: 13))),
                    trailing: ExcludeSemantics(
                        child: CircleAvatar(
                            backgroundColor: unlocked
                                ? FidelColors.primary
                                : FidelColors.cream,
                            child: Icon(
                                completed
                                    ? Icons.star_rounded
                                    : unlocked
                                        ? Icons.play_arrow_rounded
                                        : Icons.lock_outline_rounded,
                                color: completed
                                    ? FidelColors.sunbeam
                                    : unlocked
                                        ? Colors.white
                                        : FidelColors.muted))),
                  ),
                ]),
          ),
        ),
      ),
    ));
  }
}

/// Original vector dishes. Illustrations are decorative, not recipe directions.
class KitchenDishArt extends StatelessWidget {
  const KitchenDishArt(this.mission, {super.key, required this.size});
  final LifeMissionId mission;
  final Size size;
  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
      size: size, child: CustomPaint(painter: _DishPainter(mission)));
}

class _DishPainter extends CustomPainter {
  const _DishPainter(this.mission);
  final LifeMissionId mission;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 200, size.height / 140);
    final paint = Paint()..isAntiAlias = true;
    void oval(Rect rect, Color color) {
      paint.color = color;
      canvas.drawOval(rect, paint);
    }

    void dot(double x, double y, Color color, [double radius = 4]) {
      paint.color = color;
      canvas.drawCircle(Offset(x, y), radius, paint);
    }

    void rounded(Rect rect, Color color, double radius) {
      paint.color = color;
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(radius)), paint);
    }

    const tomato = Color(0xFFE56F59);
    const green = Color(0xFF4D9C68);
    const cream = Color(0xFFF5DFAD);
    oval(const Rect.fromLTWH(25, 110, 150, 16), const Color(0x200D4560));
    oval(const Rect.fromLTWH(21, 15, 158, 110), Colors.white);
    oval(const Rect.fromLTWH(33, 25, 134, 86), const Color(0xFFE5F1F4));
    if (mission == LifeMissionId.avocadotoast) {
      rounded(const Rect.fromLTWH(53, 33, 95, 69), const Color(0xFFB47741), 18);
      rounded(const Rect.fromLTWH(59, 36, 83, 59), const Color(0xFFF1C68A), 15);
      for (var i = 0; i < 4; i++) {
        oval(Rect.fromLTWH(67 + i * 13.0, 41, 17, 46), green);
        oval(Rect.fromLTWH(71 + i * 13.0, 44, 9, 39), const Color(0xFFA6CB6D));
      }
      dot(86, 54, tomato, 9);
      dot(119, 76, tomato, 9);
    } else if (mission == LifeMissionId.lunch ||
        mission == LifeMissionId.chickpealunch) {
      oval(const Rect.fromLTWH(38, 29, 124, 78), const Color(0xFFD8AC72));
      for (var i = 0; i < 22; i++) {
        dot(51 + (i * 17 % 96).toDouble(), 39 + (i * 13 % 55).toDouble(),
            const Color(0xFFB78850), 2);
      }
      for (var i = 0; i < 12; i++) {
        dot(
            64 + (i * 7 % 31).toDouble(),
            51 + (i * 9 % 30).toDouble(),
            mission == LifeMissionId.lunch ? const Color(0xFFC98537) : cream,
            5);
      }
      for (var i = 0; i < 5; i++) {
        oval(Rect.fromLTWH(112 + (i % 2) * 10.0, 40 + i * 8.0, 14, 22),
            mission == LifeMissionId.lunch ? const Color(0xFFF1964B) : green);
      }
    } else if (mission == LifeMissionId.pastalunch) {
      for (var i = 0; i < 16; i++) {
        rounded(
            Rect.fromLTWH(51 + (i * 19 % 88).toDouble(),
                36 + (i * 13 % 56).toDouble(), 23, 9),
            const Color(0xFFF5C56C),
            5);
      }
      for (var i = 0; i < 8; i++) {
        dot(57 + (i * 17 % 84).toDouble(), 40 + (i * 11 % 50).toDouble(),
            i.isEven ? tomato : green, 5);
      }
    } else {
      final yogurt = mission == LifeMissionId.yogurtbowl;
      final breakfast = mission == LifeMissionId.breakfast;
      final potato = mission == LifeMissionId.potatopeas;
      oval(const Rect.fromLTWH(42, 30, 116, 77), const Color(0xFFA6C9DC));
      oval(const Rect.fromLTWH(43, 28, 114, 60), yogurt ? Colors.white : cream);
      if (yogurt || breakfast) {
        for (var i = 0; i < 4; i++) {
          oval(Rect.fromLTWH(62 + i * 17.0, 43 + (i % 2) * 14, 17, 14),
              const Color(0xFFF4CD64));
          dot(70 + i * 17.0, 49 + (i % 2) * 14, const Color(0xFFCBAB58), 2);
        }
        for (var i = 0; i < 6; i++) {
          dot(55 + (i * 17 % 86).toDouble(), 42 + (i * 13 % 32).toDouble(),
              yogurt ? tomato : const Color(0xFFC5A879), yogurt ? 5 : 2);
        }
      } else {
        for (var i = 0; i < 18; i++) {
          final color = potato
              ? (i.isEven ? cream : green)
              : i % 3 == 0
                  ? const Color(0xFF9E6750)
                  : i % 3 == 1
                      ? green
                      : const Color(0xFFF9F1D6);
          oval(
              Rect.fromLTWH(
                  52 + (i * 17 % 88).toDouble(),
                  39 + (i * 11 % 36).toDouble(),
                  potato ? 12 : 9,
                  potato ? 10 : 6),
              color);
        }
        if (mission == LifeMissionId.lentilrice) {
          for (var i = 0; i < 7; i++) {
            dot(64 + i * 10.0, 61, tomato, 4);
          }
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DishPainter oldDelegate) =>
      mission != oldDelegate.mission;
}
