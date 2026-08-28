# Rudad — Reporting System

Rudad is the reporting section of Muqaddim.

Two report types:
- **سرکل کا خاکہ** — Circle Report, submitted by Circle In-Charge
- **خاکہ بزم ساتھی** — Pocket/Bazm Report, submitted by Pocket In-Charge, aggregated by Bazm In-Charge

Both follow identical UX and submission flow. Only the template and person filling differ.

---

## Language Rule
The entire app is in English. The Rudad Canvas templates are in Urdu — exactly as the paper forms. No English is added inside the templates. No Urdu is used anywhere outside the templates. The submit button and any Flutter UI around the WebView is in English.

---

## Who Submits What — Master Rules

### Circle In-Charge
- Submits the **Circle Report** (سرکل کا خاکہ) monthly
- Uses `circle_template.html` in the Canvas WebView
- Report scoped to their circle only — circle members, circle programs, circle activities
- Submitted report goes directly to Nazim
- `report_type = 'circle'`, `circle_id = their circle`
- Can see their own submitted reports in Rudad tab
- Cannot see pocket reports at all
- Yearly: generates circle yearly report when all 12 circle monthly reports submitted

### Pocket In-Charge
- Submits the **Pocket Report** (خاکہ بزم ساتھی) monthly
- Uses `pocket_template.html` in the Canvas WebView
- Report scoped to their pocket only — pocket members, pocket programs, pocket activities
- Submitted report goes to Bazm In-Charge first — NOT directly to Nazim
- `report_type = 'pocket'`, `pocket_id = their pocket`
- Can see their own submitted reports in Rudad tab
- Cannot see other pockets' reports
- No yearly report — Bazm IC handles the yearly aggregation

### Bazm In-Charge
- Does NOT fill their own separate template from scratch
- Instead: system auto-aggregates all pocket reports under them into one combined report
- Uses same `pocket_template.html` but pre-filled with aggregated data from all pockets
- Bazm IC reviews the auto-filled aggregated form, edits any errors, submits
- Submitted Bazm summary goes directly to Nazim
- `report_type = 'bazm'`
- Can see all pocket reports from all pockets under them (read-only)
- Can see their own submitted Bazm summaries
- Yearly: generates Bazm yearly report when all 12 Bazm monthly summaries submitted

### Nazim
- Sees ALL reports — circle reports, pocket reports, Bazm summaries
- Read-only view of all submitted reports
- Can add private annotations to any report (never visible to the submitter)
- Receives acknowledgement card when yearly reports are generated
- Must acknowledge yearly report before 10-day deletion countdown starts
- Can see missed month visibility — which circles/pockets haven't submitted

### Regular Members
- Cannot submit any reports
- Cannot see any reports
- No Rudad access at all

### Report flow summary:
```
Pocket IC submits pocket report
  → Bazm IC sees it, aggregates with other pocket reports
    → Bazm IC reviews aggregated form, submits Bazm summary
      → Nazim sees Bazm summary

Circle IC submits circle report
  → Nazim sees it directly

Yearly generation:
  Circle IC: all 12 circle reports submitted → generate circle yearly → Nazim acknowledges
  Bazm IC: all 12 Bazm summaries submitted → generate Bazm yearly → Nazim acknowledges
  After acknowledgement: 10-day countdown → monthly reports deleted
```

### What pre-fills in each template:
```
Both templates auto-fill from Supabase before WebView opens:
  - Header fields: circle/pocket name, in-charge name, date, report session (readonly)
  - Member counts: from members table by type (Rufaqa, Karkunan, Shaheen etc.)
  - Programs held: from programs table, matched by name to template rows
  - Attendance counts: from attendance_records per program
  - Library book count: from books_availability view (circle template only)
  - Everything else: starts at 0, person fills manually
```

---

## The Colouring Book Approach

The HTML template is a **static file** that looks exactly like the paper form. It is built once and never changed. The Urdu text, table structure, borders, labels — all hardcoded static HTML.

The only interactive elements are `<input type="number">` fields replacing the blank boxes a person would write in by hand.

**Data injection:** Flutter knows some values already (circle name, member count, programs this month). It injects these into specific fields by ID using JavaScript before the form displays. The person then fills in the remaining zeros manually.

