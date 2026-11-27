// Interactive Little Wallet Web Bill Splitter.
// Uses the exact same integer-cent largest-remainder split math as backend/server/split.js,
// mints real server-backed PayPal Orders v2 & Venmo Sandbox links, and polls live share status.

const $ = id => document.getElementById(id);
const PALETTE = ["#5E8B4A", "#E08A4F", "#C9637A", "#4F7FB8", "#8B6BB8", "#2E8B8B", "#C48A3A", "#B5584C"];
const STORAGE_KEY = "little_wallet_web_splits_v1";

// Exact integer-cent split math (mirrors backend/server/split.js).
const toCents = v => Math.max(0, Math.round((Number(v) || 0) * 100));
const fromCents = c => (c / 100).toFixed(2);
const money = c => "$" + fromCents(c);

function spread(total, weights) {
  const sum = weights.reduce((a, b) => a + b, 0);
  if (sum === 0) return weights.map((_, i) => (i === 0 ? total : 0));
  const exact = weights.map(w => (total * w) / sum);
  const parts = exact.map(Math.floor);
  let left = total - parts.reduce((a, b) => a + b, 0);
  const order = exact.map((x, i) => [x - Math.floor(x), i]).sort((a, b) => b[0] - a[0] || a[1] - b[1]);
  for (const [, i] of order) {
    if (left-- <= 0) break;
    parts[i] += 1;
  }
  return parts;
}

function computeShares(people, lines, extrasCents) {
  const ids = people.map(p => p.id);
  const res = Object.fromEntries(ids.map(id => [id, { count: 0, subtotal: 0, extras: 0, total: 0 }]));
  for (const line of lines) {
    const cents = toCents(line.price);
    const who = line.people.filter(id => res[id]);
    if (!cents || !who.length) continue;
    spread(cents, who.map(() => 1)).forEach((part, i) => {
      res[who[i]].subtotal += part;
      res[who[i]].count += 1;
    });
  }
  const extras = spread(extrasCents, ids.map(id => res[id].subtotal));
  ids.forEach((id, i) => {
    res[id].extras = extras[i];
    res[id].total = res[id].subtotal + extras[i];
  });
  return res;
}

