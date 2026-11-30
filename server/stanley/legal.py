"""Terms of Use and the Privacy Policy, served as plain pages at /terms and
/privacy (build 18): App Store Connect asks for a privacy policy URL, and
these are it. The app shows the same words natively (`ios/Stanley/
Legal.swift`); `tests/test_legal.py` fails if the two ever differ.

Each document is a list of sections, each a heading (or None) and its
lines. A line starting with "- " is a list item, and one starting with
"## " is a subheading within the section.

Every claim here is about what the code does. When the code changes what
it collects, keeps, shares or deletes, change the words with it, and
`PRIVACY_LABEL.md` too. No straight double quotes or backslashes in the
text: it's copied into Swift string literals verbatim.
"""
from __future__ import annotations

from html import escape

CONTACT = "ayushkapileshwar@gmail.com"
# The Terms' date, and the Privacy Policy's own. The Privacy Policy changed on
# November 30, 2026 (build 89): Quiet This Circle, which was the mute for
# a circle's pages, now quiets everything the circle sends and its news on
# the Journal's first page; a letter still comes. Before that, on
# November 29, 2026 (build 85): the circle's question is asked daily, its
# answers kept as a page in each member's journal (in the circle's shared
# journal since build 87, the wording changed the same day), and a seventh notice,
# Nudges, carries the name of someone still waiting on your answer. The same
# day, for build 87: up to two photos on a journal page, kept with the page,
# seen by whoever the page is shared with and nobody else, stored by Cloudflare. Both changed on November 19,
# 2026: the Terms for build 81 (a day's post holds up to three photos, added
# or one taken out until the day ends; the policy's wording of the same rule
# changed with it), and the Privacy Policy, the same day, for the move to R2: photos, profile photos and
# chosen covers stored by Cloudflare, no longer on Fly's disk. Before that, on
# November 17, 2026 (build 79): photos and profile photos you've
# seen kept on your phone, erased a day after you last saw them. Before that,
# on November 16, 2026 (build 76): a photo you may choose from your
# phone for your own journal's cover, kept for you alone. Before that, on
# November 15, 2026 (build 65): the mark on a day is set on that
# day only, from the answer sheet, and stays when a photo from the day is
# deleted. Both changed before that on November 14, 2026: the journal as a book (build 45), whose pages are kept
# for their writer alone, and a Journal widget that keeps a few days' opening
# lines on the phone; and, the same day, the shared journal (build 51): a
# page its writer chooses to share is read by that circle, and a reader's
# heart on it is shown to the writer alone; and, still the same day (build
# 52), a page shared with one person in a circle, read by that person and
# its writer alone, and the mark a person may leave on their day after
# posting a photo, kept for them alone; and, the same day again (build 57),
# a sixth notice, when a page lands in a shared journal you read, carrying
# the writer's name and the circle's, mutable per journal. Before that, November 13: letters to the circle (build
# 42), which the circle reads unsigned while the server keeps who wrote each;
# November 12:
# the Home Screen widget (build 40), which keeps small copies of a few photos
# and a note on the phone, so a deleted photo can stay in someone's widget
# for up to a day; November 11: two reminders
# a person may set for themselves (build 39), so five notices, not three;
# November 7: Circle Posts, which carries the poster's name to the people in
# their circle who turned it on (build 37); and November 4: the board's own notes (build 27) and Face ID or
# Touch ID (build 29).
EFFECTIVE = "November 19, 2026"
PRIVACY_EFFECTIVE = "November 30, 2026"

