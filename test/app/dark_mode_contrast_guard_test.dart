// Keeps dark mode readable, permanently.
//
// ── WHAT THIS PREVENTS ─────────────────────────────────────────────────────
// Three `AppTextStyles` members bake a colour in: `labelSmall`, `bodyMedium`
// and `overline` all carry `colorTextSecondary` (#5A6E85). A baked colour beats
// the theme, so any use of them WITHOUT a colour of its own renders that
// light-mode grey in dark mode too — roughly 3.5:1 on `colorDarkBg`, under the
// 4.5:1 body-text floor DESIGN.md commits to.
//
// Dark mode is user-toggleable from the More screen, so these are screens
// people really open. 139 sites were swept on 2026-09-08; this keeps the count
// at zero rather than trusting everyone to remember.
//
// The fix at a new site is always the same:
//
//     Text(x, style: AppTextStyles.labelSmall)
//     Text(x, style: AppTextStyles.labelSmall
//                       .copyWith(color: context.textSecondary))
//
// A colour that is deliberately not theme-aware still passes — `colorWhite` on
// the navy bottom bar is correct and stays correct in both themes. The rule is
// that the site DECIDES, not that it decides one particular way.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The members that carry `colorTextSecondary` and therefore beat the theme.
const _baked = ['labelSmall', 'bodyMedium', 'overline'];

/// Where the argument list opened at [open] ends.
int _closeOf(String s, int open) {
  var depth = 0;
  for (var i = open; i < s.length; i++) {
    final c = s[i];
    if (c == '(' || c == '[' || c == '{') {
      depth++;
    } else if (c == ')' || c == ']' || c == '}') {
      depth--;
      if (depth == 0) return i;
    } else if (c == "'" || c == '"') {
      final q = c;
      i++;
      while (i < s.length && s[i] != q) {
        if (s[i] == r'\') i++;
        i++;
      }
    }
  }
  return -1;
}

/// Does this argument list set `color:` at its OWN level?
///
/// ⚠️ PAREN-MATCHED, AND THE FIRST VERSION OF THIS TEST WAS NOT. A regex
/// looking for `.copyWith(\s*color:` only sees a colour passed FIRST, so it
/// reported two false positives — a `colorWhite` three arguments in, and a
/// `context.textSecondary` two arguments in — and it would equally have been
/// fooled the other way by a `color:` inside a nested call. Counting at the
/// right nesting level is the whole job here.
bool _setsColour(String args) {
  var depth = 0;
  for (var i = 0; i < args.length; i++) {
    final c = args[i];
    if (c == '(' || c == '[' || c == '{') {
      depth++;
    } else if (c == ')' || c == ']' || c == '}') {
      depth--;
    } else if (depth == 0 && args.startsWith('color:', i)) {
      return true;
    }
  }
  return false;
}

/// Blanks out comments, preserving offsets so positions stay meaningful.
///
/// ⚠️ WITHOUT THIS, DOC COMMENTS COUNT AS CODE. `section_header.dart` documents
/// itself with `[AppTextStyles.overline]` and `cockpit_card.dart` does the
/// same — neither is a rendered style, and both were reported as defects. The
/// sweep that created this guard had the identical blind spot and rewrote one
/// of those doc references into `[AppTextStyles.overline.copyWith(color:
/// context.textSecondary)]`, which is not a symbol anyone can link to.
String _stripComments(String s) {
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (c == "'" || c == '"') {
      final q = c;
      out.write(c);
      i++;
      while (i < s.length && s[i] != q) {
        if (s[i] == r'\') {
          out.write(' ');
          i++;
        }
        out.write(s[i] == '\n' ? '\n' : ' ');
        i++;
      }
      if (i < s.length) out.write(s[i]);
      continue;
    }
    if (c == '/' && i + 1 < s.length && s[i + 1] == '/') {
      while (i < s.length && s[i] != '\n') {
        out.write(' ');
        i++;
      }
      if (i < s.length) out.write('\n');
      continue;
    }
    if (c == '/' && i + 1 < s.length && s[i + 1] == '*') {
      while (i < s.length && !(s[i] == '*' && i + 1 < s.length && s[i + 1] == '/')) {
        out.write(s[i] == '\n' ? '\n' : ' ');
        i++;
      }
      out.write('  ');
      i++;
      continue;
    }
    out.write(c);
  }
  return out.toString();
}

/// Is a colour applied to this style anywhere in the expression it sits in?
///
/// ⚠️ NOT JUST THE `.copyWith` DIRECTLY AFTER IT. A colour applied to the whole
/// expression counts, and two real sites have that shape:
///
///     style: (isLarge ? headlineMedium : labelSmall).copyWith(color: color)
///
/// Both branches are coloured by the outer call, so neither needs its own — and
/// the sweep that added one to the inner branch was writing dead code, since
/// the outer `copyWith` wins. Scanning only the adjacent call would demand that
/// dead code back.
///
/// So this walks forward to the end of the surrounding expression — allowing
/// the depth to go negative as enclosing brackets close — and asks whether any
/// `copyWith` along the way sets a colour at its own level.
bool _colouredSomewhere(String src, int from) {
  var depth = 0;
  for (var i = from; i < src.length; i++) {
    final c = src[i];
    if (c == '(' || c == '[' || c == '{') {
      depth++;
    } else if (c == ')' || c == ']' || c == '}') {
      depth--;
    } else if ((c == ',' || c == ';') && depth <= 0) {
      return false; // end of this argument or statement
    }
    if (depth <= 0 && src.startsWith('.copyWith', i)) {
      final open = src.indexOf('(', i);
      if (open < 0) return false;
      final close = _closeOf(src, open);
      if (close < 0) return false;
      if (_setsColour(src.substring(open + 1, close))) return true;
      i = close;
    }
  }
  return false;
}

void main() {
  test('every colour-baked text style decides its own colour', () {
    final use = RegExp('AppTextStyles\\.(${_baked.join('|')})\\b');
    final offenders = <String>[];

    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final src = _stripComments(f.readAsStringSync());
      for (final m in use.allMatches(src)) {
        if (!_colouredSomewhere(src, m.end)) {
          offenders.add('${f.path}: ${m[0]} with no colour of its own');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason: 'These render light-mode grey in dark mode. Give each one a '
          'colour — `context.textSecondary` unless it should be something '
          'else:\n${offenders.take(10).join('\n')}',
    );
  });
}