const PRESETS = {
  tj: () => ({
    title: "Trader Joe's run",
    paidWith: "Apple Pay",
    mode: "itemized",
    evenAmount: "75.68",
    extras: "3.41",
    people: [
      { id: "p1", name: "Jiawen", color: PALETTE[0], organizer: true },
      { id: "p2", name: "Sam", color: PALETTE[1] },
      { id: "p3", name: "Mia", color: PALETTE[2] },
      { id: "p4", name: "Alex", color: PALETTE[3] },
    ],
    items: [
      { id: "i1", emoji: "🥛", name: "Oat milk", price: "4.99", people: ["p1", "p2", "p3", "p4"] },
      { id: "i2", emoji: "🐟", name: "Atlantic salmon", price: "14.99", people: ["p1", "p2"] },
      { id: "i3", emoji: "🥑", name: "Avocados (bag of 4)", price: "5.49", people: ["p3"] },
      { id: "i4", emoji: "🍓", name: "Strawberries", price: "4.29", people: ["p1", "p2", "p3", "p4"] },
      { id: "i5", emoji: "🍞", name: "Sourdough loaf", price: "5.99", people: ["p2", "p4"] },
      { id: "i6", emoji: "🥣", name: "Greek yogurt", price: "6.49", people: ["p4"] },
      { id: "i7", emoji: "☕", name: "Coffee beans", price: "12.99", people: ["p1"] },
      { id: "i8", emoji: "🍝", name: "Pasta + marinara", price: "8.98", people: ["p1", "p2", "p3", "p4"] },
      { id: "i9", emoji: "🍗", name: "Chicken thighs", price: "11.47", people: ["p3", "p4"] },
    ],
  }),
  sushi: () => ({
    title: "Sushi Night",
    paidWith: "Apple Pay",
    mode: "itemized",
    evenAmount: "98.75",
    extras: "19.75",
    people: [
      { id: "p1", name: "Jiawen", color: PALETTE[0], organizer: true },
      { id: "p2", name: "Sam", color: PALETTE[1] },
      { id: "p3", name: "Mia", color: PALETTE[2] },
    ],
    items: [
      { id: "i1", emoji: "🥟", name: "Edamame & gyoza", price: "14.50", people: ["p1", "p2", "p3"] },
      { id: "i2", emoji: "🍣", name: "Omakase nigiri flight", price: "36.00", people: ["p1", "p2"] },
      { id: "i3", emoji: "🍙", name: "Spicy tuna & dragon rolls", price: "28.25", people: ["p1", "p2", "p3"] },
      { id: "i4", emoji: "🍜", name: "Matcha soba + yuzu soda", price: "20.00", people: ["p3"] },
    ],
  }),
  coffee: () => ({
    title: "Morning Coffee Run",
    paidWith: "Apple Pay",
    mode: "itemized",
    evenAmount: "26.00",
    extras: "2.40",
    people: [
      { id: "p1", name: "Jiawen", color: PALETTE[0], organizer: true },
      { id: "p2", name: "Alex", color: PALETTE[3] },
      { id: "p3", name: "Priya", color: PALETTE[4] },
    ],
    items: [
      { id: "i1", emoji: "☕", name: "Oat cortado", price: "5.75", people: ["p1"] },
      { id: "i2", emoji: "🍵", name: "Iced matcha latte", price: "6.50", people: ["p2"] },
      { id: "i3", emoji: "🧋", name: "Vanilla cold brew", price: "5.75", people: ["p3"] },
      { id: "i4", emoji: "🥐", name: "Almond croissants (box)", price: "8.00", people: ["p1", "p2", "p3"] },
    ],
  }),
  blank: () => ({
    title: "Dinner with friends",
    paidWith: "Apple Pay",
    mode: "even",
    evenAmount: "60.00",
    extras: "9.00",
    people: [
      { id: "p1", name: "You", color: PALETTE[0], organizer: true },
      { id: "p2", name: "Sam", color: PALETTE[1] },
      { id: "p3", name: "Alex", color: PALETTE[3] },
    ],
    items: [
      { id: "i1", emoji: "🍽️", name: "Shared meal", price: "60.00", people: ["p1", "p2", "p3"] },
    ],
  }),
};

let seq = 100;
const nextId = prefix => `${prefix}${++seq}`;

let state = {
  ...PRESETS.tj(),
  venmo: "",
};

let activeBoard = null;
let pollTimer = null;

const api = async (path, body) => {
  const res = await fetch(path, {
    method: body ? "POST" : "GET",
    headers: body ? { "Content-Type": "application/json" } : {},
    body: body ? JSON.stringify(body) : undefined,
  });
  const json = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(json.error || "Something went wrong. Please try again.");
  return json;
};

const showBuilderError = msg => {
  const el = $("builder-error");
  el.textContent = msg || "";
  el.hidden = !msg;
};

const showQuickNote = msg => {
  const el = $("quick-note");
  el.textContent = msg || "";
  el.hidden = !msg;
};