PRIVACY: list[tuple[str | None, list[str]]] = [
    (
        "1. Introduction",
        [
            "Stanley is built by Ayush Kapileshwar. This policy explains what data Stanley collects, how it's used, and your rights.",
            "Stanley is a small app for small circles of people who know each other: one post a day, seen only by your circle, fading unless someone keeps it. We've tried to collect only what that needs, and to say plainly what it is. When this policy says “we” or “us”, it means Stanley and the person who builds it.",
            "This policy covers the Stanley app for iPhone and the server it talks to. It's effective November 30, 2026.",
        ],
    ),
    (
        "2. What we collect",
        [
            "## Account data",
            "- Your display name, which you enter, or which Sign in with Apple gives us the first time you sign in if you choose to share it",
            "- Your username, which you choose",
            "- An identifier from Sign in with Apple, so we recognize you when you sign in again. It's a code Apple makes for Stanley alone, not your Apple Account's email or password",
            "- Your profile photo, if you add one",
            "- Your bio, if you write one",
            "- The circles you're in, when you joined them, and which ones you started",
            "- Your settings, such as which notifications you've turned on and which circles you've quieted",
            "## Content you create",
            "- Photos you post. We keep each one at full size, with smaller copies for the app to show",
            "- When each photo was taken. That's the only photo metadata we keep: everything else, including any location, is removed before a photo is stored",
            "- Captions and the place names you put on your photos",
            "- Stories you add to photos, your answers to “What do you remember?”",
            "- Notes you leave on your circle's board",
            "- Journal entries you write on your own photos, and your reflections on your week. Only you ever see these",
            "- The pages you write in your journal, one for a day, the ink you chose for each, the name you give the journal, up to two photos you put on a page, and a photo you choose from your phone for its cover. Only you ever see these, except a page you choose to share with a circle or with one person in it",
            "- The mark you may leave on your day: one of five, with no words attached, on that day only. Only you ever see it",
            "- Your answers to your circle's question of the day",
            "- Letters you write to your circle. Your circle reads them without your name. We keep who wrote each one, as described below",
            "- Who was there: the people you tag on a photo",
            "- The photos you like and hold, and any private note you keep with a held photo",
            "- Reports you make and the people you block",
            "## Collected automatically",
            "- Your time zone, so your day starts at your midnight and a notice set for a time of day arrives at that time where you are",
            "- Your town and country, only if you allow location, sent when you open the World tab to choose which headlines to show you. We don't store them with your account",
            "- A notification token for your phone, only if you turn on a notification. Apple gives it to your phone so we can send it the notices you asked for",
            "- Crash reports, through Sentry, when crash reporting is on in your version of the app: what went wrong in the code, your iPhone model, the iOS and app versions, and a short trail of what the app did just before, such as opening Held or posting a photo. They're anonymous, with no account, name, photo or location attached, and the trail never says what you wrote, whose photo it was or who you are",
            "- Your phone's IP address, which our host receives with each request in order to answer it, as every internet service does. We don't keep it with your account or use it to identify you",
            "## About location",
            "If you allow location, your phone uses it to suggest a place name for a new photo, by asking Apple's maps service what's there. Those coordinates stay between your phone and Apple: Stanley's servers never receive GPS coordinates. Only the place name you keep on a photo reaches us, and you can change or clear it. For a photo from your library, the suggestion comes from the location saved in that photo, worked out on your phone the same way.",
            "## What we don't collect",
            "- Your email address. Stanley doesn't ask Apple for it, so we never receive it, real or relayed",
            "- Your phone number",
            "- Your contacts or address book",
            "- Precise location or GPS coordinates",
            "- Your photo library. The system's photo picker gives Stanley only the one photo you choose, and your phone removes its metadata before it's sent",
            "- Browsing, usage or analytics data. Nothing in Stanley records what you tap, view or open, except that short trail, which stays on your phone and is sent only with a crash report",
            "- Advertising identifiers",
            "- Biometric data. If you lock Stanley with Face ID or Touch ID, your iPhone checks your face or fingerprint; Stanley only learns whether it matched",
        ],
    ),
    (
        "3. How we use your data",
        [
            "We use what we collect to run Stanley, and for nothing else:",
            "- To show your photos, stories, answers and profile to your circle, and theirs to you",
            "- To keep the pages of your journal, your journal entries, your reflections and the marks you leave on your days, and show them to you alone, or, for a page you share, to the circle or the one person you shared it with",
            "- To keep Stanley's rules: one post a day in each circle (up to three photos), the fading, and the keeping",
            "- To run your circles, their invite codes, and your blocks",
            "- To send the notices you've turned on, and only those",
            "- To show headlines from near you, if you've allowed location",
            "- To find and fix crashes",
            "- To review reports and keep people safe",
            "We do not use your data for advertising. There are no ads in Stanley.",
            "We do not sell your data to anyone.",
            "We do not use your photos, or anything else you post, to train AI models, ours or anyone else's.",
            "We don't build a profile of you, and we don't rank you or your photos. Today shows your circle's photos newest first, and that's all.",
        ],
    ),
    (
        "4. How long we keep it",
        [
            "Fading is the point of Stanley, and it applies to your data too.",
            "- A photo is seen for about six days, fading as it goes",
            "- If no one held it, it then becomes a tombstone, and within seven days the photo, its caption, place, likes, tags and stories are permanently deleted from our servers",
            "- A photo someone held stays with them until they let go of it or delete their account, or until the person who posted it deletes it",
            "- When someone deletes a photo they posted, its image is removed everywhere at once, including from the collections of people who held it (a copy kept on someone's phone, or a Home Screen widget, can take up to a day to let go of it, as described below). They keep a note that a memory was there, and the stories they wrote themselves. The person who posted a photo always has the last word",
            "- A journal entry on your photo lasts as long as the photo does for you: while it's in Today, and after that only while you hold it. It's deleted when the photo fades without your hold, when you let go of it, when the photo is deleted, or when you delete the entry",
            "- Reflections don't fade. Each is kept until you delete it or your account",
            "- The pages of your journal don't fade either. Each is kept until you delete it or your account. A photo you put on a page is kept with the page until you take it off, delete the page or delete your account; it's a part of the page, never in Today, and never fades. A photo you choose for your journal's cover is kept until you choose another, put the automatic cover back, or delete your account. A page you've shared with a circle stays in that circle's shared journal until you make it private again, delete it, leave the circle or delete your account. A page you've shared with one person stays shared with them on the same terms, and also goes back to being yours alone if they leave the circle or delete their account. If someone reports a shared page, the report keeps the start of its words so it can be reviewed",
            "- The mark you may leave on your day doesn't fade, and stays when a photo from that day fades or is deleted. A day can be marked, or its mark changed or cleared, only on that day. It's kept until you clear it that day or delete your account",
            "- Your note on your circle's board clears at the end of the day you wrote it, and is deleted from our servers then. If someone reports a note, the report keeps a copy of its words so it can be reviewed",
            "- Your answers to your circle's questions are kept until you delete your account: each day's as that day's page in the circle's shared journal, read by everyone in the circle who was there that day, and the weekly ones Stanley used to ask in the circle's journal",
            "- A letter to your circle is kept sealed until the month it was written in is over for everyone in the circle, then shown for seven days, then deleted from our servers. You can delete yours at any time, before it opens or after. If someone reports a letter, the report keeps a copy of its words and a record of who wrote it, so it can be reviewed after the letter is gone",
            "- When you delete your account, we delete your data right away: your profile, your photos (including ones other people held), your stories, likes, holds, tags, notes, the pages of your journal, the photos on them and the hearts you left on shared ones, your journal's cover photo, the marks you left on your days, journal entries, reflections, answers, letters, settings, notification tokens and circle memberships. What's left is a bare record with nothing about you in it, so that the people who held your photos see “a memory was here” instead of an error, and so that reports can still be reviewed",
            "- Our database is backed up once a day and each backup is kept for seven days, so anything deleted is gone from our backups within seven days",
            "- A notification token is deleted when you sign out on that phone, when you delete your account, or when Apple tells us it no longer works",
            "- Places you've used recently or starred are saved only on your phone, never on our servers, and are erased from your phone when you delete your account there",
            "- Photos you've seen in Stanley are kept on your phone so they open without downloading again, and so are the profile photos of people in your circles. Each is erased from your phone a day after you last saw it, and all of them when you sign out. They never leave your phone. So a photo that someone deletes can stay on your phone, though Stanley no longer shows it, for up to a day after you last saw it",
            "- If you put Stanley's widget on your Home Screen, your phone keeps small copies of a few of your circle's newest photos, and the newest note on its board, so the widget can show them without going online. They never leave your phone, and they're replaced each time you open Stanley. The widget shows a note only on the day it was written, and stops showing a photo and erases its copy about a day after you last opened Stanley, or when the photo's six days are up, whichever comes first. So a photo that someone deletes can stay in your widget until you next open Stanley, for about a day at most. Nothing is kept for a widget while Face ID or Touch ID is required or after you sign out, and if you remove the widget, what was kept for it is erased the next time you open Stanley",
            "- If you put Stanley's Journal widget on your Home Screen, your phone keeps the opening lines of your last few days' pages so the widget can show them without going online. They are only what you wrote yourself, they never leave your phone, and they are erased when you sign out. Nothing is kept for it while Face ID or Touch ID is required",
            "- Headlines aren't about you. We keep each edition for about half an hour before fetching it fresh, and forget a town's headlines once no one has asked for them in a day",
        ],
    ),
    (
        "5. Who we share it with",
        [
            "## Your circle",
            "Your photos, captions, places, stories and tags are seen by the members of the circle you post them to, and your profile by the people who share a circle with you. Likes and holds are different: only the person who posted a photo sees who liked or held it, as faces, never as a number.",
            "When you post a photo, the people in that circle who turned on Circle Posts get a notice with your name, saying you shared a moment. It carries nothing else: not the photo, the caption or the place. People you've blocked, and people who have blocked you, don't get it.",
            "A page you share with one person, and a sealed letter you send to one person, tell that person, unless they turned off Written to You: a notice with your name, saying you wrote them a page or sent them a letter. It never carries your words, the date a letter opens, or a number. A page you put in a circle's shared journal notifies nobody, and neither does a private page or a letter to your circle. People you've blocked, and people who have blocked you, don't get it, nor, for a page, does anyone who has quieted the circle it's in (a letter comes from you, not a circle, so quieting a circle doesn't stop it), and nobody gets more than one an hour from you. Rewriting a page where it already is, or making it private, notifies nobody.",
            "Once you've answered your circle's question of the day, you can tap once to tell the people who haven't answered yet that you're waiting: each gets a notice with your name, saying you're still waiting on them, unless they turned off Nudges. It carries nothing else: not the question, your answer or a number. Nobody gets more than one a day, from anyone in any circle, none is sent between 11 at night and 8 in the morning where they are, and people you've blocked, and people who have blocked you, don't get it. Answering, and reading the answers, notify nobody.",
            "Your journal entries, your reflections and the mark you may leave on your day (one of five, with no labels) are never shown to anyone but you, and neither are the pages of your journal unless you share one, nor a photo you choose for its cover. A page you share with a circle goes into that circle's shared journal, where its members can read it with your name on it, from the day they joined the circle. The photos you put on a page go where the page does: on a page you haven't shared, nobody else sees them. A page you share with one person in a circle is read by that person and you only: nobody else in the circle sees it. You can make a page private again at any time. A reader can leave one heart on a shared page: only the person who wrote the page sees who left one, and Stanley never counts them. Leaving a heart notifies nobody. Your answer to your circle's question of the day is sealed until everyone in the circle has answered it, or until that day has ended for all of them, at the last midnight among them. Until then, once you've answered, you see who is still to answer, as faces, never how many, and nobody sees anyone's words. Then everyone in the circle can read that day's answers together, whether they answered or not, and they're kept as that day's page in the circle's shared journal. Until then, the answer you gave is shown to you alone there, as that day's page waiting to open. People who join later don't see the days before they joined. The answers to the weekly questions Stanley asked before stay in the circle's journal.",
            "Once a month you can write your circle a letter. It is unsigned. When the month's letters open, everyone who was in the circle then reads each letter's words with no name, face or time on it, in an order that says nothing about who wrote it or when, and nobody is told who has written one. A letter is anonymous to your circle, not to us: our server keeps a record of who wrote each letter, so that you can change or delete yours and so that a reported letter can be acted on, and the person who runs Stanley can see who wrote a letter that has been reported. Blocking someone doesn't hide a letter, yours from them or theirs from you, because a letter that disappeared when you blocked someone would tell you who wrote it. If you leave a circle, your letter goes with you only while it is still sealed. And what you write can give you away by itself: a letter is only as anonymous as its words.",
            "People who hold your photo keep it, and can include it when they export their memories. A copy someone has exported is outside Stanley, where we can't delete it. And as with anything you show people, someone could take a screenshot.",
            "## Services that run Stanley",
            "Beyond your circle, we share data only with the services Stanley needs to work:",
            "- Apple, to sign you in, and to deliver the notifications you've turned on (Apple carries the words of each notice to your phone). Place-name suggestions also come from Apple, on your phone",
            "- Fly.io, which hosts our server and database",
            "- Cloudflare, which stores photos, profile photos, the photos you put on your journal's pages and the photos you choose for your journal's cover",
            "- Sentry, which receives anonymous crash reports",
            "- PBS, the BBC and Google News, the sources of The World Today. Our server fetches their headlines; for local news it asks Google News for your town's headlines without saying who asked. Nothing else about you reaches them",
            "When you open a full news article, it loads from the publisher's own website, where their privacy policy applies.",
            "We don't share your data with advertisers, data brokers or analytics companies.",
            "## When the law requires it",
            "We may disclose information if the law requires it, or if we believe in good faith that it's needed to prevent harm to someone, to deal with fraud or abuse, or to protect Stanley and the people who use it.",
        ],
    ),
    (
        "6. Where it's stored and how it's protected",
        [
            "Stanley's server and database are in the United States, hosted by Fly.io in Chicago. Photos are stored in the eastern United States by Cloudflare.",
            "- Every connection between the app and our server is encrypted with HTTPS (TLS)",
            "- Photos are never public. Each one is shown through a signed link that stops working after 15 minutes",
            "- Our database is stored on an encrypted disk, and Cloudflare encrypts photos where it stores them",
            "- Your sign-in is kept in your iPhone's Keychain, and you can lock Stanley with Face ID or Touch ID",
            "We take reasonable care to protect your data, but no system is perfectly secure. If something happens that affects your data, we'll tell you.",
        ],
    ),
    (
        "7. Children",
        [
            "Stanley is not intended for children under 13, and you must be at least 13 to use it.",
            "We don't knowingly collect data from children under 13. If you believe a child under 13 has created an account, contact us and we will delete it.",
        ],
    ),
    (
        "8. Your rights and choices",
        [
            "- Export: your held memories, with their captions and places and your journal entries on them, the pages of your journal with the photos on them and the photo you chose for its cover, the marks you left on your days, your reflections, your answers to your circle's questions, and the letters you've written to your circles that are still on our servers, any time from Settings → Privacy & Security → Export My Memories",
            "- Change: your name, username, bio and photo, any time, from the You tab",
            "- Delete: a page of your journal, a journal entry or a reflection, any time, from where you read it; your account, any time, from Settings → Privacy & Security → About Your Account → Delete Account",
            "- Notifications: five of the seven are off until you turn them on in Settings → Quiet; Written to You and Nudges are on until you turn them off there. None reaches your phone unless you allow Stanley's notifications in iOS, and you can turn any of them off in either place. Two of them are reminders you set for yourself, to leave a note or to share a photo, at a time of day you choose; each is sent at most once a day, and only if you haven't already done it. One, Written to You, tells you when someone writes a page to you or sends you a letter. You can quiet any one circle in Settings → Circle: it then sends you no notifications at all and shows nothing new on the Journal's first page, though a letter to you still comes, since it's from a person, not the circle. One, Nudges, is on until you turn it off: it tells you when someone in your circle who has answered the day's question is still waiting on yours",
            "- Location: you can say no, or change your mind in iOS Settings. Stanley works without it; you type your own places and see national news",
            "- Ask us: for a copy of the data we hold about you, or to correct or delete something, write to us. We'll answer within 30 days",
            "California residents: we do not sell or share personal information as the California Consumer Privacy Act defines those words, and we don't use it for targeted advertising. You have the right to know what we collect, to have it corrected or deleted, and not to be treated differently for asking.",
            "If you're in the European Economic Area, the United Kingdom or Switzerland: we process your data to provide the service you signed up for, with your consent for location and notifications (which you can withdraw any time in Settings), and in our legitimate interest in keeping Stanley working and safe, such as crash reports and reviewing reports. You have the right to access, correct, delete or export your data, to restrict or object to how we use it, and to complain to your local data protection authority.",
        ],
    ),
    (
        "9. International data transfers",
        [
            "Stanley is run from the United States. If you use it from somewhere else, your data is transferred to and processed in the United States, where data protection laws may differ from yours. Wherever you are, we protect it as this policy describes.",
        ],
    ),
    (
        "10. Changes to this policy",
        [
            "We may update this policy as Stanley changes. When we do, we'll change the effective date at the top.",
            "If a change is material, such as collecting something new or using data in a new way, we'll tell you in the app before it takes effect.",
            "If you keep using Stanley after a change takes effect, that means you accept the updated policy. If you don't, you can delete your account at any time.",
        ],
    ),
    (
        "11. Contact",
        [
            f"Questions, requests or worries about your privacy: {CONTACT}",
            "Stanley, Bloomington, Indiana, United States",
        ],
    ),
]

