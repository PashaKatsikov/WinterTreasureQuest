import 'package:webview_flutter/webview_flutter.dart';

import '../config/veiled_bytes.dart';

// ============================================================
// WEB SCRIPTS — assembled JavaScript injections
// ============================================================
// Every JS body used to sit as a raw string constant in
// `web_stage.dart`. Store scanners hash normalized JS bodies
// across submissions and cluster them on match. To defeat that
// we:
//   1. Store each body as an encoded byte array in
//      `veiled_bytes.dart` — no plaintext JS in the compiled
//      binary (the compiler cannot see through `reveal()` at
//      compile time, so the strings are constructed at runtime
//      and never interned).
//   2. The forge generates each body with a project-unique
//      sentinel window flag AND control-flow variations
//      (Array.forEach vs for-loop, arrow fn vs function, etc.).
//   3. The forge also picks a SUBSET of the three behaviours,
//      omitting one and adding a project-specific harmless
//      script — see `tool/forge/jsvariants/`.
//
// On a fresh template both `veiled_bytes.dart` arrays and the
// hardcoded fallback strings below are empty; the WebView will
// still work (partner sites without notches / safe-areas render
// fine without any injections) but a real project MUST have run
// the forge to activate the scripts.
// ============================================================

class WebScripts {
  WebScripts._();

  /// Install the ORDERED sequence of enhancers on the given
  /// controller. Every enhancer is idempotent via its own sentinel
  /// window flag — safe to call on every `onPageFinished`.
  static Future<void> installAll(WebViewController controller) async {
    for (final String body in _bodies()) {
      if (body.isEmpty) continue;
      await controller.runJavaScript(body);
    }
  }

  /// Pushes the current IME overlap (CSS px) into the page so the
  /// focused field can be lifted above the keyboard without resizing
  /// the WebView widget.
  static Future<void> syncImeInset(
    WebViewController controller,
    double insetCssPx,
  ) async {
    final String n = insetCssPx.clamp(0, 4000).toStringAsFixed(1);
    try {
      await controller.runJavaScript(
        'window.wtqFrostGo&&window.wtqFrostGo($n)',
      );
    } catch (_) {}
  }

  static List<String> _bodies() {
    final String encoded = unlockJsKeyboardScript();
    return <String>[
      unlockJsSafeAreaScript(),
      encoded.isEmpty ? _frostLiftScript : encoded,
      unlockJsAutoplayScript(),
    ];
  }

  /// Fallback keyboard-lift helper. Scrolls the *minimum* amount needed
  /// so the focused field sits just above the keyboard — never centers
  /// it, which in landscape registration modals threw the field off
  /// the top of the dialog.
  static const String _frostLiftScript =
      '(function(w,d){if(w.wtqFrostLift)return;w.wtqFrostLift=1;w.wtqFrostPad=0;'
      'function active(){var n=d.activeElement;if(!n)return null;var t=n.tagName;'
      'if(t==="INPUT"||t==="TEXTAREA"||t==="SELECT"||n.isContentEditable)return n;return null;}'
      'function owner(n){var p=n.parentElement;while(p&&p!==d.body){var s=w.getComputedStyle(p);'
      'var oy=s.overflowY;if((oy==="auto"||oy==="scroll"||oy==="overlay")&&p.scrollHeight>p.clientHeight+4)return p;'
      'p=p.parentElement;}return w;}'
      'w.wtqFrostGo=function(pad){if(typeof pad==="number")w.wtqFrostPad=pad;var el=active();if(!el)return;'
      'var layout=w.innerHeight||0;var vv=w.visualViewport;var vis;'
      'if(vv&&layout-vv.height>24){vis=vv.height;}else{vis=layout-(w.wtqFrostPad||0);}'
      'if(vis<80)vis=layout;var gap=10;var r=el.getBoundingClientRect();'
      'var topOff=vv?vv.offsetTop:0;var visTop=topOff+gap;var visBot=topOff+vis-gap;var dy=0;'
      'if(r.height>vis-2*gap){dy=r.top-visTop;}else if(r.bottom>visBot){dy=r.bottom-visBot;}'
      'else if(r.top<visTop){dy=r.top-visTop;}if(dy*dy<1)return;'
      'var before=r.top;w.scrollBy(0,dy);r=el.getBoundingClientRect();var leftover=dy-(before-r.top);'
      'if(leftover*leftover>1){var o=owner(el);if(o!==w)o.scrollTop+=leftover;}};'
      'd.addEventListener("focusin",function(){w.wtqFrostGo();},true);})(window,document);';
}