**Why this approach:**
- Loads instantly — no generation time
- Template correct forever — matches PDF exactly
- Visual bugs isolated to specific fields only
- Offline friendly — HTML is a local asset
- The only downside (adding new fields requires editing HTML) does not apply — Rudad template is fixed by Jamiyat protocol

---

## Asset Location

```
assets/rudad/
├── circle_template.html     ← سرکل کا خاکہ — built from circle_template.png
└── pocket_template.html     ← خاکہ بزم ساتھی — built from pocket_template_1.png + pocket_template_2.png
```

**Cursor instruction:** Build both HTML files by looking at the PNG images provided:
- `circle_template.png` — exact visual reference for `circle_template.html`
- `pocket_template_1.png` — page 1 of pocket template
- `pocket_template_2.png` — page 2 of pocket template

The HTML must be a pixel-faithful replica of those images. Every Urdu label, every table cell, every border must match.

---

## HTML Template Rules

```html
<!-- Applied to both templates -->
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">

<style>
/* All text is RTL Urdu — use system Arabic/Urdu font stack */
body {
  font-family: 'Noto Nastaliq Urdu', 'Arabic UI Text', serif;
  direction: rtl;
  background: #fff;
  font-size: 13px;
  padding: 12px;
}

/* Input fields — replace blank boxes in paper form */
input[type="number"] {
  width: 100%;
  border: none;
  border-bottom: 1px solid #ccc;
  text-align: center;
  font-size: 13px;
  background: transparent;
  padding: 2px;
  -moz-appearance: textfield;
}
input[type="number"]:focus {
  outline: 2px solid #0077B6;
  background: #CAF0F8;
  border-radius: 2px;
}
input[type="number"]::-webkit-inner-spin-button,
input[type="number"]::-webkit-outer-spin-button {
  -webkit-appearance: none;
}

/* Auto-filled fields (pre-filled from database) */
input.autofilled {
  background: #E8F4FC;
  color: #03045E;
}

/* Readonly header fields */
input.readonly {
  color: #6B7B8D;
  pointer-events: none;
  border: none;
}

/* Tables match paper form exactly */
table { width: 100%; border-collapse: collapse; margin-bottom: 8px; }
th, td { border: 1px solid #000; padding: 4px 6px; text-align: center; font-size: 12px; }
th { background: #f5f5f5; }

/* Progress bar — simple, no text */
#progress_bar_container {
  width: 100%;
  height: 4px;
  background: #E2E8F0;
  border-radius: 2px;
  position: sticky;
  top: 0;
  z-index: 100;
}
#progress_bar {
  height: 4px;
  background: #0077B6;
  border-radius: 2px;
  width: 0%;
  transition: width 0.3s ease;
}

/* Submit button — English, app style */
.submit-btn {
  width: 100%;
  padding: 14px;
  background: #0077B6;
  color: white;
  border: none;
  border-radius: 10px;
  font-size: 15px;
  font-family: 'Inter', sans-serif;
  font-weight: 600;
  margin-top: 20px;
  cursor: pointer;
  letter-spacing: 0.3px;
}
.submit-btn:active { background: #03045E; }
</style>
```

---

## Field ID Reference — Circle Template

All input fields and their IDs. Flutter injects data using these IDs.

### Header (readonly — auto-filled by Flutter)
| Field ID | Label | Source |
|----------|-------|--------|
| `circle_name` | سرکل/اسرہ | `circles.name` |
| `halqa` | حلقہ | area metadata |
| `area` | علاقہ | area metadata |
| `report_session` | رپورٹ سیشن | "Month Year" auto |
| `incharge_name` | دستخط انچارج | `profiles.full_name` |
| `report_date` | تاریخ | today's date auto |