TERMS: list[tuple[str | None, list[str]]] = [
    (
        "1. Introduction and acceptance",
        [
            "Welcome to Stanley. These Terms of Use are an agreement between you and Ayush Kapileshwar, who builds and runs Stanley (“Stanley”, “we”, “us”). They cover the Stanley app and the server it uses.",
            "By creating an account or using Stanley, you agree to these terms and to our Privacy Policy. If you don't agree, please don't use Stanley.",
            "You must be at least 13 years old to use Stanley. If you're under the age of majority where you live, you need a parent's or guardian's permission, and they agree to these terms for you.",
            "These terms are effective November 19, 2026.",
        ],
    ),
    (
        "2. Your account",
        [
            "- You need Sign in with Apple to create an account. It's the only way in",
            "- One account per person. Your account is yours alone: don't share it, sell it, or let anyone else use it",
            "- Keep your phone and your Apple Account secure. You can also lock Stanley with Face ID or Touch ID in Settings",
            "- You're responsible for what happens on your account. If you think someone else has used it, tell us",
            "- Use your own name, or the one your circle knows you by. Don't choose a name or username meant to mislead",
        ],
    ),
    (
        "3. Your content",
        [
            "“Content” means the photos, captions, stories, place names, community notes, tags, the pages of your journal, the marks you leave on your days, journal entries, reflections, answers to your circle's questions, letters to your circle and profile information you create or share on Stanley.",
            "You own your content. Stanley does not claim ownership of anything you post.",
            "To run Stanley, we need your permission to handle it. So you give us a limited, non-exclusive, royalty-free, worldwide license to store your content on our servers, to process it as needed to provide the service (resizing it, cropping it to fit, removing its metadata, and serving it), and to show it to the people Stanley shows it to: the members of the circle you posted it to, the people who hold it, and you.",
            "This license is only for running Stanley. It ends when your content is deleted: when a photo fades and no one has held it, when you delete it, or when you delete your account. Copies that people in your circle exported before then are theirs, and outside our reach.",
            "- Stanley does not use your content for AI training",
            "- Stanley does not license or sell your content to third parties",
            "- Stanley does not use your content for advertising, or show it to anyone outside your circle",
            "You promise that you have the right to share what you post, and that posting it doesn't break these terms or anyone's rights. If other people are in your photo, think about whether they'd want it shared.",
            "## Other people's content",
            "What other people post is theirs. When you hold someone's photo, or export your memories, you're keeping a copy for yourself, the way you'd keep a print a friend gave you. Don't repost it outside Stanley, or use it commercially, without their permission.",
        ],
    ),
    (
        "4. How Stanley works",
        [
            "Stanley is built on a few rules, and they're the point:",
            "- One post a day in each circle you're in, at least 12 hours apart, holding up to three photos you may add to (or take one from) until your day ends. If you delete today's post, you can make it again once; deleting it a second time spends the day",
            "- Photos fade over approximately six days and then disappear, unless someone holds them",
            "- A photo you hold stays with you until you let go of it or delete your account, or until the person who posted it deletes it",
            "- Likes and holds are private: only the person who posted a photo sees who liked or held it, and Stanley never counts them",
            "- You can be in up to 5 circles, and each circle has a soft cap of 100 members",
            "- Anyone with a circle's invite code can join it, so share it only with people you'd want there. The person who started a circle can reset its code and remove members",
            "- Notifications are off until you turn them on, but for the one about pages and letters written to you, which you can turn off; there are only six, two of them reminders you set for yourself",
            "These mechanics may be adjusted as we improve the service. If a change matters to how you use Stanley, we'll tell you in the app.",
        ],
    ),
    (
        "5. Community guidelines",
        [
            "Stanley is for people who know each other. Treat your circle with respect, the way you'd treat them in person.",
            "Don't post or share content that:",
            "- Is illegal, or encourages anything illegal",
            "- Is harmful, threatening, abusive or harassing, or bullies or intimidates anyone",
            "- Is defamatory, or shares someone's private information without their permission",
            "- Is hateful toward people because of who they are, including their race, ethnicity, religion, disability, sex, gender identity or sexual orientation",
            "- Is sexually explicit",
            "- Exploits or endangers minors in any way",
            "- Shows graphic violence",
            "- Impersonates someone else",
            "- You don't have the right to share, including other people's photos or work",
            "Don't use Stanley to spam, phish or distribute malware, and don't try to break, overload, scrape or get around how Stanley works, or to see what you're not meant to see.",
            "There's no tolerance for objectionable content or abusive behavior. Breaking these guidelines may result in your content being removed or your account being terminated.",
            "If someone's content or behavior bothers you, you can report it or block them. Blocking someone means you no longer see each other's photos. Reported content is reviewed within 24 hours.",
            "A letter to your circle is unsigned, and it is still yours. These guidelines apply to it as they do to anything else you post, it can be reported like anything else, and the person who runs Stanley can see who wrote a letter that has been reported.",
        ],
    ),
    (
        "6. Content moderation",
        [
            "- We may remove content that violates these terms or our community guidelines",
            "- We may suspend or terminate accounts for violations, without notice when the situation calls for it",
            "- We review every report within 24 hours, and remove the content, the person who posted it, or both, when that's warranted",
            "- Block and report are there for your safety. Use them whenever you need to",
            "- We comply with applicable laws regarding illegal content, including reporting content that exploits children to the authorities",
            "If you think we've removed your content or account by mistake, write to us and we'll take another look.",
        ],
    ),
    (
        "7. News content",
        [
            "The World Today shows headlines, and some summaries, from third-party news sources: currently PBS News Hour, the BBC and Google News.",
            "Stanley does not create, edit, endorse or verify news content. Each source chooses its own stories, and what they say is theirs.",
            "News is provided for your convenience only. Stanley is not a news service, and we don't guarantee that any story is accurate, complete or current.",
            "A full article opens on the publisher's own website, under the publisher's terms.",
        ],
    ),
    (
        "8. Intellectual property",
        [
            "Stanley, including its name, logo, design, code, words and visual identity, is the property of Ayush Kapileshwar and is protected by copyright, trademark and other laws.",
            "We give you a personal, non-exclusive, non-transferable, revocable license to use the Stanley app on Apple devices you own or control, for your own non-commercial use, under these terms.",
            "You may not copy, modify or distribute Stanley's code or design, sell or rent any part of Stanley, or reverse engineer it, without our written permission or unless the law allows it.",
            "Don't use the Stanley name or look in a way that suggests we endorse you or anything you make.",
            "If you send us ideas or feedback, we may use them without owing you anything. Thank you for them.",
        ],
    ),
    (
        "9. Termination",
        [
            "You can delete your account at any time, in Settings → Privacy & Security → About Your Account → Delete Account.",
            "We may suspend or terminate accounts that violate these terms, when the law requires it, or to protect other people. If we terminate your account for a violation, please don't make a new one without our permission. We may also stop offering Stanley altogether; if we do, we'll tell you in the app first and give you time to export your held memories.",
            "When an account is deleted, for whatever reason, its content is deleted right away, and from our backups within seven days.",
            "That includes copies of its photos held by other people: when the person who posted a photo deletes it, it's removed everywhere. A Home Screen widget on someone else's phone can go on showing it until they next open Stanley, for about a day at most. The people who held it keep a note that a memory was there, and the stories they wrote themselves.",
            "Sections 8 and 10 through 17 continue to apply after your account ends.",
        ],
    ),
    (
        "10. Disclaimer of warranties",
        [
            "Stanley is provided “as is” and “as available”. To the fullest extent the law allows, we disclaim all warranties, express or implied, including warranties of merchantability, fitness for a particular purpose and non-infringement.",
            "We do not guarantee that Stanley will be uninterrupted, secure or error-free, or that content will never be lost. Photos fade by design; if one matters to you, hold it.",
            "We do not guarantee the accuracy of news content, and we're not responsible for content posted by other users, or for what they say or do.",
            "Some places don't allow these disclaimers, so some of them may not apply to you.",
        ],
    ),
    (
        "11. Limitation of liability",
        [
            "To the maximum extent permitted by law, Stanley and its creator are not liable for any indirect, incidental, special, consequential or punitive damages, or for any loss of data, photos, profits or goodwill, arising from or related to your use of Stanley, even if we were told such damages were possible.",
            "Our total liability for any claim about Stanley is limited to the amount you paid for Stanley in the twelve months before the claim. Stanley is free, so that amount is currently $0.",
            "Nothing in these terms limits liability that the law doesn't allow to be limited.",
        ],
    ),
    (
        "12. Indemnification",
        [
            "You agree to defend, indemnify and hold harmless Stanley and its creator from any claims, damages, losses and costs (including reasonable legal fees) arising from your use of Stanley, your content, or your violation of these terms or of anyone else's rights.",
        ],
    ),
    (
        "13. Governing law",
        [
            "These terms are governed by the laws of the State of Indiana, United States, without regard to its conflict of law rules.",
            "Any dispute about Stanley or these terms will be resolved in the courts of Monroe County, Indiana, and you and we both agree to their jurisdiction.",
            "If the consumer laws where you live give you the right to bring a claim in your own courts or under your own laws, nothing in these terms takes that right away.",
        ],
    ),
    (
        "14. Changes to these terms",
        [
            "We may update these terms. When we do, we'll change the effective date at the top.",
            "If a change is material, we'll tell you in the app before it takes effect.",
            "If you keep using Stanley after a change takes effect, that means you accept the updated terms. If you don't, you can delete your account at any time.",
        ],
    ),
    (
        "15. Severability",
        [
            "If any provision of these terms is found unenforceable, it will be enforced as far as it can be, and the rest of these terms remain in full effect.",
            "If we don't enforce part of these terms right away, we haven't given up the right to enforce it later.",
        ],
    ),
    (
        "16. Entire agreement",
        [
            "These terms and the Privacy Policy are the entire agreement between you and Stanley about Stanley, and they replace anything said before. No other promises or representations apply.",
            "You can't transfer your rights under these terms to anyone else. We may transfer ours, for example if Stanley moves to a new owner, and these terms will continue to protect you.",
        ],
    ),
    (
        "17. Apple",
        [
            "Stanley is distributed through Apple's App Store, so a few things about Apple apply:",
            "- These terms are between you and us, not Apple. We, not Apple, are responsible for Stanley and its content",
            "- Apple has no obligation to provide maintenance or support for Stanley",
            "- If Stanley fails to meet a warranty that applies to it, you may notify Apple, and Apple will refund its purchase price, which is $0. Apple has no other warranty obligation for Stanley",
            "- Apple is not responsible for any claims relating to Stanley, including product liability claims, claims that Stanley fails to meet a legal or regulatory requirement, claims under consumer protection or privacy laws, and claims that Stanley infringes someone's intellectual property. We are responsible for dealing with those",
            "- You confirm that you're not in a country under a United States government embargo, and not on any United States government list of prohibited or restricted parties",
            "- You must also follow the App Store's own terms when you use Stanley",
            "- Apple and its subsidiaries are third-party beneficiaries of these terms, and once you accept them, Apple has the right to enforce them against you",
        ],
    ),
    (
        "18. Contact",
        [
            f"Questions about these terms, or something to report: {CONTACT}",
            "Stanley, Bloomington, Indiana, United States",
        ],
    ),
]