// Lightweight natural-language parser inspired by Little Wallet's on-device SmartExpenseParser.
function parseQuickBill(raw) {
  const text = raw.trim();
  if (!text) return null;

  // Extract dollar amount (prefer explicit $XX.XX, otherwise standalone number not followed by % or "ways").
  const dollarMatch = text.match(/\$\s*(\d+(?:\.\d{1,2})?)/);
  const plainMatch = text.match(/(?:^|\s)(\d+(?:\.\d{1,2})?)(?!\s*(?:%|ways?|people|friends))/i);
  const amount = Number(dollarMatch?.[1] || plainMatch?.[1] || 0);

  // Extract optional tip/tax percentage or dollar amount.
  const pctMatch = text.match(/(\d+(?:\.\d{1,2})?)\s*%\s*(?:tip|tax)?/i);
  const tipDollarMatch = text.match(/(?:plus|\+|,)\s*\$?\s*(\d+(?:\.\d{1,2})?)\s*(?:tip|tax)/i);

  // Extract friends after "with ..."
  let friends = [];
  const withMatch = text.match(/\bwith\s+([A-Za-z][A-Za-z\s,&-]+?)(?=(?:\s*(?:,|for|split|at|\$|\d+%|\d+\s*ways|$)))/i);
  if (withMatch) {
    friends = withMatch[1]
      .split(/\s*(?:,|\band\b|&)\s*/i)
      .map(s => s.trim())
      .filter(s => s && !/^(me|myself|i|us|split|tip|tax)$/i.test(s))
      .map(s => s[0].toUpperCase() + s.slice(1, 24))
      .slice(0, 7);
  }
  // If "split N ways" is given without names, create Friend 1..N-1.
  const waysMatch = text.match(/split\s+(\d)\s+ways?/i);
  if (!friends.length && waysMatch) {
    const n = Math.min(8, Math.max(2, Number(waysMatch[1])));
    for (let i = 1; i < n; i++) friends.push(`Friend ${i}`);
  }

  // Extract title: everything before the first number/$/"split"/"with".
  let title = text
    .replace(/\$\s*\d+(?:\.\d{1,2})?/g, "")
    .replace(/\b\d+(?:\.\d{1,2})?\s*%\s*(?:tip|tax)?/gi, "")
    .replace(/\bsplit\s+\d+\s+ways?/gi, "")
    .replace(/\bwith\s+.*/i, "")
    .replace(/\b(?:even|evenly|total|bill|for)\b/gi, "")
    .replace(/[,+]+/g, " ")
    .replace(/\s+/g, " ")
    .trim();
  if (!title) title = "Shared bill";

  const organizerName = state.people[0]?.name || "You";
  const people = [{ id: "p1", name: organizerName, color: PALETTE[0], organizer: true }];
  (friends.length ? friends : ["Sam", "Alex"]).forEach((name, idx) => {
    people.push({ id: `p${idx + 2}`, name, color: PALETTE[(idx + 1) % PALETTE.length] });
  });

  const subtotal = amount > 0 ? Math.min(1000, amount) : 60;
  let extras = 0;
  if (tipDollarMatch) extras = Math.min(500, Number(tipDollarMatch[1]));
  else if (pctMatch) extras = Math.min(500, Math.round(subtotal * Number(pctMatch[1])) / 100);

  return {
    title: title.slice(0, 80),
    paidWith: state.paidWith,
    mode: "even",
    evenAmount: subtotal.toFixed(2),
    extras: extras.toFixed(2),
    people,
    items: [{ id: nextId("i"), emoji: "🧾", name: title.slice(0, 48), price: subtotal.toFixed(2), people: people.map(p => p.id) }],
  };
}

function activeLines() {
  if (state.mode === "even") {
    const amt = Number(state.evenAmount);
    if (!Number.isFinite(amt) || amt <= 0) return [];
    return [{
      id: "even-total",
      emoji: "🧾",
      name: state.title.trim() || "Shared bill",
      price: amt.toFixed(2),
      people: state.people.map(p => p.id),
    }];
  }
  return state.items;
}

function renderFields() {
  $("bill-title").value = state.title;
  $("organizer-name").value = state.people[0]?.name || "";
  $("paid-with").value = state.paidWith;
  $("organizer-venmo").value = state.venmo;
  $("even-amount").value = state.evenAmount;
  $("extras-input").value = state.extras;

  const isItemized = state.mode === "itemized";
  $("mode-itemized").setAttribute("aria-selected", String(isItemized));
  $("mode-even").setAttribute("aria-selected", String(!isItemized));
  $("itemized-panel").hidden = !isItemized;
  $("even-panel").hidden = isItemized;
}

