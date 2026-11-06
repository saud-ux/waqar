# وقار — تصميم ويدجت الصلاة المعتمد (2026-11-06)

هذه مواصفات التصميم **المعتمدة** لتحويلها لاحقًا إلى كود SwiftUI داخل مشروع وقار. **لم تُنفذ هنا تغييرات على التطبيق.**

- \`CLAUDE_CODE_PROMPT.md\`: برومبت التنفيذ المعتمد لـ Claude Code.
- \`references/05-states-light.svg\`: الرسومات المرجعية للواجهة العاجية.
- \`references/06-states-dark.svg\`: الرسومات المرجعية للواجهة الخضراء الداكنة.
- يوجد أيضًا ملف ZIP أُرفق في محادثة الاعتماد يحتوي الصور الأصلية PNG التي وافق عليها صاحب المشروع، مع البرومبت وملفات SVG.

**قواعد ثابتة:** قبل الأذان «الصلاة القادمة». عند دخول الوقت «دخل وقت الصلاة» + «صليتها؟» وعلامة **×** بمعنى «لم يتم تأكيدها في التطبيق»، وليس حُكمًا على أداء المستخدم. بعد التأكيد تظهر ✓ ثم يعود الويدجت إلى الصلاة القادمة التالية.

### الصيغة الجاهزة لـ Claude Code
> Read \`docs/design-proposals/2026-11-06-approved-prayer-widget/CLAUDE_CODE_PROMPT.md\` and its reference SVGs. Implement the approved WAQAR prayer widget light/dark visual design and the documented prayer state machine and deep-link fixes. Do not redesign Home/Quran/Adhkar. Preserve widget kind IDs, add App Intents and tests, and report actual verified test results.

الأوقات في الصور أمثلة فقط، والبرومبت هو المرجع النهائي للسلوك والتسمية.