# Support (build 34): the page App Store Connect's Support URL points to.
# Apple asks for a web page that leads to real contact information, which a
# mailto link isn't. Set like the Terms, with no effective date: it's not a
# document anyone agrees to.
SUPPORT_TITLE = "Stanley Support"
SUPPORT: list[tuple[str | None, list[str]]] = [
    (None, [
        "For questions, feedback, or issues, contact:",
        CONTACT,
        "We'll get back to you within 48 hours.",
    ]),
]


# The web pages are set for reading, not in the app's journal look: these
# are the URLs App Store Connect links, and terms someone agrees to should
# look like terms. A white page, a 680px column, the system's sans-serif at
# 16px, bold headings, the effective date under the title, the contact
# address as a mailto link, and nothing fetched from anywhere else.
STYLE = """
:root { color-scheme: light; }
* { box-sizing: border-box; }
html { -webkit-text-size-adjust: 100%; text-size-adjust: 100%; }
body { margin: 0; background: #ffffff; color: #1d1d1f;
       font: 16px/1.65 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif; }
main { max-width: 680px; margin: 0 auto; padding: 48px 24px 72px; }
header { padding-bottom: 28px; margin-bottom: 8px; border-bottom: 1px solid #e5e5ea; }
.brand { margin: 0 0 20px; font-size: 15px; font-weight: 700; letter-spacing: .02em; }
h1 { margin: 0; font-size: 32px; line-height: 1.2; font-weight: 700; letter-spacing: -.01em; }
.effective { margin: 8px 0 0; color: #6e6e73; font-size: 15px; }
h2 { margin: 40px 0 12px; font-size: 21px; line-height: 1.3; font-weight: 700; }
h3 { margin: 28px 0 8px; font-size: 17px; line-height: 1.35; font-weight: 700; }
p { margin: 0 0 14px; }
ul { margin: 0 0 16px; padding-left: 22px; }
li { margin: 0 0 8px; padding-left: 2px; }
a { color: #0066cc; text-decoration: none; overflow-wrap: anywhere; }
a:hover, a:focus { text-decoration: underline; }
footer { margin-top: 48px; padding-top: 24px; border-top: 1px solid #e5e5ea; color: #6e6e73; font-size: 15px; }
footer p { margin: 0 0 6px; }
@media (max-width: 480px) {
  main { padding: 32px 20px 56px; }
  h1 { font-size: 28px; }
  h2 { font-size: 19px; margin-top: 32px; }
}
"""