function renderPeople() {
  $("people-count").textContent = `${state.people.length} ${state.people.length === 1 ? "person" : "people"}`;
  const list = $("people-list");
  list.replaceChildren(...state.people.map(person => {
    const pill = document.createElement("div");
    pill.className = "person-pill" + (person.organizer ? " is-org" : "");

    const dot = document.createElement("span");
    dot.className = "dot";
    dot.style.background = person.color;
    dot.textContent = (person.name[0] || "?").toUpperCase();

    const name = document.createElement("span");
    name.className = "person-name";
    name.textContent = person.name;

    pill.append(dot, name);
    if (person.organizer) {
      const badge = document.createElement("small");
      badge.className = "org-tag";
      badge.textContent = "Paid";
      pill.append(badge);
    } else if (state.people.length > 2) {
      const rm = document.createElement("button");
      rm.type = "button";
      rm.className = "rm-btn";
      rm.setAttribute("aria-label", `Remove ${person.name}`);
      rm.textContent = "×";
      rm.onclick = () => removePerson(person.id);
      pill.append(rm);
    }
    return pill;
  }));
}

function renderItems() {
  const wrap = $("items-editor");
  wrap.replaceChildren(...state.items.map(item => {
    const row = document.createElement("div");
    row.className = "item-card";

    const top = document.createElement("div");
    top.className = "item-top";

    const emojiInput = document.createElement("input");
    emojiInput.className = "item-emoji";
    emojiInput.type = "text";
    emojiInput.maxLength = 4;
    emojiInput.value = item.emoji || "🛒";
    emojiInput.setAttribute("aria-label", "Item emoji");
    emojiInput.oninput = e => { item.emoji = e.target.value; };

    const nameInput = document.createElement("input");
    nameInput.className = "item-name";
    nameInput.type = "text";
    nameInput.maxLength = 60;
    nameInput.placeholder = "Item name";
    nameInput.value = item.name;
    nameInput.setAttribute("aria-label", "Item name");
    nameInput.oninput = e => { item.name = e.target.value; renderPreview(); };

    const priceWrap = document.createElement("label");
    priceWrap.className = "price-input";
    const dollar = document.createElement("span");
    dollar.textContent = "$";
    const priceInput = document.createElement("input");
    priceInput.type = "number";
    priceInput.min = "0.01";
    priceInput.max = "1000";
    priceInput.step = "0.01";
    priceInput.inputMode = "decimal";
    priceInput.value = item.price;
    priceInput.setAttribute("aria-label", "Item price");
    priceInput.oninput = e => { item.price = e.target.value; renderPreview(); };
    priceWrap.append(dollar, priceInput);

    const delBtn = document.createElement("button");
    delBtn.type = "button";
    delBtn.className = "icon-del";
    delBtn.textContent = "×";
    delBtn.title = "Remove item";
    delBtn.disabled = state.items.length <= 1;
    delBtn.onclick = () => {
      state.items = state.items.filter(x => x.id !== item.id);
      renderItems();
      renderPreview();
    };

    top.append(emojiInput, nameInput, priceWrap, delBtn);

    // Assignees bar: Everyone quick button + individual person pills
    const assignees = document.createElement("div");
    assignees.className = "item-assignees";

    const allAssigned = state.people.every(p => item.people.includes(p.id));
    const allBtn = document.createElement("button");
    allBtn.type = "button";
    allBtn.className = "who-chip" + (allAssigned ? " active" : "");
    allBtn.textContent = "All";
    allBtn.onclick = () => {
      item.people = allAssigned ? [state.people[0].id] : state.people.map(p => p.id);
      renderItems();
      renderPreview();
    };
    assignees.append(allBtn);

    for (const p of state.people) {
      const on = item.people.includes(p.id);
      const chip = document.createElement("button");
      chip.type = "button";
      chip.className = "who-chip" + (on ? " active" : "");
      if (on) chip.style.setProperty("--chip-color", p.color);

      const dot = document.createElement("span");
      dot.className = "mini-dot";
      dot.style.background = p.color;
      chip.append(dot, document.createTextNode(p.name));

      chip.onclick = () => {
        if (on) {
          if (item.people.length > 1) item.people = item.people.filter(id => id !== p.id);
        } else {
          item.people = [...item.people, p.id];
        }
        renderItems();
        renderPreview();
      };
      assignees.append(chip);
    }

    row.append(top, assignees);
    return row;
  }));
}

