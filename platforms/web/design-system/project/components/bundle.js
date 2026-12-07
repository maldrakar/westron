/* Generated from platforms/web/src/westron.js by `tools/westron generate`: a copy. Do not edit: change the source. */
/*
 * westron.js (decisions/0020, point 1.2): the behaviour a contract asks for that HTML lacks. A classic script with no
 * dependencies, which holds no state beyond the attributes; safe on any page, a framework's included.
 *
 * Button, loading: "presses are not accepted". A click on a <button aria-busy="true">, from a pointer, Space, Return or
 * a form's implicit submission, is refused in the capture phase on window, before any other handler sees it.
 *
 * Disclosure: a click on a button with data-westron-toggle, the chevron, which no handler before has cancelled with
 * preventDefault(), flips its aria-expanded and sets hidden on each element its aria-controls names, the group's
 * content, to match; a chevron disabled, natively or by aria-disabled="true", is not toggled. The fades are the
 * stylesheet's, not this script's: unhidden after a press, the chevron hovered or focused, the content fades in from
 * disclosure.css's @starting-style; hidden, it fades out before it leaves the layout (not in Firefox, which does not
 * transition display). A product that keeps the state itself, in a framework's model, leaves data-westron-toggle out
 * and sets both attributes, as this does, and its reveals fade the same way.
 */
(function () {
  "use strict";
  var loaded = typeof Symbol === "function" ? Symbol.for("westron.js") : "__westronJS";
  if (window[loaded]) return;
  window[loaded] = true;

  window.addEventListener(
    "click",
    function (event) {
      var target = event.target;
      if (!target || typeof target.closest !== "function") return;
      if (target.closest('button[aria-busy="true"]')) {
        event.preventDefault();
        event.stopImmediatePropagation();
      }
    },
    true
  );

  window.addEventListener("click", function (event) {
    if (event.defaultPrevented) return;
    // The element pressed, inside a shadow root too, where event.target on window is the host.
    var target = event.composedPath ? event.composedPath()[0] : event.target;
    if (!target || typeof target.closest !== "function") return;
    var toggle = target.closest("[data-westron-toggle]");
    if (!toggle || toggle.disabled || toggle.getAttribute("aria-disabled") === "true") return;
    var expanded = toggle.getAttribute("aria-expanded") !== "true";
    toggle.setAttribute("aria-expanded", expanded ? "true" : "false");
    var root = toggle.getRootNode ? toggle.getRootNode() : document;
    var ids = (toggle.getAttribute("aria-controls") || "").split(/\s+/);
    for (var index = 0; index < ids.length; index++) {
      var content = ids[index] && root.getElementById ? root.getElementById(ids[index]) : null;
      if (!content) continue;
      content.hidden = !expanded;
    }
  });
})();

/* The Design System artifact's namespace: westron draws with classes and data attributes, so it holds no components. */
window.westron = window.westron || {};
