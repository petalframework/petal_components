// PetalAlertDialog / PetalAlertDialogTrigger hooks.
//
// The component's whole point is friction: the dialog opens focused on the
// least destructive action, Escape runs the same cancel path as the Cancel
// button, and clicking the backdrop does nothing at all. Every spec here
// guards one of those - plus the exit funnel, which is the reason a click on
// Cancel no longer closes the dialog in the same tick.
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import hooks from "../../assets/js/petal_components.js";

const mounted = [];

// jsdom has no <dialog> behaviour: showModal()/close() are not implemented,
// and the `open` property is not wired to them. Stub the parts the hook
// touches so the specs test the hook's decisions, not jsdom's gaps.
function stubDialog(el) {
  el.showModal = () => {
    el.open = true;
    el.showModalCalls = (el.showModalCalls || 0) + 1;
  };
  el.close = () => {
    el.open = false;
    el.closeCalls = (el.closeCalls || 0) + 1;
    // real dialogs fire the close event; the hook's unlock path drains it
    el.dispatchEvent(new Event("close"));
  };
  el.open = false;
  el.showModalCalls = 0;
  el.closeCalls = 0;
  return el;
}

function mount({ withTrigger = false } = {}) {
  const wrap = document.createElement("div");
  wrap.innerHTML = `
    ${
      withTrigger
        ? `<div id="d-trigger" data-dialog="d"><button type="button" id="opener">Delete</button></div>`
        : ""
    }
    <dialog id="d" class="pc-alert-dialog" role="alertdialog">
      <div class="pc-alert-dialog__panel">
        <div class="pc-alert-dialog__footer">
          <button type="button" class="pc-alert-dialog__cancel"
                  data-pc-alert-dialog-cancel data-pc-alert-dialog-close>Cancel</button>
          <button type="button" class="pc-alert-dialog__confirm"
                  data-pc-alert-dialog-confirm data-pc-alert-dialog-close>Continue</button>
        </div>
      </div>
    </dialog>
  `;
  document.body.appendChild(wrap);

  const el = stubDialog(wrap.querySelector("#d"));
  const hook = Object.create(hooks.PetalAlertDialog);
  hook.el = el;
  hook.mounted();

  const entry = { hooks: [hook], wrap };

  let trigger = null;
  if (withTrigger) {
    trigger = wrap.querySelector("#d-trigger");
    const triggerHook = Object.create(hooks.PetalAlertDialogTrigger);
    triggerHook.el = trigger;
    triggerHook.mounted();
    entry.hooks.push(triggerHook);
  }

  mounted.push(entry);

  return {
    hook,
    el,
    wrap,
    trigger,
    cancel: wrap.querySelector(".pc-alert-dialog__cancel"),
    confirm: wrap.querySelector(".pc-alert-dialog__confirm"),
  };
}

function click(el) {
  el.dispatchEvent(new MouseEvent("click", { bubbles: true }));
}

// The exit animation finishing. Real browsers fire this off the CSS
// keyframes; here the spec decides when the 150ms is up.
function endExit(el) {
  el.dispatchEvent(new Event("animationend"));
}

// The ::backdrop's animation reports on the SAME element, distinguished only
// by pseudoElement. jsdom has no AnimationEvent, so stamp the field on.
function endBackdropExit(el) {
  const e = new Event("animationend");
  Object.defineProperty(e, "pseudoElement", { value: "::backdrop" });
  el.dispatchEvent(e);
}

function closing(el) {
  return el.classList.contains("pc-alert-dialog--closing");
}

function locked() {
  return document.body.classList.contains("overflow-hidden");
}

// jsdom's matchMedia always answers false, which is the motion-allowed
// default every spec but the reduced-motion ones want.
function withReducedMotion(fn) {
  const real = window.matchMedia;
  window.matchMedia = (q) => ({ matches: q.includes("reduce"), media: q });
  try {
    fn();
  } finally {
    window.matchMedia = real;
  }
}