function renderPreview() {
  const lines = activeLines();
  const subtotalCents = lines.reduce((sum, l) => sum + toCents(l.price), 0);
  const extrasCents = toCents(state.extras);
  const totalCents = subtotalCents + extrasCents;
  const shares = computeShares(state.people, lines, extrasCents);
  const orgId = state.people[0]?.id;
  const owedBackCents = state.people.filter(p => p.id !== orgId).reduce((s, p) => s + (shares[p.id]?.total || 0), 0);

  $("preview-title").textContent = state.title.trim() || "Untitled bill";
  $("preview-total").textContent = fromCents(totalCents);
  $("preview-owed").textContent = money(owedBackCents);
  $("preview-subtotal").textContent = money(subtotalCents);
  $("preview-extras").textContent = money(extrasCents);
  $("preview-grand").textContent = money(totalCents);

  const list = $("breakdown-list");
  list.replaceChildren(...state.people.map((person, idx) => {
    const share = shares[person.id] || { count: 0, subtotal: 0, extras: 0, total: 0 };
    const li = document.createElement("li");
    li.style.setProperty("--i", idx);

    const av = document.createElement("span");
    av.className = "breakdown-av";
    av.style.background = person.color;
    av.textContent = (person.name[0] || "?").toUpperCase();

    const meta = document.createElement("span");
    meta.className = "name";
    meta.textContent = person.name + (person.organizer ? " (paid)" : "");
    const detail = document.createElement("small");
    if (state.mode === "even") {
      detail.textContent = share.extras ? `even share + ${money(share.extras)} tax/tip` : "even share";
    } else {
      const itemLabel = `${share.count} ${share.count === 1 ? "item" : "items"}`;
      detail.textContent = share.extras ? `${itemLabel} + ${money(share.extras)} tax/tip` : itemLabel;
    }
    meta.append(detail);

    const amt = document.createElement("span");
    amt.className = "amount";
    amt.textContent = money(share.total);

    li.append(av, meta, amt);
    return li;
  }));

  const btn = $("create-links-btn");
  btn.textContent = owedBackCents > 0
    ? `Create PayPal & Venmo Links · get back ${money(owedBackCents)}`
    : "Create PayPal & Venmo Links";
}

function removePerson(id) {
  state.people = state.people.filter(p => p.id !== id);
  for (const item of state.items) {
    item.people = item.people.filter(pid => pid !== id);
    if (!item.people.length) item.people = [state.people[0].id];
  }
  renderPeople();
  renderItems();
  renderPreview();
}

function addPerson(rawName) {
  const name = rawName.trim().slice(0, 40);
  if (!name) return;
  if (state.people.length >= 8) {
    showBuilderError("Up to 8 people are supported in the interactive web demo.");
    return;
  }
  showBuilderError("");
  const used = new Set(state.people.map(p => p.color));
  const color = PALETTE.find(c => !used.has(c)) || PALETTE[state.people.length % PALETTE.length];
  const person = { id: nextId("p"), name, color };
  state.people.push(person);
  // In even mode or on single-item bills, include the new person on shared items automatically.
  if (state.items.length === 1) state.items[0].people.push(person.id);
  renderPeople();
  renderItems();
  renderPreview();
}

