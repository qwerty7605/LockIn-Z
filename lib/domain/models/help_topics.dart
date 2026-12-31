import 'help_topic.dart';

/// What Help explains. The names between stars are checked against the app's
/// own words by a test, so help never tells people to tap what isn't there.
const helpGroups = [
  HelpGroup(
    HelpKind.notebooks,
    'Notebooks',
    'Making them, PDFs, scanning, folders, finding things',
    [
      HelpTopic(
        'Try things out first',
        [
          '*Getting started* is a notebook to practice in, with something to '
              'try on each page. You can write in it, change it or delete it.',
          'If you deleted it, the button below makes a new one.',
        ],
        opens: HelpPlace.practice,
        also:
            'practice tutorial sample example demo learn begin beginner new '
            'start guide tour',
      ),
      HelpTopic(
        'See the guide again',
        [
          'The guide lights up the buttons one by one and says what each is '
              'for: on the home screen now, and in the next notebook you open.',
        ],
        opens: HelpPlace.guide,
        also:
            'show around tutorial introduction tour explain buttons icons '
            'first time beginner new start learn',
      ),
      HelpTopic('Make a notebook', [
        'Tap + on the home screen, then *New notebook*. Pick its name, page '
            'size and paper, then tap *Create*.',
        'The paper of any page can be changed later.',
      ], also: 'new start add'),
      HelpTopic(
        'Write on a PDF',
        [
          'Tap + on the home screen, then *Import PDF*. It becomes a '
              'notebook, with a page to write on for each page of the PDF.',
          'You can also open or share the PDF in Messenger, Gmail, Google '
              'Classroom or your files, and pick LockIn Z there.',
          'Save Word and PowerPoint files as a PDF first.',
        ],
        also:
            'open file import handout module document docx pptx slides '
            'annotate download',
      ),
      HelpTopic('Turn paper into pages', [
        'Tap + on the home screen, then *Scan pages* and *Take photos*. '
            'The camera opens again after each photo. Go back when you '
            'have them all.',
        'Each photo is cut out and made straight and white, and becomes a '
            'page you can write on.',
        'To add pages to a notebook you have, open it, tap the page number, '
            'such as 1 / 5, then *Scan pages*.',
      ], also: 'camera picture handout book whiteboard blackboard scanner'),
      HelpTopic('Put notebooks in folders', [
        'Tap + on the home screen, then *New folder*.',
        'Hold a notebook and drag it onto the folder. To move more at '
            'once, hold one, tap the others, then tap *Move to*.',
      ], also: 'organize sort group select many'),
      HelpTopic('Find a notebook, or something you wrote', [
        'Tap the magnifier on the home screen. It looks through the names '
            'of your notebooks and the words on their pages: typing, PDFs, '
            'scanned pages and handwriting.',
        'In an open notebook, use ⋮ → *Find in notebook*. What it finds is '
            'marked in yellow, and the arrows go from one to the next.',
        'Your handwriting needs a small download, once: when a search says '
            "that handwriting isn't searched yet, tap *Search it*.",
      ], also: 'search look words lost missing'),
      HelpTopic('Give a notebook a label, a cover or a pin', [
        'Tap ⋮ on its card, then *Labels*, *Change cover* or *Pin to '
            'top*.',
        'A cover can have a photo. Drag it to pick the part that shows and '
            'pinch to bring it closer, or have the whole photo show. To '
            'change that later: *Change cover* → *Move and zoom the photo*.',
      ], also: 'color tag photo picture rename favorite top order'),
      HelpTopic('Send notes to someone', [
        'Tap ⋮ on its card, then *Share*. *As a PDF* is for anyone: they can '
            'open it and print it. With *As a notebook* they can go on '
            'writing in it: they open that file with LockIn Z, or with + → '
            '*Open notebook file*.',
        'One page as a picture: open the notebook, then ⋮ → *Share* → *This '
            'page as an image*.',
      ], also: 'share export print classmate submit give file lockinz'),
      HelpTopic(
        'Bring back a deleted notebook',
        [
          'Tap ☰ → *Recently deleted*. Deleted notebooks wait there for 30 '
              'days.',
        ],
        opens: HelpPlace.recentlyDeleted,
        also: 'restore trash bin undo lost gone missing recover',
      ),
      HelpTopic(
        'Change how the app looks',
        [
          'Tap ☰ → *Settings* → *Appearance*: the theme color, light or dark, '
              'and the text size.',
        ],
        opens: HelpPlace.look,
        also: 'dark mode night theme letters font size bigger',
      ),
    ],
  ),
  HelpGroup(
    HelpKind.writing,
    'Writing and drawing',
    'Pens, erasing, moving, shapes, text, the toolbar',
    [
      HelpTopic('Write with a pen or with a finger', [
        'Pick a tool in the toolbar and write. Two fingers scroll and zoom.',
        "Once you've used a pen, fingers only scroll, so your hand can rest on "
            'the page. To write with a finger again, tap the hand on the '
            'toolbar, which is *Scroll with finger*.',
      ], also: 'stylus palm hand touch draw scroll zoom'),
      HelpTopic(
        "Change a pen's color, size or kind",
        [
          'Tap the tool to pick it, then tap it again. Its options open '
              'beside it: colors, sizes, kinds of pen, and *Stabilization* for '
              'shaky lines.',
          'The star there keeps the pen as it is, as a button of its own at '
              'the end of the toolbar.',
        ],
        also:
            'thick thin width ballpoint fountain fineliner calligraphy '
            'marker highlighter brush pencil favorite steady shaky',
      ),
      HelpTopic('Erase', [
        'Pick the *Eraser* and rub. Tap it again for its options: *Stroke '
            'eraser* takes a whole line at once.',
      ], also: 'delete remove rubber clean mistake'),
      HelpTopic('Undo and redo', [
        'Tap the arrows above the page. Or tap the page with two fingers '
            'to undo, and with three to redo.',
        'Undo still works after you close the notebook.',
        'What these touches do can be changed: tap ☰ → *Settings* → *Writing '
            'and gestures*, under *Gestures*.',
      ], also: 'back mistake gesture fingers tap swipe'),
      HelpTopic('Draw straight lines and neat shapes', [
        'Draw a line, circle, box or triangle, and hold still at the end '
            'without lifting. It becomes a perfect one.',
        '*Shapes* in the toolbar has arrows, graphs, 3D shapes and more.',
      ], also: 'ruler square rectangle table diagram arrow graph'),
      HelpTopic('Move, copy or resize what you wrote', [
        'Pick the *Lasso* and draw around it, or tap a picture or a text '
            'with it. Drag it to move it, and drag a corner to resize it.',
        'The bar that shows has *Cut*, *Copy*, *Turn right*, *Delete* and '
            'more. After copying, you can paste it in other notebooks too.',
      ], also: 'select paste bigger smaller rotate drag duplicate'),
      HelpTopic('Write small on a phone', [
        'Tap + at the end of the toolbar, then *Zoom window*. Its button is '
            'on the toolbar now: tap that. What you write big in the window '
            'comes out small and neat on the page.',
        'Drag the frame on the page to write somewhere else. When you '
            'write in the shaded part at the end, the window moves on by '
            'itself.',
      ], also: 'tiny neat magnify zoom handwriting'),
      HelpTopic('Draw straight with the ruler', [
        'Tap + at the end of the toolbar, then *Ruler*. Its button is on the '
            'toolbar now: tap that to show the ruler, and again to put it '
            'away.',
        'Nothing you draw goes through it: lines that come to it run straight '
            'along its edge. How long the line is shows beside your pen, so '
            'lift it when it is long enough.',
        'Drag the ruler with one finger to move it, and turn it with two, to '
            'any degree. For an exact angle, tap the number on it and slide '
            'the dial, one degree at a time.',
        'It measures in *Centimeters* or *Inches*: tap the number on it to '
            'pick.',
        'If you draw with your finger, start beside the ruler or on its '
            'marks. A finger on its middle moves it.',
      ], also: 'straight line measure length angle degrees cm mm inch unit'),
      HelpTopic('Measure and draw angles with the protractor', [
        'Tap + at the end of the toolbar, then *Protractor*. Its button is on '
            'the toolbar now: tap that to show the protractor, and again to '
            'put it away.',
        'To measure an angle, put the small circle on its corner and swing '
            'the arm by the button at its end. The numbers beside the arm '
            'are the degrees on both sides of it.',
        'To draw an angle, tap that button and set the degrees. Then draw '
            'from the small circle along the arm, and once more along the '
            'bottom line. Both lines come out straight, with exactly that '
            'angle between them.',
        'Drag the protractor with one finger to move it. Turn it with two, '
            'or by the button on its left.',
      ], also: 'degrees corner triangle geometry math'),
      HelpTopic('Draw circles with the compass', [
        'Tap + at the end of the toolbar, then *Compass*. Its button is on '
            'the toolbar now: tap that to show the compass, and again to put '
            'it away.',
        'Drag the small circle in its middle to where the middle of yours '
            'goes. Drag the number to make it bigger or smaller, or tap it to '
            'set the exact radius, in *Centimeters* or *Inches*.',
        'Draw along its circle with any pen: the line runs right on it, for '
            'a whole circle or a part of one. How far round you are shows '
            'beside your pen, in degrees.',
        'Everywhere else you draw as always, also right through it.',
      ], also: 'circle round arc curve radius diameter geometry math'),
      HelpTopic(
        'Make words bold, or lists with checkboxes',
        [
          'Pick the *Text* tool and tap the page, or a text that is there. The '
              'buttons over the box change the words you select, or what you '
              'type next: *Bold*, *Italic*, *Color of the words*, *Highlight '
              'the words*, *Raised, as in x²* and more.',
          '*Bullets*, *Numbers*, *Letters* and *Checkboxes* start a list, and '
              'Enter goes on with it. Enter on an empty line ends it. Typing '
              '"- ", "1. " or "[] " starts one too.',
          'Tap a checkbox on the page to tick it, with any tool but the '
              'lasso.',
          '*Title or heading*, *Side of the lines*, *Space between lines*, '
              '*Color of the box* and *Symbols*, such as π and √, are there '
              'too.',
        ],
        also:
            'underline strikethrough superscript subscript bullet number '
            'todo tick check align center justify spacing symbol greek format '
            'style border box background',
      ),
      HelpTopic('Put a sticky note on a page', [
        'Tap ⋮ → *Add to page* → *Add a sticky note* and type what you want to '
            'remember. Only a small yellow sign shows, so it covers little of '
            'a PDF.',
        'Tap the sign to read or change the note. Pick the *Lasso* and tap '
            'it to move it, resize it or give it another color.',
        'In an exported PDF, a tap on it opens the note in most PDF apps.',
      ], also: 'comment annotation annotate pdf remark post-it memo'),
      HelpTopic('Make a contents page', [
        'Tap the page number, such as 1 / 5, then *Contents page*. It lists '
            'your bookmarks, and the titles and headings you typed, on a page '
            'at the start. A tap on one goes to its page.',
        'Tap it again after you add or move pages, and the list is made '
            'anew. What you wrote on that page yourself stays.',
      ], also: 'table of contents index headings chapters list toc outline'),
      HelpTopic('Change a word everywhere', [
        'Tap ⋮ → *Find in notebook*, type the word, then *Replace*. '
            '*Whole words only* leaves "cat" in "category" alone.',
        'It changes what you typed, on every page, and *Undo* brings it '
            'back. Handwriting and the words of PDFs stay as they are.',
      ], also: 'find and replace rename correct spelling'),
      HelpTopic('Make a table', [
        'Tap ⋮ → *Add to page* → *Add a table*, type in it, or leave it empty '
            'to write in by hand, and tap *Add*. *Row* and *Column* add more. '
            'The arrow above a column makes it wider or narrower, or deletes '
            'it.',
        'Drag the table to move it, and its corners or sides to resize it. '
            'To change it later, tap it with the text tool, or select it and '
            'tap *Edit table*.',
      ], also: 'tables grid rows columns cells spreadsheet chart'),
      HelpTopic('Link to another page or notebook', [
        'Tap ⋮ → *Add to page* → *Add a link*, and pick a page of this '
            'notebook, or another notebook. The link goes on the page as '
            'underlined text, which you can move, change and color.',
        'Tap it with your finger or pen to go there. *Go back* brings you '
            'back for a few seconds.',
        'To make text you typed a link, select it and tap *Link to a page or '
            'notebook*. With the lasso or the text tool a tap selects a link '
            'instead: *Open link* and *Remove link* are in the bar then.',
      ], also: 'jump hyperlink connect index table of contents go to page'),
      HelpTopic('Have your notes read aloud', [
        'In a notebook, tap ⋮ → *Study tools* → *Read aloud*. It reads from '
            'the page in view on: PDFs, typed text, handwriting and the words '
            'in pictures. A summary has *Read aloud* at its top.',
        'The bar at the bottom pauses, goes back or on a sentence, and changes '
            'the speed and the voice. The × stops it. It goes on with the '
            'screen off, with Pause and Stop in the notification.',
        'To fall asleep to it, tap the speed, then *Sleep timer*, and pick '
            'when it pauses.',
        'In a flashcard review, tap the speaker at the top to have each card '
            'read as it shows. Tap it again to turn that off.',
        "Nothing is read until you ask. It's your phone's own voice, so it's "
            'free and works without internet.',
      ], also: 'listen voice speak audio text to speech tts commute sleep bed'),
      HelpTopic('Tell what is wrong, or share an idea', [
        'Tap ☰ → *Help and feedback* → *Send feedback*. In a notebook it is '
            'in ⋮ too. Pick *A problem*, *An idea* or *Something else*, and '
            'write it down. You can add pictures.',
        'You see all of it before it goes, and nothing is sent by itself.',
      ], also: 'feedback suggestion suggest report bug contact request email'),
      HelpTopic('Report something the AI got wrong', [
        'Below a summary or a quiz question, tap *Report this summary* or '
            '*Report this question*. In a flashcard review, tap the flag at '
            'the top.',
        'Pick what is wrong and tap *Send*. It goes to whoever makes LockIn Z, '
            "with what the AI wrote. Your notes themselves don't go along.",
        'The AI can make mistakes. Check what matters against your notes.',
      ], also: 'mistake false offensive flag complain wrong answer'),
      HelpTopic('Point something out with the laser', [
        'Tap + at the end of the toolbar, then *Laser pointer*. Its button is '
            'on the toolbar now: tap that and draw on the page.',
        'The lines fade by themselves and are never saved, so you can '
            'explain something to classmates without marking your notes. Pick '
            'another tool to go on writing.',
      ], also: 'present presentation show teach red light fade'),
      HelpTopic('Type instead of writing', [
        'Pick *Text* in the toolbar and tap the page. To change it later, '
            'tap it with the same tool.',
      ], also: 'keyboard typing text box letters font'),
      HelpTopic('Turn handwriting into text', [
        'Draw around it with the *Lasso*, then tap *Convert to text*.',
        'To have it done while you write, tap *Handwriting to text* in the '
            "pen's options: tap the pen, then tap it again.",
        "It needs internet once, for a download. Math isn't read.",
      ], also: 'convert recognize type language'),
      HelpTopic('Hide answers to learn them by heart', [
        'Pick *Tape* and draw over the words. Tap the tape to see what is '
            'under it, and tap again to cover it.',
        'Its options cover or show everything at once.',
      ], also: 'memorize recall cover secret test study'),
      HelpTopic(
        'Add tools to the toolbar',
        [
          'Tap + at the end of the toolbar. Tap a tool there to put it on the '
              'toolbar, and tap it again to take it off: pens, the ruler, '
              'pictures, stickers, the calculator and more.',
          '*Math*, *Reading* and *Drawing* fill the whole toolbar with one '
              'tap, and you can change it after that. *Standard* brings back '
              'the usual one.',
          '*Arrange* beside *Add tools* has where the toolbar is, the order of '
              'its buttons, and *Colors and sizes on the toolbar*.',
        ],
        also:
            'buttons move top bottom floating customize shortcut plus set up '
            'ready-made template reset',
      ),
      HelpTopic('Hide the names under the icons', [
        'Tap + at the end of the toolbar, then *Arrange*, and switch off '
            '*Names under the icons*. More icons fit on a phone then.',
        'Holding an icon always shows its name.',
        'When not all of them fit, slide the toolbar sideways to see the rest.',
      ], also: 'labels words text show swipe more tools missing'),
      HelpTopic('Use two toolbars', [
        'Tap + at the end of the toolbar, then *Arrange*, and switch on '
            '*Second toolbar*.',
        'It has a + of its own: tap that to fill it. 1 or 2 on a tool is the '
            'toolbar it is on. A tap moves it from the other one to this one.',
        '*Arrange* also has where each of them is. Switched off, the tools of '
            'the second go back to the first.',
      ], also: 'split more tools room another bar'),
      HelpTopic('Use the button on your pen', [
        'Tap + at the end of the toolbar, then *Settings*. Under *Pen button*, '
            'pick the tool you get while you hold it.',
      ], also: 'stylus side s pen'),
    ],
  ),
  HelpGroup(
    HelpKind.pages,
    'Pages and pictures',
    'Adding pages, paper, photos, stickers, two notebooks at once',
    [
      HelpTopic('Add, move or delete pages', [
        'Tap *Add page* below the last page. To put one in between, tap the '
            'page number at the top right, such as 1 / 5: *Add page* there '
            "puts one after the page you're on.",
        '*All pages* there shows them all. Hold a page and drag it to move '
            'it, or tap *Pick pages* to delete some.',
        '*Go to page* takes you to the page you type the number of.',
      ], also: 'new reorder order remove overview jump number'),
      HelpTopic('Change the paper', [
        'Tap the page number, such as 1 / 5, then *Paper*: lined, grid, '
            'dotted, Cornell notes, checklists and more, with the spacing and '
            'colors you like.',
        '*Use on all pages* changes the whole notebook.',
      ], also: 'lines background template squares music color ruled'),
      HelpTopic('Use a page again as a template', [
        'Tap the page number, such as 1 / 5, then *Templates* and *Save '
            'this page as a template*. From then on, a tap there adds a page '
            'like it, in any notebook.',
      ], also: 'design layout copy page'),
      HelpTopic('Put a picture on a page', [
        'Tap ⋮ → *Add to page* → *Insert image* or *Take a photo*, or *Paste* '
            'for one you copied.',
        'You can also share a picture from another app and pick LockIn Z, '
            'or drag it onto the page while both apps are open.',
      ], also: 'photo image camera gallery insert screenshot'),
      HelpTopic('Crop, straighten or turn a picture', [
        'Tap it with the *Lasso*. The bar that shows has *Crop*, '
            '*Straighten* and *Turn right*.',
      ], also: 'photo image cut rotate edit'),
      HelpTopic('Make and use stickers', [
        'Draw around something with the *Lasso*, then tap *Save as '
            'sticker*.',
        'Tap ⋮ → *Add to page* → *Stickers* to put one on a page, in any '
            'notebook.',
      ], also: 'decorate cute picture reuse'),
      HelpTopic('Mark pages to go back to', [
        'Tap the ribbon above the page to mark it, and to go to the pages '
            'you marked.',
      ], also: 'bookmark bookmarks jump favorite'),
      HelpTopic('Open two notebooks at once', [
        'In a notebook, tap ⋮ → *Split screen*. On a wide screen '
            'there is also a button for it above the page. Or hold one on '
            'the home screen, tap a second one, then tap *Open both*.',
        'To have the button on the toolbar, tap + at the end of the toolbar, '
            'then *Split screen*.',
        'Drag the line between them to give one more room. *Swap places* '
            'and *Close this notebook* are in ⋮.',
      ], also: 'another side by side beside pdf compare'),
      HelpTopic('Look something up beside your notes', [
        'Tap the globe above the page. If there is no room for it, use ⋮ → '
            '*Web search*.',
        'To write and look at the same time, tap *Float over the page*, the '
            'button with a small window. Drag the window by its top, and '
            'make it bigger or smaller at its bottom right corner.',
        'Hold a picture there to put it on your page. Or select words, '
            'then tap *Add text to page*.',
      ], also: 'web internet google browser website search online window'),
    ],
  ),
  HelpGroup(
    HelpKind.studying,
    'Studying',
    'Summaries, flashcards, quizzes, recording, the timer, friends',
    [
      HelpTopic('Get a summary, flashcards or a quiz from your notes', [
        'Open the notebook, then tap ⋮ → *Study tools* → *Study guide*.',
        'The AI reads your typing, handwriting, PDFs, scanned pages and '
            'photos of printed pages. It needs internet. For handwriting the '
            'app asks for a small download first, once.',
        'For only a part, such as one chapter, type its pages under *From '
            'page* and *To page*. Nothing else is sent, and it uses less of '
            "your plan. Count as the app does, such as 500 / 755: a book's "
            'printed page numbers can differ.',
        "Your notes' words are sent to OpenAI for this. Photos themselves are "
            'never sent.',
        'It can make mistakes, so check what matters in your notes.',
      ], also: 'ai chatgpt exam test reviewer questions make generate range'),
      HelpTopic('Get, change or end a plan', [
        'Making summaries, flashcards and quizzes with AI needs a plan. '
            'Everything else in the app is free.',
        'Tap ☰ → *Settings* → *Plans* to pick one. You pay in Google Play, '
            'by the month or by the year.',
        'There you also see how much of the month you used. Before the AI '
            'makes something, it says about how much that uses.',
        'To change it, pick another one there. To end it, open Google Play, '
            'tap your picture, then Payments & subscriptions. Deleting the '
            "app doesn't end it.",
        'What you made stays yours after a plan ends.',
      ], also: 'subscription subscribe pay price cost cancel refund refill'),
      HelpTopic(
        'Learn with flashcards',
        [
          'Tap ☰ → *Flashcards*, then *Review*. Tap a card to see its answer, '
              'then *Forgot*, *Hard*, *Good* or *Easy*. It comes back just '
              "before you'd forget it.",
          '*Remind me when cards are due* sends you a notification on days '
              'with cards to review.',
        ],
        opens: HelpPlace.flashcards,
        also: 'cards review practice memorize repetition reminder',
      ),
      HelpTopic('Record a class', [
        'Tap the microphone above the page. It goes on while you write, use '
            'other apps or turn the screen off. Tap the red button to stop.',
        'Listen to it with ⋮ → *Recordings*.',
      ], also: 'voice audio lecture sound listen play microphone recorder'),
      HelpTopic('Work something out', [
        'In a notebook, tap ⋮ → *Study tools* → *Calculator*. Anywhere else, '
            'tap ☰, then *Calculator*. *More* has roots, angles and '
            'logarithms.',
        'It stays over your notes while you write. Drag it by its top, and '
            'make it bigger or smaller at its bottom right corner.',
        'In a notebook, the button with a page puts the sum and its result '
            'on the page.',
      ], also: 'calculator math sum percent sin cos tan square root floating'),
      HelpTopic('Focus with the study timer', [
        'Tap ☰ → *Study timer*. It starts with 25 minutes of focus and a '
            'short break. Change both under *Timer settings*.',
        'It keeps going while you use other notebooks or close the app.',
        '*Full screen* shows only the time left. *Background sound* there '
            'plays rain, waves and more while you focus.',
        'To focus with a sound or song of your own, tap *Add your own* there '
            'and pick its file, such as an MP3. It repeats until the break, '
            'and goes on where it stopped the next time.',
      ], also: 'pomodoro clock concentrate break music rain song noise mp3'),
      HelpTopic(
        'See how long you studied',
        [
          'Tap ☰ → *Statistics*: by week, month or year, and by subject.',
          'It counts the focus of the study timer. Add your subjects there.',
        ],
        opens: HelpPlace.studyTime,
        also: 'statistics stats streak chart hours subject',
      ),
      HelpTopic(
        'Study with friends',
        [
          'Tap ☰ → *Study with friends*. Pick a name and a code, and give '
              'both to your friends. They add you with them, and you accept.',
          "You see who is studying now, and everyone's study time. Nobody "
              'sees your notes.',
        ],
        opens: HelpPlace.friends,
        also: 'add friend code name classmate together rank',
      ),
    ],
  ),
  HelpGroup(
    HelpKind.planning,
    'Calendar and classes',
    'Exams, alarms, your class schedule, holidays, widgets',
    [
      HelpTopic(
        'Plan exams, due dates and things to do',
        [
          'Tap ☰ → *Calendar*, then *Add*. Pick what it is, when, and a '
              'reminder if you want one.',
        ],
        opens: HelpPlace.planner,
        also: 'planner agenda deadline assignment event task schedule date',
      ),
      HelpTopic(
        'Set an alarm or a reminder',
        [
          'When you add something to the calendar, pick a time under '
              '*Reminder*. With *Ring like an alarm* it rings until you stop '
              'it, even with the app closed and your {device} on silent.',
          'For your classes, open your class schedule and turn on *Alarm '
              'before each class*.',
          'Tap a reminder to see its day in the calendar.',
        ],
        opens: HelpPlace.planner,
        also: 'notification wake notify ring sound time',
      ),
      HelpTopic(
        'Put your class schedule in the app',
        [
          'Tap ☰ → *Class schedule*. Take a photo of the one your school gave '
              'you, or tap *Type it in*. Then check the classes it found.',
          '*Add classes to your calendar* shows them on their days. When you '
              'change a class in the schedule, it changes there too.',
          '*Picture* makes a picture of your schedule, also for your '
              'wallpaper.',
        ],
        opens: HelpPlace.schedule,
        also:
            'timetable subjects study load enrolment registration cor '
            'wallpaper design',
      ),
      HelpTopic(
        'Mark a day without classes',
        [
          'In the calendar, tap the day, then *No class* beside its date. The '
              "classes are crossed out, and their reminders don't come.",
          'For more days, such as a break, tap *Add*, then *No class*, and '
              'pick the last day.',
        ],
        opens: HelpPlace.planner,
        also: 'suspended suspension typhoon holiday vacation cancelled off',
      ),
      HelpTopic(
        'See holidays',
        [
          "In the calendar, tap ⋮, then your {device}'s calendar, and turn it "
              'on. Google Calendar has the holidays of most countries.',
          'In the Philippines, ⋮ → *Philippine holidays* also takes your '
              'classes off on them.',
        ],
        opens: HelpPlace.planner,
        also: 'holiday no class nonworking regular special eid country',
      ),
      HelpTopic('Get a planner to write in', [
        'Tap + on the home screen, then *New planner*. It has pages for the '
            'year, each month, each week and any day you tap, and shows '
            'what is in your calendar.',
      ], also: 'digital journal diary calendar agenda monthly weekly daily'),
      HelpTopic('Put LockIn Z on your home screen', [
        "Tap ☰ → *Settings* → *Home screen widgets*: today's plan, the study "
            'timer, or the days left until your exams.',
      ], also: 'widget countdown launcher'),
    ],
  ),
  HelpGroup(
    HelpKind.keeping,
    'Keeping your notes safe',
    'Backups, a new phone, earlier versions, a lock, free space',
    [
      HelpTopic(
        'Where your notes are kept',
        [
          'On this {device}. They save by themselves while you write, and '
              'work without internet.',
          'The app also keeps a backup in this {device}\'s Documents, in the '
              'LockIn Z folder. It stays there if the app is deleted. *Backup* '
              'in *Settings* says when it was last made.',
        ],
        opens: HelpPlace.backup,
        also:
            'save saved saving backup cloud offline internet storage safe '
            'lose',
      ),
      HelpTopic(
        'Move to a new phone or tablet',
        [
          'On the old one, tap ☰ → *Settings* → *Backup* → *Make a backup '
              'file*, and send it to the new one. There, open it with LockIn '
              'Z.',
          'Or keep a copy in your own *Google Drive*, and bring it back on the '
              'new one. It is on the same screen.',
        ],
        opens: HelpPlace.backup,
        also:
            'transfer change device restore backup drive copy sync lost '
            'broken',
      ),
      HelpTopic('Go back to an earlier version', [
        'In the notebook, tap ⋮ → *Version history* and tap a version. '
            '*Open as a copy* makes a new notebook of it. *Restore this '
            'version* turns this notebook back to how it was then.',
      ], also: 'history undo old before mistake deleted page recover'),
      HelpTopic('Lock the app', [
        'Tap ☰ → *Settings* → *App lock*. It opens with the fingerprint, '
            'face or PIN that unlocks your {device}.',
      ], also: 'password pin privacy private secret fingerprint security'),
      HelpTopic(
        'Free up space on your {device}',
        [
          'Tap ☰ → *Settings* → *Storage*. It shows what takes up room, and '
              'what can go without losing any notes.',
        ],
        opens: HelpPlace.storage,
        also: 'space full memory delete big size clean',
      ),
    ],
  ),
  HelpGroup(
    HelpKind.trouble,
    "When something doesn't work",
    'Alarms, recordings, the keyboard, study guides',
    [
      HelpTopic(
        'An alarm or reminder came late, or not at all',
        [
          'Open the calendar and tap *Alarms*. It says what is missing, with a '
              'button to set it right. *Ring a test* tries it.',
          'Xiaomi, Redmi and POCO phones stop apps you close. In the settings '
              'of LockIn Z on your phone, turn on "Background autostart" and '
              'set "Battery saver" to "No restrictions".',
        ],
        opens: HelpPlace.planner,
        also: 'notification ring silent miui hyperos battery missed',
      ),
      HelpTopic('My finger only scrolls, and no longer writes', [
        'That is so your hand can rest on the page while a pen writes. To '
            'write with a finger again, tap the hand on the toolbar, which is '
            '*Scroll with finger*.',
      ], also: 'draw touch stuck cant'),
      HelpTopic('A recording has no sound', [
        'Another app was using the microphone, such as a video call. Only '
            'one app at a time can use it, so end the call first.',
        "Also check that the microphone isn't turned off in the quick "
            'settings you pull down from the top of the screen.',
      ], also: 'silent voice audio empty microphone quiet'),
      HelpTopic('There is only a small bar instead of the keyboard', [
        'It shows when you tap a text box with a pen, so you can write there '
            'by hand. Tap the text box with a finger for the keyboard.',
      ], also: 'typing keys stylus missing small'),
      HelpTopic("A study guide can't be made", [
        'It needs internet. If you have that, wait a little and try again.',
        'The notebook also needs some words. In photos, printed pages work '
            'best.',
      ], also: 'ai answer reviewer summary quiz flashcards error failed'),
      HelpTopic("A PDF doesn't open", [
        'It may be damaged, or locked with a password. Take the password '
            'off in the app or website it is from, and import it again.',
      ], also: 'import file error broken locked'),
      HelpTopic(
        'The app is slow, or closed by itself',
        [
          'Check that your {device} has free space: tap ☰ → *Settings* → '
              '*Storage*. Then close other apps and open LockIn Z again. Your '
              'notes are safe: they save while you write.',
          'If it happens again, tap ☰ → *Help and feedback* → *Send '
              'feedback*. What the app noted about it can go along.',
        ],
        opens: HelpPlace.storage,
        also: 'crash crashes lag laggy freeze hang stops bug error',
      ),
    ],
  ),
];
