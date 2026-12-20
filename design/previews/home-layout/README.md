# Responsive Home captures

Actual Flutter widget renders using bundled Nunito/Noto Sans Ethiopic and
original mascot/scenery assets. These demonstrate local test learners with no
completed activity history; they are not physical-device acceptance evidence.

| Layout | Capture |
| --- | --- |
| Phone 390×844 | [Welcome](en-phone-welcome.png) |
| Tablet 1024×768 | [Learning choices](en-tablet-learning.png) |
| Desktop 1440×1000 | [Welcome and four choices](en-desktop-welcome.png) |
| Amharic 320×900, 200% text | [Learning choices](am-phone-2x-learning.png) |
| Amharic landscape 1000×360, 200% text | [Reachable choices and navigation](am-landscape-2x-learning.png) |

Regenerate from `mobile` with
`flutter test tool/capture_home_layout_test.dart`.
The full automated matrix also covers English/Amharic 320×640 at both text sizes.