// LocalStorage history of splits created in this browser session.
function loadRecent() {
  try { return JSON.parse(localStorage.getItem(STORAGE_KEY) || "[]"); } catch { return []; }
}
function saveRecent(entry) {
  const list = [entry, ...loadRecent().filter(x => x.id !== entry.id)].slice(0, 6);
  try { localStorage.setItem(STORAGE_KEY, JSON.stringify(list)); } catch {}
  renderRecent();
}
function renderRecent() {
  const list = loadRecent();
  $("recent-card").hidden = list.length === 0;
  $("recent-list").replaceChildren(...list.map(item => {
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = "recent-item" + (activeBoard?.id === item.id ? " active" : "");
    btn.innerHTML = `<span></span><strong></strong>`;
    btn.querySelector("span").textContent = item.title;
    btn.querySelector("strong").textContent = `$${item.total}`;
    btn.onclick = () => loadBoard(item.id);
    return btn;
  }));
}

async function copyText(text, btn, doneLabel = "Copied!") {
  try {
    await navigator.clipboard.writeText(text);
    const prev = btn.textContent;
    btn.textContent = doneLabel;
    setTimeout(() => { btn.textContent = prev; }, 1600);
  } catch {
    prompt("Copy link:", text);
  }
}

function renderBoard(board) {
  activeBoard = board;
  $("organizer-board").hidden = false;
  $("board-title").textContent = `${board.title} · $${board.total}`;
  $("board-json-link").href = `/api/splits/${encodeURIComponent(board.id)}`;

  const shares = Object.entries(board.shares || {});
  const totalOwedCents = shares.reduce((s, [, x]) => s + toCents(x.total), 0);
  const collectedCents = shares.filter(([, x]) => x.status === "paid").reduce((s, [, x]) => s + toCents(x.total), 0);
  const pct = totalOwedCents > 0 ? Math.round((collectedCents / totalOwedCents) * 100) : 100;

  $("board-progress-text").textContent = `${money(collectedCents)} of ${money(totalOwedCents)} collected`;
  $("board-progress-fill").style.width = `${pct}%`;

  const container = $("board-shares");
  container.replaceChildren(...shares.map(([, share]) => {
    const card = document.createElement("div");
    card.className = "share-row" + (share.status === "paid" ? " is-paid" : "");

    const top = document.createElement("div");
    top.className = "share-top";

    const who = document.createElement("div");
    who.className = "share-who";
    const av = document.createElement("span");
    av.className = "breakdown-av";
    av.style.background = share.color || "#5E8B4A";
    av.textContent = (share.name[0] || "?").toUpperCase();
    const label = document.createElement("div");
    const strong = document.createElement("strong");
    strong.textContent = share.name;
    const badge = document.createElement("span");
    badge.className = `status-badge status-${share.status}`;
    badge.textContent = share.status === "paid"
      ? `Paid${share.paidVia ? " · " + share.paidVia : ""}`
      : share.status === "opened" ? "Opened link" : "Sent";
    label.append(strong, badge);
    who.append(av, label);

    const amt = document.createElement("span");
    amt.className = "share-amt";
    amt.textContent = `$${share.total}`;
    top.append(who, amt);

    const actions = document.createElement("div");
    actions.className = "share-actions";

    const openLink = document.createElement("a");
    openLink.className = "action-btn action-primary";
    openLink.href = share.link;
    openLink.target = "_blank";
    openLink.rel = "noopener";
    openLink.textContent = share.status === "paid" ? "View Receipt ↗" : "Open PayPal / Venmo ↗";

    const copyBtn = document.createElement("button");
    copyBtn.type = "button";
    copyBtn.className = "action-btn";
    copyBtn.textContent = "Copy link";
    copyBtn.onclick = () => copyText(share.link, copyBtn);

    actions.append(openLink, copyBtn);

    if (share.status !== "paid" && board.id.startsWith("web-") && share.token) {
      const simBtn = document.createElement("button");
      simBtn.type = "button";
      simBtn.className = "action-btn action-sim";
      simBtn.textContent = "Simulate Paid";
      simBtn.title = "Sandbox shortcut: mark this share paid via Venmo without a Sandbox buyer login";
      simBtn.onclick = async () => {
        simBtn.disabled = true;
        simBtn.textContent = "Paying…";
        try {
          await api(`/api/demo/shares/${encodeURIComponent(share.token)}/simulate-paid`, { via: "Venmo" });
          await refreshActiveBoard();
        } catch (err) {
          showBuilderError(err.message);
          simBtn.disabled = false;
          simBtn.textContent = "Simulate Paid";
        }
      };
      actions.append(simBtn);
    }

    card.append(top, actions);
    return card;
  }));

  renderRecent();
  startPolling();
}