### Section 1 — شعبہ تنظیم
| Field ID | Label | Auto-fill source |
|----------|-------|-----------------|
| `rufaqa_count` | رفقاء تعداد | members WHERE type='rufaqa' |
| `rufaqa_izafa` | رفقاء اضافہ | manual |
| `rufaqa_kami` | رفقاء کمی | manual |
| `rufaqa_details` | تفصیلات | manual |
| `karkunan_count` | کارکنان تعداد | members WHERE type='karkunan' |
| `karkunan_izafa` | کارکنان اضافہ | manual |
| `karkunan_kami` | کارکنان کمی | manual |
| `karkunan_details` | تفصیلات | manual |
| `karkunan_circle_count` | کارکنان سرکل | manual |
| `karkunan_circle_izafa` | اضافہ | manual |
| `karkunan_circle_kami` | کمی | manual |
| `total_afraadi` | کل افرادی قوت | auto-sum (readonly) |

### Section 2 — سرگرمیاں
Each activity row has 5 fields: `[key]_tay_shuda`, `[key]_ho_yein`, `[key]_haazri_circle`, `[key]_haazri_total`, `[key]_notes`

| Row key | Activity | ho_yein auto-fill |
|---------|----------|------------------|
| `circle_meeting` | سرکل میٹنگ | programs matching name |
| `dars_quran` | درسِ قرآن | programs matching name |
| `rawabit_party` | روابط پارٹی | programs matching name |
| `custom_1` | (blank — user fills name) | manual |
| `custom_2` | (blank) | manual |
| `custom_3` | (blank) | manual |

### Summary fields
| Field ID | Label |
|----------|-------|
| `rawabit_tadaad` | روابط: تعداد |
| `rawabit_izafa` | اضافہ |
| `rawabit_kami` | کمی |
| `rawabit_register` | رجسٹر (select: منتظم/غیر منتظم) |
| `ijtamai_namaz` | اجتماعی نماز |
| `muttalia_quran` | مطالعہ قرآن و حدیث |
| `ausat_haazri` | اوسط حاضری (auto-calculated) |
| `raabita_hadaf` | رابطہ طلبہ: ہدف |
| `raabita_tadaad` | تعداد |
| `raabita_sessions` | کل رابطہ (سیشن) |
| `nizam_khair_tadaad` | نظام خیر: تعداد |
| `adakar_karkunan` | ادا کرنے والے کارکنان |
| `nizam_roze_o_shab` | نظام روزے و شب |
| `nizam_ka_check` | نظام کا چیک (select) |
| `library_kutub` | تعداد کتب (auto from books table) |
| `library_izafa` | اضافہ |
| `library_kami` | کمی |
| `library_taqseem` | تقسیم |
| `library_qareen` | قارئین |
| `library_register` | رجسٹر (select) |
| `shirkat_halqa` | حلقہ |
| `shirkat_zone_markaz` | علاقہ/زون/مرکز |
| `ashia_taqseem` | اشیاء برائے تقسیم (textarea) |
| `koi_aur_baat` | کوئی اور بات (textarea) |
| `tabsira` | تبصرہ (textarea) |

---

## Field ID Reference — Pocket Template

Reference: `pocket_template_1.png` and `pocket_template_2.png`

### Header (readonly)
| Field ID | Source |
|----------|--------|
| `report_number` | auto-incremented |
| `halqa` | circle/pocket metadata |
| `area` | area metadata |
| `zone` | zone metadata |
| `report_session` | "Month Year" auto |
| `incharge_name` | profiles.full_name |
| `report_date` | today auto |

### Section 1 — شعبہ تنظیم
| Field ID | Label | Auto-fill |
|----------|-------|----------|
| `shaheen_count` | شاہین | members WHERE type='shaheen' |
| `shaheen_izafa` | اضافہ | manual |
| `shaheen_kami` | کمی | manual |
| `member_count` | ممبر | members WHERE type='member' |
| `member_izafa` | اضافہ | manual |
| `member_kami` | کمی | manual |
| `total_count` | کل | auto-sum |

### Section 2 — احتسابات
Each row: `[key]_tay_shuda`, `[key]_ho_yein`, `[key]_haazri`

| Row key | Activity |
|---------|----------|
| `shaheen_meeting` | شاہین میٹنگ |
| `member_meeting` | ممبر میٹنگ |
| `ihtisab_custom_1` | (blank) |

### Section 3 — شعبہ دعوت
Each row: `[key]_tay_shuda`, `[key]_ho_yein`, `[key]_haazri`

| Row key | Activity |
|---------|----------|
| `dawat_shaheen` | شاہین میٹنگ |
| `dawat_member` | ممبر میٹنگ |
| `dawat_custom_1` | (blank) |