def _linked(text: str) -> str:
    """A line made safe for HTML, with the contact address as a mailto link."""
    safe = escape(text)
    return safe.replace(escape(CONTACT), f'<a href="mailto:{CONTACT}">{escape(CONTACT)}</a>')


def page(title: str, sections: list[tuple[str | None, list[str]]], effective: str | None = EFFECTIVE) -> str:
    """A plain, readable page: no scripts, no trackers, no external assets.
    Without an effective date (Support), the line under the title is left out."""
    parts: list[str] = []
    for heading, lines in sections:
        if heading:
            parts.append(f"<h2>{escape(heading)}</h2>")
        items: list[str] = []
        for line in lines + [""]:
            if line.startswith("- "):
                items.append(f"<li>{_linked(line[2:])}</li>")
                continue
            if items:
                parts.append("<ul>" + "".join(items) + "</ul>")
                items = []
            if line.startswith("## "):
                parts.append(f"<h3>{escape(line[3:])}</h3>")
            elif line:
                parts.append(f"<p>{_linked(line)}</p>")
    body = "\n".join(parts)
    dated = f'\n<p class="effective">Effective {escape(effective)}</p>' if effective else ""
    return f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{escape(title if title.startswith('Stanley') else f'{title} · Stanley')}</title>
<style>{STYLE}</style></head>
<body>
<main>
<header>
<p class="brand">Stanley</p>
<h1>{escape(title)}</h1>{dated}
</header>
{body}
<footer>
<p>Questions: <a href="mailto:{CONTACT}">{escape(CONTACT)}</a></p>
<p><a href="/terms">Terms of Use</a> · <a href="/privacy">Privacy Policy</a> · <a href="/support">Support</a></p>
</footer>
</main>
</body></html>"""