describe("PetalAlertDialog", () => {
  afterEach(() => {
    mounted.splice(0).forEach(({ hooks, wrap }) => {
      hooks.forEach((h) => h.destroyed());
      wrap.remove();
    });
  });

  it("locks background scroll on open and unlocks on every close path", () => {
    const { el, cancel } = mount();

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    expect(locked()).toBe(true);

    // close INTENT is not the close: the page stays locked while the dialog
    // is still on screen playing its exit
    click(cancel);
    expect(locked()).toBe(true);

    endExit(el);
    expect(locked()).toBe(false);
  });

  it("a close that bypassed the hook still runs the cancel path", () => {
    // Chrome's close watcher lets a second rapid Escape skip the cancelable
    // `cancel` event entirely - the dialog closes natively without our code
    const { el, cancel } = mount();
    let cancelClicks = 0;
    cancel.addEventListener("click", () => cancelClicks++);

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    // native bypass: the browser closed it, not us
    el.open = false;
    el.dispatchEvent(new Event("close"));

    expect(cancelClicks).toBe(1);
    expect(locked()).toBe(false);
  });

  it("a patch removing an OPEN dialog never leaves the page locked", () => {
    const { el, hook } = mount();
    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    expect(locked()).toBe(true);

    hook.destroyed();
    expect(locked()).toBe(false);
    // afterEach will call destroyed() again; it is idempotent
  });

  it("opens as a modal on the open event", () => {
    const { el } = mount();

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));

    expect(el.showModalCalls).toBe(1);
    expect(el.open).toBe(true);
  });

  it("focuses the cancel button on open, never confirm", () => {
    const { el, cancel } = mount();

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));

    expect(document.activeElement).toBe(cancel);
  });

  it("tells the engine the modality: tap-open asks for focusVisible false, keyboard true", () => {
    // WebKit marks any focus inside a freshly shown modal keyboard-visible -
    // even script focus after a tap, even deferred (measured in real WebKit;
    // this is why the blur-refocus alone satisfied Chromium and still ringed
    // on the maintainer's iPhone). FocusOptions.focusVisible is the shared
    // escape hatch, driven by tracked input modality.
    const { hook, el, cancel } = mount();
    const focusCalls = [];
    cancel.focus = (opts) => focusCalls.push(opts);

    document.dispatchEvent(new Event("pointerdown", { bubbles: true }));
    hook.focusCancel();
    expect(focusCalls).toEqual([{ focusVisible: false }]);

    document.dispatchEvent(
      new KeyboardEvent("keydown", { key: "Tab", bubbles: true }),
    );
    hook.focusCancel();
    expect(focusCalls).toEqual([
      { focusVisible: false },
      { focusVisible: true },
    ]);

    // a modifier chord is a shortcut, not keyboard navigation
    document.dispatchEvent(new Event("pointerdown", { bubbles: true }));
    document.dispatchEvent(
      new KeyboardEvent("keydown", { key: "k", metaKey: true, bubbles: true }),
    );
    hook.focusCancel();
    expect(focusCalls[2]).toEqual({ focusVisible: false });
  });

  it("re-issues a FRESH focus even when the native pass already sits on cancel", () => {
    // showModal()'s own focusing pass marks whatever it lands on as
    // keyboard-visible unconditionally - a permanent ring on every
    // tap-open. A focus() no-op on the already-focused button would keep
    // that state, so focusCancel must blur and refocus: the fresh script
    // focus follows the user's input modality instead (the Radix behavior
    // the maintainer compared against on an iPhone).
    const { hook, cancel } = mount();
    let focusEvents = 0;
    cancel.addEventListener("focus", () => focusEvents++);

    cancel.focus(); // stand in for the native focusing pass
    expect(focusEvents).toBe(1);

    hook.focusCancel();
    expect(focusEvents).toBe(2);
    expect(document.activeElement).toBe(cancel);
  });

  it("ignores a second open while already open", () => {
    const { el } = mount();

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));

    expect(el.showModalCalls).toBe(1);
  });

  it("closes when the cancel button is clicked", () => {
    const { el, cancel } = mount();

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    click(cancel);
    endExit(el);

    expect(el.closeCalls).toBe(1);
    expect(el.open).toBe(false);
  });

  it("closes when the confirm button is clicked", () => {
    const { el, confirm } = mount();

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    click(confirm);
    endExit(el);

    expect(el.closeCalls).toBe(1);
    expect(el.open).toBe(false);
  });

  it("closes when a click lands on a child of an action button", () => {
    const { el, confirm } = mount();
    const span = document.createElement("span");
    confirm.appendChild(span);

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    click(span);
    endExit(el);

    expect(el.closeCalls).toBe(1);
  });

  it("does NOT close on a backdrop click - the friction is the point", () => {
    const { el } = mount();

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    // a backdrop click is a click whose target is the dialog element itself
    click(el);

    expect(el.closeCalls).toBe(0);
    expect(el.open).toBe(true);
  });

  it("does NOT close on a click inside the panel but outside the actions", () => {
    const { el, wrap } = mount();

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    click(wrap.querySelector(".pc-alert-dialog__panel"));

    expect(el.closeCalls).toBe(0);
    expect(el.open).toBe(true);
  });

  it("routes Escape through the cancel button so it runs the same cancel path", () => {
    const { el, cancel } = mount();
    const clicked = [];
    cancel.addEventListener("click", () => clicked.push("cancel"));

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    const cancelEvent = new Event("cancel", { cancelable: true });
    el.dispatchEvent(cancelEvent);
    endExit(el);

    // native close is swallowed; the cancel button drives the close instead
    expect(cancelEvent.defaultPrevented).toBe(true);
    expect(clicked).toEqual(["cancel"]);
    expect(el.open).toBe(false);
    expect(el.closeCalls).toBe(1);
  });

  it("still closes on Escape when there is no cancel button to route through", () => {
    const { el, cancel } = mount();
    cancel.remove();

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    el.dispatchEvent(new Event("cancel", { cancelable: true }));
    endExit(el);

    expect(el.open).toBe(false);
    expect(el.closeCalls).toBe(1);
  });

  it("close is a no-op when the dialog is already closed", () => {
    const { el, confirm } = mount();

    click(confirm);

    expect(el.closeCalls).toBe(0);
  });

  it("removes every listener on destroy so a reused node cannot close a torn-down dialog", () => {
    const { hook, el, confirm } = mount();

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    hook.destroyed();

    el.showModalCalls = 0;
    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    click(confirm);
    endExit(el);
    el.dispatchEvent(new Event("cancel", { cancelable: true }));

    expect(el.showModalCalls).toBe(0);
    expect(el.closeCalls).toBe(0);
  });
});

