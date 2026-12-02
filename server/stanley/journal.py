"""Writing things down (build 26): a private journal entry on your own
photo, a reflection at the end of your week, and the circle's question of
the week, answered privately and read together. Pure functions only, like
`physics.py`: the weeks, the limits, and the forty questions.

What each one is, and who reads it:

- A journal entry ("Anything else about today?") is the photo's owner's
  alone: never in the feed, never in a payload anyone else gets. It lives
  exactly as long as the photo does for its owner: while the photo is in
  Today, and after that only if the owner held it. Deleted, purged or let go
  of, it goes with the photo (`decay.py`).
- A reflection ("How was your week?") is the writer's alone too, and doesn't
  decay. It's kept until they delete it or their account.
- The circle's question is one per circle per week, Monday to Monday in
  UTC (a circle spans time zones, so its week can't be anyone's local one).
  Answers stay sealed until Saturday 00:00 UTC, then everyone in the circle
  can read them together, whether they answered or not. Answering closes
  when they open: nobody answers having read the others first. A member
  reads the weeks they were in the circle for, not the ones before they
  joined, so an answer is never read by someone it wasn't written for.

None of them counts anything, and none sends a notification.

Since build 85 the circle's question is a daily one (`DAILY_QUESTIONS`,
and who answers and when in `questions.py`); the weekly questions above
are kept so the weeks already answered stay readable. The journal's
writing prompts (build 63) began as a copy of them; since build 95 the app's
are its own, each shortened to fit one line (`ios/Stanley/WritingPrompts.swift`),
and nothing here needs changing with them.
"""
from __future__ import annotations

import hashlib
import random
from datetime import date, datetime, time, timedelta, timezone
from zoneinfo import ZoneInfo

JOURNAL_MAX = 1000
REFLECTION_MAX = 500
ANSWER_MAX = 300

# The journal as a book (build 45): a page a day, in the writer's own words
# and ink, read by nobody else. The app shows no limit ("it's a journal");
# this one exists only so a single request can't be made arbitrarily large,
# and is far past what anyone writes in a day (about fifty pages of a book).
PAGE_MAX = 50_000
# How many stretches of ink a page may be sent in: far more than a hand
# changes pens in a day, and a bound on the request.
RUNS_MAX = 2_000
INKS = ("black", "violet", "red")
# "blue" was the second ink's name until build 98; a build before it still
# sends it and only knows it, so it is read as violet and, for those builds,
# sent back as blue (`ink_out`).
LEGACY_INKS = {"blue": "violet"}


def ink_in(name: str) -> str:
    """An ink name as sent by any build, in today's name."""
    return LEGACY_INKS.get(name, name)


def ink_out(name):
    """An ink name as the asking build can read it: a build before 98 knows
    "blue" and turns any other name it doesn't know into black."""
    from .builds import client_build

    build = client_build.get()
    if name == "violet" and build is not None and build < 98:
        return "blue"
    return name
# What a journal may be called: short enough to stay on its cover in the
# hand (build 76; it was 60).
TITLE_MAX = 40

# A reflection is written on Sunday evening (the app asks from 6pm until
# midnight). One sent in the small hours of Monday still belongs to the week
# it's about, so a slow send at 00:01 isn't filed under a week that has
# barely begun, and doesn't take that week's place.
REFLECTION_GRACE = timedelta(hours=6)

# The circle's question opens on Monday and its answers on Saturday, 00:00
# UTC both.
REVEAL_AFTER = timedelta(days=5)

