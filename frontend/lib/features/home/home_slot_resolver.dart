import '../../core/time/beijing_clock.dart';

enum HomeHeroKind {
  morningPrompt,
  eveningRelax,
  poorMoodGentle,
  todayWorkoutDone,
  daytimeWalk,
}

class HomeSlotResolution {
  const HomeSlotResolution({
    required this.dayKey,
    required this.dateLabel,
    required this.weekdayLabel,
    required this.greeting,
    required this.isEvening,
    required this.heroKind,
    required this.kicker,
    required this.heading,
    required this.description,
    required this.actionLabel,
  });

  final String dayKey;
  final String dateLabel;
  final String weekdayLabel;
  final String greeting;
  final bool isEvening;
  final HomeHeroKind heroKind;
  final String kicker;
  final String heading;
  final String description;
  final String? actionLabel;
}

/// Pure Beijing-time priority resolver for 02 Home (PRD §02.1, A05, A06).
class HomeSlotResolver {
  const HomeSlotResolver._();

  static String greetingForHour(int hour) {
    if (hour < 4) {
      return '夜深了';
    }
    if (hour < 12) {
      return '早安';
    }
    if (hour < 14) {
      return '中午好';
    }
    if (hour < 18) {
      return '下午好';
    }
    return '晚上好';
  }

  static HomeSlotResolution resolve({
    required DateTime nowUtc,
    String? skippedDayKey,
    String? todayJournalMood,
    int todayValidWorkoutCount = 0,
    String? morningFactsSummary,
  }) {
    final bjt = BeijingDateTime.fromUtc(nowUtc);
    final dayKey = bjt.dayKey;
    final greeting = greetingForHour(bjt.hour);
    final isEvening = bjt.isEveningSlot;
    final hasJournal = todayJournalMood != null && todayJournalMood.isNotEmpty;
    final skippedToday = skippedDayKey == dayKey;

    if (bjt.isMorningPromptSlot && !hasJournal && !skippedToday) {
      return HomeSlotResolution(
        dayKey: dayKey,
        dateLabel: bjt.dateLabel,
        weekdayLabel: bjt.weekdayLabel,
        greeting: greeting,
        isEvening: false,
        heroKind: HomeHeroKind.morningPrompt,
        kicker: '晨间问候',
        heading: '昨晚休息得怎么样？',
        description:
            (morningFactsSummary != null && morningFactsSummary.isNotEmpty)
                ? morningFactsSummary
                : '选个感受，记下这一晚',
        actionLabel: null,
      );
    }

    if (isEvening) {
      return HomeSlotResolution(
        dayKey: dayKey,
        dateLabel: bjt.dateLabel,
        weekdayLabel: bjt.weekdayLabel,
        greeting: greeting,
        isEvening: true,
        heroKind: HomeHeroKind.eveningRelax,
        kicker: '睡前时光',
        heading: '放松一下，准备好眠',
        description: '听雨声和煤球的呼噜声',
        actionLabel: '去听雨声',
      );
    }

    if (todayJournalMood == 'poor') {
      return HomeSlotResolution(
        dayKey: dayKey,
        dateLabel: bjt.dateLabel,
        weekdayLabel: bjt.weekdayLabel,
        greeting: greeting,
        isEvening: false,
        heroKind: HomeHeroKind.poorMoodGentle,
        kicker: todayValidWorkoutCount > 0 ? '煤球的鼓励' : '今日建议',
        heading: '慢一点，也没关系',
        description: todayValidWorkoutCount > 0
            ? '今天动过啦，记得多休息、喝口水'
            : '按今天舒服的节奏慢慢来',
        actionLabel: todayValidWorkoutCount > 0 ? '查看本周' : '轻松走 10 分钟',
      );
    }

    if (todayValidWorkoutCount > 0) {
      return HomeSlotResolution(
        dayKey: dayKey,
        dateLabel: bjt.dateLabel,
        weekdayLabel: bjt.weekdayLabel,
        greeting: greeting,
        isEvening: false,
        heroKind: HomeHeroKind.todayWorkoutDone,
        kicker: '煤球的鼓励',
        heading: '今天动过啦，真棒！',
        description: '休息一下，喝口水吧',
        actionLabel: '查看本周',
      );
    }

    return HomeSlotResolution(
      dayKey: dayKey,
      dateLabel: bjt.dateLabel,
      weekdayLabel: bjt.weekdayLabel,
      greeting: greeting,
      isEvening: false,
      heroKind: HomeHeroKind.daytimeWalk,
      kicker: '今日建议',
      heading: '一起出去走走吧！',
      description: '起身透透气，换个心情',
      actionLabel: '轻松走 10 分钟',
    );
  }
}