### Summary + other sections
| Field ID | Label |
|----------|-------|
| `ausat_haazri` | اوسط حاضری (auto) |
| `namaz_kard_members` | نماز کارڈ ممبران |
| `nizam_ka_check` | نظام کا چیک (select) |
| `cheque_count` | چیک تعداد |
| `masjid_nashist_tay_shuda` | مسجد نشست: طے شدہ |
| `masjid_nashist_ho_yein` | ہو ئیں |
| `masjid_nashist_raabita` | کل رابطہ |
| `taqreeb_tay_shuda` | تقریب تقسیم: طے شدہ |
| `taqreeb_ho_yein` | ہو ئیں |
| `taqreeb_raabita` | کل رابطہ |
| `tarbiati_custom_tay_shuda` | (blank row) |
| `library_tabsira` | شعبہ لائبریری: تبصرہ |
| `risala_hadaf` | رسالہ ساتھی: ہدف |
| `risala_aaye` | آئے |
| `risala_taqseem` | تقسیم |
| `masjid_astalarz` | مساجد کے اثالرز |
| `taqseem_shaheen` | تقسیم شاہین |
| `taqseem_members` | تقسیم ممبران |
| `ashia_taqseem` | اشیاء برائے تقسیم |
| `namaz_kard` | نماز کارڈ |
| `diger` | دیگر |
| `shirkat_ilaaqai` | علاقائی |
| `shirkat_zonal` | زونل |
| `shirkat_markazi` | مرکزی |
| `koi_aur_baat` | کوئی اور بات (textarea) |
| `tabsira` | تبصرہ (textarea) |

---

## JavaScript — Data Injection + Auto-calc + Submit

```javascript
// ── Progress bar (no text — visual only) ──────────────────────
function updateProgressBar() {
  const fields = document.querySelectorAll('input[type="number"]:not(.readonly)');
  const filled = Array.from(fields).filter(el => el.value !== '' && el.value !== '0').length;
  const pct = Math.round((filled / fields.length) * 100);
  document.getElementById('progress_bar').style.width = pct + '%';
}

// ── Data injection (called by Flutter after page load) ────────
function injectData(jsonString) {
  const data = JSON.parse(jsonString);
  Object.keys(data).forEach(function(key) {
    const el = document.getElementById(key);
    if (!el) return;
    el.value = data[key];
    if (el.classList.contains('autofilled') && data[key] && data[key] !== '0') {
      el.style.background = '#E8F4FC';
    }
  });
  updateAutoCalc();
  updateProgressBar();
}

// ── Auto calculations ─────────────────────────────────────────
function updateAutoCalc() {
  // Total Afraadi (circle template)
  const rufaqa = parseInt(document.getElementById('rufaqa_count')?.value) || 0;
  const karkunan = parseInt(document.getElementById('karkunan_count')?.value) || 0;
  const karkunanCircle = parseInt(document.getElementById('karkunan_circle_count')?.value) || 0;
  const totalEl = document.getElementById('total_afraadi');
  if (totalEl) totalEl.value = rufaqa + karkunan + karkunanCircle;

  // Total count (pocket template)
  const shaheen = parseInt(document.getElementById('shaheen_count')?.value) || 0;
  const members = parseInt(document.getElementById('member_count')?.value) || 0;
  const totalCountEl = document.getElementById('total_count');
  if (totalCountEl) totalCountEl.value = shaheen + members;

  // Average attendance
  const activityKeys = [
    'circle_meeting', 'dars_quran', 'rawabit_party',
    'shaheen_meeting', 'member_meeting',
    'custom_1', 'custom_2', 'custom_3'
  ];
  let totalAtt = 0, progCount = 0;
  activityKeys.forEach(function(key) {
    const held = parseInt(document.getElementById(key + '_ho_yein')?.value) || 0;
    const att = parseInt(
      document.getElementById(key + '_haazri_total')?.value ||
      document.getElementById(key + '_haazri')?.value
    ) || 0;
    if (held > 0) { totalAtt += att; progCount += held; }
  });
  const ausat = document.getElementById('ausat_haazri');
  if (ausat) ausat.value = progCount > 0 ? Math.round(totalAtt / progCount) : 0;
}

// ── Listen to all number inputs ───────────────────────────────
document.querySelectorAll('input[type="number"]').forEach(function(input) {
  input.addEventListener('input', function() {
    updateAutoCalc();
    updateProgressBar();
  });
});

// ── Auto-save draft every 30 seconds ─────────────────────────
setInterval(function() {
  const data = {};
  document.querySelectorAll('input, textarea, select').forEach(function(el) {
    if (el.id) data[el.id] = el.value;
  });
  if (window.DraftSaveChannel) {
    DraftSaveChannel.postMessage(JSON.stringify(data));
  }
}, 30000);

// ── Submit ────────────────────────────────────────────────────
function submitReport() {
  updateAutoCalc();
  const data = {};
  document.querySelectorAll('input, textarea, select').forEach(function(el) {
    if (el.id) data[el.id] = el.value;
  });
  const fields = document.querySelectorAll('input[type="number"]:not(.readonly)');
  const filled = Array.from(fields).filter(el => el.value !== '' && el.value !== '0').length;
  const completeness = Math.round((filled / fields.length) * 100);

  if (window.SubmitChannel) {
    SubmitChannel.postMessage(JSON.stringify({ data, completeness }));
  }
}
```