// The exit funnel. dialog.close() is instant - the element leaves the top
// layer in the same frame - so an out animation only exists if the hook holds
// the close back. These specs pin that hold: one door in (requestClose), one
// door out (finishClose), and nothing that can leave a dialog stuck half-way.
describe("PetalAlertDialog - the exit funnel", () => {
  beforeEach(() => {
    vi.useFakeTimers();
  });

  afterEach(() => {
    vi.useRealTimers();
    mounted.splice(0).forEach(({ hooks, wrap }) => {
      hooks.forEach((h) => h.destroyed());
      wrap.remove();
    });
  });

  function open() {
    const ctx = mount();
    ctx.el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    return ctx;
  }

  it("a close intent marks the dialog closing and holds the real close back", () => {
    const { el, cancel } = open();

    click(cancel);

    expect(closing(el)).toBe(true);
    expect(el.open).toBe(true);
    expect(el.closeCalls).toBe(0);
  });

  it("the animation ending is what closes the dialog, and it clears the class", () => {
    const { el, cancel } = open();

    click(cancel);
    endExit(el);

    expect(el.closeCalls).toBe(1);
    expect(el.open).toBe(false);
    expect(closing(el)).toBe(false);
  });

  it("the watchdog closes the dialog when animationend never arrives", () => {
    // a background tab, a consumer who overrode the keyframes away, a frame
    // dropped at the boundary - the dialog must not stay stuck open
    const { el, cancel } = open();

    click(cancel);
    expect(el.closeCalls).toBe(0);

    vi.advanceTimersByTime(500);

    expect(el.closeCalls).toBe(1);
    expect(closing(el)).toBe(false);
  });

  it("closes exactly once when the animation and the watchdog both land", () => {
    const { el, cancel } = open();

    click(cancel);
    endExit(el);
    vi.advanceTimersByTime(500);

    expect(el.closeCalls).toBe(1);
  });

  it("the ::backdrop finishing first does not cut the box's exit short", () => {
    // the backdrop animates separately and reports on the SAME element; only
    // the box's own animationend may end the exit
    const { el, cancel } = open();

    click(cancel);
    endBackdropExit(el);

    expect(el.closeCalls).toBe(0);
    expect(el.open).toBe(true);

    endExit(el);
    expect(el.closeCalls).toBe(1);
  });

  it("the ENTRANCE animation ending never closes the dialog", () => {
    // same element, same event name - only the closing flag tells them apart
    const { el } = open();

    endExit(el);

    expect(el.closeCalls).toBe(0);
    expect(el.open).toBe(true);
  });

  it("a second close intent during the exit is ignored", () => {
    const { el, cancel, confirm } = open();

    click(cancel);
    click(confirm);
    endExit(el);

    expect(el.closeCalls).toBe(1);
  });

  it("Escape funnels through the same exit as the buttons", () => {
    const { el } = open();

    el.dispatchEvent(new Event("cancel", { cancelable: true }));

    expect(closing(el)).toBe(true);
    expect(el.open).toBe(true);

    endExit(el);
    expect(el.closeCalls).toBe(1);
  });

  it("a programmatic pc:alert-dialog-close funnels through the exit too", () => {
    const { el } = open();

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-close"));

    expect(closing(el)).toBe(true);
    expect(el.open).toBe(true);

    endExit(el);
    expect(el.closeCalls).toBe(1);
  });

  it("pc:alert-dialog-close on a closed dialog is a no-op", () => {
    const { el } = mount();

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-close"));

    expect(closing(el)).toBe(false);
    expect(el.closeCalls).toBe(0);
  });

  it("reopening mid-exit recovers: the exit is abandoned, the dialog stays", () => {
    const { el, cancel } = open();

    click(cancel);
    expect(closing(el)).toBe(true);

    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));

    expect(closing(el)).toBe(false);
    expect(el.open).toBe(true);
    expect(el.closeCalls).toBe(0);
    // it kept the dialog it already had rather than closing and reopening
    expect(el.showModalCalls).toBe(1);
    expect(document.activeElement).toBe(cancel);

    // and the abandoned exit's watchdog cannot close it later
    vi.advanceTimersByTime(500);
    expect(el.closeCalls).toBe(0);
    expect(el.open).toBe(true);
  });

  it("the scroll lock releases exactly once, at the real close", () => {
    const { el, cancel } = open();
    expect(locked()).toBe(true);

    click(cancel);
    expect(locked()).toBe(true);

    endExit(el);
    expect(locked()).toBe(false);

    // a late watchdog must not re-run the unlock against a page that has
    // since opened something else
    document.body.classList.add("overflow-hidden");
    vi.advanceTimersByTime(500);
    expect(locked()).toBe(true);
    document.body.classList.remove("overflow-hidden");
  });

  it("destroy during an exit clears the watchdog and the closing class", () => {
    const { el, hook, cancel } = open();

    click(cancel);
    hook.destroyed();

    expect(closing(el)).toBe(false);
    expect(locked()).toBe(false);

    vi.advanceTimersByTime(500);
    expect(el.closeCalls).toBe(0);
  });

  it("reduced motion skips the animation and closes in the same tick", () => {
    withReducedMotion(() => {
      const { el, cancel } = open();

      click(cancel);

      // nothing to wait on: no animation would ever fire animationend
      expect(closing(el)).toBe(false);
      expect(el.closeCalls).toBe(1);
      expect(el.open).toBe(false);
      expect(locked()).toBe(false);
    });
  });

  it("reduced motion still routes Escape through the cancel path", () => {
    withReducedMotion(() => {
      const { el, cancel } = open();
      const clicked = [];
      cancel.addEventListener("click", () => clicked.push("cancel"));

      el.dispatchEvent(new Event("cancel", { cancelable: true }));

      expect(clicked).toEqual(["cancel"]);
      expect(el.closeCalls).toBe(1);
    });
  });
});

