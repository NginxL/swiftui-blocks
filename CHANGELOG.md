# Changelog

Every notable change to SwiftUI Blocks, called Awesome SwiftUI Components
until 0.11.0. Versions follow
[Semantic Versioning](https://semver.org/), and each release is tagged `X.Y.Z`
on `main`.

## Unreleased

### Fixed

- Blur Fade Transition keeps the card above the background while it blurs and fades out, so removal no longer disappears in one frame.

## 0.22.1 - 2026-12-02

### Added

- An issue form to improve an existing component, and a link to Discussions
  for questions and ideas when you open an issue.

### Changed

- The README asks for a star if a component saves you time, and points new
  contributors to the good first issues, the component requests and
  Discussions.

## 0.22.0 - 2026-12-02

### Added

- Treemap Chart, a treemap whose tiles are sized by their values with the
  squarified algorithm: a tap selects a tile into a caption with its value and
  share, and the tiles glide to their new places when the data changes.
- Copy Feedback Button, a button that copies a text to the pasteboard and
  confirms it: its symbol becomes a checkmark and its title Copied for a
  moment, with a haptic and an announcement for VoiceOver.
- Plasma Shader Background, a full-screen plasma that flows slowly in three
  colors you choose, drawn by a Metal shader, with its speed and the scale of
  its shapes as parameters. It comes with a `.metal` file to copy.
- Inline Banner Alert, a banner in four tones that sits in the layout with an
  optional action and close button. Dismissing it, by hand or after a duration,
  collapses it and moves the content up.
- Streak Calendar, a month grid for habits where completed days in a row join
  into a rounded band, with the current and longest streaks. Tap a day to
  toggle it; future days are dimmed, and it follows the calendar of the
  environment and right-to-left.
- Glass Morph Transition, a row of Liquid Glass tools that merges into one
  capsule and splits into circles, with the glass transition of your choice:
  matched geometry, materialize or identity. Its demo switches between the
  three to compare them.
- Loading State Container, a view that shows a shimmering placeholder, the
  loaded content, an empty state or a failure with Retry from one phase,
  crossfading between them. It can also run an async load for you, turning an
  empty collection into the empty state and a thrown error into the failure.
- Split Action Button, a button with a main action and a chevron that opens a
  menu of alternatives. A choice from the menu either runs or becomes the new
  main action, and the button comes filled, tinted or bordered.
- Countdown Resend Button, a Resend Code button for verification screens that
  locks itself after each send and counts down to when it works again, with
  waits that grow with every attempt.
- Depth Push Button Style, a button style with physical depth: the face sits on
  a darker edge of its color and presses down onto it like a key. It follows
  the tint or takes a color, picks a readable label color, and stays flat and
  dimmed when disabled.
- Analog Clock Face, a live analog clock for any time zone with a sweeping
  second hand and minimal, railway and dark faces. It ticks instead of sweeping
  with Reduce Motion and reads the time to VoiceOver.
- Meteor Shower Background, a dark sky crossed by meteors with fading tails
  that fall at an angle forever. Count, angle, color, speed range and seed are
  yours to set, and Reduce Motion shows a still sky.
- Glassmorphism Card, a frosted glass container with a gradient border, a soft
  inner highlight and a shadow, for iOS 18 without Liquid Glass. It takes any
  content, a corner radius, a material and an optional tint, and turns opaque
  with Reduce Transparency.
- Range Bar Chart, a health-style chart of daily ranges with a capsule from low
  to high, an average marker and a callout for the day you tap or drag to.
- Storage Usage Bar, a rounded bar split into colored categories with the free
  space left empty and a legend of sizes. Its segments grow in one after
  another, and tapping one highlights it with its share.
- Alert Dialog Card, a custom alert presented with a binding: a dimmed backdrop
  and a card with a symbol, a title, a message and one or two buttons, one of
  them destructive. It springs in, fades out, stacks its buttons with large
  text and keeps VoiceOver inside.
- Rating Breakdown Summary, a store-style review summary with the average in
  half stars and five bars that fill in sequence. A tap on a bar filters by
  that rating through a binding.
- Poll Voting Card, a poll whose results stay hidden until you vote, then grow
  in as bars with rolling percentages, a checkmark on your choice and the
  leader in bold. The vote can be changed or taken back.
- QR Code Card, a card that turns any text into a crisp QR code in the color
  you choose, with a quiet zone and an optional symbol badge at the center. It
  shows a placeholder when the text is empty or too long to encode.
- Username Availability Field, a lowercase username field that checks the local
  rules and then availability after a pause in typing, with a spinner, a
  checkmark or the reason a name cannot be used.
- Todo Checklist, a to-do list whose checked tasks are struck through from the
  leading edge and then move to a collapsible Completed section. It has a field
  to add tasks, swipe to delete, and a slim progress bar with a count.
- Multi Step Loader, a list of named steps that checks each one off with a
  drawn checkmark while a spinner marks the current one. It advances by itself
  or through a binding and keeps the current step in view when the list is
  long.
- Settings Screen Grouped, a settings screen like the system one, with a
  profile row and grouped rows that hold switches, values that push a detail,
  pickers, buttons and a destructive action. A search field filters the rows by
  title, ignoring case and accents.
- Login Sign Up Card, a card that switches between logging in and signing up
  and grows to show the name and the password confirmation. Its fields autofill
  and reveal the password, validate inline after the first attempt and move on
  with Return, and its button waits for your async check and shows why it
  failed.
- Vertical Fill Slider, a tall rounded control center style slider that fills
  from the bottom as you drag it from anywhere on it. Its symbol follows the
  level and changes color as the fill passes under it, and it stretches a
  little past either end.
- Credit Card Form, a payment card form with a live card preview: the number
  groups itself as it is typed and is checked with Luhn, the expiry is checked
  against the current month, and the card turns over while the security code is
  entered.
- Pendulum Wave, a row of pendulums of increasing length that drift in and out
  of step, drawing travelling waves and splits before they line up again after
  each cycle. Tap to restart, and with Reduce Motion it shows one still wave.
- Sorting Visualizer, bars that bubble, insertion, selection or quick sort put
  in order one step at a time, with the compared pair highlighted, sliding
  swaps, and controls to play, step, shuffle and change the speed.
- Interactive Dot Grid Background, a grid of dots that parts around the finger
  like a lens, glows in an accent color and springs back on release. A tap
  sends a ripple across it, and at rest a slow wave of light keeps it alive.
- Year Overview Calendar, a year at a glance in twelve small month grids, with
  today circled and dots on marked days. Tapping a month zooms it into a full
  month view and back, following the calendar of the environment.
- Tear Off Ticket Card, a notched ticket with a dotted perforation and a
  barcode stub you drag to tear off. The stub leans, falls away and stamps the
  ticket as used through a binding, with a Use ticket action for VoiceOver.
- Folder Open Card, a folder drawn in code whose flap tilts open as the papers
  inside rise and fan out. Tapping a paper brings it forward, and the folder
  reads to VoiceOver as a button with its state.
- Sleep Stages Chart, a hypnogram of one night with a block per stretch of
  Awake, REM, Core and Deep sleep joined by thin lines. Drag across it to read
  a stage with its times, and read the total of each stage in the legend below.
- Funnel Chart, a conversion funnel whose stages narrow in proportion to their
  values and show their count, their share of the first stage and the drop from
  the one before. Tapping a stage highlights it, and the stages reshape
  smoothly when the data changes.
- Waterfall Chart, a bridge chart from a starting total to a closing one, with
  floating green and red bars for each change, connector lines, signed labels
  and the running total of the bar you tap.
- Prompt Composer Bar, the composer of an assistant chat with removable
  attachment chips, a mode menu and a button that turns from a microphone into
  send and then stop while the answer streams.
- Feature Comparison Table, a paywall table that compares plans feature by
  feature, with a pinned header, a highlight that slides to the chosen plan and
  a price and button for each plan.
- Product Variant Picker, color dots and size chips for a product page. Sizes
  that are out of stock for the chosen color are struck through and cannot be
  picked, and a line shows the selection and how many are left.
- Rotary Knob, a round control turned by dragging around it, with tick marks,
  an arc for the value, optional detents with a haptic tick and a readout, in a
  flat or raised style.
- Neumorphic Controls, a soft button style, toggle style and round icon button
  pressed out of a matching background with light and dark shadows that follow
  the color scheme. Pressed and on also take the tint, and Increase Contrast
  adds borders.
- Pixel Art Canvas, a pixel art editor with a palette, an eraser, a paint
  bucket, undo, clear and a live thumbnail. Its grid is a Codable value of
  color indices, ready to save.
- Animated Beam Connector, curved lines that join any views by id with a bright
  pulse of gradient travelling along each one, for diagrams of services
  connected to a hub. Each connection has its own delay, direction and bend,
  and the lines stay still under Reduce Motion.
- Streak Flame Counter, a daily streak counter with a flame drawn in code that
  sways, swells and throws sparks when the count goes up, pales and flickers
  when the streak is at risk and turns grey when it is lost, over a row of the
  last seven days. Its logic works out the state, the count and the week from
  the days completed.
- Photo Collage Grid, a message-style collage that lays out any views as photo
  tiles in a mosaic chosen by their count and shows a plus-N label for the ones
  it leaves out. It reports the tapped tile and reads each tile's position to
  VoiceOver.
- Week Schedule Grid, a week of a calendar with seven day columns and hour
  rows, where events sit by their times, overlapping ones side by side, and a
  line marks the current time. It follows the calendar and the locale for the
  first weekday and the hour format, and reports the tapped event.
- Node Connector Canvas, a small node editor where you drag nodes on a dotted
  grid and draw bezier wires from an output to an input. It refuses cycles and
  repeated wires, and its graph is a plain value with positions and a set of
  connections.
- Voice Message Recorder, a chat composer microphone that records while held.
  Slide toward the leading side to drop the recording in a bin, slide up to
  lock it hands-free with stop, delete and send, or let go to send it as a
  waveform message.
- Dither Shader Effect, a view modifier that draws any view through an ordered
  Bayer dither in a Metal shader, as one-bit pairs like black and white or
  amber terminal, or a few levels per channel. It has chunky dots, an amount
  that animates in and out, and an optional slow shimmer that stands still
  under Reduce Motion.
- Realtime Line Chart, a live line chart for streaming values like heart rate
  or processor load. It slides smoothly between samples, marks the newest value
  with a pulsing dot and a readout, rescales to the visible window and can be
  paused.
- Sun Arc Tracker, a sunrise to sunset arc with a glowing sun at the current
  time, the daylight left and the length of the day. Drag along the arc to
  explore the day; below the horizon the sun carries on through the night.
- Delivery Tracker Card, an order tracking card whose line of stages fills as
  the order advances, with a vehicle riding to the current stage and an arrival
  time that counts down. It turns vertical with large text and reads as one
  summary in VoiceOver.
- Seat Selection Map, a cinema seat map with a curved screen, aisles and row
  letters, where taken seats are crossed out, chosen seats bounce up to a
  limit, and a bar lists them with their total.
- Histogram Range Slider, a two-thumb range slider over a histogram of how many
  items fall at each value, like a shop's price filter. The bars in range take
  the tint, a caption counts the results, and the track takes taps as well as
  drags.
- Thermostat Dial, a round thermostat with a blue-to-orange arc, a thumb you
  drag in half-degree steps and plus and minus buttons. It shows the room
  temperature and whether it is heating or cooling, in the locale's unit.
- Icon Cloud Sphere, a cloud of symbols on a slowly turning 3D sphere drawn
  with perspective in one Canvas. Drag it in any direction and it coasts; tap a
  symbol and the sphere turns it to the front.
- Achievement Badge Unlock, a scalloped medal on a ribbon that flips from grey
  to color when an achievement unlocks, with a sweep of shine and a burst of
  sparks. It shows a ring of progress on the way there, announces the unlock to
  VoiceOver and crossfades under Reduce Motion.
- Transformable Sticker Board, a board of stickers you drag with one finger and
  pinch and twist with two, with a dashed selection frame whose handles delete
  a sticker or resize and rotate it with a single finger, and a tray that adds
  more. Stickers are any view, and VoiceOver can resize, rotate, raise and
  delete them.
- Thumbnail Strip Gallery, a paged picture gallery with a strip of thumbnails
  under it. Swiping slides a ring along the strip and keeps it centered,
  tapping a thumbnail jumps to its picture, and a counter reads "3 of 8".
- Amount Entry Keypad, a money entry with a large currency amount that shrinks
  as it grows, a springy keypad that follows the locale's separator and the
  decimals of the currency, quick-add chips, and a maximum that shakes away
  extra digits. Holding delete clears it, and VoiceOver reads the amount as
  currency after each key.
- Sortable Data Table, a phone data table whose headers sort the rows up or
  down with an arrow, keeping missing values last. The header and the first
  column stay pinned while the rows scroll down and the other columns scroll
  sideways.
- Magnifier Loupe Shader, a round magnifying glass that floats above the finger
  and enlarges whatever is under it, with a lens bulge, a glass rim and a soft
  shadow, drawn by a Metal shader.
- Corner Peel Reveal, a card whose corner peels back like a sticker as you drag
  it, with a shaded paper curl and a shadow, to reveal what lies beneath. It
  peels off past a threshold, springs back before it, and fades instead with
  Reduce Motion.
- Camera Zoom Dial, a camera zoom control whose lens buttons jump to a factor
  and whose curved dial opens on drag, turning on a logarithmic scale with a
  snap and a haptic at each lens.
- Winding Level Path, a level map that scrolls up a path winding from side to
  side, with finished, current and locked levels grouped in units. The current
  level bounces under a Start bubble, locked ones shake, and a floating button
  brings the current level back.
- CRT Screen Shader, a view modifier that turns any view into an old tube
  screen with curved glass, scanlines, an RGB grille, dark corners and a faint
  flicker, switched on and off with a power-on sweep, drawn by a Metal shader.
- Pattern Lock Grid, a three by three grid of dots joined with a drag to
  unlock. The line follows the finger, fills in skipped dots, turns green on
  the right pattern and red with a shake on a wrong one, and VoiceOver can
  enter it dot by dot.
- Honeycomb Layout, a custom layout that packs any views as rounded hexagons in
  interlocking rows, with an optional focus that grows the cells near the
  middle of a scroll view, like a launcher of bubbles.
- Justified Photo Grid, a custom layout that fills each row with photos of one
  height, keeping every aspect ratio and scaling the row to span the width,
  like the grid of a photo library. Panoramas get a row of their own, and the
  last row keeps its height instead of stretching.
- TOTP Code Row, an authenticator row that computes a real time-based one-time
  code from a secret with CryptoKit. A ring empties over the thirty seconds the
  code lasts, turns red and pulses at the end, and a tap copies the code.
- Image Resolve Loader, a placeholder for a picture being generated or loaded
  that resolves from a coarse, blurred mosaic in its own colors into the sharp
  content, with a shimmer, a progress label and a short glow.
- Hourglass Loader, an hourglass drawn in code whose sand drains into a growing
  mound and turns over with a spring. It can also show real progress, and
  VoiceOver reads it as a progress indicator.
- Map Cards Carousel, a map with a snapping carousel of place cards that stays
  in sync both ways: swiping to a card flies the camera to its enlarged marker,
  and tapping a marker scrolls to its card.
- Chaptered Seek Bar, a video seek bar split into chapter segments. While
  scrubbing, the chapter under the thumb grows and a bubble shows its title and
  time; releasing seeks.
- Now Playing Bars, a small equalizer mark for the track that is playing. Its
  bars bounce out of step, settle when paused, follow the font like a symbol
  and take the tint.
- Background Extension Hero, a detail screen whose artwork continues under the
  navigation bar as a mirrored, blurred reflection instead of being stretched
  or cropped. It takes any artwork, a title and the content that scrolls below,
  and the effect can be turned off.
- Terminal Window, a dark terminal that plays a script of commands typed behind
  a blinking cursor and their output, with checkmarks, auto scroll, looping and
  tap to replay.
- Phone Number Field, a phone field with a flag and dial code button that opens
  a searchable list of countries. It formats the number as it is typed, picks
  the country of a pasted +number and reports the number in international form
  with a validity flag.
- Card Fan Hand, a hand of cards fanned along an arc by a custom Layout. Touch
  a card to lift it, slide to move along the hand, and drag it up to play it
  while the rest close the gap.
- Podium Leaderboard, a leaderboard whose top three rise onto a podium with a
  crown for the first, while the rest follow as ranked rows. When scores
  change, places swap with a spring, scores roll and the current player's row
  stays highlighted.
- Floating Bubble Picker, a multi-select picker of floating bubbles that drift
  without overlapping, grow and fill with their color when chosen, and enable
  Continue once enough are picked. Reduce Motion arranges them once and keeps
  them still.
- Mood Flower Picker, a how-do-you-feel slider of seven steps whose breathing
  flower morphs from a tight violet star into an open orange blossom as the
  name of the feeling changes.
- Liquid Pull To Refresh, a pull to refresh whose drop stretches from the top
  edge, snaps off past the threshold, spins as a ring while your async refresh
  runs and melts back up. It reads the pull from scroll geometry, offers
  VoiceOver a Refresh action and falls back to a plain filling ring with Reduce
  Motion.
- Color Wheel Picker, a wheel for hue and saturation with a brightness slider,
  the previous and new color side by side, and a hex code you can copy. It
  binds to a plain `Color` and keeps the hue of grays and black.
- Analog Clock Time Picker, a clock face for picking a time: drag the hand to
  the hour and then to the minute, with an AM and PM switch, or an inner ring
  for 13 to 23 when the locale uses twenty-four hours.
- Month Year Picker, a year header with arrows over a grid of months for a card
  expiry or a report, with the current month outlined and the months outside a
  range dimmed. It follows the calendar and locale of the environment.
- Tic Tac Toe Board, a game of noughts and crosses whose marks draw themselves,
  with a struck and bouncing winning line, a shake on a draw, a score, and a
  choice between two players and a computer that never loses.
- Sliding Tile Puzzle, the classic fifteen puzzle in three by three or four by
  four. Tap a tile in line with the gap to slide the whole row or column, with
  moves, a clock, a shuffle that is always solvable and a small wave when it is
  solved.
- Dice Roller, one to four dice drawn as 3D cubes that tumble, bounce and land
  on random values, with a total that rolls up, the last rolls and a seedable
  generator for repeatable results.
- Quiz Question Flow, a multiple-choice quiz that locks the answer, marks it
  right or wrong with a short explanation, slides to the next question and ends
  on a score ring with a Restart button.
- Game Of Life Grid, Conway's Game of Life on a grid that wraps at its edges.
  You draw cells with your finger, then play, step or change the speed, fill
  the grid at random or place a glider, blinker, pulsar or glider gun, while
  newborn cells fade in and dying ones fade out.
- Generated Avatar, an avatar made from a name that is the same every time,
  with initials on a hashed gradient or a mirrored identicon, as a circle or a
  rounded square. It handles names of several words, emoji and scripts without
  capitals, and picks white or black text to contrast with the background.
- Follow Toggle Button, a follow button that shows a spinner while it saves,
  settles into a quieter Following, asks before unfollowing and shakes back
  when the request fails. It also comes as a small round badge for an avatar
  that turns into a checkmark and shrinks away.
- Presence Status Avatar, an avatar of any view with a presence dot cut out of
  its corner that shows online, away, busy or offline by shape as well as by
  color, on a circle or a rounded square.
- Stopwatch With Laps, a stopwatch with hundredths, Start, Stop, Lap and Reset
  buttons, and a list of laps where the fastest is green and the slowest red.
  Its state is a small `Codable` value built from dates, so it stays exact
  while the app is away.
- Morphing Dock Panel, a floating pill at the bottom of the screen that springs
  open into a panel for a quick note or feedback, and shrinks back with a
  checkmark once sent. Tap outside or pull its handle down to close it.
- Payment Success Screen, a payment confirmation whose checkmark draws itself
  in a burst of rings above the amount and a notched receipt card with a
  copyable reference, with a failed variant that offers Try again.
- Calculator Pad, a working four-function calculator with round keys that
  spring, a highlighted pending operation, repeated equals and a display that
  groups and shrinks long numbers. It calculates with Decimal and binds the
  number on its display.
- Spoiler Dust Text, a spoiler that hides text under fine moving dust across
  every wrapped line and scatters it from the touch to reveal it. VoiceOver
  reads it as a hidden spoiler with an action to reveal it.
- Shatter Transition, a transition that breaks a view into triangular shards
  that fly off, spin and fall as they fade, and fly back together when the view
  returns. You choose the number of shards, the force, the gravity and the
  point they burst from.
- Liquid Swipe Pager, a pager where the next page pours in from the edge as a
  liquid wave that follows your finger, then floods the screen or settles back.
  It takes any views as pages and a binding to the index, plays the same flood
  when the index moves forward, and crossfades with Reduce Motion.
- Unsaved Changes Sheet, a frame for an editing sheet with Cancel and Save that
  will not swipe away while there are unsaved changes and asks before
  discarding them. It comes with a helper that tells whether a draft really
  differs from the original, ignoring the spaces around each text.
- Search Tab Screen, a tab view with the system's search tab that filters a
  list ignoring case and accents and remembers recent searches. Its tabs are
  data and a picked result pushes its own detail.
- Toolbar Spacer Groups, an editor screen whose toolbar actions are groups of
  data, split into separate pieces of Liquid Glass by fixed toolbar spacers,
  with a flexible spacer that keeps the primary action at the end of the bottom
  bar.
- Action Sheet Menu, a custom action sheet with a binding: rows with symbols
  and subtitles, one of them destructive or disabled, and a Cancel button under
  them. It slides up over a dimmed backdrop and closes with a drag down.
- Filter Options Sheet, a shopping filter sheet with a sort order, category
  chips, a minimum rating and switches. It edits a draft, shows the live number
  of results in a pinned button that rolls as the filters change, and applies
  only when that button is tapped.
- Floating Card Sheet, a rounded card that springs up over a dimmed screen with
  margins around it and a close button, like an accessory pairing card. Present
  it with a binding and any content, or with a symbol, a title, a message and
  one or two buttons; drag it down, tap outside or close it to dismiss.
- Circular Text, text laid around a circle like the lettering of a seal, each
  letter spaced by its own width, reading over the top or along the bottom and
  optionally turning slowly.
- Hand Drawn Highlight Text, a paragraph whose marked phrases get a marker
  highlight, underline, wavy line or circle that draws itself by hand, one
  after another, following the words as they wrap.
- Dot Matrix Ticker, an LED sign that scrolls a message across glowing round
  dots like a departures board, with its own five by seven font. It can also
  stand still and centered, and with Reduce Motion it shows still pages that
  fade.
- Linkified Text, a text that finds the mentions, hashtags and web addresses in
  a string, colors each kind and tells a closure which one was tapped instead
  of opening the browser.
- Markdown Blocks View, a renderer for headings, lists with nesting, quotes,
  task items, rules and scrolling fenced code, with bold, italic, code and
  links inline. A small parser in the file turns chat answers or release notes
  into ordinary views that scale, mirror and read well with VoiceOver.
- Code Block View, a card for code snippets with the name of the language, a
  copy button that confirms with a checkmark, and line numbers that stay put
  while long lines scroll sideways. It colors Swift-like code with a small
  built-in tokenizer and can highlight chosen lines.
- Keyboard Accessory Bar, a modifier that adds Previous and Next arrows, quick
  insertions for the focused field and a Done button above the keyboard. The
  arrows follow the order of the form, skip disabled fields and stop at the
  ends.
- Clock Wipe Transition, a custom transition that reveals or hides a view with
  a radial sweep like the hand of a clock, from any start angle and in either
  direction. It works with any `if` or `switch` and fades with Reduce Motion.
- Cube Pager Transition, a horizontal pager whose pages turn like the faces of
  a cube as you drag, settling on the nearest page. It takes any views as pages
  and a binding to the current index, mirrors in right-to-left layouts and
  slides flat with Reduce Motion.
- Logo Mask Reveal, a launch-style reveal where a logo on a solid cover pulses
  and then grows into a window onto the first screen of the app. Any shape or
  symbol works as the window, growing from a point inside it, and Reduce Motion
  turns it into a fade.
- Scroll Tilt Hero, a landing hero whose device-like card starts tilted back in
  3D and turns to face the viewer as the page scrolls. It follows the scroll
  both ways, and with Reduce Motion the card stays flat.
- Circle Expand Onboarding, an onboarding where each page grows out of the Next
  button as a circle of its color while its content slides in. It has dots,
  Skip and a Get started button, takes white or black text from each color, and
  crossfades with Reduce Motion.
- Pomodoro Timer Card, a focus timer that cycles through focus sessions, short
  breaks and a long break, with a ring that empties, session dots and Start,
  Pause and Skip buttons. It keeps time from end dates, so it stays right while
  the app is away.
- Flight Progress Arc, a flight card with a plane that glides along a dotted
  arc between two airport codes, with the departure and arrival times, the time
  left and an On time, Delayed or Landed pill. Its progress can be given or
  worked out from the two dates and the clock.

### Changed

- The README starts the way the site does: the skill command and what to ask
  your agent, then how to copy a file by hand, what every component keeps and
  the catalog. It drops the summary table and the table of contents, which
  repeated the rules, and its credits name every source the catalog credits.
- Previews are recorded in English with the United States region, whatever
  the simulator uses. The 38 previews that showed Spanish dates, prices,
  numbers or a Spanish keyboard were recorded again, and Weather Forecast
  Screen now shows its temperatures in Fahrenheit.
- Filter Chip Group and Character Count Text Editor credit Kavsoft as their
  inspiration: their tutorials on chip selection and on a limited text field
  were looked at while writing them, though no code comes from them.

### Fixed

- The social cards of Blur Fade Transition and Staggered Appear List show the
  component instead of a nearly empty screen. Their previews start over at
  the middle frame, so a new optional `previewCardFrame` in the metadata picks
  the frame a card shows, and `make cards` keeps it.
- The clock of the Notification Stack demo stays on one line with a 12-hour
  region.
- A demo that plays by itself lets the touch that stops it reach what it
  touched. Under the gesture that stopped it, a segmented picker, a toolbar
  button with an icon and, on iOS 18, a slider ignored a touch of normal
  length, as in the demos of Funnel Chart, Masonry Layout and Sorting
  Visualizer. The 101 demos that stop this way now see the touch begin with
  a gesture recognizer that lets it through.

## 0.21.0 - 2026-11-27

### Added

- The site counts visits with Umami, on the project's own server: no
  cookies, no IP addresses, and no query or fragment of an address. A Privacy
  page says what it counts and who else sees a visit. Local builds and
  `make docs-dev` do not count.

## 0.20.0 - 2026-11-24

### Added

- The skill offers the Showcase app when someone wants to try every
  component, and clones the repository for it with their OK.
- AGENTS.md has the commands to build and run the Showcase from the
  terminal, in the simulator and on an iPhone.

### Changed

- The README says what the Showcase needs: Xcode 27.2 or later, or, with
  Xcode 26.6, removing the components of iOS 27; the Metal toolchain; and, on
  an iPhone, your own team and bundle identifier.

## 0.19.0 - 2026-11-23

### Added

- The landing page links to itself in the other language from the bar at the
  top: Español at `/` and English at `/es/`.

### Changed

- The search box on the landing page suggests one example in the language of
  the page, "button that shines" at `/` and "botón que brilla" at `/es/`, short
  enough to show whole on a phone.
- The search on the landing page matches the start of words, so "rain" no
  longer finds "grain", splits API names, so "animator" finds PhaseAnimator,
  and knows more of the words people type, such as "shiny", "dragging",
  "cargando", "muro de pago" or "gráfico de tarta".
- Every version since 0.7.0 has its GitHub release, which the README's badge
  reads, and the steps for a release in CONTRIBUTING.md now publish it.

## 0.18.1 - 2026-11-23

### Changed

- The prompts on the landing page keep drifting under the pointer. Only focus
  on a card holds them, so the card reached with the keyboard stays in place.
- The cards of that strip no longer name the Swift file under each preview,
  and its title reads "What you ask, and what your agent adds".

## 0.18.0 - 2026-11-23

### Added

- Minimizing Navigation Bar, for iOS 27: a navigation stack whose bar gets out
  of the way while the content scrolls down, and comes back on scrolling up or
  only at the top.
- Multi Item Drag Grid, for iOS 27: a grid where tapping selects items and
  dragging one of them carries the whole selection to a drop target, as a
  single system drag.
- Alphabet Indexed List, for iOS 26: a list in sections by the first letter of
  each name, ignoring accents, with the system's index of letters to jump
  between them and the names that start with a number or a symbol under #.
- Swipe To Reply Bubble, a message bubble that slides toward the trailing edge
  to reply, with a reply arrow behind it and a tap of the phone when the drag
  passes the point of no return. VoiceOver offers it as a Reply action.
- Map Pin Location Picker, a map with a pin fixed at its center that lifts
  while the map moves and lands where it stops, to pick a place by moving the
  map under it.
- Signature Pad, a box to sign with a finger over a baseline, which ignores
  stray taps, clears with a button and turns the signature into an image
  cropped to the ink.
- Memory Match Game, a memory game of cards that turn over in 3D to find their
  pairs, where a missed pair turns back after a moment and the moves are
  counted. Its rules are a board without a view, with tests.
- Promo Code Field, a promo code field whose Apply button checks the code, then
  shows it applied with a way to remove it, or shakes, says why it was turned
  down and takes the focus back to fix it.

### Changed

- The prompts on the landing page drift in two rows, in opposite directions,
  as the carousel before them did, and no longer have a Pause button.
  Hovering or focusing the strip still holds it, and Reduce Motion still stops
  it.

## 0.17.1 - 2026-11-21

### Fixed

- Download .swift and Download .metal on the page of a component, and the
  download links above its code, save the file. Before, the browser opened it
  as text, because they went to raw.githubusercontent.com, another site, where
  browsers ignore `download`. The site now serves the files of every component
  itself.

## 0.17.0 - 2026-11-21

### Changed

- Install for your agent opens with a tab per agent: Any agent, Claude Code,
  Codex, Copilot CLI, Gemini CLI and Cursor, each with the same four steps to
  run, start a new session, ask and keep it up to date. A link like
  /install/#codex opens its tab, the agent picked there is the one the landing
  page opens with, and long commands wrap instead of scrolling.
- The page of a component opens its usage and its files folded, with a button
  that shows all their lines, and marks the line of the usage that uses the
  component. Its Description no longer repeats the summary at the top.
- The page of a component leads back to its category above its title and
  gathers the ways to add it under Add it: Copy full prompt for any agent, or
  the files by hand. It says how long its file is, and its preview says it was
  recorded in the iOS Simulator.
- The Introduction shows the two ways to add a component side by side, with the
  command that installs the skill, then what every component keeps and what it
  needs, with its figures read from the catalog. On a phone, the API reference
  of a component shows each parameter as a block of its own.
- The sidebar shows how many components the catalog and each category hold,
  and on a touch screen its links, the outline, the theme picker and the tabs
  answer in 44 points.

## 0.16.0 - 2026-11-21

### Changed

- The icon of the Claude Code plugin fills its whole square, so a directory
  that rounds its corners or crops it to a circle shows the gradient to the
  edge. Before, it was the rounded tile of the logo inside a transparent
  margin, which a circular crop turned into a circle with four flat sides.

### Fixed

- The line down each group of the site's sidebar runs unbroken past the
  categories. Before, it was cut above each one.
- The agent tabs on the landing page scroll only sideways, and the line under
  the open tab shows whole. Before, they also scrolled a pixel up and down, and
  half of that line was hidden.
- Video Player Chrome gives VoiceOver the names of its transport buttons (Back
  10 seconds, Play, Pause and Forward 10 seconds) as text the app can
  translate. Before, they stayed in English whatever the language.
- Voice Orb gives VoiceOver its state as a text the app can translate, and its
  demo shows the states the same way. Before, both used the English name of
  the state.
- Billing Period Toggle, Breathing Guide Circle, Coin Flip View, Polygon Morph
  Shape, Shutter Capture Button, Spring Study Playground, Surface 3D Chart and
  Symbol Effect Gallery show the names of their options, and give them to
  VoiceOver, as text the app can translate. Before, they used the English name
  of each option.
- The category picker of Structured Output Form, the label VoiceOver reads for
  the shutter of Shutter Capture Button, and the demos of Adaptive Columns Grid,
  Model Availability Gate, Navigation Path Router, Tabs Picker Pages and Voice
  Orb show text the app can translate too. Before, it stayed in English
  whatever the language.
- The texts a caller passes to Sliding Segmented Picker (the title of each
  segment), Search Scopes And Suggestions (the title of each scope) and
  Structured Output Form (the failure message) are `LocalizedStringResource`,
  so a literal lands in the app's String Catalog instead of showing
  untranslated. A `String` that is not a literal is passed as `"\(value)"`,
  also from the two closures: `{ "\($0.rawValue)" }`.
- The texts a caller passes to On Device Streaming Answer (the placeholder and
  the failure message), Glass Segmented Control (the title of each segment) and
  Dropdown Select Menu (the placeholder and the label of each option) are
  `LocalizedStringResource` too. The "Writing" that On Device Streaming Answer
  gives VoiceOver while it writes can be translated as well.
- The texts with a default in Animated Badge Count, Animated Checkmark Badge,
  Before After Slider, Circular Range Slider, Gauge Chart, Hamburger Menu
  Button, Load More Footer, Map Route Tracker, Multi Step Form, Passcode Keypad,
  Range Slider, Search Field With Suggestions, Spinning Vinyl Art, Tabs Picker
  Pages, Tag Input Field and Tick Mark Slider are `LocalizedStringResource` too,
  so the default and a literal a caller passes land in the app's String
  Catalog. Before, they stayed in English whatever the language. Nested Comment
  Thread shows "Show 3 replies" as text the app can translate, with its plural.

## 0.15.0 - 2026-11-19

### Added

- The landing page also comes in Spanish, at /es/, with its own title,
  description and social card, so search engines find the site in both
  languages. The two versions point to each other; the rest of the site stays
  in English.
- The skill installs with the plugin commands of Codex and Copilot CLI, and as
  a Gemini CLI extension, from the same repository as the Claude Code plugin,
  so each agent can also update it on its own.
- The Claude Code plugin has an icon.
- The Introduction page shows an agent adding a component with the skill,
  next to the component running: its search of the index, its check of the
  minimum iOS and the file it adds, or its question when the component needs
  a newer iOS than the app. Every line is worked out from `components.tsv` and
  the Swift file when the site is built.
- Anatomy of a file, a page under Reference that walks through a component
  file part by part, the shader included.

### Changed

- The landing page opens with the install command and what an agent does with
  the catalog: a box with one tab per agent, whose choice /install/ keeps, and
  a strip of prompts that work, each with the component it adds and a button to
  pause it. The big logo, the carousel and the three sections that repeated the
  install make way for them.
- Search results and shared links now speak of agents: a new title and
  description, and a social card in JPEG, light enough for WhatsApp, with the
  two extra rows Slack shows under a link to the landing page.
- Every row of the API reference of a component page now says what the
  property or parameter does, with its range, units and edge cases, and Quick
  Help in Xcode shows the same text.
- On a wide window the docs sit in one centered block: the bar, the sidebar,
  the page and its outline line up, and the page is wider. The lines between
  them and under the title are gone, and headings are a size smaller.

### Fixed

- The texts a caller passes to Read More Text, Globe 3D Wireframe, Voice Orb,
  Drop Zone Highlight, Long Press Radial Menu, What's New Sheet and
  Completion Swipe Row are `LocalizedStringResource`, so a literal lands in
  the app's String Catalog instead of showing untranslated.
- Split Flap Counter keeps its digits in order in a right-to-left layout,
  where it showed 1321 as 12310.
- With Reduce Motion on, the previews of the site's catalog and component
  pages stand still on their middle frame instead of playing, and the preview
  on the page of a component has a button to pause it.

## 0.14.0 - 2026-11-17

### Added

- The skill installs with one command, `npx skills add
  magnoscg/swiftui-blocks-skill`, and in Claude Code as a plugin, from a small
  repository that holds only the skill, so installing it downloads a few
  kilobytes instead of the catalog.
- Pages to install the skill, with prompts that work, and to add a
  component by hand.

### Changed

- Below the previews, the landing page now gives the install command, the
  Claude Code plugin and twelve prompts with the component each one finds.
  The figures, the six cards, the table, the questions and the category chips
  are gone.
- The docs are ordered as Get started, Reference and Project. How it works is
  now Introduction, and For AI agents is now Install for your agent and Files
  for agents. The old addresses redirect.

## 0.13.0 - 2026-11-17

### Added

- A skill, `skills/swiftui-blocks/SKILL.md`, that teaches a coding agent to
  find a component, check its minimum iOS and download its files.
- `components.tsv`, one line per component, which an agent searches with
  `grep`, so only the matches reach it.

### Changed

- `llms.txt` is now a short index: how to add a component and every name by
  category, 8 KB instead of 130 KB. A web fetch used to cut it before the
  last 69 components.
- The landing page tells people where to start, with or without an agent,
  shows a prompt they only have to change in one line and lists the eight
  largest categories instead of all 36.
- `llms.txt` tells an agent without a shell to write the raw file unchanged
  and check its license header, and to ask before replacing a file it
  already has. The skill asks about an existing `.metal` file too, and every
  entry point checks that a download has its license header and ends with
  its `#Preview`, which `make check` now requires.
- `make check` keeps summaries to one line of 200 characters and keywords to
  40, with no links or backticks, because they reach agents that run
  commands.

## 0.12.0 - 2026-11-14

### Added

- Weather Forecast Screen: a weather screen in the style of Apple's Weather
  app, with a header that shrinks to one line as it scrolls, an hourly strip,
  a ten-day list of temperature range bars over the week and an animated sky
  with rain or snow.
- Weather Effects Background: an animated sky for seven kinds of weather,
  with a turning sun, twinkling stars, drifting clouds, rain with splashes,
  lightning, swaying snow and fog, that fades from one to the next.

### Changed

- `make check` fails when a component's social card was not made from its
  current preview, which the card now records, and `make docs` fails when a
  built component page does not share its own card.

## 0.11.1 - 2026-11-14

### Fixed

- The bar at the top of the site names the project SwiftUI Blocks.

## 0.11.0 - 2026-11-14

### Changed

- The project is now SwiftUI Blocks. The site moves to
  `https://swiftuiblocks.dev/`, with a `robots.txt` that points search
  engines to its sitemap, and the repository to `magnoscg/swiftui-blocks`.
  Links to the old repository keep working; the old address of the site,
  `magnoscg.github.io/swiftui-components`, no longer does.

## 0.10.0 - 2026-11-14

### Added

- Each component has a social card, a still of its preview that its page
  shows when it is shared, and its page describes it to search engines as
  source code with a breadcrumb to its category. `make preview` and
  `make record` write the card, `make cards` remakes it, and `make check`
  requires it.

## 0.9.1 - 2026-11-13

### Changed

- The catalog and the page of each category drop their empty outline and
  spread their grid of previews, with larger cards, across the width it
  leaves.

### Fixed

- The outline of a component's page marks Code when that section is opened
  or the page is scrolled to its end.

## 0.9.0 - 2026-11-13

### Added

- The page of a component has an outline with four parts: a description
  from its documentation comment, its demo as an example of use, an API
  reference with the parameters a caller sets, and the code. Long files
  scroll inside their block and can be reached with the keyboard.
- Rule 15 in AGENTS.md: how to write the documentation comments of a
  component, following Swift's API Design Guidelines.

### Changed

- The six components drawn with a Metal shader say to copy both files in an
  `- Important:` callout, which Xcode and the site show apart.

## 0.8.1 - 2026-11-13

### Fixed

- The two rows of previews on the landing page fill the whole width of any
  screen. Each preview that leaves one edge comes back at the other, and both
  rows play every preview, in opposite directions.

## 0.8.0 - 2026-11-13

### Added

- Each category of the catalog has a page on the site with the gallery of its
  components. Its name in the sidebar, the categories on the landing page and
  the category of a component lead to it.

### Changed

- The sidebar of the site is a rail: a line down each group with a mark at
  the open page, which slides to its new place when the page changes, and a
  highlight that follows the mouse. The arrow of a category opens and closes
  its list apart from its name.
- All components shows a section per category, and each card holds its
  preview in a frame with an arrow beside the name.
- Arrows beside the title of a page lead to the previous and next pages.
- `make check` rejects a component whose id is `index`, the page of its
  category on the site.

## 0.7.0 - 2026-11-12

### Added

- Character Count Text Editor, a multiline field with a ring and a count
  that turn orange near the limit and red past it, without cutting the text.
- Clearable Text Field, a text field with a leading symbol, a clear button
  that keeps the keyboard up and an optional error under it.
- Filter Chip Group, filter chips that show a checkmark when chosen and wrap
  onto as many rows as they need.
- Weekday Segmented Picker, round buttons that pick several days of the week
  in the order of the calendar, with a summary such as Weekdays.
- Settings Toggle Row, a row like the ones in the Settings app: a symbol on
  a colored square, a title, a subtitle and a switch.
- Icon Switch Toggle Style, a switch whose knob carries a symbol for each
  state, so on and off do not depend on color alone.
- Select All Checklist, a list of checkable rows under a select-all box that
  is mixed when only some rows are checked, with a count.
- Checkmark Box Toggle Style, a checkbox for any toggle on iOS, whose box
  fills and draws its checkmark, with a dash when it is mixed.
- Badged Icon Button, an icon button with a count on its corner that pops
  in, rolls its number and stops at 99+.
- Async Action Button, a button that runs an async action with a spinner in
  place of its label, keeps its width and ignores taps until the action
  ends.
- Button Variant Style, a button style with filled, tinted, outlined and
  plain variants that follows `.controlSize`, `.disabled` and the
  destructive role, like the system styles.

## 0.6.0 - 2026-11-12

### Changed

- The README has a logo and an animated button to the catalog, a table of
  contents, the section for coding agents before the rest, with the three
  things an agent has to check before copying a component, and sections for
  development and credits.
- The site has a new look, in neutral black and white, and a bar with the
  logo, the sections and the stars of the repository. The sidebar opens one
  category at a time and marks the components that need iOS 26 or iOS 27.
- The page of a component opens with its preview on a stage, what it needs
  as labels, and buttons to copy the code, download its files and copy a
  prompt that tells a coding agent how to add it.
- The landing page searches the catalog as you type, in English and Spanish,
  and has the prompt for coding agents in a box with a button to copy it.
- The button to the catalog in the README stands alone, without the file
  names that floated around it.
- `make check` rejects a component folder that is not one word of letters
  and numbers, and an origin whose address is not a web address. Both reach
  the pages of the site, which run code when it is built.

### Added

- Four pages on the site: the rules every component keeps, accessibility,
  contributing and this changelog.

## 0.5.3 - 2026-11-11

### Added

- Chromatic Glitch Shader, a modifier that breaks a view up like a bad
  signal: its colors come apart, bands jump sideways and scan lines cross
  it. Drawn by a Metal shader.
- Map Cluster Annotations, a map where places that are close together are
  drawn as one bubble with their count, which splits as the map zooms in.
- Profile Header Stretchy, a profile whose cover stretches when the page is
  pulled down and closes into a bar with the name as it scrolls.
- Day Schedule Timeline, the hours of a day down a column, with each event
  drawn over the time it takes, overlapping events side by side and a line
  at the current time.
- Permission Primer Screen, the screen shown before the system asks for a
  permission: what it is for, what the person gets and one button that leads
  to the system's question.
- Slot Machine Reels, reels of symbols that spin and stop one after another,
  with the result under a line across them.
- Notification Stack, notifications piled under the newest one, like a lock
  screen, that open into a column with a tap and can be swiped away.
- Typing Indicator Bubble, three dots that bounce in turn inside a message
  bubble while someone is typing.
- Pulse Ring Button takes `isPulsing`. Set it to false to leave the button
  without rings, as when what it signals has stopped.
- Glass Segmented Control follows a finger dragged along it, as the system's
  control does.
- Sparkline Stat Tile takes `higherIsBetter`. Set it to false for a figure
  that is good news when it falls, like churn, and a fall is drawn in green.
- Masked Text Field takes `isValid`, to check what a mask cannot, like a
  month over 12, before it shows its checkmark.
- Rating Stars clears the rating with a tap on the chosen star.
- Gooey Floating Menu closes with a tap outside it.
- The Showcase app has the Spanish of one demo, Onboarding Pager, in a String
  Catalog, shown when the app is launched with `-AppleLanguages "(es)"`. It
  shows what passing texts as `LocalizedStringResource` buys: the component
  is not touched, and the app that copies it translates it.

### Changed

- `make check` rejects a text that agrees with its count and has no entry
  in the String Catalog of the Showcase. Without one it loses its plural
  when the app is launched in Spanish.
- The README opens with ten components playing, says how to use one in three
  steps and gives coding agents the line to paste and the four files they
  read. The number of components on its badge is read from `catalog.json`.
- The site has a landing page: previews that drift under the title, the
  catalog in four figures counted when it builds, what every component
  keeps, the line to give a coding agent, and every category as a link to
  the catalog filtered by it. Cards in the catalog keep the shape of a phone
  before their preview loads, and the preview on the page of a component is
  framed like a screen.

### Fixed

- Small buttons are easier to hit. In 27 components a button or a row answers
  to a touch in an area of at least 44 points, the size Apple recommends:
  links of one line of text, legends, crumbs, tabs, chips, stars and icons
  inside fields, among others. Where a bigger button would have changed the
  design, only the area that answers grew.
- A count agrees with its noun: "1 photo", not "1 photos". Nine components
  wrote the plural for every number, on screen or to VoiceOver: Adaptive
  Sidebar Layout, Countdown Ring, Drawing Pad Speed Brush, Drawing Pad Undo
  Redo, Kanban Board, Pull Progress Refresh, Radial Layout, Range Slider and
  Shutter Capture Button.
- A demo you can empty offers to start over. Five left an empty screen once
  every item was gone: Context Menu Preview Card, Drop Zone Highlight, Edit
  Mode Multi Select, Swipe Action Cards and Swipe Action Row.
- In the demos of Audio Player Card and Video Player Chrome, Play at the end
  starts again. It did nothing.
- Netflix Rows Scroller and Shimmer Button dim and shrink a little while they
  are pressed. They gave no answer to a touch.
- Buttons that did nothing in a demo now do: Previous and Next in Expanding
  Mini Player, the tabs of the bar in Hide On Scroll Bar, and the rows of
  Dynamic Height Tray, which also closes from its last step.
- Dynamic Island Pill starts its content under the pill. On a device the
  sensors of the island covered the first line. Its demo hides the status
  bar while the pill is expanded, which drew over it.
- Surface 3D Chart fits in its view. In a frame taller than wide the corners
  of the plot and the axis labels were cut at the sides.
- Long Press Radial Menu keeps the title of the option under the finger on
  one line. It broke a word in two.
- Provider Sign In Button Stack keeps the button that is signing in at full
  strength, and only dims the ones that wait.
- Country Picker writes its rows in the color of text. They took the tint,
  like links.
- Inline Date Picker Disclosure fades its calendar in as the row grows. It
  slid in over the row for a moment.
- Spin Wheel Roulette spins when you tap the wheel, not only its hub.
- Toolbar Overflow Demo shows its title, large and under the bar. Five
  actions left no room for it.
- In demos: the curve of Spring Study Playground reaches the line whatever
  the spring takes to settle, the email field of Floating Label Text Field
  has the keyboard of an email, Map Route Tracker says the order was
  delivered when it arrives, the strokes of Drawing Pad Speed Brush cast no
  shadow, and the sheet of Toast Host opens at half height, so a toast does
  not cover its bar.
- Candlestick Chart is one value to adjust for VoiceOver, which reads the
  date and the four prices of a day at a time. Charts grouped the candles
  into ranges of dates, with no prices.
- Emoji Picker lights the tab of the last section when the grid reaches its
  end. A short section there never got its tab.
- Expanding Search Button and Map Search Sheet do not capitalize what you
  search for.
- In demos: Calendar Range Selector asks for a later day when the stay has no
  nights, Contribution Heatmap shuffles its data from a button and not every
  two seconds, Expanding Search Button says when nothing matches, Glass Tool
  Strip only holds tools, Inline Date Picker Disclosure keeps the return on
  or after the departure, Kanban Board shows part of its third column, the
  expiry of Masked Text Field rejects a month over 12, and the pages of Paged
  Grid Launcher tell their apps apart.
- Line Chart Draw In fills under the line only as far as it is drawn. The
  fill showed whole from the start.
- Circular Progress Ring draws nothing at zero. Its round cap left a dot.
- Animated Tab Bar keeps the tabs that are not chosen readable over a
  colorful screen.
- Full Screen Menu Overlay lines up the titles of its links, whatever the
  width of their symbols.
- Scattered Photo Board keeps a tilted photo whole inside the board. A
  corner went past the edge.
- Pricing Tier Cards shows the whole shadow of the recommended plan.
- Keyframe Timeline Showcase draws its last dots whole.
- In demos: titles and buttons that were hard to read over a color in
  Adaptive Sidebar Layout, Navigation Path Router, Scroll Edge Header and Two
  Pane Split Layout, names that did not line up in Bottom Drawer and
  Hamburger Menu Button, buttons of unequal width in Spring Study
  Playground, a title that moved in Step Progress Indicator, rows that
  changed height when Skeleton Shimmer Modifier finished loading, figures
  that jumped in Activity Rings, thumbs that overlapped in Range Slider, a
  photo cut by the edge in Multi Photo Picker Tray, icons that changed their
  rhythm in Jiggle Edit Modifier when one was removed, and the white corners
  of the drag preview in Drop Zone Highlight.

## 0.5.2 - 2026-11-11

### Changed

- A demo that plays by itself stops for good when you touch it. Fourteen kept
  moving and undid what you did: Adaptive Columns Grid, Cover Flow Carousel,
  Custom Detent Sheet, Double Tap Heart Overlay, Double Tap Zoom Image, Hide
  On Scroll Bar, Masonry Layout, Paged Grid Launcher, Scroll Progress Bar,
  Scroll Visibility Reveal, Search Scopes And Suggestions, Spinning Vinyl Art,
  Sticky Stacked Cards and Vertical Full Screen Feed.

### Fixed

- Scroll Spy Header jumps to the section of the chip you tap. It did nothing
  for a section the list had not built yet. A chip whose section is too near
  the end to reach the top stays chosen until the list moves again.
- Undo Snackbar announces its message to VoiceOver again, and the demo of
  Notched Tab Bar shows its heading. Since 0.5.0 both printed the internals of
  the localizable text instead of the text.
- Swipe Action Row keeps one row open at a time: opening another, or tapping
  one, closes it.
- Embedded Web Browser selects the whole address when you tap it, so typing
  replaces it, and its three buttons have a touch target of 44 points.
- Command Palette runs the first match when you press Return.
- Rich Text Editor formats each part of a selection on its own font, so a
  title keeps its size when the selection also covers the text under it.
- Swipe To Confirm Slider carries its symbol back with the thumb. The check
  stayed at the far end for a moment, over an empty thumb.
- Matched Hero Card stays opaque while it opens and closes, and clips its
  detail, which ran over the rows below the card.
- Interactive Pager Transition shows black behind the page that recedes, not
  bands of the app's background.
- Image Derived Gradient Background fades from one gradient to the next. It
  dipped through black on every change.
- Map Annotation Callout only moves the map when you tap a pin. The first
  tap also zoomed it.
- The demo of Search Scopes And Suggestions shows its scopes when you search
  by hand. Playing by itself left the search without them.
- Emoji Picker jumps to the section of the category you tap, and that tab
  stays chosen until the grid moves again. It had the fault Scroll Spy Header
  had.
- Wheel Picker draws its wheel around the selected row. The effect was
  centered two rows below it, so the selected value looked small and faded.
- Dropdown Select Menu opens its list under the field, with every option. It
  opened over the field, squeezed to the height of one row.
- Interactive Line Chart shows the value and the date over the rule while you
  drag. On iOS 27 the tooltip was not drawn, and before it its background was
  black.

## 0.5.1 - 2026-11-11

### Added

- The site carries the file that verifies it in Google Search Console, so its
  pages can be submitted for indexing.

## 0.5.0 - 2026-11-11

### Added

- The catalog on the site can be searched and filtered by category, by the iOS
  version your app runs on and by level. The filters stay in the address, so a
  filtered view can be shared. It also filters by an Apple API, like
  `TimelineView` or `Canvas`, and by having a Metal shader, and the search
  finds a component by the APIs it uses.
- A page of the site shared on a network or in a chat shows a card with six
  components.

### Changed

- The texts you pass to a component are becoming `LocalizedStringResource`, so
  a literal lands in your app's String Catalog. A literal keeps working as it
  is; a `String` variable is now passed as `"\(value)"`. Done in the ten
  buttons that take a title, a label or a prompt, in five controls (Animated
  Radio Button, Counter Stepper, Day Night Toggle, Ruler Scroll Picker and
  Swipe To Confirm Slider) and in six inputs (Floating Label Text Field,
  Masked Text Field, Multi Step Form, OTP Code Field, Password Strength Field
  and Validated Text Field), and in eleven components with tabs, bars and
  navigation titles: Animated Tab Bar, Collapsing Bottom Bar, Floating Dock
  Bar, Full Screen Menu Overlay, Notched Tab Bar, Prominent Tab Bar, Search
  Scopes And Suggestions, Sidebar Adaptive Tabs, Tab Navigation State
  Preserve, Toolbar Overflow Demo and Two Pane Split Layout. Also in Add To
  Cart Fly Button, Add To Cart Stepper, Download Pill Progress, Empty State
  Placeholder, Expandable Info Card, Glass Action Menu, Glass Tool Strip, Long
  Press Radial Menu, Sparkline Stat Tile, Swipe Action Row, Trial Timeline
  Paywall and Vertical Timeline. And in Blur Up Image, Coach Mark Tour, Color Reveal
  Image, Double Tap Zoom Image, Dropdown Select Menu, Gooey Floating Menu,
  Inline Date Picker Disclosure, Ken Burns Image, Keyboard Tracking Input Bar,
  Map Search Sheet, Onboarding Pager, Paged Grid Launcher, Path Trim Draw On,
  Photo Multi Select Grid, Symbol Morph Toggle, Toast Banner, Toast Host,
  Tooltip Popover, Undo Snackbar, What's New Sheet and Wheel Picker.
- Emoji Reaction Picker identifies each option by its emoji, not by its name.

### Fixed

- Text and icons drawn over a color you choose stay readable on a light one:
  they turn black on yellow or a pastel and stay white on the system's own
  colors. It reaches the 19 components that did it: the six buttons that take
  a tint, Add To Cart Stepper, Animated Badge Count, Completion Swipe Row,
  Download Pill Progress, Expandable Info Card, Gooey Floating Menu, Keyboard
  Tracking Input Bar, Liquid Fill Progress, Nested Comment Thread, Scroll To
  Top Button, Swipe Action Row, Tooltip Popover and Vertical Timeline.

## 0.4.0 - 2026-11-11

### Added

- Intelligence Glow Border, a soft band of color that travels around a view's
  edge and spreads inward, like an assistant that is listening.
- Karaoke Lyrics Text, lyrics that start dim and light up from the first
  letter to the last as they are sung.
- Wallet Card Stack, a stack of cards where the one you tap rises to the top
  with its details and the rest wait in a pile below.
- Circular Range Slider, a dial with two handles that sets a range around the
  clock, like a night of sleep.
- Passcode Keypad, a number pad with a dot per digit that shakes and empties
  when the passcode is wrong.
- Range Slider, a slider with two thumbs that picks a range, like the lowest
  and highest price of a filter.
- Tag Input Field, a field that turns what you type into removable tags, which
  wrap onto as many lines as they need.
- What's New Sheet, a sheet that lists what a new version brings and comes up
  once for each version.
- Trial Timeline Paywall, a paywall that shows what happens on each day of the
  free trial, with the plans and the button to start it.
- Toast Host, a queue of toasts that show above everything, sheets and
  full-screen covers included.
- Map Search Sheet, the first component with a map: a sheet of places that
  rests at the bottom, filters as you type and flies to the place you choose.
- Map Annotation Callout, map pins with a short label that open a callout
  above them when tapped, while the camera moves to fit it.
- Map Route Tracker, a route on a map with a marker that travels along it,
  like an order on its way.
- Voice Orb, a glowing orb for a voice assistant whose colors swirl and that
  swells with the voice while it listens or speaks.
- Tapback Reaction Bubble, a message you press and hold to react to, with the
  chosen reaction kept as a badge on its corner.
- Dynamic Height Tray, a sheet exactly as tall as its content, which grows and
  shrinks as one step of a flow gives way to the next.
- Streaming Text, text that arrives in chunks, like the answer of a language
  model, and fades each new part in.
- Progressive Blur Header, a blur that grows toward the top edge of a scroll
  view, drawn by a Metal shader, so what scrolls under a header melts away.
- Pixelate Shader Effect, a modifier that draws a view in big square blocks,
  like a spoiler, and brings it into focus as they shrink.
- Candlestick Chart, a chart of open, high, low and close prices, with a rule
  that reads the day under the finger.
- Radar Chart, an axis per quality around a center and a shape per series that
  grows out when it appears.
- Gauge Chart, a half-moon gauge with colored zones and a needle that swings
  to the value.
- Scrollable Bar Chart, a bar chart that scrolls sideways a week at a time and
  marks the average of the days in sight.
- Tick Mark Slider, for iOS 26: the system slider with a mark at the values
  that matter, which settles on the nearest one when let go.
- Rich Text Editor, for iOS 26: a text editor with a bar to make the selection
  bold, italic, underlined, struck through or highlighted.
- Embedded Web Browser, for iOS 26: a small browser inside the app, with an
  address bar, back, forward and reload.
- Swipe Action Cards, for iOS 27: a column of cards with the system's swipe
  actions, outside a `List`.
- Tabs Picker Pages, for iOS 27: a row of tabs over a page that slides in with
  them, on the new tabs picker style.

### Changed

- The project is now called Awesome SwiftUI Components, and its repository
  `swiftui-components`, so the name says what is inside. The old repository
  address redirects, and the site moves to
  `https://magnoscg.github.io/swiftui-components/`.
- Two Pane Split Layout is now built on the system's `NavigationSplitView`,
  which adds the button that hides the list, the swipe back and the keyboard.
- The nine components inspired by Kavsoft credit it by name and link to its
  channel.
- A component inspired by something else must link it, and `make check`
  rejects one that does not. Border Beam Modifier now credits Magic UI, and
  five components that named no source are listed as original: Command
  Palette, Contribution Heatmap, Floating Dock Bar, Kanban Board and Sticky
  Stacked Cards.
- A number written four or more times in a component has a name, so there is
  one place to change it. `make check` requires it, and 17 components were
  updated.

## 0.3.1 - 2026-11-10

### Fixed

- On a narrow iPhone, the preset buttons of Spring Study Playground no longer
  break their names in two, and the demo of Animated Badge Count keeps its
  third badge on screen.
- On iOS 18, Interactive Line Chart no longer cuts its last date, and the tab
  bars in the demos of Sidebar Adaptive Tabs and Tab Navigation State Preserve
  can be read over their colored pages.

### Changed

- CI also runs the Showcase tests on iOS 18, the oldest version the catalog
  supports.

## 0.3.0 - 2026-11-10

### Added

- A component can be drawn by a Metal shader. It then has a second file to
  copy, `<Name>.metal`, which its page on the site, `catalog.json`, `llms.txt`
  and `llms-full.txt` show next to its Swift file.
- The first three components with a shader, for 252 in all: Ripple Shader
  Effect, a wave that bends the view from the point you tap; Holographic Card,
  a foil that shifts as you tilt the card; and Dissolve Shader Transition,
  which burns a view away through noise.

### Fixed

- Components compile in projects that use the main actor as their default
  isolation, which is how Xcode sets up a new app. 26 of them did not, and 5
  more raised warnings.
- In right-to-left layouts, 24 components now follow the finger instead of
  moving away from it, among them the swipe rows, the side drawer, the sliders,
  the pager, the card stack, the dock, the radial menu, the reaction picker and
  the photo board, viewers and croppers. Crops and zooms stay in the photo's
  own coordinates.
- Chevrons and arrows that mean back or forward now point the right way in
  right-to-left layouts.
- Photo Lightbox returns every page to fit when its photos change. A photo
  that moved into another's place used to inherit its zoom.

### Changed

- `make verify` and CI also compile every component with the main actor as the
  default isolation.
- The rules ask every component to work in right-to-left layouts, and say how
  to convert a gesture and how to try a demo that way.

## 0.2.1 - 2026-11-09

### Fixed

- The site deploys again. It loads the previews from the repository instead of
  bundling them, which keeps it small enough for GitHub Pages.

## 0.2.0 - 2026-11-09

### Added

- 149 components, for 249 in all, in 35 categories, including charts, pickers,
  calendars, chat, media, image viewers and on-device intelligence.

## 0.1.0 - 2026-11-09

### Added

- 100 components for iOS 18, 26 and 27, in 18 categories, each with an animated
  preview, a page on the site and keywords in English and Spanish.
- A page per category in `catalog/`, so GitHub only loads the previews you open.
- The foundation of the repository: license, contribution workflow, rules for
  components and templates for issues and pull requests.
- Catalog tooling: validates every component and generates `catalog.json`,
  `llms.txt`, `llms-full.txt` and the table in the README.
- Every component must have an animated WebP preview, shown in the README, and
  `make preview` creates one from a recording.
- CI for every pull request, and a deploy of the site to GitHub Pages from
  `main`.
- The documentation site: a page and a searchable entry for every component,
  generated from its metadata.
- The Showcase app: compiles every component on iOS 18 and later with Swift 6
  and warnings as errors, and lets you search and try them.