async function refreshActiveBoard() {
  if (!activeBoard?.id) return;
  try {
    const fresh = await api(`/api/splits/${encodeURIComponent(activeBoard.id)}`);
    renderBoard(fresh);
  } catch {
    // Split may have been pruned; stop polling quietly.
    stopPolling();
  }
}

async function loadBoard(id) {
  try {
    const fresh = await api(`/api/splits/${encodeURIComponent(id)}`);
    renderBoard(fresh);
    $("organizer-board").scrollIntoView({ behavior: "smooth", block: "nearest" });
  } catch (err) {
    showBuilderError("That older demo split is no longer on the server. Create a fresh one above!");
  }
}

function stopPolling() {
  if (pollTimer) { clearInterval(pollTimer); pollTimer = null; }
}
function startPolling() {
  stopPolling();
  const shares = Object.values(activeBoard?.shares || {});
  const allPaid = shares.length > 0 && shares.every(s => s.status === "paid");
  $("live-poll-label").textContent = allPaid ? "All settled ✓" : "Live sync";
  if (allPaid) return;
  pollTimer = setInterval(() => {
    if (!document.hidden && activeBoard?.id) refreshActiveBoard();
  }, 4000);
}

async function submitSplit() {
  showBuilderError("");
  const lines = activeLines();
  if (state.people.length < 2) return showBuilderError("Add at least one friend to split with.");
  if (!lines.length) return showBuilderError("Enter an amount greater than $0.00.");

  const validLines = lines
    .map(l => ({ ...l, cents: toCents(l.price), who: l.people.filter(id => state.people.some(p => p.id === id)) }))
    .filter(l => l.name.trim() && l.cents > 0 && l.who.length > 0);
  if (!validLines.length) return showBuilderError("Each item needs a name, a price above $0, and at least one person.");
  if (validLines.some(l => l.cents > 100000)) return showBuilderError("Each item must be $1,000 or less in the web demo.");

  const org = state.people[0];
  if (!org.name.trim()) return showBuilderError("Enter who paid the bill.");
  const friendHasShare = state.people.slice(1).some(f => validLines.some(l => l.who.includes(f.id)));
  if (!friendHasShare) return showBuilderError("Assign at least one item to a friend so they have a share to pay.");

  const payload = {
    title: state.title.trim() || "Shared bill",
    paidWith: state.paidWith,
    organizer: { id: org.id, venmo: state.venmo.trim() || undefined },
    people: Object.fromEntries(state.people.map(p => [p.id, { name: p.name.trim() || "Friend", color: p.color }])),
    lines: validLines.map(l => ({
      id: l.id,
      name: l.name.trim(),
      price: fromCents(l.cents),
      people: l.who,
      emoji: (l.emoji || "").trim() || undefined,
    })),
    extras: fromCents(toCents(state.extras)),
  };

  const btn = $("create-links-btn");
  btn.disabled = true;
  btn.textContent = "Minting PayPal & Venmo links…";
  try {
    const made = await api("/api/demo/splits", payload);
    saveRecent({ id: made.id, title: made.title, total: made.total });
    renderBoard(made);
    $("organizer-board").scrollIntoView({ behavior: "smooth", block: "nearest" });
  } catch (err) {
    showBuilderError(err.message);
  } finally {
    btn.disabled = false;
    renderPreview();
  }
}

