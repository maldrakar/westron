/* Generated from platforms/web/src/westron.js by `tools/westron generate`: a copy. Do not edit: change the source. */
/*
 * westron.js (decisions/0020, point 1.2): the behaviour a contract asks for that HTML lacks. A classic script with no
 * dependencies, which holds no state beyond the attributes; safe on any page, a framework's included.
 *
 * Button, loading: "presses are not accepted". A click on a <button aria-busy="true">, from a pointer, Space, Return or
 * a form's implicit submission, is refused in the capture phase on window, before any other handler sees it.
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
})();

/* The Design System artifact's namespace: westron draws with classes and data attributes, so it holds no components. */
window.westron = window.westron || {};