---

## Flutter WebView Implementation

```dart
// lib/features/rudad/rudad_canvas_screen.dart

class RudadCanvasScreen extends StatefulWidget {
  final String reportType;       // 'circle', 'pocket', 'bazm'
  final String entityId;         // circle_id or pocket_id
  final int year;
  final int month;
  final Map<String, dynamic>? existingDraft;
  const RudadCanvasScreen({...});
}

class _RudadCanvasScreenState extends State<RudadCanvasScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // Full screen — max resources to WebView
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('DraftSaveChannel',
          onMessageReceived: (msg) => _saveDraft(jsonDecode(msg.message)))
      ..addJavaScriptChannel('SubmitChannel',
          onMessageReceived: (msg) => _handleSubmit(jsonDecode(msg.message)))
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) async {
          final data = await _buildAutofillData();
          await _controller.runJavaScript(
            'injectData(\'${jsonEncode(data).replaceAll("'", "\\'")}\')'
          );
          if (mounted) setState(() => _isLoading = false);
        },
      ))
      ..loadFlutterAsset(
        widget.reportType == 'circle'
          ? 'assets/rudad/circle_template.html'
          : 'assets/rudad/pocket_template.html'
      );
  }

  Future<Map<String, dynamic>> _buildAutofillData() async {
    // Start with existing draft values if editing
    final data = Map<String, dynamic>.from(widget.existingDraft ?? {});

    // Header — always override with current data
    data['report_session'] = _monthName(widget.month) + ' ' + widget.year.toString();
    data['report_date'] = DateTime.now().toIso8601String().split('T')[0];
    // circle_name, incharge_name etc. fetched from profile provider

    // Member counts
    final memberField = widget.reportType == 'circle' ? 'circle_id' : 'pocket_id';
    final members = await supabase.from('members')
      .select('member_type')
      .eq(memberField, widget.entityId)
      .eq('is_active', true);

    if (widget.reportType == 'circle') {
      data['rufaqa_count'] = members.where((m) => m['member_type'] == 'rufaqa').length;
      data['karkunan_count'] = members.where((m) => m['member_type'] == 'karkunan').length;
      data['total_afraadi'] = members.length;
    } else {
      data['shaheen_count'] = members.where((m) => m['member_type'] == 'shaheen').length;
      data['member_count'] = members.where((m) => m['member_type'] == 'member').length;
      data['total_count'] = members.length;
    }

    // Programs this month — match to known template rows
    final startDate = '${widget.year}-${widget.month.toString().padLeft(2,'0')}-01';
    final endDate = '${widget.year}-${widget.month.toString().padLeft(2,'0')}-31';
    final programs = await supabase.from('programs')
      .select('name, id')
      .eq(memberField, widget.entityId)
      .gte('held_on', startDate)
      .lte('held_on', endDate);

    for (final prog in programs) {
      final name = (prog['name'] as String).toLowerCase();
      // Match program names to template row keys
      String? key;
      if (name.contains('circle meeting') || name.contains('سرکل میٹنگ')) key = 'circle_meeting';
      else if (name.contains('dars') || name.contains('درس')) key = 'dars_quran';
      else if (name.contains('rawabit') || name.contains('روابط')) key = 'rawabit_party';
      else if (name.contains('shaheen meeting') || name.contains('شاہین میٹنگ')) key = 'shaheen_meeting';
      else if (name.contains('member meeting') || name.contains('ممبر میٹنگ')) key = 'member_meeting';

      if (key != null) {
        data['${key}_ho_yein'] = ((data['${key}_ho_yein'] as int?) ?? 0) + 1;
        // Get attendance count for this program
        final attCount = await supabase.from('attendance_records')
          .select('id', const FetchOptions(count: CountOption.exact))
          .eq('program_id', prog['id']);
        data['${key}_haazri_total'] = ((data['${key}_haazri_total'] as int?) ?? 0) + (attCount.count ?? 0);
      }
    }

    // Library count (circle template only)
    if (widget.reportType == 'circle') {
      final books = await supabase.from('books_availability').select('total_copies');
      data['library_kutub'] = books.fold<int>(0, (sum, b) => sum + (b['total_copies'] as int));
    }

    return data;
  }

  Future<void> _saveDraft(Map<String, dynamic> data) async {
    await supabase.from('rudad_reports').upsert({
      'report_type': widget.reportType,
      if (widget.reportType == 'circle') 'circle_id': widget.entityId
      else 'pocket_id': widget.entityId,
      'submitted_by': supabase.auth.currentUser!.id,
      'year': widget.year,
      'month': widget.month,
      'status': 'draft',
      'data': data,
    });
  }

  Future<void> _handleSubmit(Map<String, dynamic> payload) async {
    final data = payload['data'] as Map<String, dynamic>;
    final completeness = payload['completeness'] as int;

    // Show confirmation if not complete
    if (completeness < 80) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Submit Report?'),
          content: Text('$completeness% of fields filled. Some fields are still zero. Submit anyway?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Go Back')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
          ],
        ),
      ) ?? false;
      if (!proceed) return;
    }

    await supabase.from('rudad_reports').upsert({
      'report_type': widget.reportType,
      if (widget.reportType == 'circle') 'circle_id': widget.entityId
      else 'pocket_id': widget.entityId,
      'submitted_by': supabase.auth.currentUser!.id,
      'year': widget.year,
      'month': widget.month,
      'status': 'submitted',
      'completeness_pct': completeness,
      'data': data,
      'submitted_at': DateTime.now().toIso8601String(),
    });

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    if (mounted) Navigator.of(context).pop(true);
  }

  String _monthName(int m) => ['','Jan','Feb','Mar','Apr','May','Jun',
    'Jul','Aug','Sep','Oct','Nov','Dec'][m];

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(children: [
      WebViewWidget(controller: _controller),
      if (_isLoading) const Center(child: CircularProgressIndicator()),
      // Progress bar at top
      Positioned(top: 0, left: 0, right: 0,
        child: StreamBuilder(...)), // update from JS via channel
    ]),
  );
}
```