// LiveView merges the dialog's attributes against the SERVER's render, which
// carries neither `open` nor the closing class. Left alone, that means any
// patch - and the action buttons push, so the patch is the common case -
// yanks an open dialog shut with no `close` event: no exit, and a page left
// scroll-locked forever.
describe("PetalAlertDialog - surviving a LiveView patch", () => {
  afterEach(() => {
    mounted.splice(0).forEach(({ hooks, wrap }) => {
      hooks.forEach((h) => h.destroyed());
      wrap.remove();
    });
  });

  // What morphdom does to this element: everything the server did not render
  // comes off.
  function patch(hook, el) {
    hook.beforeUpdate();
    el.open = false;
    el.classList.remove("pc-alert-dialog--closing");
    hook.updated();
  }

  it("an open dialog is still open after a patch", () => {
    const { el, hook, cancel } = mount();
    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));

    patch(hook, el);

    expect(el.open).toBe(true);
    expect(el.showModalCalls).toBe(2);
    expect(document.activeElement).toBe(cancel);
  });

  it("a patch mid-exit keeps the closing class so the exit still finishes", () => {
    const { el, hook, cancel } = mount();
    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    click(cancel);

    patch(hook, el);

    expect(closing(el)).toBe(true);
    expect(el.open).toBe(true);
    expect(el.closeCalls).toBe(0);

    endExit(el);
    expect(el.closeCalls).toBe(1);
    expect(locked()).toBe(false);
  });

  it("a patch never opens a dialog that was closed", () => {
    const { el, hook } = mount();

    patch(hook, el);

    expect(el.open).toBe(false);
    expect(el.showModalCalls).toBe(0);
  });

  it("focus inside the dialog is restored to where the user left it", () => {
    const { el, hook, confirm } = mount();
    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    confirm.focus();

    patch(hook, el);

    expect(document.activeElement).toBe(confirm);
  });

  it("a patch that leaves the dialog open on its own re-does nothing", () => {
    const { el, hook } = mount();
    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));

    hook.beforeUpdate();
    hook.updated();

    expect(el.showModalCalls).toBe(1);
  });
});