function applyPreset(name) {
  const fn = PRESETS[name];
  if (!fn) return;
  const venmo = state.venmo;
  state = { ...fn(), venmo };
  showBuilderError("");
  showQuickNote("");
  renderAll();
}

function renderAll() {
  renderFields();
  renderPeople();
  renderItems();
  renderPreview();
}

// Wire up events.
$("bill-title").oninput = e => { state.title = e.target.value; renderPreview(); };
$("organizer-name").oninput = e => {
  state.people[0].name = e.target.value || "You";
  renderPeople();
  renderItems();
  renderPreview();
};
$("paid-with").onchange = e => { state.paidWith = e.target.value; };
$("organizer-venmo").oninput = e => { state.venmo = e.target.value; };
$("even-amount").oninput = e => { state.evenAmount = e.target.value; renderPreview(); };
$("extras-input").oninput = e => { state.extras = e.target.value; renderPreview(); };

$("mode-itemized").onclick = () => { state.mode = "itemized"; renderFields(); renderPreview(); };
$("mode-even").onclick = () => {
  const sub = state.items.reduce((s, l) => s + toCents(l.price), 0);
  if (sub > 0) state.evenAmount = fromCents(sub);
  state.mode = "even";
  renderFields();
  renderPreview();
};

$("add-person-form").onsubmit = e => {
  e.preventDefault();
  addPerson($("new-person-name").value);
  $("new-person-name").value = "";
};

$("add-item-btn").onclick = () => {
  if (state.items.length >= 25) return showBuilderError("Up to 25 items in the web demo.");
  state.items.push({ id: nextId("i"), emoji: "🛒", name: "", price: "10.00", people: state.people.map(p => p.id) });
  renderItems();
  renderPreview();
  const names = $("items-editor").querySelectorAll(".item-name");
  names[names.length - 1]?.focus();
};

document.querySelectorAll(".pct-pills .mini-pill").forEach(btn => {
  btn.onclick = () => {
    const pct = Number(btn.dataset.pct);
    const subCents = activeLines().reduce((s, l) => s + toCents(l.price), 0);
    const calc = Math.round((subCents * pct) / 100);
    state.extras = fromCents(calc);
    $("extras-input").value = state.extras;
    renderPreview();
  };
});

document.querySelectorAll("#presets .chip").forEach(btn => {
  btn.onclick = () => applyPreset(btn.dataset.preset);
});

$("quick-form").onsubmit = e => {
  e.preventDefault();
  const parsed = parseQuickBill($("quick-input").value);
  if (!parsed) return;
  state = { ...parsed, venmo: state.venmo };
  showBuilderError("");
  showQuickNote(`Filled "${parsed.title}" ($${parsed.evenAmount}${Number(parsed.extras) > 0 ? ` + $${parsed.extras} tax/tip` : ""}) split across ${parsed.people.map(p => p.name).join(", ")}. Edit anything below or mint links now.`);
  renderAll();
};

$("create-links-btn").onclick = submitSplit;
$("refresh-board-btn").onclick = refreshActiveBoard;
$("copy-all-btn").onclick = () => {
  if (!activeBoard) return;
  const lines = Object.values(activeBoard.shares).map(s => `${s.name} ($${s.total}): ${s.link}`);
  copyText(`${activeBoard.title} — Little Wallet\n` + lines.join("\n"), $("copy-all-btn"), "Copied all!");
};
$("clear-recent-btn").onclick = () => {
  try { localStorage.removeItem(STORAGE_KEY); } catch {}
  renderRecent();
};

document.addEventListener("visibilitychange", () => {
  if (!document.hidden && activeBoard?.id) refreshActiveBoard();
});

// Boot: fetch environment badge and restore latest split if any.
renderAll();
renderRecent();
api("/api/config").then(cfg => {
  $("env-pill").textContent = cfg.env === "live" ? "PayPal Live" : "PayPal Sandbox";
}).catch(() => {});
const recent = loadRecent();
if (recent.length) loadBoard(recent[0].id);