---

## Rudad Tab (`rudad_screen.dart`)

### For Circle In-Charge, Pocket In-Charge, Bazm In-Charge

App Bar: "Rudad" — Right: no extra buttons

### Year progress row
12 coloured dots. Horizontal scrollable.
- Sky blue (`colorPrimary`) = submitted
- Orange = draft
- Grey = not started
Tap any dot → that month's report.

### Monthly list
Each month row:
- Month name (Inter SemiBold, navy)
- Status badge
- Completeness progress bar (thin, `colorPrimary` fill) — no percentage text
- Submitted date if submitted
- Tap → submitted: view. Draft: reopen Canvas. Not started: new Canvas.

### Yearly section
Hidden until all 12 months submitted.
On month 12 submit → section fades in:
Card with sky blue gradient: "All 12 reports submitted! Generate yearly report."
[Generate Yearly Report] button.

---

## Bazm Summary Aggregation

```dart
Map<String, dynamic> aggregatePocketReports(List<Map<String, dynamic>> reports) {
  final result = <String, dynamic>{};

  const sumFields = [
    'shaheen_count', 'member_count', 'total_count',
    'shaheen_meeting_ho_yein', 'shaheen_meeting_haazri',
    'member_meeting_ho_yein', 'member_meeting_haazri',
    'dawat_shaheen_ho_yein', 'dawat_member_ho_yein',
    'namaz_kard_members', 'masjid_nashist_ho_yein',
    'shirkat_ilaaqai', 'shirkat_zonal', 'shirkat_markazi',
  ];

  const avgFields = ['ausat_haazri'];
  const lastFields = ['library_kutub', 'risala_hadaf'];

  for (final f in sumFields) {
    result[f] = reports.fold<int>(0, (s, r) =>
      s + ((r['data'][f] as num?)?.toInt() ?? 0));
  }
  for (final f in avgFields) {
    final vals = reports.map((r) =>
      ((r['data'][f] as num?)?.toDouble() ?? 0.0)).toList();
    result[f] = vals.isEmpty ? 0 : (vals.reduce((a,b) => a+b) / vals.length).round();
  }
  for (final f in lastFields) {
    result[f] = reports.last['data'][f] ?? 0;
  }

  return result;
}
```