QUESTIONS = [
    "What's something you believed at the start of this week that you're not sure about anymore?",
    "What moment this week would you relive if you could?",
    "What's something you didn't say this week but wanted to?",
    "If this week had a title, what would it be and why?",
    "What's something you noticed that nobody else seemed to?",
    "What felt heavy this week, and did it get lighter?",
    "What would your week look like from someone else's eyes?",
    "What's a conversation you had this week that stuck with you?",
    "What are you carrying into next week that you wish you could leave behind?",
    "What's something small that happened that might matter more than you think?",
    "Where did your mind keep going this week when it wandered?",
    "What's something you did for the first time, even if it was tiny?",
    "What would you want to remember about this week five years from now?",
    "What's something you're figuring out right now?",
    "Who were you closest to this week, and why?",
    "What made you feel most like yourself?",
    "What's something you're not ready to talk about but could write about?",
    "What surprised you about yourself this week?",
    "If you could give this week a color, what would it be?",
    "What are you slowly becoming?",
    "What question should you be asking yourself right now?",
    "What's something you let go of this week?",
    "What's the difference between who you were on Monday and who you are now?",
    "What does your week look like if you only count the quiet moments?",
    "What's one thing you want to be true about next week?",
    "What are you pretending is fine?",
    "What did you make time for, and what made time for itself?",
    "What would you write on a postcard to your future self about this week?",
    "What's a feeling you had this week that you don't have a word for?",
    "What are you building, even if nobody can see it yet?",
    "What mattered more than you expected?",
    "What's something you keep coming back to in your head?",
    "What would this week's photo look like if you could only take one?",
    "What are you grateful for that you didn't expect?",
    "What's the most honest thing you could say about where you are right now?",
    "What did you learn about someone in your circle this week?",
    "What's something you want but haven't admitted to yourself?",
    "What does rest look like for you right now?",
    "What question would you want your circle to answer honestly?",
    "What's one line you'd write in a letter to the person you were a year ago?",
]


def _monday(day: date) -> date:
    return day - timedelta(days=day.weekday())


def question_week(now: datetime) -> date:
    """The Monday (UTC) of the circle's current week."""
    return _monday(now.astimezone(timezone.utc).date())


def reveals_at(week_start: date) -> datetime:
    """When a week's answers open: its Saturday, 00:00 UTC."""
    return datetime.combine(week_start, time(0), tzinfo=timezone.utc) + REVEAL_AFTER


def revealed(week_start: date, now: datetime) -> bool:
    return now >= reveals_at(week_start)


def last_revealed_week(now: datetime) -> date:
    """The newest week whose answers are open: this one from Saturday on,
    otherwise last week."""
    week = question_week(now)
    return week if revealed(week, now) else week - timedelta(days=7)


def reflection_week(now: datetime, tz_name: str) -> date:
    """The Monday of the person's own week, in their time zone, for a
    reflection written now. Until 6am on Monday it's still the week just
    ended (`REFLECTION_GRACE`)."""
    local = now.astimezone(ZoneInfo(tz_name)) - REFLECTION_GRACE
    return _monday(local.date())


def local_day(now: datetime, tz: str) -> date:
    """The calendar day it is for someone in `tz`: the day a page written now
    belongs to. An unknown zone reads as UTC."""
    try:
        zone = ZoneInfo(tz)
    except Exception:
        zone = timezone.utc
    return now.astimezone(zone).date()


def week_end(week_start: date) -> date:
    """The week's Sunday."""
    return week_start + timedelta(days=6)


def pick_question(recent: list[str], rng: random.Random | None = None) -> str:
    """This week's question for a circle: any of the forty that isn't among
    its last thirty-nine, so none comes round again within forty weeks.
    `recent` is the circle's questions, newest first."""
    rng = rng or random.SystemRandom()
    used = set(recent[: len(QUESTIONS) - 1])
    fresh = [q for q in QUESTIONS if q not in used]
    return rng.choice(fresh or QUESTIONS)