// The way in. The dialog can open with one of its buttons where the pointer
// is, and then the second click of a double click on the opener, or a second
// tap, would answer it unread (on a phone, Delete is full width and on top).
// For 500ms after the open, a pointer click within 48px of the last press
// before the open is dropped before the button, onAction or LiveView hear
// it, and the press's mousedown is kept from moving focus. A dropped click
// restarts the half second. Everything else goes through: the keyboard,
// Escape, a click more than 48px away, a late click, any click in a dialog
// the keyboard opened.
describe("PetalAlertDialog - the second click of a double click", () => {
  // The hook reads performance.now() at the open, and at a press or click
  // whose own timeStamp is not on that clock (jsdom stamps events in epoch
  // milliseconds, far past the stub, so every event falls back). The spy
  // hands it `now`, so a spec says to the millisecond how long the user took.
  // A spec that needs an event's own time stamps it with stamp().
  let now = 0;
  const after = (ms) => {
    now = ms;
  };
  // Where the opener sits on screen, and so where the dialog put a button.
  const P = { x: 200, y: 600 };
  const Q = { x: 120, y: 300 };

  // LiveView hears a click on window, bubbling. A spec that sees nothing
  // here knows the button's phx-click never ran.
  let windowHeard;
  const onWindowClick = (e) => windowHeard.push(e);

  beforeEach(() => {
    now = 0;
    vi.spyOn(performance, "now").mockImplementation(() => now);
    windowHeard = [];
    window.addEventListener("click", onWindowClick);
  });

  afterEach(() => {
    window.removeEventListener("click", onWindowClick);
    vi.restoreAllMocks();
    mounted.splice(0).forEach(({ hooks, wrap }) => {
      hooks.forEach((h) => h.destroyed());
      wrap.remove();
    });
  });

  // A press with a position, the way a mouse, a finger or a pen gives one.
  // jsdom has no PointerEvent; a MouseEvent carries clientX/clientY.
  const pressAt = (el, { x, y }) =>
    el.dispatchEvent(
      new MouseEvent("pointerdown", { bubbles: true, clientX: x, clientY: y }),
    );
  // The event's own time, on the performance clock, as a browser stamps it.
  const stamp = (e, t) => {
    if (t !== undefined) Object.defineProperty(e, "timeStamp", { value: t });
    return e;
  };
  const mouseAt = (type, el, { x, y }, detail = 1, t = undefined) => {
    const e = stamp(
      new MouseEvent(type, {
        bubbles: true,
        cancelable: true,
        detail,
        clientX: x,
        clientY: y,
      }),
      t,
    );
    el.dispatchEvent(e);
    return e;
  };
  const clickAt = (el, at, detail = 1, t = undefined) =>
    mouseAt("click", el, at, detail, t);
  const mousedownAt = (el, at, detail = 1, t = undefined) =>
    mouseAt("mousedown", el, at, detail, t);
  // The second half of a double click: the press (pointerdown, then the
  // mousedown that would move focus) and the click all land on whatever
  // the dialog put at that spot.
  const secondClick = (el, at, detail = 1) => {
    pressAt(el, at);
    mousedownAt(el, at, detail);
    return clickAt(el, at, detail);
  };

  // A pointer press on the page at `at`, then the open: what a click on an
  // opener that calls open_alert_dialog/2 comes to.
  function openFrom(at, detail) {
    const ctx = mount();
    pressAt(document.body, at);
    ctx.el.dispatchEvent(new CustomEvent("pc:alert-dialog-open", { detail }));
    return ctx;
  }

  // `opens` is how many times the spec opened the dialog, every open but
  // this one answered: a dropped click neither shows it again nor closes it.
  function expectUnanswered(el, e, opens = 1) {
    expect(e.defaultPrevented).toBe(true);
    expect(windowHeard).toEqual([]);
    expect(closing(el)).toBe(false);
    expect(el.open).toBe(true);
    expect(el.showModalCalls).toBe(opens);
    expect(el.closeCalls).toBe(opens - 1);
  }

  function expectAnswered(el, e) {
    expect(e.defaultPrevented).toBe(false);
    expect(windowHeard).toContain(e);
    expect(closing(el)).toBe(true);
    const closes = el.closeCalls;
    endExit(el);
    expect(el.closeCalls).toBe(closes + 1);
    expect(el.open).toBe(false);
  }

  it("drops a second click on confirm at the open point 40ms after the open", () => {
    const { el, confirm } = openFrom(P);
    let confirmHeard = 0;
    confirm.addEventListener("click", () => confirmHeard++);

    after(40);
    const e = secondClick(confirm, P);

    expectUnanswered(el, e);
    expect(confirmHeard).toBe(0);
  });

  it("drops it on cancel too: the dialog does not flash and go", () => {
    const { el, cancel } = openFrom(P);

    after(40);
    const e = secondClick(cancel, P);

    expectUnanswered(el, e);
    expect(document.activeElement).toBe(cancel);
  });

  it("drops it at 150, 300 and 499ms, and whatever detail the engine reports", () => {
    // iOS Safari is believed to report 1 for every tap; Chrome counts 2 for
    // a fast second tap and 1 for a slower one. A fresh dialog each time: a
    // dropped click restarts the half second, so three clicks on one dialog
    // would each be timed from the click before.
    let opened = 0;
    for (const [ms, detail] of [
      [150, 2],
      [300, 1],
      [499, 1],
    ]) {
      after(opened);
      const { el, confirm } = openFrom(P);

      after(opened + ms);
      expectUnanswered(el, secondClick(confirm, P, detail));
      opened += 1000;
    }
  });

  it("lets the same click through 500ms after the open", () => {
    const { el, confirm } = openFrom(P);

    after(500);
    expectAnswered(el, secondClick(confirm, P));
  });

  it("drops a click 48px from the open point and lets one 49px away through", () => {
    // 49px is just outside the circle: a browser test that clicks confirm's
    // centre 49px or more from where it clicked the opener is never held back
    const { el, confirm } = openFrom(P);

    after(40);
    expectUnanswered(el, secondClick(confirm, { x: P.x + 48, y: P.y }));
    expectAnswered(el, secondClick(confirm, { x: P.x, y: P.y - 49 }));
  });

  it("measures the distance in a straight line", () => {
    // 30 across and 40 down: each under 48, but 50 away
    const { el, confirm } = openFrom(P);

    after(40);
    expectAnswered(el, secondClick(confirm, { x: P.x + 30, y: P.y + 40 }));
  });

  it("never holds back a keyboard click (detail 0)", () => {
    const { el, confirm } = openFrom(P);

    after(40);
    // Enter on confirm: the browser's click has detail 0 and the position
    // of nothing in particular; give it the open point to be sure
    expectAnswered(el, clickAt(confirm, P, 0));
  });

  it("never holds back Escape: the hook's own Cancel click goes through", () => {
    const { el, cancel } = openFrom(P);
    const clicked = [];
    cancel.addEventListener("click", () => clicked.push("cancel"));

    after(40);
    el.dispatchEvent(new Event("cancel", { cancelable: true }));

    expect(clicked).toEqual(["cancel"]);
    expect(closing(el)).toBe(true);
    endExit(el);
    expect(el.closeCalls).toBe(1);
  });

  it("holds nothing back in a dialog opened from the keyboard", () => {
    // the pointer was last at P, then the user tabbed to the opener
    const { el, confirm } = mount();
    pressAt(document.body, P);
    document.dispatchEvent(
      new KeyboardEvent("keydown", { key: "Tab", bubbles: true }),
    );
    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));

    after(40);
    expectAnswered(el, secondClick(confirm, P));
  });

  it("holds nothing back when the trigger says its click had no pointer", () => {
    // assistive technology's activate: detail 0 on the trigger, no key press
    const { el, confirm } = openFrom(P, { keyboard: true });

    after(40);
    expectAnswered(el, secondClick(confirm, P));
  });

  it("holds nothing back when no pointer ever went down", () => {
    const { el, confirm } = mount();
    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));

    after(40);
    expectAnswered(el, secondClick(confirm, { x: 0, y: 0 }));
  });

  it("a press the page stops on its way up still sets the point", () => {
    // an opener inside something that stops pointerdown (a drag handle, a
    // menu): the document listener is in the capture phase, so it hears
    // the press before anything can stop it
    const { el, confirm } = mount();
    const stopper = document.createElement("div");
    document.body.appendChild(stopper);
    stopper.addEventListener("pointerdown", (e) => e.stopPropagation());
    pressAt(stopper, P);
    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    stopper.remove();

    after(40);
    expectUnanswered(el, secondClick(confirm, P));
  });

  it("each open takes its own point and time", () => {
    const { el, confirm } = openFrom(P);
    after(700);
    expectAnswered(el, secondClick(confirm, P));
    windowHeard = [];

    // the next opener is somewhere else, a while later
    after(1000);
    pressAt(document.body, Q);
    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));

    after(1040);
    expectUnanswered(el, secondClick(confirm, Q), 2);
    windowHeard = [];
    expectAnswered(el, secondClick(confirm, P));
  });

  it("an open request for a dialog already open moves neither point nor time", () => {
    // a third click on the opener behind the dialog cannot reach it, but a
    // second open_alert_dialog/2 push can arrive while it is up
    const openAgainFrom = (el, at) => {
      pressAt(document.body, at);
      el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    };

    // the point is still P: inside the half second, a click at Q (where the
    // pointer was for the second request) is a click elsewhere and answers
    const first = openFrom(P);
    after(300);
    openAgainFrom(first.el, Q);
    after(450);
    expectAnswered(first.el, secondClick(first.confirm, Q));
    windowHeard = [];

    // the time is still the first request's: 600ms after it a click at P
    // answers, though the second request came only 300ms before
    after(1000);
    const second = openFrom(P);
    after(1300);
    openAgainFrom(second.el, Q);
    after(1600);
    expectAnswered(second.el, secondClick(second.confirm, P));
  });

  it("a reopen that abandons the exit takes a new point and time", () => {
    const { el, cancel, confirm } = openFrom(P);
    after(600);
    secondClick(cancel, P);
    expect(closing(el)).toBe(true);

    after(650);
    pressAt(document.body, Q);
    el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));
    expect(closing(el)).toBe(false);
    windowHeard = [];

    after(690);
    expectUnanswered(el, secondClick(confirm, Q));
    expect(closing(el)).toBe(false);
    after(700);
    expectAnswered(el, secondClick(confirm, P));
  });

  it("guards a dialog opened through the trigger hook", () => {
    const { el, wrap, confirm } = mount({ withTrigger: true });
    const opener = wrap.querySelector("#opener");

    // the first click of the double click opens it
    secondClick(opener, P);
    expect(el.open).toBe(true);
    windowHeard = [];

    after(40);
    expectUnanswered(el, secondClick(confirm, P));
  });

  it("guards a dialog opened by open_alert_dialog/2 (a dispatched event)", () => {
    const row = document.createElement("tr");
    document.body.appendChild(row);
    const { el, confirm } = openFrom(P, { dispatcher: row });

    after(40);
    expectUnanswered(el, secondClick(confirm, P));
    row.remove();
  });

  it("a LiveView patch to the open dialog does not reset the guard", () => {
    const { el, hook, confirm } = openFrom(P);

    after(20);
    hook.beforeUpdate();
    el.open = false;
    hook.updated();

    after(40);
    const e = secondClick(confirm, P);
    expect(e.defaultPrevented).toBe(true);
    expect(el.open).toBe(true);
    expect(el.closeCalls).toBe(0);
  });

  it("still holds under reduced motion, where an answer closes at once", () => {
    withReducedMotion(() => {
      const { el, confirm } = openFrom(P);

      after(40);
      expectUnanswered(el, secondClick(confirm, P));
      after(700);
      const e = secondClick(confirm, P);
      expect(e.defaultPrevented).toBe(false);
      expect(el.closeCalls).toBe(1);
    });
  });

  it("a dropped click leaves the close and focus-return state as it was", () => {
    const opener = document.createElement("button");
    document.body.appendChild(opener);
    const { el, hook, cancel, confirm } = openFrom(P, { opener });
    const state = () => ({
      closeKind: hook.closeKind,
      actionWithoutPointer: hook.actionWithoutPointer,
      closedByKeyboard: hook.closedByKeyboard,
      closing: hook.closing,
      focusArmed: hook.focusArmed,
      opener: hook.opener,
      active: document.activeElement,
    });
    const before = state();
    expect(before.focusArmed).toBe(true);
    expect(before.opener).toBe(opener);
    expect(before.active).toBe(cancel);

    after(40);
    secondClick(confirm, P);

    expect(state()).toEqual(before);
    opener.remove();
  });

  it("destroyed() takes the guard away with the hook", () => {
    const { el, hook, confirm } = openFrom(P);
    hook.destroyed();

    after(40);
    expect(mousedownAt(confirm, P).defaultPrevented).toBe(false);
    const e = secondClick(confirm, P);
    expect(e.defaultPrevented).toBe(false);
    expect(windowHeard).toContain(e);
  });

  // The press. Chrome moves focus to a button on its mousedown, and a touch
  // sends a mousedown too, so a dropped click alone left focus on confirm
  // and the next Enter answered. jsdom moves no focus, so the specs read
  // defaultPrevented, which is what keeps the browser from moving it.
  describe("the press", () => {
    it("holds back a mousedown at the open point 40ms after the open", () => {
      const { confirm, cancel } = openFrom(P);
      // a listener on the button already sees it held back: capture phase
      let preventedAtButton = null;
      confirm.addEventListener("mousedown", (e) => {
        preventedAtButton = e.defaultPrevented;
      });

      after(40);
      const e = mousedownAt(confirm, P);
      expect(e.defaultPrevented).toBe(true);
      expect(preventedAtButton).toBe(true);
      // only its default: LiveView's window listener still hears it
      let windowDown = 0;
      const onDown = () => windowDown++;
      window.addEventListener("mousedown", onDown);
      mousedownAt(cancel, P);
      window.removeEventListener("mousedown", onDown);
      expect(windowDown).toBe(1);
    });

    it("lets a mousedown 49px away, at 500ms or with detail 0 through", () => {
      const { confirm } = openFrom(P);

      after(40);
      expect(mousedownAt(confirm, { x: P.x, y: P.y - 49 }).defaultPrevented)
        .toBe(false);
      expect(mousedownAt(confirm, P, 0).defaultPrevented).toBe(false);
      after(500);
      expect(mousedownAt(confirm, P).defaultPrevented).toBe(false);
    });

    it("holds back no mousedown in a dialog opened from the keyboard", () => {
      const { el, confirm } = mount();
      pressAt(document.body, P);
      document.dispatchEvent(
        new KeyboardEvent("keydown", { key: "Enter", bubbles: true }),
      );
      el.dispatchEvent(new CustomEvent("pc:alert-dialog-open"));

      after(40);
      expect(mousedownAt(confirm, P).defaultPrevented).toBe(false);
    });

    it("a held-back mousedown alone does not restart the half second", () => {
      const { el, confirm } = openFrom(P);

      after(400);
      expect(mousedownAt(confirm, P).defaultPrevented).toBe(true);
      after(600);
      expectAnswered(el, clickAt(confirm, P));
    });
  });

  // The clock. A click made soon after the open but handled late (behind a
  // long task on a slow phone) is judged by when it happened.
  describe("the clock", () => {
    it("drops a click stamped 100ms after the open though handled at 900ms", () => {
      const { el, confirm } = openFrom(P);

      after(900);
      expect(mousedownAt(confirm, P, 1, 100).defaultPrevented).toBe(true);
      expectUnanswered(el, clickAt(confirm, P, 1, 100));
    });

    it("lets a click stamped 600ms after the open through", () => {
      const { el, confirm } = openFrom(P);

      after(650);
      expectAnswered(el, clickAt(confirm, P, 1, 600));
    });

    it("falls back to performance.now() for a stamp on another clock", () => {
      const { el, confirm } = openFrom(P);

      after(40);
      const e = clickAt(confirm, P);
      // jsdom's own stamp, in epoch milliseconds
      expect(e.timeStamp).toBeGreaterThan(performance.now());
      expectUnanswered(el, e);
      // the dropped click at 40 restarted the half second
      after(539);
      expectUnanswered(el, clickAt(confirm, P));
      after(1039);
      expectAnswered(el, clickAt(confirm, P));
    });

    it("falls back to performance.now() for a stamp of 0", () => {
      // no real input is stamped 0; an event that is must not read as made
      // before the open and be held for as long as the dialog is up
      after(100);
      const { el, confirm } = openFrom(P);

      after(700);
      expectAnswered(el, clickAt(confirm, P, 1, 0));
    });

    it("a dropped click restarts the half second from its own stamp", () => {
      const { el, confirm } = openFrom(P);

      after(900);
      expectUnanswered(el, clickAt(confirm, P, 1, 100));
      // 550ms after the dropped click was made, though only 100ms after it
      // was handled
      after(1000);
      expectAnswered(el, clickAt(confirm, P, 1, 650));
    });

    it("a click stamped before the open counts and does not shorten the half second", () => {
      // made while the dialog was on its way, delivered onto it
      after(100);
      const { el, confirm } = openFrom(P);

      after(120);
      expectUnanswered(el, clickAt(confirm, P, 1, 60));
      // 460ms after the open: still held, though 500ms after that stamp
      after(560);
      expectUnanswered(el, clickAt(confirm, P, 1, 560));
      after(1100);
      expectAnswered(el, clickAt(confirm, P, 1, 1100));
    });
  });

  // A run of quick clicks at the spot: a tremor, a second try on a slow
  // phone. Each dropped click restarts the half second, so the run is held
  // until it pauses.
  describe("a run of clicks", () => {
    it("drops clicks at 200, 400, 600 and 800ms, then answers at 1400ms", () => {
      const { el, confirm } = openFrom(P);

      for (const ms of [200, 400, 600, 800]) {
        after(ms);
        expectUnanswered(el, secondClick(confirm, P));
      }
      after(1400);
      expectAnswered(el, secondClick(confirm, P));
    });

    it("a click 60px away in the middle of a run still answers", () => {
      const { el, confirm } = openFrom(P);

      after(300);
      expectUnanswered(el, secondClick(confirm, P));
      after(500);
      expectAnswered(el, secondClick(confirm, { x: P.x, y: P.y - 60 }));
    });
  });
});

describe("PetalAlertDialogTrigger", () => {
  afterEach(() => {
    mounted.splice(0).forEach(({ hooks, wrap }) => {
      hooks.forEach((h) => h.destroyed());
      wrap.remove();
    });
  });

  it("opens the dialog named in data-dialog", () => {
    const { el, wrap } = mount({ withTrigger: true });

    click(wrap.querySelector("#opener"));

    expect(el.showModalCalls).toBe(1);
    expect(el.open).toBe(true);
  });

  it("does nothing when data-dialog points at no element", () => {
    const { el, trigger, wrap } = mount({ withTrigger: true });
    trigger.dataset.dialog = "not-here";

    expect(() => click(wrap.querySelector("#opener"))).not.toThrow();
    expect(el.showModalCalls).toBe(0);
  });

  it("stops opening the dialog once destroyed", () => {
    const { el, wrap, hooks: _ } = mount({ withTrigger: true });
    mounted[mounted.length - 1].hooks[1].destroyed();

    click(wrap.querySelector("#opener"));

    expect(el.showModalCalls).toBe(0);
  });
});