---

## Yearly Report Generation

Button appears ONLY when all 12 submitted:
```dart
final count = await supabase
  .from('rudad_reports')
  .select('id', const FetchOptions(count: CountOption.exact))
  .eq('submitted_by', userId)
  .eq('year', currentYear)
  .eq('status', 'submitted');
final showButton = (count.count ?? 0) == 12;
```

On generate:
1. Fetch all 12 monthly reports
2. Aggregate using same pattern as Bazm aggregation (sum/avg/last across 12 months)
3. Open Canvas WebView with same template, pre-filled with aggregated data
4. In-charge reviews + submits yearly version
5. PDF generated via `pdf` package
6. Saved to Supabase Storage `rudad-reports` bucket
7. Nazim notified via Supabase Realtime

---

## Nazim Acknowledgement Flow

Nazim dashboard shows card:
```
Yearly Report Ready
[Circle/Bazm Name] — 2026

[Remind Me Later]  [Acknowledge & Start 10-Day Deletion]
```

- **Remind Me Later:** Snoozes 24hrs. Timer does NOT start.
- **Acknowledge:** Sets `nazim_acknowledged = TRUE`, `deletion_scheduled_at = NOW()`. 10-day countdown begins.
- If never acknowledged: monthly reports stay forever. No silent deletion.

pg_cron daily check deletes monthly reports 10 days after `deletion_scheduled_at`.

---

## In-App Notifications (No Firebase)

All notifications via Supabase Realtime + `in_app_notifications` table.

```sql
CREATE TABLE in_app_notifications (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  title       TEXT NOT NULL,
  body        TEXT NOT NULL,
  type        TEXT NOT NULL,
  is_read     BOOLEAN NOT NULL DEFAULT FALSE,
  data        JSONB,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
```

Rudad reminder created by pg_cron on 5th of month for any in-charge without that month's report.
Notification badge on Rudad tab when unread reminders exist.
Realtime listener updates badge instantly.

---

## Rudad Report Streak

```sql
ALTER TABLE profiles ADD COLUMN rudad_streak INT NOT NULL DEFAULT 0;

-- Recalculate after every submission
CREATE OR REPLACE FUNCTION recalculate_rudad_streak(p_id UUID)
RETURNS VOID AS $$
DECLARE streak INT := 0; m INT; y INT;
BEGIN
  m := EXTRACT(MONTH FROM NOW())::INT;
  y := EXTRACT(YEAR FROM NOW())::INT;
  LOOP
    m := m - 1;
    IF m = 0 THEN m := 12; y := y - 1; END IF;
    IF EXISTS (SELECT 1 FROM rudad_reports
      WHERE submitted_by = p_id AND month = m AND year = y AND status = 'submitted')
    THEN streak := streak + 1;
    ELSE EXIT; END IF;
    EXIT WHEN streak > 120;
  END LOOP;
  UPDATE profiles SET rudad_streak = streak WHERE id = p_id;
END;
$$ LANGUAGE plpgsql;
```