def pairings(day: date, circle_id: str, writer_ids: list[str]) -> list[tuple[str, str | None]]:
    """Who faces whom in a circle's shared journal on a day (build 51): a
    pure function of the day, the circle and who wrote, so every member is
    shown the same spreads. A round robin: with the same people writing,
    each day turns the wheel one place, so a writer faces someone different
    each day until they've faced everyone. With an odd number one page is
    alone (a different person each day), and that spread comes last."""
    writers = sorted(set(writer_ids))
    if not writers:
        return []
    seats: list[str | None] = list(writers)
    if len(seats) % 2:
        seats.append(None)
    count = len(seats)
    if count == 2:
        lineup = seats
    else:
        # Each circle starts its wheel somewhere of its own.
        start = int(hashlib.sha256(circle_id.encode()).hexdigest()[:8], 16)
        turn = (day.toordinal() + start) % (count - 1)
        rest = seats[1:]
        lineup = [seats[0]] + rest[turn:] + rest[:turn]
    pairs: list[tuple[str, str | None]] = []
    alone: tuple[str, None] | None = None
    for i in range(count // 2):
        a, b = lineup[i], lineup[count - 1 - i]
        if a is None or b is None:
            alone = (a or b, None)
        else:
            # Which of the two is on the left turns with the days as well.
            pairs.append((a, b) if (day.toordinal() + i) % 2 == 0 else (b, a))
    return pairs + ([alone] if alone else [])


# --- The circle's question of the day (build 85) ------------------------------
#
# One a day per circle, the same for everyone in it, each person answering
# on their own calendar day. The forty weekly questions, said of a day, then
# eighty more, so a circle goes four months before one comes round again.

DAILY_QUESTIONS = [
    "What's something you believed this morning that you're not sure about anymore?",
    "What moment today would you relive if you could?",
    "What's something you didn't say today but wanted to?",
    "If today had a title, what would it be and why?",
    "What's something you noticed that nobody else seemed to?",
    "What felt heavy today, and did it get lighter?",
    "What would your day look like from someone else's eyes?",
    "What's a conversation you had today that stuck with you?",
    "What are you carrying into tomorrow that you wish you could leave behind?",
    "What's something small that happened that might matter more than you think?",
    "Where did your mind keep going today when it wandered?",
    "What's something you did for the first time, even if it was tiny?",
    "What would you want to remember about today five years from now?",
    "What's something you're figuring out right now?",
    "Who were you closest to today, and why?",
    "What made you feel most like yourself?",
    "What's something you're not ready to talk about but could write about?",
    "What surprised you about yourself today?",
    "If you could give today a color, what would it be?",
    "What are you slowly becoming?",
    "What question should you be asking yourself right now?",
    "What's something you let go of today?",
    "What's the difference between who you were this morning and who you are now?",
    "What does your day look like if you only keep the quiet moments?",
    "What's one thing you want to be true about tomorrow?",
    "What are you pretending is fine?",
    "What did you make time for, and what made time for itself?",
    "What would you write on a postcard to your future self about today?",
    "What's a feeling you had today that you don't have a word for?",
    "What are you building, even if nobody can see it yet?",
    "What mattered more than you expected?",
    "What's something you keep coming back to in your head?",
    "What didn't make it into today's photo?",
    "What are you grateful for that you didn't expect?",
    "What's the most honest thing you could say about where you are right now?",
    "What did you learn about someone in your circle today?",
    "What's something you want but haven't admitted to yourself?",
    "What does rest look like for you right now?",
    "What question would you want your circle to answer honestly?",
    "What's one line you'd write in a letter to the person you were a year ago?",
    "What's the first thing you remember about today?",
    "What sound from today would you keep?",
    "Who made you laugh today?",
    "What did you eat today that you'd happily eat again tomorrow?",
    "Where were you at noon, and what were you thinking?",
    "What did you see today that you'd like to show someone here?",
    "What did you put off today, and what was underneath it?",
    "What did the light look like where you were today?",
    "What's a small kindness you noticed today?",
    "What did you change your mind about today?",
    "What would you tell yesterday's you about today?",
    "What was the best part of your day, however small?",
    "What did you do today that nobody will ever know about?",
    "What's a song that fits today?",
    "What were you waiting for today?",
    "Where did you feel most at home today?",
    "What's something you're looking forward to that's still a while away?",
    "What did someone say today that you want to remember word for word?",
    "What made today different from yesterday?",
    "What would you do with an extra hour today?",
    "What did your hands spend most of today doing?",
    "What's the smallest thing that made you happy today?",
    "What did you learn today, about anything at all?",
    "What were you brave about today, even a little?",
    "Who did you think about today without telling them?",
    "What's something you'd like to ask someone in this circle?",
    "What did today smell like?",
    "What's one thing you'd keep exactly the same about today?",
    "What took longer than you thought it would today?",
    "What did you see out of a window today?",
    "When did you feel most awake today?",
    "What did you need today that you didn't get?",
    "What did you give today without being asked?",
    "What's something you're proud of that you wouldn't say out loud?",
    "What's a place you passed today that you'd like to know more about?",
    "What did you almost do today?",
    "What did you read, watch or hear today that stayed with you?",
    "Where did today go off-plan, and was it better or worse for it?",
    "What does tonight look like from where you are?",
    "What did you do today just because you wanted to?",
    "What's something you'd tell this circle that you haven't yet?",
    "What's a question someone asked you today?",
    "What made you slow down today?",
    "What part of today would make a good story later?",
    "What did you notice about the weather today, or manage to ignore?",
    "What reminded you of home today?",
    "What did you hear yourself say today that sounded like someone else?",
    "Who would you have liked to spend today with?",
    "What's one thing you'd undo about today, if you could?",
    "What are you curious about right now?",
    "What was hard today that you handled anyway?",
    "What would you name the place you spent most of today?",
    "What did you forget today, and did it matter?",
    "What's the last thing that made you stop and look?",
    "What did you see today that you'd want to draw?",
    "What felt easy today that used to be hard?",
    "What's a small plan you made today?",
    "Who did you see today that you don't usually see?",
    "What's something you hope stays the same for a long time?",
    "What did today ask of you?",
    "What did you leave unfinished today, on purpose?",
    "What's a word you'd use for today, and why that one?",
    "Where would you have gone today if you could have gone anywhere?",
    "What did you find funny today that nobody else did?",
    "What made you feel looked after today?",
    "What did you carry with you all day?",
    "What would you like more of tomorrow?",
    "What did you walk past today without stopping?",
    "What's something you'd like to get better at, slowly?",
    "What surprised you about someone today?",
    "What did you say yes to today?",
    "What did you say no to today?",
    "What were you thinking about just before you fell asleep last night?",
    "What's something ordinary from today you'd miss if it were gone?",
    "When were you just watching today, and what did you see?",
    "What was the kindest thing you said to yourself today?",
    "What do you want to remember to tell someone tomorrow?",
    "What did today teach you about the people around you?",
    "Where did you sit longest today, and what was around you?",
    "If today were a page in a book, what would happen on the next one?",
]

# A nudge (§10 N8) never reaches anyone at night, by their own clock: not
# from 11pm, nor before 8am.
NUDGE_QUIET_FROM = 23
NUDGE_QUIET_UNTIL = 8


def day_ends(day: date, tz: str | None) -> datetime:
    """The moment that day is over for someone in `tz`: midnight as it ends.
    An unknown zone reads as UTC."""
    try:
        zone = ZoneInfo(tz) if tz else timezone.utc
    except Exception:
        zone = timezone.utc
    after = day + timedelta(days=1)
    return datetime(after.year, after.month, after.day, tzinfo=zone).astimezone(timezone.utc)


def night_for(now: datetime, tz: str | None) -> bool:
    """Whether it's too late or too early, where they are, for a nudge."""
    try:
        zone = ZoneInfo(tz) if tz else timezone.utc
    except Exception:
        zone = timezone.utc
    hour = now.astimezone(zone).hour
    return hour >= NUDGE_QUIET_FROM or hour < NUDGE_QUIET_UNTIL


def pick_daily_question(recent: list[str], rng: random.Random | None = None) -> str:
    """A day's question for a circle: any that isn't among its most recent
    days' (all but one of the bank), so none comes round again within as
    many days as there are questions. `recent` is newest first."""
    rng = rng or random.SystemRandom()
    used = set(recent[: len(DAILY_QUESTIONS) - 1])
    fresh = [q for q in DAILY_QUESTIONS if q not in used]
    return rng.choice(fresh or DAILY_QUESTIONS)
