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
 * content, to match. Unhidden, the content fades in by the transition disclosure.css gives its opacity, started from
 * 0; hidden, it fades out the same way before it leaves the layout. A product that keeps the state itself, in a
 * framework's model, leaves data-westron-toggle out and sets both attributes, as this does.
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
    var target = event.target;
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
      if (expanded) {
        content.hidden = false;
        // Shown from no box at all, the content has no opacity to start a transition from: start it from 0.
        content.style.opacity = "0";
        getComputedStyle(content).opacity;
        content.style.opacity = "";
        if (!content.getAttribute("style")) content.removeAttribute("style");
      } else {
        content.hidden = true;
      }
    }
  });
})();

/* The Design System artifact's namespace: westron draws with classes and data attributes, so it holds no components. */
window.westron = window.westron || {};
